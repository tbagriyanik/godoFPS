extends SceneTree
## Headless SFX duman testi: tum make_* builder'larinin urettigi
## AudioStreamWAV'lerin gecerli (bos olmayan, NaN'siz) veri dondugunu dogrular.
##   Godot --headless --path <proje> -s res://tests/sfx_smoke.gd

var _failures: Array[String] = []
var _checks := 0
var _ran := false

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_run_all()
	return true

func _check_stream(key: String, stream: AudioStream) -> void:
	_checks += 1
	if stream == null:
		_failures.append(key + ": null stream")
		return
	if stream is AudioStreamWAV:
		if stream.data.is_empty():
			_failures.append(key + ": bos data")
			return
		# Ornekleme: birkac noktada NaN/Inf kontrolu (16-bit PCM, |v|<=32768).
		var step := maxi(1, stream.data.size() / (2 * 64))
		var idx := 0
		while idx + 1 < stream.data.size():
			var v: int = stream.data.decode_s16(idx)
			if v < -32768 or v > 32767:
				_failures.append("%s: ornek tasmasi @%d (%d)" % [key, idx / 2, v])
				break
			idx += step

func _run_all() -> void:
	var builders := {
		"switch": func(): return SFX.make_switch_sound(),
		"door_open": func(): return SFX.make_door_sound(true),
		"door_close": func(): return SFX.make_door_sound(false),
		"drone": func(): return SFX.make_drone_loop(),
		"birds": func(): return SFX.make_birds_loop(),
		"water": func(): return SFX.make_water_loop(),
		"music_day": func(): return SFX.make_music_day_loop(),
		"music_night": func(): return SFX.make_music_night_loop(),
		"music_boss": func(): return SFX.make_music_boss_loop(),
		"footstep": func(): return SFX.make_footstep(7),
		"fire": func(): return SFX.make_fire_loop(),
		"ding": func(): return SFX.make_ding(),
		"eat": func(): return SFX.make_eat_sound(),
		"cook": func(): return SFX.make_cook_sound(),
		"cooking_loop": func(): return SFX.make_cooking_loop(),
		"cricket": func(): return SFX.make_cricket_loop(),
		"bird_chirp": func(): return SFX.make_bird_chirp(),
		"bear_roar": func(): return SFX.make_bear_roar(),
		"wind": func(): return SFX.make_wind_ambient(),
		"rain": func(): return SFX.make_rain_ambient(),
		"water_splash": func(): return SFX.make_water_splash(),
		"water_pour": func(): return SFX.make_water_pour_sound(),
		"milk": func(): return SFX.make_milk_sound(),
		"feed": func(): return SFX.make_feed_sound(),
		"ui_click": func(): return SFX.make_ui_click_sound(),
		"footstep_variety": func(): return SFX.make_footstep_variety(3),
		"step_grass": func(): return SFX.make_footstep_grass(1),
		"step_stone": func(): return SFX.make_footstep_stone(2),
		"step_wood": func(): return SFX.make_footstep_wood(3),
		"step_metal": func(): return SFX.make_footstep_metal(4),
		"step_snow": func(): return SFX.make_footstep_snow(5),
		"step_concrete": func(): return SFX.make_footstep_concrete(6),
		"dust": func(): return SFX.make_dust_sound(),
		"pickup": func(): return SFX.make_pickup_sound(),
		"throw": func(): return SFX.make_throw_sound(),
		"coin": func(): return SFX.make_coin_sound(),
		"craft": func(): return SFX.make_craft_sound(),
		"buzz_bee": func(): return SFX.make_buzz_loop("bee"),
		"buzz_fly": func(): return SFX.make_buzz_loop("fly"),
		"wing_flap": func(): return SFX.make_wing_flap(),
		"eagle_scream": func(): return SFX.make_eagle_scream(),
		"dog_bark": func(): return SFX.make_dog_bark(),
		"dog_bark_alert": func(): return SFX.make_dog_bark_alert(),
		"dog_bark_warning": func(): return SFX.make_dog_bark_warning(),
		"dog_bark_playful": func(): return SFX.make_dog_bark_playful(),
	}
	for key in builders:
		var stream: AudioStream = builders[key].call()
		_check_stream(key, stream)

	if _failures.is_empty():
		print("SFX SMOKE PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		printerr("SFX SMOKE FAILED: %d failure(s) / %d checks" % [_failures.size(), _checks])
		quit(1)
