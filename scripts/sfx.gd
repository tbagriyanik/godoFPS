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

static func make_switch_sound() -> AudioStreamWAV:
	return _cached("switch", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.05)
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			var t := float(i) / sr
			var env := exp(-t * 90.0)
			samples[i] = sin(TAU * 1200.0 * t) * env * 0.45
		return _make_wav(samples, sr, false))

static func make_door_sound(opening: bool) -> AudioStreamWAV:
	return _cached("door_open" if opening else "door_close", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.25)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var f0 := 110.0 if opening else 150.0
		var f1 := 160.0 if opening else 85.0
		for i in count:
			var t := float(i) / sr
			var p := float(i) / count
			var freq := lerpf(f0, f1, p)
			var env := sin(PI * p) * 0.4
			samples[i] = (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 2.1 * t)) * env
		return _make_wav(samples, sr, false))

static func make_drone_loop() -> AudioStreamWAV:
	return _cached("drone", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.5)
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			var t := float(i) / sr
			var hum := sin(TAU * 120.0 * t) * 0.22 + sin(TAU * 240.0 * t) * 0.12 + sin(TAU * 360.0 * t) * 0.06
			samples[i] = hum
		return _make_wav(samples, sr, true))

static func make_birds_loop() -> AudioStreamWAV:
	return _cached("birds", _build_birds_loop)

static func _build_birds_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 10.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	# Daha seyrek, hafif kuş cıvıltıları
	var chirp_times := [1.2, 4.8, 8.6]
	for i in count:
		var t := float(i) / sr
		var val := 0.0
		for ct in chirp_times:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.12:
				var env := sin(PI * dt / 0.12)
				var freq := 2500.0 + sin(dt * 45.0) * 350.0
				val += sin(TAU * freq * dt) * env * 0.07
		samples[i] = val
	return _make_wav(samples, sr, true)

static func make_water_loop() -> AudioStreamWAV:
	return _cached("water", _build_water_loop)

static func _build_water_loop() -> AudioStreamWAV:
	var sr := 22050
	var count := int(sr * 2.0)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var prev := 0.0
	for i in count:
		var n := rng.randf_range(-1.0, 1.0)
		prev = lerpf(prev, n, 0.08)
		var mod := 0.7 + 0.3 * sin(TAU * 1.5 * float(i) / sr)
		samples[i] = prev * mod * 0.25
	return _make_wav(samples, sr, true)

static func make_music_day_loop() -> AudioStreamWAV:
	return _cached("music_day", _build_music_day_loop)

static func _build_music_day_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 8.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var voices := [
		[110.00, 0.100, 0.05],
		[164.81, 0.070, 0.07],
		[220.00, 0.050, 0.09],
		[261.63, 0.035, 0.06],
		[329.63, 0.020, 0.11],
	]
	for i in count:
		var t := float(i) / sr
		var val := 0.0
		for v in voices:
			var f: float = v[0]
			var a: float = v[1]
			var lfo: float = v[2]
			var trem := 0.6 + 0.4 * sin(TAU * lfo * t + f)
			val += sin(TAU * f * t) * a * trem
		samples[i] = val * 0.9
	var fade := int(sr * 0.8)
	for i in fade:
		var idx := count - fade + i
		var p := float(i) / fade
		samples[idx] = lerpf(samples[idx], samples[i], p)
	return _make_wav(samples, sr, true)

static func make_music_night_loop() -> AudioStreamWAV:
	return _cached("music_night", _build_music_night_loop)

static func _build_music_night_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 10.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in count:
		var t := float(i) / sr
		# Gece: daha düşük, ambiyanslı, yavaş titreşimli
		var val := 0.0
		val += sin(TAU * 55.0 * t) * 0.04
		val += sin(TAU * 82.5 * t) * 0.03
		val += sin(TAU * 110.0 * t) * 0.02
		# Hafif periyotik titreşim
		var pulse := 0.5 + 0.5 * sin(TAU * 0.3 * t)
		samples[i] = val * pulse * 0.5
	var fade := int(sr * 1.0)
	for i in fade:
		var idx := count - fade + i
		var p := float(i) / fade
		samples[idx] = lerpf(samples[idx], samples[i], p)
	return _make_wav(samples, sr, true)

static func make_music_boss_loop() -> AudioStreamWAV:
	return _cached("music_boss", _build_music_boss_loop)

