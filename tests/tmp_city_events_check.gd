extends Node
## Şehir olayları entegrasyon testi: CityEvents zamanlama, yaya bayrakları,
## kalabalık artışı, şemsiye, elektrik kesintisi ve tahliye.

var _fail := 0

func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fail += 1

func _wait_frames(city, n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _event_ped_count() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if is_instance_valid(p) and p.has_meta("event_type"):
			n += 1
	return n

func _flag_count(meta: String) -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if is_instance_valid(p) and bool(p.get_meta(meta, false)):
			n += 1
	return n

func _find_window(city, salt: int, night_only: bool) -> Array:
	for d in range(1, 4000):
		for hi in range(0, 2400):
			var h := hi / 100.0
			if city._rare_day_window(d, salt, h):
				var night := h >= 18.3 or h < 5.7
				if night_only and not night:
					continue
				return [d, h]
	return []

func _ready() -> void:
	await get_tree().process_frame
	var city = load("res://city.tscn").instantiate()
	add_child(city)
	await _wait_frames(city, 5)
	var ev = city.get_node_or_null("CityEvents")
	if ev == null:
		_check(false, "CityEvents node")
		get_tree().quit(1)
		return

	# --- FESTIVAL: gün 9, saat 12 (0.5) ---
	city.city_day_count = 9
	city.city_time = 0.5
	await _wait_frames(city, 5)
	_check(ev.is_active(CityEvents.EventType.FESTIVAL), "festival scheduled active")
	_check(_event_ped_count() == 8, "festival crowd +8 (got %d)" % _event_ped_count())
	_check(_flag_count("festival_mode") > 0, "festival_mode flag on pedestrians")
	var fair_errands := 0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if str(p.get("_errand")) == "fair":
			fair_errands += 1
	_check(fair_errands > 0, "peds heading to fair (%d)" % fair_errands)

	# Yağmur festivalle aynı anda: kalabalık şemsiye açar, festival bitince
	# normal yayaların şemsiyeleri kaybolmaz.
	city.rain_enabled = true
	await _wait_frames(city, 5)
	_check(ev.is_active(CityEvents.EventType.RAIN) and ev.is_active(CityEvents.EventType.FESTIVAL),
		"rain and festival run simultaneously")
	var umbrella_during := 0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if bool(p.get_meta("has_umbrella", false)) and p.get("_umbrella") != null and p._umbrella.visible:
			umbrella_during += 1
	_check(umbrella_during > 0, "umbrellas up during rain+festival (%d)" % umbrella_during)

	# Festival bitince kalabalık normale dönsün; yağmur sürdüğü için şemsiye kalır.
	city.city_time = 0.9 # 21.6 -> pencere dışı
	await _wait_frames(city, 5)
	_check(_event_ped_count() == 0, "festival crowd despawned")
	_check(_flag_count("has_umbrella") > 0, "umbrellas persist after festival while raining")
	city.rain_enabled = false
	await _wait_frames(city, 5)
	_check(_flag_count("has_umbrella") == 0, "umbrellas cleared after rain")

	# --- MARKET_DAY: hafta sonu (gün 6), gündüz ---
	city.city_day_count = 6
	city.city_time = 0.5
	await _wait_frames(city, 5)
	_check(ev.is_active(CityEvents.EventType.MARKET_DAY), "market day active on weekend")
	_check(_event_ped_count() == 4, "market crowd +4 (got %d)" % _event_ped_count())
	city.city_day_count = 7 # pazartesi
	await _wait_frames(city, 5)
	_check(not ev.is_active(CityEvents.EventType.MARKET_DAY), "market day off on weekday")
	_check(_event_ped_count() == 0, "market crowd despawned")

	# --- RAIN: yağmurda şemsiye ---
	city.rain_enabled = true
	await _wait_frames(city, 5)
	_check(ev.is_active(CityEvents.EventType.RAIN), "rain event follows weather")
	var umbrella := 0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if bool(p.get_meta("has_umbrella", false)) and p.get("_umbrella") != null and p._umbrella.visible:
			umbrella += 1
	_check(umbrella > 0, "umbrellas shown in rain (%d)" % umbrella)
	city.rain_enabled = false
	await _wait_frames(city, 5)
	_check(_flag_count("has_umbrella") == 0, "umbrellas cleared after rain")

	# --- NIGHT_CALM: gece ---
	city.city_time = 0.9
	await _wait_frames(city, 5)
	_check(ev.is_active(CityEvents.EventType.NIGHT_CALM), "night calm at night")
	var calm_speed := 0.0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if bool(p.get_meta("night_calm", false)):
			calm_speed = maxf(calm_speed, float(p.get("_event_speed_scale")))
	_check(calm_speed > 0.0 and calm_speed < 0.7, "night calm slows pedestrians (%.2f)" % calm_speed)
	city.city_time = 0.5
	await _wait_frames(city, 5)
	_check(not ev.is_active(CityEvents.EventType.NIGHT_CALM), "night calm ends at day")

	# --- BLACKOUT: geceye denk gelen pencereli gün bul ---
	var bw := _find_window(city, 17, true)
	_check(not bw.is_empty(), "found night blackout day")
	if not bw.is_empty():
		city.city_day_count = int(bw[0])
		city.city_time = float(bw[1]) / 24.0
		await _wait_frames(city, 5)
		_check(ev.is_active(CityEvents.EventType.BLACKOUT), "blackout active in window")
		await _wait_frames(city, 20) # lamba güncellemesi 0.25 sn'de bir
		var emission_on := false
		if city._bulb_mat != null and city._bulb_mat.emission_enabled:
			emission_on = true
		_check(not emission_on, "street lamp bulbs off during blackout")
		var lamp_lit := false
		for l in city._lamp_lights:
			if l.light_energy > 0.5 and l.visible:
				lamp_lit = true
		_check(not lamp_lit, "street lamp lights off during blackout")
		# Kesinti bitince ışıklar eski durumlarına dönsün (gece -> ampuller yeniden yanar).
		city.city_time = float(bw[1]) / 24.0 + 0.03
		await _wait_frames(city, 30)
		_check(not ev.is_active(CityEvents.EventType.BLACKOUT), "blackout ended")
		var emission_restored: bool = city._bulb_mat != null and city._bulb_mat.emission_enabled
		_check(emission_restored, "street lamp bulbs restored after blackout")

	# --- EMERGENCY: tahliye ---
	var ew := _find_window(city, 91, false)
	_check(not ew.is_empty(), "found emergency day")
	if not ew.is_empty():
		city.city_day_count = int(ew[0])
		city.city_time = float(ew[1]) / 24.0
		await _wait_frames(city, 5)
		_check(ev.is_active(CityEvents.EventType.EMERGENCY), "emergency active in window")
		_check(_flag_count("evacuating") == _event_total_peds(), "all pedestrians evacuating (%d)" % _flag_count("evacuating"))
		var evac_speed := 0.0
		for p in get_tree().get_nodes_in_group("city_pedestrians"):
			if bool(p.get_meta("evacuating", false)):
				evac_speed = maxf(evac_speed, float(p.get("_event_speed_scale")))
		_check(evac_speed >= 3.0, "evacuees run (scale %.1f)" % evac_speed)
		# Herkes güvenli alana (hastane) doğru yola çıkmalı.
		var evac_errands := 0
		var near_safe := 0
		for p in get_tree().get_nodes_in_group("city_pedestrians"):
			if str(p.get("_errand")) == "evacuate":
				evac_errands += 1
				if p.get("_errand_point") is Vector3 and (p._errand_point as Vector3).distance_to(city.SAFE_POSITION) < 40.0:
					near_safe += 1
		_check(evac_errands == _event_total_peds(), "all pedestrians headed to safe point (%d/%d)" % [evac_errands, _event_total_peds()])
		_check(near_safe == evac_errands, "evacuation target is the safe area (%d)" % near_safe)

	print("FAILURES: %d" % _fail)
	city.queue_free()
	get_tree().quit(1 if _fail > 0 else 0)

func _event_total_peds() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if is_instance_valid(p):
			n += 1
	return n
