class_name SFX

static var _stream_cache: Dictionary = {}

static func _cached(key: String, builder: Callable) -> AudioStreamWAV:
	if _stream_cache.has(key):
		return _stream_cache[key]
	var s := builder.call() as AudioStreamWAV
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
	return _cached("birds", func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 3.0
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var chirp_times := [0.25, 0.45, 1.3, 1.48, 2.2, 2.55]
		for i in count:
			var t := float(i) / sr
			var val := 0.0
			for ct in chirp_times:
				var dt: float = t - ct
				if dt >= 0.0 and dt < 0.14:
					var env := sin(PI * dt / 0.14)
					var freq := 2600.0 + sin(dt * 60.0) * 600.0
					val += sin(TAU * freq * dt) * env * 0.12
			samples[i] = val
		return _make_wav(samples, sr, true))

static func make_water_loop() -> AudioStreamWAV:
	return _cached("water", func() -> AudioStreamWAV:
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
		return _make_wav(samples, sr, true))

static func make_music_loop() -> AudioStreamWAV:
	return _cached("music", func() -> AudioStreamWAV:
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
		return _make_wav(samples, sr, true))

static func make_footstep(seed: int = 99) -> AudioStreamWAV:
	return _cached("step_%d" % seed, func() -> AudioStreamWAV:
		var sr := 22050
		var dur := 0.09
		var count := int(sr * dur)
		var samples := PackedFloat32Array()
		samples.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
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