static func _build_music_boss_loop() -> AudioStreamWAV:
	var sr := 22050
	var dur := 6.0
	var count := int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9999
	for i in count:
		var t := float(i) / sr
		# Boss: daha agresif, hızlı, perkalı ritim
		var val := 0.0
		val += sin(TAU * 130.0 * t) * 0.08
		val += sin(TAU * 260.0 * t) * 0.05
		val += sin(TAU * 390.0 * t) * 0.03
		# Perkalı vurgu
		var beat := sin(TAU * 2.5 * t)
		if beat > 0.7:
			val += 0.15
		samples[i] = val * 0.7
	var fade := int(sr * 0.5)
	for i in fade:
		var idx := count - fade + i
		var p := float(i) / fade
		samples[idx] = lerpf(samples[idx], samples[i], p)
	return _make_wav(samples, sr, true)

static func make_footstep(seed_val: int = 99) -> AudioStreamWAV:
	return _cached("step_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.09
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.4)
			var env := exp(-t * 55.0)
			samples[i] = prev * env * 0.9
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
			prev = lerpf(prev, n, 0.12)
			samples[i] = prev * 0.10 + sin(TAU * 90.0 * t) * 0.015
		for p in 26:
			var start := rng.randf_range(0.0, dur - 0.08)
			var fdur := rng.randf_range(0.02, 0.06)
			var freq := rng.randf_range(500.0, 2200.0)
			var amp := rng.randf_range(0.15, 0.4)
			var s0 := int(start * sr)
			var sn := int(fdur * sr)
			for j in sn:
				var idx := s0 + j
				if idx >= count:
					break
				var tt := float(j) / sr
				samples[idx] += sin(TAU * freq * tt) * exp(-tt * 60.0) * amp
		var fade := int(sr * 0.3)
		for i in fade:
			var idx := count - fade + i
			var p := float(i) / fade
			samples[idx] = lerpf(samples[idx], samples[i], p)
		return _make_wav(samples, sr, true))

static func make_ding() -> AudioStreamWAV:
	return _cached("ding", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.45
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			var t := float(i) / sr
			var v := sin(TAU * 880.0 * t) * exp(-t * 5.0) * 0.5
			if t > 0.12:
				var t2 := t - 0.12
				v += sin(TAU * 1320.0 * t2) * exp(-t2 * 5.0) * 0.4
			samples[i] = v * 0.6
		return _make_wav(samples, sr, false))

static func make_eat_sound() -> AudioStreamWAV:
	return _cached("eat", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.35)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			var env := exp(-t * 40.0)
			var crunch := sin(TAU * 900.0 * t) * 0.3 + sin(TAU * 1400.0 * t) * 0.2
			samples[i] = (n * 0.5 + crunch) * env * 0.25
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
		# Rastgele kabarcık/pop zamanları
		var pops: Array[float] = []
		for p in 9:
			pops.append(rng.randf_range(0.02, dur - 0.05))
		pops.sort()
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var env := minf(t * 18.0, 1.0) * exp(-t * 4.5)
			# Yumuşak kızarma/gürültü tabanı
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.18)
			var sizzle := prev * 0.55 + sin(TAU * 180.0 * t) * 0.04 + sin(TAU * 320.0 * t) * 0.03
			# Küçük yağ kabarcığı patlamaları
			var pop := 0.0
			for pt in pops:
				var dt: float = t - pt
				if dt >= 0.0 and dt < 0.035:
					var penv := exp(-dt * 140.0)
					pop += sin(TAU * (900.0 + pt * 300.0) * dt) * penv * 0.22
			samples[i] = (sizzle + pop) * env * 0.55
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
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.08)
			# Tencere içinden gelen düşük fokurtu ve hafif sıvı hareketi.
			var base := prev * 0.12 + sin(TAU * 58.0 * t) * 0.055 + sin(TAU * 96.0 * t) * 0.035 + sin(TAU * 145.0 * t) * 0.018
			# Farklı zamanlarda yumuşak kabarcık patlamaları; loop sınırında ani kesilme yok.
			var bubble := 0.0
			for k in 9:
				var phase := fposmod(t * (1.15 + k * 0.23) + k * 0.37, 1.0)
				if phase < 0.075:
					var bubble_env := sin(PI * phase / 0.075)
					bubble += sin(TAU * (185.0 + k * 32.0) * phase) * bubble_env * 0.16
			samples[i] = (base + bubble) * 0.9
		var fade := int(sr * 0.12)
		for i in fade:
			var p := float(i) / fade
			samples[i] *= p
			samples[count - fade + i] *= 1.0 - p
		return _make_wav(samples, sr, true))

