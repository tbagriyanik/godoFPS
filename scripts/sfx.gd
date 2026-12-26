class_name SFX

static var _stream_cache: Dictionary = {}

# Ses bus'lari: Master -> Music / SFX / Ambient
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const BUS_AMBIENT: StringName = &"Ambient"
static var _buses_ready := false

static func ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX, BUS_AMBIENT]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")

static func set_bus_volume(bus_name: StringName, v: float) -> void:
	ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	if v <= 0.0:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		# 0-100 -> -30 dB .. 0 dB
		AudioServer.set_bus_volume_db(idx, lerpf(-30.0, 0.0, v / 100.0))

# Kayitli kanal seslerini oyun basinda uygular (menu.acilmadan once de dogru duyulsun)
static func apply_saved_volumes(path: String = "user://save.cfg") -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for entry in [["vol_music", BUS_MUSIC], ["vol_sfx", BUS_SFX], ["vol_ambient", BUS_AMBIENT]]:
		set_bus_volume(entry[1], float(cfg.get_value("settings", entry[0], 100.0)))

static func _cached(key: String, builder: Callable) -> AudioStreamWAV:
	if _stream_cache.has(key):
		return _stream_cache[key]
	# warm_async işi bittiyse sonucu buradan da al (su şelalesi gibi erken
	# çağıranlar async yolu bypass etmeden yararlanır).
	var warmed := warmed_stream(key)
	if warmed != null:
		return warmed
	var s := builder.call() as AudioStreamWAV
	_stream_cache[key] = s
	return s

# --- Asenkron ön üretim -----------------------------------------------------
# Uzun loop'lar (kuş/müzik/su) sample-sample GDScript'te üretilir ve yüzlerce
# ms sürer. warm_async() bunları WorkerThreadPool'da üretir; warmed_stream()
# ana thread'de sonucu almaya yarar. Builder'lar _stream_cache'e thread'den
# dokunmaz; sonuç ancak warmed_stream() ile ana thread'e girer.

static var _warm_tasks: Dictionary = {}
static var _warm_results: Dictionary = {}
static var _warm_mutex := Mutex.new()
static var _warm_started := false

static func warm_async() -> void:
	if _warm_started:
		return
	_warm_started = true
	# Yalnızca world_gen'in _pending_loops ile her frame yokladığı anahtarlar;
	# task sonucu mutlaka consumed edilir (wait_for_task_completion şartı).
	for spec in [["birds", _build_birds_loop], ["music_day", _build_music_day_loop]]:
		var key: String = spec[0]
		_warm_results[key] = null
		_warm_tasks[key] = WorkerThreadPool.add_task(_warm_run.bind(key, spec[1] as Callable))

## wait_for_task_completion sonuç döndürmez; builder çıktısını paylaşılan
## sözlükten okuruz. Yazma/okuma mutex ile korunur.
static func _warm_run(key: String, builder: Callable) -> void:
	var s := builder.call() as AudioStreamWAV
	_warm_mutex.lock()
	_warm_results[key] = s
	_warm_mutex.unlock()

## Hazırsa stream'i döndürür ve cache'e işler; henüz bitmediyse null.
static func warmed_stream(key: String) -> AudioStreamWAV:
	if not _warm_tasks.has(key):
		return null
	var task_id: int = _warm_tasks[key]
	if not WorkerThreadPool.is_task_completed(task_id):
		return null
	WorkerThreadPool.wait_for_task_completion(task_id)
	_warm_tasks.erase(key)
	_warm_mutex.lock()
	var s: AudioStreamWAV = _warm_results.get(key)
	_warm_results.erase(key)
	_warm_mutex.unlock()
	if s != null:
		_stream_cache[key] = s
	return s

