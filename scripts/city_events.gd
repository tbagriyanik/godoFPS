class_name CityEvents
extends Node

## Dinamik şehir olayları yöneticisi:
## yağmurda şemsiyeli yayalar, gece sakinleşmesi, festival/pazar günleri,
## elektrik kesintileri ve acil durum/tahliye.

enum EventType { NONE, RAIN, NIGHT_CALM, FESTIVAL, MARKET_DAY, BLACKOUT, EMERGENCY }

signal event_started(event_type: int, event_name: String)
signal event_ended(event_type: int, event_name: String)

var current_event: int = EventType.NONE
var _event_timer := 0.0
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
	if current_event == EventType.NONE or _event_timer <= 0.0:
		return
	_event_timer -= delta
	if _event_timer <= 0.0:
		stop_event()

func start_event(event_type: int, duration_sec: float = 60.0) -> void:
	if current_event != EventType.NONE:
		stop_event()
	current_event = event_type
	_event_timer = maxf(duration_sec, 0.0)
	match event_type:
		EventType.RAIN:
			_apply_pedestrian_flag("has_umbrella", true)
		EventType.NIGHT_CALM:
			_apply_pedestrian_flag("night_calm", true)
		EventType.FESTIVAL:
			_apply_pedestrian_flag("festival_mode", true)
		EventType.MARKET_DAY:
			_apply_pedestrian_flag("market_day", true)
		EventType.BLACKOUT:
			_set_city_lights_enabled(false)
		EventType.EMERGENCY:
			_apply_pedestrian_flag("evacuating", true)
	var name_str := get_event_name(event_type)
	event_started.emit(event_type, name_str)
	_notify_player(name_str)

func stop_event() -> void:
	var ended := current_event
	if ended == EventType.NONE:
		return
	match ended:
		EventType.RAIN:
			_apply_pedestrian_flag("has_umbrella", false)
		EventType.NIGHT_CALM:
			_apply_pedestrian_flag("night_calm", false)
		EventType.FESTIVAL:
			_apply_pedestrian_flag("festival_mode", false)
		EventType.MARKET_DAY:
			_apply_pedestrian_flag("market_day", false)
		EventType.BLACKOUT:
			_set_city_lights_enabled(true)
		EventType.EMERGENCY:
			_apply_pedestrian_flag("evacuating", false)
	current_event = EventType.NONE
	_event_timer = 0.0
	event_ended.emit(ended, get_event_name(ended))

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