static func make_cricket_loop() -> AudioStreamWAV:
	return _cached("cricket", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 3.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		# Cırcır böcek: yüksek tonlu hızlı titreşimli cıvıltı patlamaları.
		# Taşıyıcı 4300 Hz ve 3 sn'lik döngüde tam 12900 çevrim -> kesintisiz.
		var chirp_times := [0.15, 1.05, 2.05]
		for i in count:
			var t := float(i) / sr
			var val := 0.0
			for ct in chirp_times:
				var dt: float = t - ct
				if dt >= 0.0 and dt < 0.45:
					var env := sin(PI * dt / 0.45)
					var pulse := 0.55 + 0.45 * sin(TAU * 30.0 * dt)
					val += sin(TAU * 4300.0 * dt) * env * pulse * 0.10
					val += sin(TAU * 2150.0 * dt) * env * pulse * 0.04
			samples[i] = val
		return _make_wav(samples, sr, true))

static func make_bird_chirp() -> AudioStreamWAV:
	return _cached("bird_chirp", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.5
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3333
		for i in count:
			var t := float(i) / sr
			var env := sin(PI * t / dur)
			var freq := 2200.0 + sin(t * 30.0) * 400.0
			var chirp := sin(TAU * freq * t) * env * 0.15
			var chirp2 := sin(TAU * (freq * 1.5) * t) * env * env * 0.08
			samples[i] = (chirp + chirp2) * 0.5
		return _make_wav(samples, sr, false))

static func make_bear_roar() -> AudioStreamWAV:
	return _cached("bear_roar", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 1.2
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7777
		for i in count:
			var t := float(i) / sr
			# Düşük frekanslı gürültü + armonikler (ayi avcısı sesi)
			var env := sin(PI * t / dur)
			var base := 60.0 + sin(t * 15.0) * 20.0
			var roar := sin(TAU * base * t) * env * 0.5
			var roar2 := sin(TAU * (base * 1.5) * t) * env * env * 0.25
			var roar3 := sin(TAU * (base * 0.5) * t) * env * 0.3
			var noise := rng.randf_range(-1.0, 1.0) * env * 0.2
			samples[i] = (roar + roar2 + roar3 + noise) * 0.35
		return _make_wav(samples, sr, false))

static func make_wind_ambient() -> AudioStreamWAV:
	return _cached("wind", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 4.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5555
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.05)
			var env := 0.3 + 0.2 * sin(t * 2.0)
			var low := sin(TAU * 60.0 * t) * 0.15
			samples[i] = (prev * 0.4 + low) * env * 0.25
		return _make_wav(samples, sr, true))

static func make_rain_ambient() -> AudioStreamWAV:
	return _cached("rain_ambient", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 4.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8181
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.22)
			var hiss := (n * 0.75 + prev * 0.25) * 0.22
			var low := sin(TAU * 95.0 * t) * 0.025
			samples[i] = hiss + low
		var fade := int(sr * 0.18)
		for i in fade:
			var p := float(i) / fade
			samples[i] *= p
			samples[count - fade + i] *= 1.0 - p
		return _make_wav(samples, sr, true))

static func make_water_splash() -> AudioStreamWAV:
	return _cached("water_splash", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.4
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6666
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			var env := exp(-t * 60.0)
			var splash := sin(TAU * 800.0 * t) * 0.4 + sin(TAU * 1200.0 * t) * 0.25
			samples[i] = (n * 0.6 + splash) * env * 0.25
		return _make_wav(samples, sr, false))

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
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var p := float(i) / count
			# Akış başta güçlü, sona doğru hafifçe azalır.
			var env := sin(PI * p) * (1.0 - p * 0.35)
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.35)
			var flow := prev * 0.45 + sin(TAU * 320.0 * t) * 0.06 + sin(TAU * 480.0 * t) * 0.04
			# Suyun içindeki kabarcık/damla patlamaları.
			var bubble := 0.0
			for k in 7:
				var bt := 0.05 + float(k) * 0.09
				var dt: float = t - bt
				if dt >= 0.0 and dt < 0.06:
					bubble += sin(TAU * (700.0 + k * 140.0) * dt) * exp(-dt * 90.0) * 0.18
			samples[i] = (flow + bubble) * env * 0.55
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
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.25)
			var v := 0.0
			# Yaklaşık her 0.13 sn'de bir kısa "fış" darbesi.
			for k in 4:
				var st := 0.04 + float(k) * 0.13
				var dt: float = t - st
				if dt >= 0.0 and dt < 0.05:
					var penv := exp(-dt * 70.0)
					var f := lerpf(520.0, 260.0, dt / 0.05)
					v += (sin(TAU * f * dt) * 0.35 + prev * 0.35) * penv
			# Kova içine süt akışının yumuşak tabanı.
			v += prev * 0.06 * (1.0 - t / dur)
			samples[i] = clampf(v * 0.6, -1.0, 1.0)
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
		# Kuru tane dökülme gürültüsü.
		for i in count:
			var p := float(i) / count
			var env := sin(PI * p)
			var grain := rng.randf_range(-1.0, 1.0) * 0.22
			samples[i] = grain * env
		# Tek tek tanelerin düşme tıkırtıları.
		for k in 22:
			var st := rng.randf_range(0.02, dur - 0.05)
			var amp := rng.randf_range(0.15, 0.45)
			var freq := rng.randf_range(800.0, 2400.0)
			var s0 := int(st * sr)
			var sn := int(0.03 * sr)
			for j in sn:
				var idx := s0 + j
				if idx >= count:
					break
				var tt := float(j) / sr
				samples[idx] += sin(TAU * freq * tt) * exp(-tt * 120.0) * amp
		return _make_wav(samples, sr, false))

