class_name CityEvents
extends Node

## Dinamik şehir olayları yöneticisi:
## yağmurda şemsiyeli yayalar, gece sakinleşmesi, festival/pazar günleri,
## elektrik kesintileri ve acil durum/tahliye.
## Birden fazla olay aynı anda aktif olabilir (ör. yağmur + sakin gece);
## her olay kendi yaya meta bayrağını ve ışık etkisini yönetir.

enum EventType { NONE, RAIN, NIGHT_CALM, FESTIVAL, MARKET_DAY, BLACKOUT, EMERGENCY }

signal event_started(event_type: int, event_name: String)
signal event_ended(event_type: int, event_name: String)

## Olay türü -> yaya meta anahtarı. city_pedestrian._on_city_event bunu okur.
const EVENT_FLAGS := {
	EventType.RAIN: "has_umbrella",
	EventType.NIGHT_CALM: "night_calm",
	EventType.FESTIVAL: "festival_mode",
	EventType.MARKET_DAY: "market_day",
	EventType.EMERGENCY: "evacuating",
}

## Oyuncuya duyurulmayan atmosferik olaylar (her gece tekrarlanan sakin gece spam olmasın).
const SILENT_EVENTS: Array[int] = [EventType.NIGHT_CALM]

## Aktif olaylar: tür -> kalan süre (saniye). Süre <= 0 ise olay stop_event ile durdurulana dek sürer.
var _active_events: Dictionary = {}
## En son başlayan olay; bilgi amaçlı (çoklu olayda tek anlamı yok).
var current_event: int = EventType.NONE
var _saved_light_states: Dictionary = {}

const EVENT_NAMES_TR := {
	EventType.NONE: "",
	EventType.RAIN: "Yağmur",
	EventType.NIGHT_CALM: "Sakin Gece",
	EventType.FESTIVAL: "Festival",
	EventType.MARKET_DAY: "Pazar Günü",
	EventType.BLACKOUT: "Elektrik Kesintisi",
	EventType.EMERGENCY: "Acil Durum / Tahliye",
}
const EVENT_NAMES_EN := {
	EventType.NONE: "",
	EventType.RAIN: "Rain",
	EventType.NIGHT_CALM: "Quiet Night",
	EventType.FESTIVAL: "Festival",
	EventType.MARKET_DAY: "Market Day",
	EventType.BLACKOUT: "Blackout",
	EventType.EMERGENCY: "Emergency / Evacuation",
}

func _process(delta: float) -> void:
	var active_types := active_event_types()
	for event_type in active_types:
		if not _active_events.has(event_type):
			continue
		var remaining := float(_active_events[event_type])
		if remaining <= 0.0:
			continue
		remaining -= delta
		if remaining <= 0.0:
			_active_events.erase(event_type)
			_deactivate_event(event_type)
			_refresh_current_event()
			event_ended.emit(event_type, get_event_name(event_type))

func is_active(event_type: int) -> bool:
	return _active_events.has(event_type)

func active_event_types() -> Array[int]:
	var out: Array[int] = []
	for event_type in _active_events.keys():
		out.append(int(event_type))
	return out

## Aktif olayların yaya meta bayrakları tek sözlükte birleşir (ör. {"has_umbrella": true}).
func active_pedestrian_flags() -> Dictionary:
	var flags := {}
	for event_type in _active_events.keys():
		var flag := str(EVENT_FLAGS.get(int(event_type), ""))
		if not flag.is_empty():
			flags[flag] = true
	return flags

## Belirli bir saatte olay isteniyorsa başlatır, istenmiyorsa bitirir.
## city_world'un zaman çizelgesi bunu her kare çağırır.
func ensure_event(event_type: int, should_be_active: bool) -> void:
	if should_be_active:
		if not is_active(event_type):
			start_event(event_type, 0.0)
	elif is_active(event_type):
		stop_event(event_type)

func start_event(event_type: int, duration_sec: float = 60.0) -> void:
	if event_type == EventType.NONE:
		return
	if is_active(event_type):
		_active_events[event_type] = duration_sec
		return
	_active_events[event_type] = duration_sec
	_activate_event(event_type)
	current_event = event_type
	var name_str := get_event_name(event_type)
	event_started.emit(event_type, name_str)
	if not SILENT_EVENTS.has(event_type):
		_notify_player(name_str)

func stop_event(event_type: int) -> void:
	if not _active_events.has(event_type):
		return
	_active_events.erase(event_type)
	_deactivate_event(event_type)
	_refresh_current_event()
	event_ended.emit(event_type, get_event_name(event_type))

func stop_all_events() -> void:
	var active_types := active_event_types()
	for event_type in active_types:
		_deactivate_event(int(event_type))
		event_ended.emit(int(event_type), get_event_name(int(event_type)))
	_active_events.clear()
	current_event = EventType.NONE

func _refresh_current_event() -> void:
	current_event = EventType.NONE
	for event_type in _active_events.keys():
		current_event = int(event_type)
		return

func _activate_event(event_type: int) -> void:
	var flag := str(EVENT_FLAGS.get(event_type, ""))
	if not flag.is_empty():
		_apply_pedestrian_flag(flag, true)
	if event_type == EventType.BLACKOUT:
		_set_city_lights_enabled(false)

func _deactivate_event(event_type: int) -> void:
	var flag := str(EVENT_FLAGS.get(event_type, ""))
	if not flag.is_empty():
		_apply_pedestrian_flag(flag, false)
	if event_type == EventType.BLACKOUT:
		_set_city_lights_enabled(true)

func get_event_name(event_type: int = current_event) -> String:
	var en := LanguageManager.lang == "en"
	var table: Dictionary = EVENT_NAMES_EN if en else EVENT_NAMES_TR
	return str(table.get(event_type, ""))

func _apply_pedestrian_flag(meta_key: String, active: bool) -> void:
	for ped in get_tree().get_nodes_in_group("city_pedestrians"):
		if ped == null or not is_instance_valid(ped):
			continue
		ped.set_meta(meta_key, active)
		if ped.has_method("_on_city_event"):
			ped.call("_on_city_event", meta_key, active)

func _set_city_lights_enabled(enabled: bool) -> void:
	for group_name in ["city_lights", "street_lights"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if node is Light3D:
				var light := node as Light3D
				if not enabled:
					_saved_light_states[light.get_instance_id()] = light.visible
					light.visible = false
				else:
					light.visible = bool(_saved_light_states.get(light.get_instance_id(), true))
	if enabled:
		_saved_light_states.clear()

func _exit_tree() -> void:
	stop_all_events()

func _notify_player(event_name: String) -> void:
	if event_name.is_empty():
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player: Node = players[0]
	if player != null and player.has_method("_show_toast"):
		var en := LanguageManager.lang == "en"
		var prefix := "City Event: " if en else "Şehir Olayı: "
		player.call("_show_toast", prefix + event_name)