static func _make_wav(samples: PackedFloat32Array, sample_rate: int = 22050, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var s := clampi(int(samples[i] * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

# --- Sentez yardımcıları ----------------------------------------------------
# Tüm prosedürel sesler bu katmanlı yapı taşları üstüne kurulu:
# _env (zarf), _blip (frekans kaymalı sinüs), _noise (filtreli gürültü),
# _loop_tail (döngü dikişini gizleyen çapraz karışım) ve _soft_limit.

## p ∈ [0,1] için hızlı atak + üstel sönüm zarfı.
static func _env(p: float, attack: float, decay_pow: float) -> float:
	return minf(p / maxf(attack, 0.0001), 1.0) * pow(1.0 - p, decay_pow)

## dst içine [t0, t0+dur) aralığında f0 -> f1 frekans kayması yapan sinüs ekler.
## harm > 0 ise ikinci armonik de eklenir. vib_hz/vib_amp titreşim (vibrato) ekler.
static func _blip(dst: PackedFloat32Array, sr: int, t0: float, dur: float,
		f0: float, f1: float, amp: float, attack: float = 0.01, decay_pow: float = 1.8,
		vib_hz: float = 0.0, vib_amp: float = 0.0, harm: float = 0.0) -> void:
	var s0 := maxi(0, int(t0 * sr))
	var n := int(dur * sr)
	if n <= 0:
		return
	var lim := mini(s0 + n, dst.size())
	var phase := 0.0
	for j in range(lim - s0):
		var idx := s0 + j
		var p := float(j) / float(n)
		var lt := float(j) / float(sr)
		var f := lerpf(f0, f1, p)
		if vib_hz > 0.0:
			f += sin(TAU * vib_hz * lt) * vib_amp
		phase += TAU * f / float(sr)
		var s := sin(phase)
		if harm > 0.0:
			s += harm * sin(phase * 2.0)
		dst[idx] += s * _env(p, attack, decay_pow) * amp

## dst içine [t0, t0+dur) aralığında filtrelenmiş gürültü patlaması ekler.
## lp_alpha: tek kutuplu alçak geçiren katsayısı (küçük = koyu bas).
## hp_alpha > 0 ise ikinci aşamalı basit yüksek geçiren eklenir.
## arch = true ise zarf sinüs kemeri olur (whoosh/swell için), değilse atak+sönüm.
static func _noise(dst: PackedFloat32Array, sr: int, rng: RandomNumberGenerator,
		t0: float, dur: float, amp: float, lp_alpha: float, decay_pow: float,
		hp_alpha: float = 0.0, attack: float = 0.02, arch: bool = false) -> void:
	var s0 := maxi(0, int(t0 * sr))
	var n := int(dur * sr)
	if n <= 0:
		return
	var lim := mini(s0 + n, dst.size())
	var lp := 0.0
	var lp2 := 0.0
	for j in range(lim - s0):
		var idx := s0 + j
		var p := float(j) / float(n)
		var w := rng.randf_range(-1.0, 1.0)
		lp += lp_alpha * (w - lp)
		var sig := lp
		if hp_alpha > 0.0:
			lp2 += lp_alpha * (sig - lp2)
			sig = sig - lp2
		var env := sin(PI * p) if arch else _env(p, attack, decay_pow)
		dst[idx] += sig * env * amp

## Döngü sonunu başa harmanlar: kuyruk, baştaki örneklerle karışır.
static func _loop_tail(samples: PackedFloat32Array, sr: int, secs: float) -> void:
	var fade := mini(int(secs * sr), samples.size() / 2)
	for i in fade:
		var p := float(i) / float(fade)
		var idx := samples.size() - fade + i
		samples[idx] = lerpf(samples[idx], samples[i], p)

## Tepe genliği peak'i aşarsa tüm tamponu orantılı kısar (yumuşak sınır).
static func _soft_limit(samples: PackedFloat32Array, peak: float = 0.92) -> void:
	var m := 0.0
	for s in samples:
		m = maxf(m, absf(s))
	if m <= peak or m <= 0.0:
		return
	var k := peak / m
	for i in samples.size():
		samples[i] *= k

## Yumuşak kırpma: saf sinüse tek harmonikler ekler, dijital tıkanma yapmaz.
static func _drive(x: float, amount: float) -> float:
	var k := 1.0 + amount * 6.0
	return tanh(x * k) / tanh(k)

## İki kutuplu rezonatör. st = [y1, y2]. Çıkış kabaca giriş genliğinde kalır.
static func _reson_step(x: float, freq: float, sr: float, q: float, st: PackedFloat32Array) -> float:
	var f := clampf(freq, 40.0, sr * 0.45)
	var qq := maxf(q, 0.7)
	var w := TAU * f / sr
	var r := clampf(exp(-PI * (f / qq) / sr), 0.0, 0.992)
	var y := x + 2.0 * r * cos(w) * st[0] - r * r * st[1]
	y = clampf(y, -8.0, 8.0)
	st[1] = st[0]
	st[0] = y
	return y * (1.0 - r) * 2.2

## Filtrelenmiş gürültüden tek formant: nefes, hırıltı, rüzgar ıslığı.
static func _formant_noise(dst: PackedFloat32Array, sr: int, rng: RandomNumberGenerator,
		t0: float, dur: float, amp: float, freq: float, q: float,
		attack: float = 0.02, decay_pow: float = 1.4) -> void:
	var s0 := maxi(0, int(t0 * sr))
	var n := int(dur * sr)
	if n <= 0:
		return
	var lim := mini(s0 + n, dst.size())
	var st := PackedFloat32Array([0.0, 0.0])
	for j in range(lim - s0):
		var p := float(j) / float(n)
		var y := _reson_step(rng.randf_range(-1.0, 1.0), freq, float(sr), q, st)
		dst[s0 + j] += y * _env(p, attack, decay_pow) * amp

## Kuş ötüşü: kayan taşıyıcı + hızlı FM. Düz sinüsten daha "boğazlı" duyulur.
static func _fm_chirp(dst: PackedFloat32Array, sr: int, t0: float, dur: float,
		f0: float, f1: float, amp: float, mod_hz: float, mod_depth: float,
		attack: float = 0.012, decay_pow: float = 2.2) -> void:
	var s0 := maxi(0, int(t0 * sr))
	var n := int(dur * sr)
	if n <= 0:
		return
	var lim := mini(s0 + n, dst.size())
	var phase := 0.0
	var mod_phase := 0.0
	for j in range(lim - s0):
		var p := float(j) / float(n)
		var f := lerpf(f0, f1, p)
		mod_phase += TAU * mod_hz / float(sr)
		phase += TAU * (f + sin(mod_phase) * mod_depth) / float(sr)
		var s := sin(phase) + 0.18 * sin(phase * 2.03)
		dst[s0 + j] += s * _env(p, attack, decay_pow) * amp

## Ortak ayak sesi gövdesi: alçak frekanslı bas tokmağı + yüzeye göre
## filtreli gürültü + isteğe bağlı kısmi tonlar (metal/ahşap tınıları).
## partials: Array of [frekans, bağıl_genlik]
static func _footstep_body(samples: PackedFloat32Array, sr: int, rng: RandomNumberGenerator,
		dur: float, noise_lp: float, noise_amp: float, noise_pow: float,
		thump_f0: float, thump_f1: float, thump_amp: float,
		partials: Array, partial_amp: float, noise_hp: float = 0.0) -> void:
	# Topuk vuruşu: sert zeminde kısa tık, yumuşak zeminde daha uzun hışırtı.
	var hard := partials.size() > 0
	var click_dur := 0.011 if hard else 0.028
	var click_lp := 0.78 if hard else clampf(noise_lp + 0.22, 0.28, 0.62)
	_noise(samples, sr, rng, 0.0, click_dur, noise_amp * (0.72 if hard else 0.48), click_lp, 5.2, 0.18 if hard else 0.06, 0.001)
	_noise(samples, sr, rng, 0.006, dur, noise_amp * 0.85, noise_lp, noise_pow, noise_hp, 0.012)
	# Gövde tokmağı + taban gecikmesi. İkinci vuruş "topuk-parmak" ayrımını verir.
	_blip(samples, sr, 0.0, dur * 0.55, thump_f0, thump_f1, thump_amp, 0.003, 3.4, 0.0, 0.0, 0.28)
	_blip(samples, sr, 0.012, dur * 0.42, thump_f0 * 0.68, thump_f1 * 0.82, thump_amp * 0.42, 0.004, 4.0)
	if noise_lp < 0.22:
		# Kar: birkaç ayrı çıtır.
		for k in 5:
			_noise(samples, sr, rng, rng.randf_range(0.0, dur * 0.5), 0.01, noise_amp * 0.28, 0.72, 5.5, 0.12, 0.001)
	for pt in partials:
		var f: float = float(pt[0]) * rng.randf_range(0.975, 1.025)
		_blip(samples, sr, 0.001, dur * 0.72, f, f * 0.972, partial_amp * float(pt[1]), 0.0012, 3.8, 0.0, 0.0, 0.15)

## Ortak köpek havlaması gövdesi: perdesi hızla düşen (veya tırmanan)
## titreşimli gövde + formant benzeri filtreli gürültü dokusu.
static func _bark_body(seed_val: int, dur: float, f_start: float, f_end: float,
		lp_alpha: float, noise_amp: float, body_amp: float, harm: float) -> PackedFloat32Array:
	var sr := 44100
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var phase := 0.0
	var sweep := dur * 0.7
	for i in count:
		var t := float(i) / sr
		var p := t / dur
		var f := lerpf(f_start, f_end, clampf(t / sweep, 0.0, 1.0))
		phase += TAU * f / float(sr)
		var s := sin(phase)
		if harm > 0.0:
			s += harm * sin(phase * 1.5) + harm * 0.55 * sin(phase * 2.07)
		s += 0.28 * sin(phase * 0.5)
		# Glottal pürüz: düz sinüs yerine boğaz titreşimi.
		var rough := 0.72 + 0.28 * sin(TAU * 37.0 * t)
		samples[i] = _drive(s, 0.35) * _env(p, 0.008, 2.2) * body_amp * rough
	_noise(samples, sr, rng, 0.0, dur * 0.35, noise_amp, lp_alpha, 2.6, 0.08, 0.002)
	_formant_noise(samples, sr, rng, 0.0, dur, noise_amp * 0.85, lerpf(f_start, f_end, 0.35) * 1.7, 5.5, 0.006, 1.8)
	_formant_noise(samples, sr, rng, 0.0, dur * 0.7, noise_amp * 0.4, lerpf(f_start, f_end, 0.2) * 3.1, 7.0, 0.004, 2.2)
	_soft_limit(samples, 0.95)
	return samples

static var _switch_stream: AudioStream = null
static func make_switch_sound() -> AudioStream:
	if _switch_stream == null:
		_switch_stream = ResourceLoader.load("res://assets/audio/sfx/switch_sound.ogg")
	return _switch_stream

static var _door_open_stream: AudioStream = null
static var _door_close_stream: AudioStream = null
static func make_door_sound(opening: bool) -> AudioStream:
	if opening:
		if _door_open_stream == null:
			_door_open_stream = ResourceLoader.load("res://assets/audio/sfx/door_open.ogg")
		return _door_open_stream
	if _door_close_stream == null:
		_door_close_stream = ResourceLoader.load("res://assets/audio/sfx/door_close.ogg")
	return _door_close_stream

static func make_drone_loop() -> AudioStream:
	# Dron sesi su loop'undan ayrı tutulur: pervane uğultusu + elektrikli motor
	# harmonikleri, su püskürtme/çevre sesleriyle karışmaz.
	return _cached("drone_motor", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 1.6
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9041
		var phase := 0.0
		var phase2 := 0.0
		for i in count:
			var t := float(i) / float(sr)
			var pulse := 0.86 + 0.14 * sin(TAU * 5.0 * t)
			phase += TAU * (176.0 + 5.0 * sin(TAU * 0.7 * t)) / float(sr)
			phase2 += TAU * 352.0 / float(sr)
			var motor := sin(phase) * 0.28 + sin(phase2) * 0.11
			var rotor := sin(TAU * 880.0 * t) * 0.035 + sin(TAU * 1320.0 * t) * 0.018
			var electrical := sin(TAU * 74.0 * t) * 0.045
			var body_noise := rng.randf_range(-1.0, 1.0) * 0.012
			samples[i] = (motor * pulse + rotor + electrical + body_noise) * 0.72
		_loop_tail(samples, sr, 0.12)
		_soft_limit(samples, 0.86)
		return _make_wav(samples, sr, true))

static func make_city_traffic_loop() -> AudioStream:
	return _cached("city_traffic", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 8.0
		var samples := PackedFloat32Array()
		samples.resize(int(sr * dur))
		var rng := RandomNumberGenerator.new()
		rng.seed = 4421
		var engine_phase := 0.0
		for i in samples.size():
			var t := float(i) / float(sr)
			engine_phase += TAU * (58.0 + 4.0 * sin(TAU * 0.13 * t)) / float(sr)
			var engine := sin(engine_phase) * 0.055 + sin(engine_phase * 2.0) * 0.025
			var road_noise := rng.randf_range(-1.0, 1.0) * 0.018
			var distant := sin(TAU * 92.0 * t) * 0.012
			samples[i] = engine + road_noise + distant
		_loop_tail(samples, sr, 0.35)
		_soft_limit(samples, 0.45)
		return _make_wav(samples, sr, true))

## Araç motoru: 1 sn'lik döngü, temel 40 Hz ve tam katlar (döngü dikişsiz kalır).
## Oynatıcı pitch'i hıza göre yükseltilir.
static func make_vehicle_engine_loop() -> AudioStreamWAV:
	return _cached("vehicle_engine", func() -> AudioStreamWAV:
		var sr := 22050
		var samples := PackedFloat32Array()
		samples.resize(sr)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7741
		for i in samples.size():
			var t := float(i) / float(sr)
			var fire := sin(TAU * 40.0 * t) * 0.32 + sin(TAU * 80.0 * t) * 0.18 + sin(TAU * 120.0 * t) * 0.09 + sin(TAU * 160.0 * t) * 0.04
			var rumble := fire * (0.8 + 0.2 * sin(TAU * 4.0 * t))
			var hiss := rng.randf_range(-1.0, 1.0) * 0.03
			samples[i] = rumble + hiss
		_loop_tail(samples, sr, 0.1)
		_soft_limit(samples, 0.5)
		return _make_wav(samples, sr, true))

## Fren lastiği cıyaklaması: 1 sn'lik döngü, frekans titremeli yüksek ton + sürtünme gürültüsü.
static func make_tire_squeal_loop() -> AudioStreamWAV:
	return _cached("tire_squeal", func() -> AudioStreamWAV:
		var sr := 22050
		var samples := PackedFloat32Array()
		samples.resize(sr)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3307
		for i in samples.size():
			var t := float(i) / float(sr)
			var tone := sin(TAU * 2150.0 * t + 0.09 * sin(TAU * 7.0 * t)) * 0.07
			var grit := rng.randf_range(-1.0, 1.0) * 0.05
			samples[i] = tone + grit
		_loop_tail(samples, sr, 0.08)
		_soft_limit(samples, 0.4)
		return _make_wav(samples, sr, true))

## Acil araç sireni: iki tonlu basit wail döngüsü.
static func make_siren_loop() -> AudioStreamWAV:
	return _cached("siren_loop", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 1.2
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			var t := float(i) / float(sr)
			var phase := fmod(t, 0.6)
			var freq := 620.0 if phase < 0.3 else 860.0
			var body := sin(TAU * freq * t) * 0.18 + sin(TAU * freq * 2.0 * t) * 0.05
			var pulse := 0.85 + 0.15 * sin(TAU * 3.0 * t)
			samples[i] = body * pulse
		_loop_tail(samples, sr, 0.05)
		_soft_limit(samples, 0.45)
		return _make_wav(samples, sr, true))

static var _birds_stream: AudioStream = null
static func make_birds_loop() -> AudioStream:
	if _birds_stream == null:
		_birds_stream = ResourceLoader.load("res://assets/audio/ambient/forest_ambience.mp3")
	return _birds_stream

static func _build_birds_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 12.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	# Seyrek ve doğal duyulan farklı ötüşler; loop aralığında sessiz boşluklar bırakır.
	var chirps := [
		[0.72, 2800.0, 3500.0, 0.16, 0.075],
		[0.96, 3300.0, 2600.0, 0.14, 0.068],
		[2.85, 2350.0, 3050.0, 0.19, 0.064],
		[3.18, 2950.0, 2250.0, 0.16, 0.060],
		[5.15, 3500.0, 3950.0, 0.20, 0.055],
		[6.72, 2550.0, 3350.0, 0.17, 0.068],
		[7.02, 3150.0, 2700.0, 0.15, 0.064],
		[9.05, 2900.0, 2300.0, 0.20, 0.060],
		[9.38, 2500.0, 3200.0, 0.16, 0.056],
		[11.15, 3250.0, 3700.0, 0.13, 0.052],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1904
	for c in chirps:
		var t0: float = c[0]
		var mod := 28.0 + float(int(t0 * 10.0) % 5) * 11.0
		_fm_chirp(samples, sr, t0, c[3], c[1], c[2], c[4], mod, 160.0 + mod, 0.008, 2.1)
		_fm_chirp(samples, sr, t0 + 0.018, c[3] * 0.45, c[2] * 1.01, c[1] * 0.94, c[4] * 0.35, mod * 1.3, 90.0, 0.01, 2.6)
		_formant_noise(samples, sr, rng, t0, 0.03, c[4] * 0.35, c[1] * 0.55, 4.0, 0.004, 3.0)
	_loop_tail(samples, sr, 0.5)
	_soft_limit(samples)
	return _make_wav(samples, sr, true)

static func make_water_loop() -> AudioStreamWAV:
	return _cached("water", _build_water_loop)

static func _build_water_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 2.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var prev := 0.0
	var body := 0.0
	for i in count:
		var t := float(i) / sr
		var n := rng.randf_range(-1.0, 1.0)
		prev = lerpf(prev, n, 0.12)
		body = lerpf(body, prev, 0.035)
		# İki katmanlı su: pembe gövde + orta şırıltı + yavaş şelale salınımı.
		var mod := 0.62 + 0.38 * sin(TAU * 0.9 * t) * sin(TAU * 0.23 * t + 1.3)
		samples[i] = (body * 0.72 + prev * 0.28) * mod * 0.32
	# Arada akan suyun "gurgul" baloncukları: alçak, kısa, biraz gürültülü.
	for k in 14:
		var t0 := 0.05 + float(k) * 0.13 + rng.randf_range(-0.02, 0.02)
		if t0 > dur - 0.15:
			continue
		var bf := rng.randf_range(180.0, 420.0)
		_blip(samples, sr, t0, 0.05, bf, bf * 0.62, 0.045, 0.008, 2.6, 0.0, 0.0, 0.35)
		_formant_noise(samples, sr, rng, t0, 0.04, 0.03, bf * 1.4, 3.5, 0.004, 2.4)
	_loop_tail(samples, sr, 0.25)
	_soft_limit(samples)
	return _make_wav(samples, sr, true)

static var _music_day_stream: AudioStream = null
static func make_music_day_loop() -> AudioStream:
	if _music_day_stream == null:
		_music_day_stream = ResourceLoader.load("res://assets/audio/music/music_day.mp3")
	return _music_day_stream

static func _build_music_day_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 16.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	# Gündüz pad'i: Am9 -> Fmaj9 geçişi, her biri 4 sn; yumuşak attack'lı
	# detune'lu akorlar + ara sıra pentatonik melodi notaları.
	var chords := [
		[[110.00, 0.085], [164.81, 0.060], [220.00, 0.045], [261.63, 0.038], [329.63, 0.022], [493.88, 0.016]],
		[[87.31, 0.085], [130.81, 0.062], [174.61, 0.045], [220.00, 0.040], [261.63, 0.028], [349.23, 0.020]],
		[[98.00, 0.080], [146.83, 0.058], [196.00, 0.045], [246.94, 0.034], [293.66, 0.024], [392.00, 0.018]],
		[[73.42, 0.078], [110.00, 0.058], [146.83, 0.043], [196.00, 0.036], [246.94, 0.024], [329.63, 0.018]],
	]
	for i in count:
		var t := float(i) / sr
		var chord: Array = chords[int(t / 4.0) % chords.size()]
		var bar := clampf(minf(t, dur - t) / 0.8, 0.0, 1.0)
		var val := 0.0
		for v in chord:
			var f: float = v[0]
			var a: float = v[1]
			var trem := 0.72 + 0.28 * sin(TAU * 0.09 * t + f * 0.013)
			# Üç kısmi: temel + yumuşak ikinci + çok hafif üçüncü.
			val += (sin(TAU * f * t) + 0.32 * sin(TAU * f * 2.0 * t) + 0.10 * sin(TAU * f * 3.0 * t)) * a * trem
		samples[i] = val * bar * 0.85
	# Melodi: _blip ile ucuz render (notalar aralıklı, sürekli döngü değil).
	var melody := [
		[0.8, 0.62, 440.00, 0.044], [1.65, 0.55, 523.25, 0.040],
		[3.0, 0.68, 392.00, 0.043], [3.85, 0.52, 329.63, 0.038],
		[5.1, 0.58, 392.00, 0.040], [6.2, 0.68, 523.25, 0.043],
		[7.15, 0.55, 440.00, 0.038], [7.85, 0.62, 392.00, 0.040],
		[8.75, 0.58, 523.25, 0.042], [9.6, 0.55, 587.33, 0.038],
		[11.0, 0.68, 440.00, 0.042], [11.85, 0.52, 392.00, 0.038],
		[13.1, 0.58, 329.63, 0.040], [14.2, 0.68, 392.00, 0.042],
		[15.15, 0.55, 440.00, 0.038],
	]
	for nt in melody:
		_blip(samples, sr, nt[0], nt[1], nt[2], nt[2], nt[3], 0.02, 2.6, 0.0, 0.0, 0.35)
	_loop_tail(samples, sr, 0.9)
	_soft_limit(samples)
	return _make_wav(samples, sr, true)

static var _music_night_stream: AudioStream = null
static func make_music_night_loop() -> AudioStream:
	if _music_night_stream == null:
		_music_night_stream = ResourceLoader.load("res://assets/audio/music/music_night.mp3")
	return _music_night_stream

static func _build_music_night_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 20.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / sr
		# Gece ambiyansı: geniş, alçak pad ve nefes gibi yavaş hareket.
		var pulse := 0.72 + 0.28 * sin(TAU * 0.055 * t)
		var val := sin(TAU * 55.0 * t) * 0.045 + sin(TAU * 82.5 * t) * 0.030 + sin(TAU * 110.0 * t) * 0.018
		val += sin(TAU * 110.0 * t * 1.003) * 0.010
		val += sin(TAU * 164.81 * t) * 0.012
		samples[i] = val * pulse * 0.58
	# Seyrek çan dokunuşları; uzun aralıklar sessizliğe yer bırakır.
	var bells := [
		[1.8, 220.0, 0.026], [5.2, 261.63, 0.023], [9.1, 196.0, 0.024],
		[13.4, 329.63, 0.021], [17.2, 261.63, 0.022],
	]
	for b in bells:
		_blip(samples, sr, b[0], 2.2, b[1], b[1], b[2], 0.01, 1.1, 0.0, 0.0, 0.6)
		_blip(samples, sr, b[0], 2.2, b[1] * 2.76, b[1] * 2.76, b[2] * 0.4, 0.01, 1.4, 0.0, 0.0, 0.7)
	_loop_tail(samples, sr, 1.2)
	_soft_limit(samples)
	return _make_wav(samples, sr, true)

static var _music_boss_stream: AudioStream = null
static func make_music_boss_loop() -> AudioStream:
	if _music_boss_stream == null:
		_music_boss_stream = ResourceLoader.load("res://assets/audio/music/music_day.mp3")
	return _music_boss_stream

static func _build_music_boss_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 12.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / sr
		# Boss teması: düşük ostinato, karanlık armoni ve kontrollü nabız.
		var bass_gate := 1.0 if fposmod(t, 0.6) < 0.28 else 0.12
		var bass_freq := 65.4 if int(t / 3.0) % 2 == 0 else 73.42
		var bass := sin(TAU * bass_freq * t) + 0.42 * sin(TAU * bass_freq * 2.0 * t) + 0.18 * sin(TAU * bass_freq * 3.0 * t)
		var tension := sin(TAU * 466.16 * t) * 0.35 + sin(TAU * 523.25 * t) * 0.28
		tension += sin(TAU * 622.25 * t) * 0.22 + sin(TAU * 349.23 * t) * 0.18
		var drive := 0.62 + 0.38 * sin(TAU * 0.5 * t)
		samples[i] = (bass * 0.13 * bass_gate + tension * 0.045 * drive) * 0.8
	# Yavaş perküsyon, 12 sn'lik cümleye göre yerleştirilir.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9999
	for k in 40:
		var t0 := float(k) * 0.3 + rng.randf_range(-0.012, 0.012)
		if t0 < dur - 0.1 and k % 2 == 0:
			_noise(samples, sr, rng, t0, 0.022, 0.075, 0.55, 4.0, 0.12, 0.001)
	for bt in [0.0, 1.8, 3.6, 5.4, 6.0, 7.8, 9.6, 11.4]:
		_blip(samples, sr, bt, 0.22, 92.0, 42.0, 0.30, 0.003, 3.5)
		_noise(samples, sr, rng, bt, 0.07, 0.20, 0.3, 2.5, 0.0, 0.001)
	_loop_tail(samples, sr, 0.6)
	_soft_limit(samples)
	return _make_wav(samples, sr, true)

static func make_footstep(seed_val: int = 99) -> AudioStreamWAV:
	return _cached("step_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.09)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.085, 0.38, 0.5, 2.0,
			165.0, 85.0, 0.4, [[520.0, 0.3]], 0.12)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_fire_loop() -> AudioStreamWAV:
	return _cached("fire", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 2.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1234
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			# Koyu köz uğultusu + daha parlak alev şırıltısı.
			prev = lerpf(prev, n, 0.06)
			var hiss := rng.randf_range(-1.0, 1.0)
			var lick := 0.75 + 0.25 * sin(TAU * 3.5 * t) * sin(TAU * 0.7 * t)
			samples[i] = (prev * 0.2 + hiss * 0.045) * lick
		# Kor gıcırtısı: çok sayıda kısa, değişken "tıstık" patlamaları.
		for k in 42:
			var t0 := rng.randf_range(0.0, dur - 0.08)
			var fdur := rng.randf_range(0.015, 0.055)
			var amp := rng.randf_range(0.08, 0.32)
			if rng.randf() < 0.7:
				_noise(samples, sr, rng, t0, fdur, amp, 0.65, 4.5, 0.0, 0.001)
			else:
				_blip(samples, sr, t0, fdur, rng.randf_range(500.0, 2300.0),
					rng.randf_range(300.0, 1200.0), amp * 0.5, 0.001, 5.0, 0.0, 0.0, 0.4)
		_loop_tail(samples, sr, 0.3)
		_soft_limit(samples)
		return _make_wav(samples, sr, true))

static func make_ding() -> AudioStreamWAV:
	return _cached("ding", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.6)
		var samples := PackedFloat32Array()
		samples.resize(count)
		# Çan: uyumsuz kısmi oranlarıyla parlak, uzun sönümlü tınlama.
		_blip(samples, sr, 0.0, 0.55, 880.0, 880.0, 0.34, 0.004, 1.5, 0.0, 0.0, 0.7)
		_blip(samples, sr, 0.0, 0.5, 1320.0 * 1.013, 1320.0 * 1.013, 0.2, 0.004, 1.8, 0.0, 0.0, 0.6)
		_blip(samples, sr, 0.0, 0.42, 2217.0, 2217.0, 0.1, 0.004, 2.2, 0.0, 0.0, 0.5)
		_blip(samples, sr, 0.1, 0.4, 1760.0, 1760.0, 0.12, 0.004, 1.9, 0.0, 0.0, 0.5)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Zayıflık isabeti: parlak, yükselen üç tonlu çınlama (kritik hissi).
static func make_weakness_ding() -> AudioStreamWAV:
	return _cached("weakness_ding", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.45)
		var samples := PackedFloat32Array()
		samples.resize(count)
		_blip(samples, sr, 0.0, 0.28, 1568.0, 1568.0, 0.30, 0.002, 2.0, 0.0, 0.0, 0.6)
		_blip(samples, sr, 0.055, 0.34, 2093.0, 2093.0, 0.24, 0.002, 2.2, 0.0, 0.0, 0.55)
		_blip(samples, sr, 0.12, 0.30, 2637.0, 2637.0, 0.16, 0.002, 2.4, 0.0, 0.0, 0.5)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Direnç/bağışıklık: boğuk, kısa "tak" sesi.
static func make_resist_thud() -> AudioStreamWAV:
	return _cached("resist_thud", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.25)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3311
		_blip(samples, sr, 0.0, 0.14, 190.0, 90.0, 0.34, 0.002, 2.6, 0.0, 0.0, 0.25)
		_noise(samples, sr, rng, 0.0, 0.11, 0.2, 0.25, 3.0, 0.3, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Kılıç savurması: havayı yaran geniş gürültü, ince metal ıslığı ile.
static func make_sword_swing() -> AudioStreamWAV:
	return _cached("sword_swing", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.3
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5150
		_noise(samples, sr, rng, 0.0, dur, 0.34, 0.5, 2.2, 0.35, 0.035)
		_noise(samples, sr, rng, 0.02, 0.2, 0.16, 0.82, 2.6, 0.55, 0.03)
		_blip(samples, sr, 0.0, 0.16, 900.0, 320.0, 0.1, 0.03, 2.0, 0.0, 0.0, 0.2)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Ağır saldırı savurması: daha derin, daha uzun, ağırlık hissi veren uğultu.
static func make_heavy_swing() -> AudioStreamWAV:
	return _cached("heavy_swing", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.42
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7710
		_noise(samples, sr, rng, 0.0, dur, 0.4, 0.3, 2.0, 0.25, 0.05)
		_blip(samples, sr, 0.0, 0.3, 260.0, 90.0, 0.2, 0.03, 1.8, 0.0, 0.0, 0.3)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Metal zırha isabet: keskin çınlama + kısa gıcırtı.
static func make_metal_clang() -> AudioStreamWAV:
	return _cached("metal_clang", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.5)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6060
		_blip(samples, sr, 0.0, 0.4, 2400.0, 2350.0, 0.26, 0.001, 2.6, 0.0, 0.0, 0.7)
		_blip(samples, sr, 0.0, 0.32, 3620.0, 3580.0, 0.16, 0.001, 3.0, 0.0, 0.0, 0.6)
		_noise(samples, sr, rng, 0.0, 0.06, 0.22, 0.7, 4.0, 0.4, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Et/kitin isabeti: tok vuruş + kısa ıslak gürültü.
static func make_flesh_hit() -> AudioStreamWAV:
	return _cached("flesh_hit", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.3)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2024
		_blip(samples, sr, 0.0, 0.16, 220.0, 70.0, 0.4, 0.002, 2.2, 0.0, 0.0, 0.3)
		_noise(samples, sr, rng, 0.0, 0.14, 0.3, 0.35, 2.6, 0.15, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Kabuk/zırh kırılması: çatlak + dökülen parça tıkırtıları.
static func make_armor_crack() -> AudioStreamWAV:
	return _cached("armor_crack", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.6
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8801
		_noise(samples, sr, rng, 0.0, 0.09, 0.45, 0.75, 2.6, 0.5, 0.001)
		_blip(samples, sr, 0.0, 0.28, 1400.0, 420.0, 0.2, 0.001, 3.0, 0.0, 0.0, 0.4)
		for k in 7:
			var t0 := rng.randf_range(0.06, 0.45)
			_noise(samples, sr, rng, t0, rng.randf_range(0.01, 0.03), rng.randf_range(0.06, 0.18),
				0.5, 5.0, 0.6, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Örümcek alarm çığlığı: sürüyü uyandıran tiz, titreşimli haykırış.
static func make_spider_screech() -> AudioStreamWAV:
	return _cached("spider_screech", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.7
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1234
		_blip(samples, sr, 0.0, dur, 1500.0, 900.0, 0.26, 0.02, 1.4, 26.0, 0.3, 0.35)
		_blip(samples, sr, 0.0, dur * 0.9, 2300.0, 1300.0, 0.14, 0.03, 1.6, 33.0, 0.35, 0.4)
		_noise(samples, sr, rng, 0.0, 0.5, 0.16, 0.6, 2.0, 0.35, 0.02)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Ateşli ok: alev hışırtısı + hafif patlama.
static func make_fire_whoosh() -> AudioStreamWAV:
	return _cached("fire_whoosh", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.55
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4321
		_noise(samples, sr, rng, 0.0, dur, 0.3, 0.28, 1.5, 0.1, 0.03, true)
		_noise(samples, sr, rng, 0.0, 0.18, 0.24, 0.65, 3.0, 0.5, 0.002)
		_blip(samples, sr, 0.0, 0.3, 170.0, 110.0, 0.16, 0.006, 1.8)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Zehirli ok: tıslayan gaz salımı.
static func make_poison_hiss() -> AudioStreamWAV:
	return _cached("poison_hiss", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.45
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2468
		_noise(samples, sr, rng, 0.0, dur, 0.26, 0.85, 1.6, 0.7, 0.02)
		_noise(samples, sr, rng, 0.04, 0.3, 0.14, 0.4, 2.0, 0.2, 0.03)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Maden muhafızı adımı: taş gümbürtüsü.
static func make_stone_stomp() -> AudioStreamWAV:
	return _cached("stone_stomp", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.5)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1357
		_blip(samples, sr, 0.0, 0.28, 110.0, 42.0, 0.5, 0.003, 1.8, 0.0, 0.0, 0.3)
		_noise(samples, sr, rng, 0.0, 0.22, 0.3, 0.2, 2.2, 0.15, 0.002)
		for k in 4:
			_noise(samples, sr, rng, rng.randf_range(0.05, 0.3), 0.03, 0.08, 0.6, 5.0, 0.5, 0.002)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Gece yaratığı fısıltısı: boğuk, ürpertici soluma.
static func make_wraith_whisper() -> AudioStreamWAV:
	return _cached("wraith_whisper", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 1.1
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9753
		_noise(samples, sr, rng, 0.0, dur, 0.2, 0.18, 1.3, 0.05, 0.25, true)
		_blip(samples, sr, 0.0, dur, 320.0, 180.0, 0.16, 0.25, 1.2, 3.0, 0.35, 0.3)
		_blip(samples, sr, 0.1, dur * 0.85, 480.0, 260.0, 0.1, 0.3, 1.4, 4.2, 0.3, 0.35)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_eat_sound() -> AudioStreamWAV:
	return _cached("eat", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.4)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		# Üç ayrı çiğneme: parlak çıtır + ıslak gövde, sonra yutma.
		for k in 3:
			var t0 := 0.03 + float(k) * 0.1
			_noise(samples, sr, rng, t0, 0.018, 0.55, 0.72, 4.2, 0.2, 0.001)
			_noise(samples, sr, rng, t0, 0.055, 0.28, 0.32, 2.4, 0.0, 0.004)
			_blip(samples, sr, t0, 0.05, 280.0 - k * 30.0, 120.0, 0.16, 0.003, 3.5)
		_blip(samples, sr, 0.32, 0.07, 220.0, 90.0, 0.16, 0.004, 3.0)
		_formant_noise(samples, sr, rng, 0.32, 0.06, 0.08, 480.0, 3.0, 0.004, 2.5)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_cook_sound() -> AudioStreamWAV:
	return _cached("cook", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.8
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9142
		# Tava cızırtısı: orta geçiren gürültü, yavaş beliren zarf.
		_noise(samples, sr, rng, 0.0, dur, 0.34, 0.35, 1.1, 0.0, 0.02, true)
		_noise(samples, sr, rng, 0.0, dur, 0.10, 0.7, 1.4, 0.2, 0.02, true)
		_blip(samples, sr, 0.0, dur, 170.0, 190.0, 0.03, 0.05, 0.8)
		# Yağ kabarcığı patlamaları: tiz, çok kısa "tıstık"lar.
		for k in 14:
			var t0 := rng.randf_range(0.03, dur - 0.06)
			var fdur := rng.randf_range(0.012, 0.04)
			var amp := rng.randf_range(0.1, 0.35)
			_blip(samples, sr, t0, fdur, rng.randf_range(800.0, 2600.0),
				rng.randf_range(400.0, 1400.0), amp, 0.001, 6.0, 0.0, 0.0, 0.5)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_cooking_loop() -> AudioStreamWAV:
	return _cached("cooking_loop", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 2.4
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7721
		# Tencere fokurtusu: koyu uğultu + ritmik kabarcık dizisi.
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.08)
			samples[i] = prev * 0.14 + sin(TAU * 58.0 * t) * 0.05 + sin(TAU * 96.0 * t) * 0.032 + sin(TAU * 147.0 * t) * 0.016
		for k in 14:
			var period := 1.05 + float(k % 5) * 0.19
			var t0 := fposmod(float(k) * 0.37 + 0.08, dur - 0.2)
			# Her kabarcık kendi periyodunda tekrarlayan kısa "bul".
			for rep in 2:
				var tt := t0 + float(rep) * period
				if tt > dur - 0.12:
					continue
				_blip(samples, sr, tt, 0.06, 190.0 + k * 31.0, 150.0 + k * 27.0,
					0.05, 0.01, 3.0, 0.0, 0.0, 0.6)
		_loop_tail(samples, sr, 0.12)
		_soft_limit(samples)
		return _make_wav(samples, sr, true))

static func make_cricket_loop() -> AudioStreamWAV:
	return _cached("cricket", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 3.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		# İki cırcır: farklı perde ve atım, tam periyotlu -> kesintisiz döngü.
		# Taşıyıcılar 4300 ve 4750 Hz; 3 sn'de tam çevrim; pulse'lar da tam.
		for i in count:
			var t := float(i) / sr
			var val := 0.0
			for spec in [[4300.0, 30.0, [0.15, 1.05, 2.05]], [4750.0, 26.0, [0.6, 1.55]]]:
				var carrier: float = spec[0]
				var rate: float = spec[1]
				# Stridülasyon: düz sinüs AM yerine keskin dişli tıkırtı.
				var tooth := pow(maxf(sin(TAU * rate * t), 0.0), 10.0)
				var gate := 0.0
				for ct in spec[2]:
					var dt: float = t - ct
					if dt >= 0.0 and dt < 0.5:
						gate = maxf(gate, sin(PI * dt / 0.5))
				if gate > 0.0:
					val += sin(TAU * carrier * t) * gate * (0.15 + 0.85 * tooth) * 0.07
					val += sin(TAU * carrier * 1.97 * t) * gate * tooth * 0.02
			samples[i] = val
		_loop_tail(samples, sr, 0.3)
		_soft_limit(samples)
		return _make_wav(samples, sr, true))

static var _bird_chirp_stream: AudioStream = null
static func make_bird_chirp() -> AudioStream:
	if _bird_chirp_stream == null:
		_bird_chirp_stream = ResourceLoader.load("res://assets/audio/sfx/bird_chirp.wav")
	return _bird_chirp_stream

static func make_bear_roar() -> AudioStreamWAV:
	return _cached("bear_roar", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 1.2
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7777
		var phase := 0.0
		for i in count:
			var t := float(i) / sr
			var p := t / dur
			# Kükreme: alçalan perde + güçlü vibrato + AM growl.
			var f := lerpf(95.0, 55.0, clampf(t / 0.5, 0.0, 1.0)) + sin(TAU * 11.0 * t) * 14.0
			phase += TAU * f / float(sr)
			var env := _env(p, 0.04, 1.1)
			var growl := 0.6 + 0.4 * sin(TAU * 23.0 * t)
			var s := sin(phase) * 0.5 + sin(phase * 1.5) * 0.28 + sin(phase * 2.02) * 0.16 + sin(phase * 0.5) * 0.3
			samples[i] = s * env * growl * 0.4
		_noise(samples, sr, rng, 0.0, dur, 0.18, 0.22, 1.4, 0.0, 0.03)
		_formant_noise(samples, sr, rng, 0.02, dur * 0.85, 0.16, 420.0, 4.5, 0.04, 1.1)
		_formant_noise(samples, sr, rng, 0.0, dur * 0.5, 0.1, 180.0, 3.2, 0.03, 1.3)
		_blip(samples, sr, 0.0, dur, 48.0, 36.0, 0.28, 0.03, 1.2)
		_soft_limit(samples, 0.95)
		return _make_wav(samples, sr, false))

static var _wind_stream: AudioStream = null
static func make_wind_ambient() -> AudioStream:
	if _wind_stream == null:
		_wind_stream = ResourceLoader.load("res://assets/audio/ambient/forest_ambience.mp3")
	return _wind_stream

## Dosya tabanlı ses önbelleği: ilk çağrıda yükler, sonra aynı örneği döner.
static var _file_streams: Dictionary = {}
static func _file_stream(path: String) -> AudioStream:
	if not _file_streams.has(path):
		_file_streams[path] = ResourceLoader.load(path)
	return _file_streams[path]

static func make_rain_ambient() -> AudioStream:
	return _file_stream("res://assets/audio/sfx/rain_loop.ogg")

## kind: "generic", "metal", "stone" veya "wood".
static func make_footstep_file(kind: String) -> AudioStream:
	return _file_stream("res://assets/audio/sfx/footstep_%s.ogg" % kind)

static var _water_splash_stream: AudioStream = null
static func make_water_splash() -> AudioStream:
	if _water_splash_stream == null:
		_water_splash_stream = ResourceLoader.load("res://assets/audio/sfx/water_splash.ogg")
	return _water_splash_stream

## Çiftlik: suluğa/kovaya su doldurma (akan su + kabarcıklar).
static func make_water_pour_sound() -> AudioStreamWAV:
	return _cached("water_pour", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.75
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5150
		# Akan su: orta bant gürültü, kemerli zarf (başta ve sonda zayıf).
		_noise(samples, sr, rng, 0.0, dur, 0.5, 0.4, 1.0, 0.08, 0.02, true)
		_noise(samples, sr, rng, 0.0, dur, 0.12, 0.7, 1.3, 0.15, 0.02, true)
		# Kabarcık/damla patlamaları.
		for k in 10:
			var t0 := rng.randf_range(0.05, dur - 0.08)
			_blip(samples, sr, t0, rng.randf_range(0.025, 0.05),
				rng.randf_range(600.0, 1400.0), rng.randf_range(350.0, 700.0),
				rng.randf_range(0.05, 0.14), 0.003, 4.0, 0.0, 0.0, 0.5)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Çiftlik: sağım (kova içine ritmik yumuşak fışkırtılar).
static func make_milk_sound() -> AudioStreamWAV:
	return _cached("milk", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.6
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6262
		# Süt akışı tabanı: yumuşak, koyu gürültü.
		_noise(samples, sr, rng, 0.0, dur, 0.1, 0.3, 0.7, 0.0, 0.03, true)
		# Sağım darbeleri: alçalan "fış" tonları + kısa gürültü.
		for k in 4:
			var t0 := 0.04 + float(k) * 0.125
			_blip(samples, sr, t0, 0.055, lerpf(560.0, 480.0, k * 0.2), 260.0, 0.16, 0.004, 3.2, 0.0, 0.0, 0.4)
			_noise(samples, sr, rng, t0, 0.04, 0.14, 0.6, 3.5, 0.1, 0.002)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Çiftlik: hayvana yem dökme (kuru tanelerin yalağa dökülme sesi).
static func make_feed_sound() -> AudioStreamWAV:
	return _cached("feed", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.6
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7373
		# Kuru dökülme bulutu: parlak, orta bant gürültü, kemerli zarf.
		_noise(samples, sr, rng, 0.0, dur, 0.3, 0.6, 1.2, 0.08, 0.02, true)
		# Tek tek tane tıkırtıları: tiz, çok kısa kısmi vuruşlar.
		for k in 30:
			var t0 := rng.randf_range(0.02, dur - 0.04)
			_blip(samples, sr, t0, 0.014, rng.randf_range(900.0, 2800.0),
				rng.randf_range(700.0, 1600.0), rng.randf_range(0.05, 0.16), 0.001, 8.0, 0.0, 0.0, 0.6)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## UI: menü/düğme tıklaması için kısa, yumuşak tık sesi.
static var _ui_click_stream: AudioStream = null
static func make_ui_click_sound() -> AudioStream:
	if _ui_click_stream == null:
		_ui_click_stream = ResourceLoader.load("res://assets/audio/sfx/ui_click.ogg")
	return _ui_click_stream

static func make_footstep_variety(seed_val: int = 0) -> AudioStreamWAV:
	return _cached("footstep_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.08)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.075, 0.36, 0.5, 2.1,
			175.0, 90.0, 0.38, [[480.0, 0.35]], 0.13)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Yüzeye özel ayak sesleri. Her biri farklı fiziksel karaktere sahip
## prosedürel ses üretir: çim, taş, ahşap, metal, su, kar, beton.

static func make_footstep_grass(seed_val: int = 1) -> AudioStreamWAV:
	return _cached("step_grass_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.10)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.095, 0.42, 0.45, 1.9,
			125.0, 68.0, 0.32, [], 0.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_footstep_stone(seed_val: int = 2) -> AudioStreamWAV:
	return _cached("step_stone_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.075)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.07, 0.3, 0.5, 2.6,
			180.0, 95.0, 0.4, [[1380.0, 0.5], [2150.0, 0.22]], 0.15, 0.08)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_footstep_wood(seed_val: int = 3) -> AudioStreamWAV:
	return _cached("step_wood_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.09)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.085, 0.36, 0.42, 2.2,
			195.0, 105.0, 0.4, [[330.0, 0.6], [525.0, 0.35], [690.0, 0.18]], 0.16)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_footstep_metal(seed_val: int = 4) -> AudioStreamWAV:
	return _cached("step_metal_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.065)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.06, 0.45, 0.3, 3.0,
			290.0, 160.0, 0.3, [[1240.0, 0.7], [1860.0, 0.4], [2480.0, 0.22]], 0.18, 0.12)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_footstep_snow(seed_val: int = 5) -> AudioStreamWAV:
	return _cached("step_snow_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.11)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.105, 0.14, 0.5, 1.7,
			95.0, 60.0, 0.28, [], 0.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_footstep_sand(seed_val: int = 8) -> AudioStreamWAV:
	return _cached("step_sand_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.1)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.09, 0.22, 0.4, 1.9,
			140.0, 80.0, 0.3, [], 0.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_footstep_concrete(seed_val: int = 6) -> AudioStreamWAV:
	return _cached("step_concrete_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.08)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		_footstep_body(samples, sr, rng, 0.075, 0.38, 0.45, 2.3,
			155.0, 82.0, 0.4, [[430.0, 0.4], [660.0, 0.18]], 0.12)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_dust_sound() -> AudioStreamWAV:
	return _cached("dust", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.22)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 999
		_footstep_body(samples, sr, rng, 0.2, 0.22, 0.4, 1.6,
			110.0, 60.0, 0.3, [], 0.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func play_2d(stream: AudioStream) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or stream == null:
		return
	var parent := tree.current_scene
	if parent == null:
		return
	if not _buses_ready:
		_buses_ready = true
		ensure_buses()
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = BUS_SFX
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

## Konumsal tek vuruşluk ses: uzaktaki düşmanların sesi mesafeye göre kısılır
## (alarm çığlığı, taş gümbürtüsü, fısıltı).
static func play_3d_at(stream: AudioStream, position: Vector3, max_distance: float = 35.0, unit_size: float = 6.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or stream == null:
		return
	var parent := tree.current_scene
	if parent == null:
		return
	if not _buses_ready:
		_buses_ready = true
		ensure_buses()
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = BUS_SFX
	p.max_distance = max_distance
	p.unit_size = unit_size
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(p)
	p.global_position = position
	p.play()
	p.finished.connect(p.queue_free)

static var _pickup_stream: AudioStream = null
static func make_pickup_sound() -> AudioStream:
	if _pickup_stream == null:
		_pickup_stream = ResourceLoader.load("res://assets/audio/sfx/pickup_sound.ogg")
	return _pickup_stream

static var _throw_stream: AudioStream = null
static func make_throw_sound() -> AudioStream:
	if _throw_stream == null:
		_throw_stream = ResourceLoader.load("res://assets/audio/sfx/switch_sound.ogg")
	return _throw_stream

static var _coin_stream: AudioStream = null
static func make_coin_sound() -> AudioStream:
	if _coin_stream == null:
		_coin_stream = ResourceLoader.load("res://assets/audio/sfx/coin_sound.ogg")
	return _coin_stream

static func make_craft_sound() -> AudioStreamWAV:
	return _cached("craft", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.26)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8080
		# Üretim: iki ahşap tokmağı + yükselen "tamamlandı" parıltısı.
		for kt in [0.02, 0.11]:
			_blip(samples, sr, kt, 0.06, 210.0, 120.0, 0.4, 0.003, 3.2, 0.0, 0.0, 0.5)
			_blip(samples, sr, kt, 0.05, 420.0, 260.0, 0.16, 0.003, 3.8, 0.0, 0.0, 0.5)
		_blip(samples, sr, 0.14, 0.12, 880.0, 1760.0, 0.12, 0.02, 2.0, 0.0, 0.0, 0.4)
		_noise(samples, sr, rng, 0.0, 0.2, 0.1, 0.55, 3.0, 0.0, 0.01, true)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Örümcek yaklaşırken: kuru yaprak/çalı hışırtısı (filtrelenmiş gürültü).
static func make_spider_rustle() -> AudioStreamWAV:
	return _cached("spider_rustle", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.35
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		var lp := 0.0
		for i in count:
			var t := float(i) / sr
			var env := sin(PI * minf(t / dur, 1.0)) * exp(-t * 3.0)
			lp = lp * 0.6 + (rng.randf() * 2.0 - 1.0) * 0.4
			samples[i] = lp * env * 0.5
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Örümcek zehir patlaması: bas "pop" + gürültü patlaması + kısa cızırtı.
static func make_explosion_sound() -> AudioStreamWAV:
	return _cached("spider_explosion", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.55)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9090
		_blip(samples, sr, 0.0, 0.2, 170.0, 48.0, 0.5, 0.004, 1.5)
		_blip(samples, sr, 0.0, 0.09, 950.0, 260.0, 0.15, 0.002, 2.4, 0.0, 0.0, 0.3)
		_noise(samples, sr, rng, 0.0, 0.34, 0.42, 0.3, 1.8, 0.0, 0.01)
		_noise(samples, sr, rng, 0.06, 0.22, 0.14, 0.75, 2.6, 0.5, 0.02)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_buzz_loop(kind: String = "bee") -> AudioStreamWAV:
	return _cached("buzz_" + kind, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 1.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var is_bee := kind == "bee"
		var fund := 210.0 if is_bee else 135.0
		var harm2 := 0.45 if is_bee else 0.3
		var harm3 := 0.2 if is_bee else 0.12
		var harm4 := 0.08 if is_bee else 0.05
		var amp := 0.16 if is_bee else 0.09
		var flutter := 190.0 if is_bee else 22.0
		for i in count:
			var t := float(i) / sr
			var vib := 1.0 + sin(TAU * 7.0 * t) * 0.02
			var fl := 0.75 + 0.25 * sin(TAU * flutter * t)
			var v := (sin(TAU * fund * vib * t)
				+ harm2 * sin(TAU * fund * 2.0 * vib * t)
				+ harm3 * sin(TAU * fund * 3.0 * vib * t)
				+ harm4 * sin(TAU * fund * 4.0 * vib * t)) * fl * amp
			# hafif gürültü dokusu
			v += sin(TAU * 3400.0 * t + sin(TAU * 90.0 * t) * 2.0) * 0.012 * fl
			samples[i] = v
		# tüm frekanslar tam sayıda Hz → 1 sn'lik döngü zaten kesintisiz
		return _make_wav(samples, sr, true))

static func make_horn(variant: int = -1) -> AudioStreamWAV:
	# Üç farklı korna profili: klasik, kalın ve tiz; her korna biraz farklı duyulur.
	var profiles := [
		{"dur": 0.62, "tones": [440.0, 554.37]},
		{"dur": 0.55, "tones": [392.0, 493.88]},
		{"dur": 0.48, "tones": [466.16, 587.33]},
	]
	if variant < 0 or variant >= profiles.size():
		variant = randi() % profiles.size()
	var profile: Dictionary = profiles[variant]
	var dur: float = profile["dur"]
	var tones: Array = profile["tones"]
	var sr := 22050
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	# İki kademeli, armonikli otomobil kornası: belirgin atak, kısa ara,
	# tok ana ton ve yumuşak bırakma. Süreler profile göre ölçeklenir.
	var k := dur / 0.62
	var detune := 1.0 + (randf() - 0.5) * 0.03
	for i in count:
		var t := float(i) / float(sr)
		var tone_start := 0.0 if t < 0.25 * k else 0.31 * k
		if t >= 0.25 * k and t < 0.31 * k:
			continue
		var local_t := t - tone_start
		var tone_duration := 0.25 * k if tone_start == 0.0 else 0.31 * k
		if local_t > tone_duration:
			continue
		var attack := minf(local_t / 0.018, 1.0)
		var release := minf((tone_duration - local_t) / 0.055, 1.0)
		var envelope := maxf(0.0, minf(attack, release))
		var fundamental: float = float(tones[0] if tone_start == 0.0 else tones[1]) * detune
		var phase := TAU * fundamental * local_t
		var waveform := sin(phase) * 0.62 + sin(phase * 2.0) * 0.24 + sin(phase * 3.0) * 0.1 + sin(phase * 4.0) * 0.04
		samples[i] = waveform * envelope * 0.62
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

static func make_wing_flap() -> AudioStreamWAV:
	return _cached("wing_flap", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.3)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7711
		# Kanat çırpması: iki zıt whoosh (aşağı + yukarı vuruş) + hafif toklar.
		_noise(samples, sr, rng, 0.0, 0.13, 0.55, 0.3, 1.8, 0.1, 0.005, true)
		_noise(samples, sr, rng, 0.15, 0.14, 0.5, 0.38, 1.9, 0.12, 0.005, true)
		_blip(samples, sr, 0.0, 0.1, 130.0, 70.0, 0.22, 0.004, 3.0)
		_blip(samples, sr, 0.15, 0.1, 150.0, 80.0, 0.2, 0.004, 3.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_eagle_scream() -> AudioStreamWAV:
	return _cached("eagle_scream", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.75
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9913
		var phase := 0.0
		for i in count:
			var t := float(i) / sr
			var p := t / dur
			var env := pow(1.0 - p, 0.4)
			var attack := minf(t * 45.0, 1.0)
			# Kartal çığlığı: hızla yükselen perde + güçlü titreme + nefes.
			var f := lerpf(480.0, 1480.0, clampf(t / 0.2, 0.0, 1.0))
			f += sin(TAU * 26.0 * t) * 130.0
			phase += TAU * f / float(sr)
			var s := sin(phase) * 0.5 + sin(phase * 1.98) * 0.22 + sin(phase * 2.9) * 0.1
			samples[i] = clampf(_drive(s, 0.25) * env * attack * 0.5, -1.0, 1.0)
		_formant_noise(samples, sr, rng, 0.0, dur * 0.85, 0.08, 1400.0, 6.0, 0.03, 1.0)
		_formant_noise(samples, sr, rng, 0.05, dur * 0.6, 0.05, 2600.0, 8.0, 0.04, 1.2)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Köpek çağırma ıslığı: iki kısa, tiz, hafif nefesli insan ıslığı.
static func make_whistle() -> AudioStreamWAV:
	return _cached("whistle", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.6
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5151
		# İki hece: yükselen "fiu" + alçalan "fiuu"; hafif titreme ve nefes.
		_blip(samples, sr, 0.0, 0.22, 1500.0, 2450.0, 0.42, 0.015, 0.9, 28.0, 45.0, 0.18)
		_blip(samples, sr, 0.28, 0.28, 2350.0, 1450.0, 0.42, 0.015, 1.1, 28.0, 45.0, 0.18)
		_noise(samples, sr, rng, 0.0, 0.22, 0.05, 0.6, 1.4, 0.35, 0.02)
		_noise(samples, sr, rng, 0.28, 0.28, 0.05, 0.6, 1.4, 0.35, 0.02)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func make_dog_bark() -> AudioStream:
	return _file_stream("res://assets/audio/sfx/dog_bark.wav")

## Köpek havlama varyasyonları: tek dosya, farklılık ses seviyesi/perdeden gelir.
static func make_dog_bark_alert() -> AudioStream:
	return _file_stream("res://assets/audio/sfx/dog_bark.wav")

static func make_dog_bark_warning() -> AudioStream:
	return _file_stream("res://assets/audio/sfx/dog_bark.wav")

static func make_dog_bark_playful() -> AudioStream:
	return _file_stream("res://assets/audio/sfx/dog_bark.wav")

## Normal köpek: dosya tek havlama içerdiği için çift havlama aynı dosyayla verilir.
static func make_dog_bark_pair() -> AudioStream:
	return _file_stream("res://assets/audio/sfx/dog_bark.wav")

## Hayvan türüne göre kısa ses (ses çıkaran türler). Ses yoksa null döner.
static func make_animal_call(animal_type: String) -> AudioStream:
	match animal_type:
		"dog":
			return make_dog_bark_pair()
		"wild_dog":
			return make_dog_bark_warning()
		"cat":
			return _cached("call_cat", _build_cat_meow)
		"sheep":
			return _cached("call_sheep", _build_sheep_bleat)
		"duck":
			return _cached("call_duck", _build_duck_quack)
		"seagull":
			return _cached("call_seagull", _build_seagull_cry)
		"wolf":
			return _cached("call_wolf", _build_wolf_howl)
		"bird":
			return make_bird_chirp()
		"squirrel":
			return _cached("call_squirrel", _build_squirrel_chirp)
	return null

static func _build_cat_meow() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.6
	var samples := PackedFloat32Array()
	samples.resize(int(sr * dur))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	# "Miyav": önce yükselen, sonra alçalan perde; hafif titreşim ve nefes sesi.
	_blip(samples, sr, 0.0, 0.3, 420.0, 760.0, 0.28, 0.04, 1.2, 6.0, 18.0, 0.45)
	_blip(samples, sr, 0.28, 0.32, 760.0, 380.0, 0.26, 0.03, 1.4, 6.0, 15.0, 0.45)
	# Ünlü formantları: "i"den "a"ya kayan miyav.
	_formant_noise(samples, sr, rng, 0.0, 0.32, 0.1, 900.0, 5.0, 0.04, 1.1)
	_formant_noise(samples, sr, rng, 0.26, 0.32, 0.1, 620.0, 4.2, 0.03, 1.2)
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

static func _build_sheep_bleat() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.7
	var samples := PackedFloat32Array()
	samples.resize(int(sr * dur))
	# "Meeee": perde vibratosu + glottal genlik darbesi.
	_blip(samples, sr, 0.0, 0.3, 280.0, 230.0, 0.26, 0.05, 1.0, 7.0, 22.0, 0.7)
	_blip(samples, sr, 0.32, 0.36, 280.0, 220.0, 0.26, 0.04, 1.0, 7.0, 22.0, 0.7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	_formant_noise(samples, sr, rng, 0.0, dur, 0.08, 700.0, 4.0, 0.05, 1.0)
	for i in samples.size():
		var t := float(i) / sr
		var pulse := pow(0.5 + 0.5 * sin(TAU * 7.2 * t), 1.5)
		samples[i] *= 0.3 + 0.7 * pulse
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

static func _build_duck_quack() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.4
	var samples := PackedFloat32Array()
	samples.resize(int(sr * dur))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6060
	# "Vak vak": burunsu, kısa iki vak.
	_blip(samples, sr, 0.0, 0.12, 480.0, 260.0, 0.3, 0.006, 1.8, 0.0, 0.0, 1.4)
	_blip(samples, sr, 0.16, 0.14, 460.0, 240.0, 0.3, 0.006, 1.8, 0.0, 0.0, 1.4)
	_formant_noise(samples, sr, rng, 0.0, 0.13, 0.12, 1100.0, 3.4, 0.004, 2.0)
	_formant_noise(samples, sr, rng, 0.16, 0.14, 0.12, 980.0, 3.4, 0.004, 2.0)
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

static func _build_seagull_cry() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.7
	var samples := PackedFloat32Array()
	samples.resize(int(sr * dur))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	# "Kiaaa": tiz, titreşimli, iki parçalı martı çığlığı.
	_fm_chirp(samples, sr, 0.0, 0.4, 780.0, 1280.0, 0.22, 18.0, 70.0, 0.05, 1.1)
	_fm_chirp(samples, sr, 0.36, 0.3, 1180.0, 760.0, 0.22, 16.0, 55.0, 0.03, 1.2)
	_formant_noise(samples, sr, rng, 0.0, dur * 0.7, 0.05, 1600.0, 5.5, 0.04, 1.2)
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

static func _build_wolf_howl() -> AudioStreamWAV:
	var sr := 22050
	var dur := 2.2
	var samples := PackedFloat32Array()
	samples.resize(int(sr * dur))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	# Uzun uluma: yükselip sonra alçalan perde, yavaş titreşim.
	_blip(samples, sr, 0.0, 1.0, 300.0, 520.0, 0.26, 0.18, 0.7, 4.5, 10.0, 0.35)
	_blip(samples, sr, 0.95, 1.2, 520.0, 340.0, 0.26, 0.04, 1.4, 4.5, 8.0, 0.35)
	_formant_noise(samples, sr, rng, 0.05, dur * 0.9, 0.07, 800.0, 5.0, 0.12, 0.8)
	_formant_noise(samples, sr, rng, 0.0, dur, 0.04, 360.0, 3.5, 0.15, 0.9)
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

static func _build_squirrel_chirp() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.3
	var samples := PackedFloat32Array()
	samples.resize(int(sr * dur))
	# Üç hızlı, ince ötüş.
	for k in 3:
		_fm_chirp(samples, sr, 0.09 * k, 0.07, 2800.0, 3900.0, 0.18, 55.0, 240.0, 0.006, 2.4)
	_soft_limit(samples)
	return _make_wav(samples, sr, false)

## Meyve toplama: ince, parlak çıtır + kısa "pop".
static var _fruit_pickup_stream: AudioStream = null
static func make_fruit_pickup_sound() -> AudioStreamWAV:
	return _cached("fruit_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.25)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5151
		# Parlak çıtır: yüksek frekanslı kısa blip.
		_blip(samples, sr, 0.0, 0.08, 2200.0, 1100.0, 0.35, 0.002, 4.0)
		_blip(samples, sr, 0.02, 0.06, 3300.0, 1650.0, 0.2, 0.002, 5.0)
		# İnce kabuk kırılışı: kısa, tiz gürültü.
		_noise(samples, sr, rng, 0.01, 0.05, 0.18, 0.85, 6.0, 0.0, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Et toplama: ıslak, kaba tokmağı + düşük gövde.
static var _meat_pickup_stream: AudioStream = null
static func make_meat_pickup_sound() -> AudioStreamWAV:
	return _cached("meat_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.35)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6262
		# Alçalan, kaba tokmağı.
		_blip(samples, sr, 0.0, 0.25, 150.0, 60.0, 0.45, 0.005, 2.2)
		_blip(samples, sr, 0.05, 0.2, 300.0, 120.0, 0.25, 0.004, 2.6)
		# İslak gövde: düşük geçiren gürültü, uzun sönüm.
		_noise(samples, sr, rng, 0.0, 0.3, 0.25, 0.25, 1.8, 0.0, 0.02)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Zehir toplama: hıssı, rahatsız edici, yüksek perdesi.
static var _poison_pickup_stream: AudioStream = null
static func make_poison_pickup_sound() -> AudioStreamWAV:
	return _cached("poison_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.3)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7373
		# Tiz, hıssı gürültü.
		_noise(samples, sr, rng, 0.0, 0.25, 0.3, 0.7, 2.0, 0.3, 0.01)
		# Dissonant iki notalı çığlık.
		_blip(samples, sr, 0.0, 0.2, 900.0, 1400.0, 0.25, 0.01, 2.0, 12.0, 40.0, 0.5)
		_blip(samples, sr, 0.08, 0.18, 1300.0, 2000.0, 0.18, 0.01, 2.4, 14.0, 50.0, 0.4)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Mısır toplama: kuru, çoklu tane tıkırtısı.
static var _corn_pickup_stream: AudioStream = null
static func make_corn_pickup_sound() -> AudioStreamWAV:
	return _cached("corn_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.4)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8484
		# Kuru dökülme: parça parça kısa tıkırtılar.
		for k in 20:
			var t0 := rng.randf_range(0.02, 0.35)
			_blip(samples, sr, t0, 0.012, rng.randf_range(1500.0, 4000.0),
				rng.randf_range(1000.0, 2500.0), rng.randf_range(0.06, 0.14), 0.001, 8.0)
		_noise(samples, sr, rng, 0.0, 0.4, 0.12, 0.7, 2.5, 0.0, 0.01, true)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Patates toplama: topraklı, kaba topla.
static var _potato_pickup_stream: AudioStream = null
static func make_potato_pickup_sound() -> AudioStreamWAV:
	return _cached("potato_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.3)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9595
		# Topraklı topla: alçak topla + kaba gürültü.
		_blip(samples, sr, 0.0, 0.2, 110.0, 45.0, 0.4, 0.006, 2.0)
		_blip(samples, sr, 0.04, 0.15, 220.0, 90.0, 0.25, 0.005, 2.4)
		_noise(samples, sr, rng, 0.0, 0.28, 0.2, 0.3, 1.6, 0.0, 0.02)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Ok toplama: ahşap topla + kısa tırtıl.
static var _arrow_pickup_stream: AudioStream = null
static func make_arrow_pickup_sound() -> AudioStreamWAV:
	return _cached("arrow_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.3)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 10101
		# Ahşap topla: orta frekanslı topla.
		_blip(samples, sr, 0.0, 0.18, 260.0, 110.0, 0.4, 0.004, 2.4)
		_blip(samples, sr, 0.03, 0.12, 520.0, 220.0, 0.25, 0.004, 2.8)
		# İnce tırtıl: uç noktası.
		_blip(samples, sr, 0.12, 0.06, 1200.0, 400.0, 0.15, 0.002, 5.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Pişmiş et toplama: hafif cızırta.
static var _cooked_meat_pickup_stream: AudioStream = null
static func make_cooked_meat_pickup_sound() -> AudioStreamWAV:
	return _cached("cooked_meat_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.35)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11212
		# Yağ cızırtısı: kemerli gürültü.
		_noise(samples, sr, rng, 0.0, 0.3, 0.2, 0.4, 1.2, 0.0, 0.02, true)
		_blip(samples, sr, 0.05, 0.15, 300.0, 150.0, 0.25, 0.005, 2.0)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Kuru et toplama: kuru, kırılgan kırılma.
static var _dried_meat_pickup_stream: AudioStream = null
static func make_dried_meat_pickup_sound() -> AudioStreamWAV:
	return _cached("dried_meat_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.28)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 12312
		# Kuru kırılma: kısa, tiz tıkırtılar.
		for k in 8:
			var t0 := rng.randf_range(0.02, 0.24)
			_blip(samples, sr, t0, 0.015, rng.randf_range(2000.0, 5000.0),
				rng.randf_range(1200.0, 3000.0), rng.randf_range(0.08, 0.18), 0.001, 7.0)
		_noise(samples, sr, rng, 0.0, 0.28, 0.15, 0.8, 3.5, 0.0, 0.01)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Elma toplama: crisp, kırılgan kırılma sesi.
static var _apple_pickup_stream: AudioStream = null
static func make_apple_pickup_sound() -> AudioStreamWAV:
	return _cached("apple_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.28)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 13413
		# Kabuk kırılışı: parlak, kısa tırtıl.
		_blip(samples, sr, 0.0, 0.08, 2800.0, 1400.0, 0.35, 0.002, 4.0)
		_blip(samples, sr, 0.02, 0.07, 4200.0, 2100.0, 0.22, 0.002, 5.0)
		_noise(samples, sr, rng, 0.01, 0.06, 0.2, 0.9, 5.0, 0.1, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

## Odun toplama: ahşap tırtıl + kaba topla.
static var _wood_pickup_stream: AudioStream = null
static func make_wood_pickup_sound() -> AudioStreamWAV:
	return _cached("wood_pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.32)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 14514
		# Ahşap topla: orta-alçak topla.
		_blip(samples, sr, 0.0, 0.2, 220.0, 90.0, 0.4, 0.004, 2.2)
		_blip(samples, sr, 0.04, 0.15, 440.0, 180.0, 0.28, 0.004, 2.6)
		# İnce ahşap tırtıl.
		_noise(samples, sr, rng, 0.02, 0.04, 0.15, 0.6, 4.0, 0.0, 0.001)
		_soft_limit(samples)
		return _make_wav(samples, sr, false))

static func spawn_dust_particles(position: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var scene := tree.current_scene
	if not scene:
		return
	var particles := GPUParticles3D.new()
	particles.name = "DustParticles"
	particles.position = position
	particles.amount = 12
	particles.lifetime = 0.6
	particles.emitting = true
	particles.one_shot = true
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 45.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0.0, -8.0, 0.0)
	pm.scale_min = 0.2
	pm.scale_max = 0.5
	particles.process_material = pm
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.08
	dust_mesh.height = 0.08
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.45, 0.40, 0.35)
	dust_mat.roughness = 1.0
	dust_mesh.material = dust_mat
	particles.draw_pass_1 = dust_mesh
	scene.add_child(particles)
	tree.create_timer(1.0).timeout.connect(particles.queue_free)

static func spawn_blood_particles(position: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var scene := tree.current_scene
	if not scene:
		return
	var particles := GPUParticles3D.new()
	particles.name = "BloodParticles"
	particles.position = position
	particles.amount = 16
	particles.lifetime = 0.5
	particles.emitting = true
	particles.one_shot = true
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.7, 0.0)
	pm.spread = 70.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.5
	pm.gravity = Vector3(0.0, -14.0, 0.0)
	pm.scale_min = 0.05
	pm.scale_max = 0.14
	particles.process_material = pm
	var blood_mesh := SphereMesh.new()
	blood_mesh.radius = 0.05
	blood_mesh.height = 0.05
	var blood_mat := StandardMaterial3D.new()
	blood_mat.albedo_color = Color(0.45, 0.03, 0.04)
	blood_mat.roughness = 0.6
	blood_mesh.material = blood_mat
	particles.draw_pass_1 = blood_mesh
	scene.add_child(particles)
	tree.create_timer(0.8).timeout.connect(particles.queue_free)

## Ödül/para/altın geri bildirimi için parıldayan kıvılcımlar: tek atımlık,
## yayılıp yerçekimiyle düşen küçük ışıyan parçacıklar.
static func spawn_sparkle_particles(position: Vector3, color: Color = Color(1.0, 0.82, 0.25), count: int = 18) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var scene := tree.current_scene
	if not scene:
		return
	var particles := GPUParticles3D.new()
	particles.name = "SparkleParticles"
	particles.position = position
	particles.amount = count
	particles.lifetime = 0.75
	particles.emitting = true
	particles.one_shot = true
	particles.visibility_aabb = AABB(Vector3(-2.0, -1.0, -2.0), Vector3(4.0, 4.0, 4.0))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 70.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0.0, -9.0, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.color = color
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(0.7, 0.85))
	fade.add_point(Vector2(1.0, 0.0))
	var fade_tex := CurveTexture.new()
	fade_tex.curve = fade
	pm.alpha_curve = fade_tex
	particles.process_material = pm
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.045
	spark_mesh.height = 0.09
	spark_mesh.radial_segments = 6
	spark_mesh.rings = 3
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = color
	spark_mat.emission_enabled = true
	spark_mat.emission = color
	spark_mat.emission_energy_multiplier = 3.0
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Parçacık rengi/saydamlığı (color + alpha_curve) albedo olarak kullanılır.
	spark_mat.vertex_color_use_as_albedo = true
	spark_mesh.material = spark_mat
	particles.draw_pass_1 = spark_mesh
	scene.add_child(particles)
	tree.create_timer(1.2).timeout.connect(particles.queue_free)