## UI: menü/düğme tıklaması için kısa, yumuşak tık sesi.
static func make_ui_click_sound() -> AudioStreamWAV:
	return _cached("ui_click", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.055
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2024
		for i in count:
			var t := float(i) / sr
			var env := exp(-t * 95.0)
			var body := sin(TAU * 1050.0 * t) * 0.5 + sin(TAU * 1600.0 * t) * 0.25
			var n := rng.randf_range(-1.0, 1.0) * 0.15
			samples[i] = (body + n) * env * 0.35
		return _make_wav(samples, sr, false))

static func make_footstep_variety(seed_val: int = 0) -> AudioStreamWAV:
	return _cached("footstep_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.08
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.35)
			var env := exp(-t * 50.0)
			var thump := sin(TAU * 180.0 * t) * 0.25 * exp(-t * 20.0)
			samples[i] = (prev * 0.5 + thump) * env * 0.85
		return _make_wav(samples, sr, false))

## Yüzeye özel ayak sesleri. Her biri farklı fiziksel karaktere sahip
## prosedürel ses üretir: çim, taş, ahşap, metal, su, kar, beton.

static func make_footstep_grass(seed_val: int = 1) -> AudioStreamWAV:
	return _cached("step_grass_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.10
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.5)
			var env := exp(-t * 45.0)
			# Çim/toprak: yumuşak, kısık, hafif sıçrama
			var thump := sin(TAU * 120.0 * t) * 0.3 * exp(-t * 15.0)
			samples[i] = (prev * 0.6 + thump) * env * 0.7
		return _make_wav(samples, sr, false))

static func make_footstep_stone(seed_val: int = 2) -> AudioStreamWAV:
	return _cached("step_stone_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.08
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.25)
			var env := exp(-t * 70.0)
			# Taş: keskin, yüksek frekanslı tıklama
			var click := sin(TAU * 400.0 * t) * 0.4 + sin(TAU * 800.0 * t) * 0.2
			samples[i] = (prev * 0.4 + click) * env * 0.9
		return _make_wav(samples, sr, false))

static func make_footstep_wood(seed_val: int = 3) -> AudioStreamWAV:
	return _cached("step_wood_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.09
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.3)
			var env := exp(-t * 50.0)
			# Ahşap: boşluş, orta frekanslı vurma
			var knock := sin(TAU * 220.0 * t) * 0.35 + sin(TAU * 440.0 * t) * 0.2
			samples[i] = (prev * 0.5 + knock) * env * 0.8
		return _make_wav(samples, sr, false))

static func make_footstep_metal(seed_val: int = 4) -> AudioStreamWAV:
	return _cached("step_metal_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.07
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.2)
			var env := exp(-t * 80.0)
			# Metal: çok keskin, yüksek frekanslı zil/tıklama
			var clang := sin(TAU * 800.0 * t) * 0.5 + sin(TAU * 1600.0 * t) * 0.25
			samples[i] = (prev * 0.3 + clang) * env * 0.85
		return _make_wav(samples, sr, false))

static func make_footstep_snow(seed_val: int = 5) -> AudioStreamWAV:
	return _cached("step_snow_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.11
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.55)
			var env := exp(-t * 40.0)
			# Kar: çok yumuşak, kısık kıvılcım sesi
			var crunch := sin(TAU * 90.0 * t) * 0.2 * exp(-t * 10.0)
			samples[i] = (prev * 0.7 + crunch) * env * 0.55
		return _make_wav(samples, sr, false))

static func make_footstep_concrete(seed_val: int = 6) -> AudioStreamWAV:
	return _cached("step_concrete_%d" % seed_val, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.085
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.35)
			var env := exp(-t * 55.0)
			# Beton: sert ama kısık, orta-bas frekanslı
			var thud := sin(TAU * 250.0 * t) * 0.35 + sin(TAU * 500.0 * t) * 0.15
			samples[i] = (prev * 0.5 + thud) * env * 0.8
		return _make_wav(samples, sr, false))

static func make_dust_sound() -> AudioStreamWAV:
	return _cached("dust", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.25)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 999
		for i in count:
			var t := float(i) / sr
			var n := rng.randf_range(-1.0, 1.0)
			var env := exp(-t * 80.0)
			var thud := sin(TAU * 120.0 * t) * 0.4 * exp(-t * 30.0)
			samples[i] = (n * 0.4 + thud) * env * 0.5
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

static func make_pickup_sound() -> AudioStreamWAV:
	return _cached("pickup", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.16)
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			var t := float(i) / sr
			var f := lerpf(520.0, 980.0, minf(t / 0.12, 1.0))
			var env := exp(-t * 22.0)
			samples[i] = sin(TAU * f * t) * env * 0.3
		return _make_wav(samples, sr, false))

static func make_throw_sound() -> AudioStreamWAV:
	return _cached("throw", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.22)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 31337
		var prev := 0.0
		for i in count:
			var p := float(i) / count
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.5)
			var env := sin(PI * p) * p
			samples[i] = prev * env * 0.6
		return _make_wav(samples, sr, false))

static func make_coin_sound() -> AudioStreamWAV:
	return _cached("coin", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.3)
		var samples := PackedFloat32Array()
		samples.resize(count)
		for i in count:
			var t := float(i) / sr
			var v := 0.0
			if t < 0.14:
				v += sin(TAU * 1568.0 * t) * exp(-t * 30.0) * 0.5
			if t > 0.07:
				var t2 := t - 0.07
				v += sin(TAU * 2093.0 * t2) * exp(-t2 * 26.0) * 0.4
			samples[i] = v * 0.6
		return _make_wav(samples, sr, false))

static func make_craft_sound() -> AudioStreamWAV:
	return _cached("craft", func() -> AudioStreamWAV:
		var sr := 22050
		var count := int(sr * 0.22)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8080
		for i in count:
			var t := float(i) / sr
			var v := 0.0
			for kt in [0.02, 0.11]:
				var dt: float = t - kt
				if dt >= 0.0 and dt < 0.07:
					v += (sin(TAU * 220.0 * dt) * 0.7 + sin(TAU * 440.0 * dt) * 0.3) * exp(-dt * 60.0) * 0.6
			var n := rng.randf_range(-1.0, 1.0)
			v += n * exp(-t * 90.0) * 0.15
			samples[i] = v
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
		var amp := 0.16 if is_bee else 0.09
		var flutter := 190.0 if is_bee else 22.0
		for i in count:
			var t := float(i) / sr
			var vib := 1.0 + sin(TAU * 7.0 * t) * 0.02
			var fl := 0.75 + 0.25 * sin(TAU * flutter * t)
			var v := (sin(TAU * fund * vib * t)
				+ harm2 * sin(TAU * fund * 2.0 * vib * t)
				+ harm3 * sin(TAU * fund * 3.0 * vib * t)) * fl * amp
			# hafif gürültü dokusu
			v += sin(TAU * 3400.0 * t + sin(TAU * 90.0 * t) * 2.0) * 0.008
			samples[i] = v
		# tüm frekanslar tam sayıda Hz → 1 sn'lik döngü zaten kesintisiz
		return _make_wav(samples, sr, true))

static func make_wing_flap() -> AudioStreamWAV:
	return _cached("wing_flap", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.28
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7711
		var prev := 0.0
		for i in count:
			var t := float(i) / sr
			var env := sin(PI * t / dur)
			var n := rng.randf_range(-1.0, 1.0)
			prev = lerpf(prev, n, 0.18)
			var whoosh := prev * 0.35 * env
			var low := sin(TAU * 90.0 * t) * 0.08 * env
			samples[i] = clampf(whoosh + low, -1.0, 1.0)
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
		for i in count:
			var t := float(i) / sr
			var env := pow(1.0 - t / dur, 0.35)
			var attack := minf(t * 40.0, 1.0)
			var freq := lerpf(520.0, 1450.0, clampf(t / 0.18, 0.0, 1.0))
			freq += sin(t * 55.0) * 90.0
			var screech := sin(TAU * freq * t) * 0.28
			var screech2 := sin(TAU * freq * 1.97 * t) * 0.16
			var noise := rng.randf_range(-1.0, 1.0) * 0.08 * (1.0 - t / dur)
			samples[i] = clampf((screech + screech2 + noise) * env * attack, -1.0, 1.0)
		return _make_wav(samples, sr, false))

static func make_dog_bark() -> AudioStreamWAV:
	return _cached("dog_bark", func() -> AudioStreamWAV:
		var sr := 44100
		var dur := 0.35
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for i in count:
			var t := float(i) / sr
			var envelope := 1.0
			if t < 0.05:
				envelope = 1.0 - exp(-t * 60.0)
			elif t > 0.30:
				envelope = exp(-(t - 0.30) * 15.0)
			var freq1 := lerpf(300.0, 150.0, clampf(t / 0.20, 0.0, 1.0))
			var freq2 := freq1 * 1.8
			var body := sin(TAU * freq1 * t) * 0.5 + sin(TAU * freq2 * t) * 0.3
			var noise := rng.randf_range(-0.5, 0.5) * 0.2
			samples[i] = clampf((body + noise) * envelope * 0.9, -1.0, 1.0)
		return _make_wav(samples, sr, false))

## Köpek havlama varyasyonları: farklı ton ve uzunlukta "hav" sesleri.
static func make_dog_bark_alert() -> AudioStreamWAV:
	return _cached("dog_bark_alert", func() -> AudioStreamWAV:
		var sr := 44100
		var dur := 0.28
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7771
		for i in count:
			var t := float(i) / sr
			var envelope := 1.0
			if t < 0.04:
				envelope = 1.0 - exp(-t * 80.0)
			elif t > 0.24:
				envelope = exp(-(t - 0.24) * 20.0)
			# Keskin, yüksek tonlu uyarı havı
			var freq1 := lerpf(420.0, 200.0, clampf(t / 0.15, 0.0, 1.0))
			var freq2 := freq1 * 2.1
			var body := sin(TAU * freq1 * t) * 0.6 + sin(TAU * freq2 * t) * 0.25
			var noise := rng.randf_range(-0.5, 0.5) * 0.15
			samples[i] = clampf((body + noise) * envelope * 0.85, -1.0, 1.0)
		return _make_wav(samples, sr, false))

static func make_dog_bark_warning() -> AudioStreamWAV:
	return _cached("dog_bark_warning", func() -> AudioStreamWAV:
		var sr := 44100
		var dur := 0.45
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9912
		for i in count:
			var t := float(i) / sr
			var envelope := 1.0
			if t < 0.06:
				envelope = 1.0 - exp(-t * 50.0)
			elif t > 0.38:
				envelope = exp(-(t - 0.38) * 12.0)
			# Daha derin, tehditkar hav
			var freq1 := lerpf(180.0, 90.0, clampf(t / 0.25, 0.0, 1.0))
			var freq2 := freq1 * 1.5
			var body := sin(TAU * freq1 * t) * 0.55 + sin(TAU * freq2 * t) * 0.3
			var noise := rng.randf_range(-0.5, 0.5) * 0.18
			samples[i] = clampf((body + noise) * envelope * 0.9, -1.0, 1.0)
		return _make_wav(samples, sr, false))

static func make_dog_bark_playful() -> AudioStreamWAV:
	return _cached("dog_bark_playful", func() -> AudioStreamWAV:
		var sr := 44100
		var dur := 0.32
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3141
		for i in count:
			var t := float(i) / sr
			var envelope := 1.0
			if t < 0.05:
				envelope = 1.0 - exp(-t * 70.0)
			elif t > 0.27:
				envelope = exp(-(t - 0.27) * 14.0)
			# Hafif, sevinçli, yukarı doğru çıkan ton
			var freq1 := lerpf(260.0, 380.0, clampf(t / 0.18, 0.0, 1.0))
			var freq2 := freq1 * 1.3
			var body := sin(TAU * freq1 * t) * 0.5 + sin(TAU * freq2 * t) * 0.2
			var noise := rng.randf_range(-0.5, 0.5) * 0.12
			samples[i] = clampf((body + noise) * envelope * 0.8, -1.0, 1.0)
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
