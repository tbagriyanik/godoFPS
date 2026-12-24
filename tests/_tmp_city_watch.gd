extends SceneTree

var _city: Node3D = null
var _prev: Dictionary = {}
var _frames := 0
var _max_jump := 0.0
var _jump_info := ""
var _hidden_events := 0
var _spawned := 0
var _removed := 0
var _seen_ids: Dictionary = {}
var _big_jumps := 0
var _arg_day := 6
var _arg_time := 0.3
var _arg_seconds := 140.0
var _arg_daylen := 120.0
var _event_ids: Dictionary = {}
var _last_hour_bucket := -1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--day="):
			_arg_day = int(a.get_slice("=", 1))
		elif a.begins_with("--time="):
			_arg_time = float(a.get_slice("=", 1))
		elif a.begins_with("--seconds="):
			_arg_seconds = float(a.get_slice("=", 1))
		elif a.begins_with("--daylen="):
			_arg_daylen = float(a.get_slice("=", 1))
	call_deferred("_start")

func _start() -> void:
	var scene: PackedScene = load("res://city.tscn")
	_city = scene.instantiate()
	root.add_child(_city)
	_city.set("city_day_length", _arg_daylen)
	_city.set("city_time", _arg_time)
	_city.set("city_day_count", _arg_day)
	for p in get_nodes_in_group("city_pedestrians"):
		_seen_ids[p.get_instance_id()] = p
	print("WATCH start day=%d time=%.2f daylen=%.1f sec=%.0f peds=%d" % [_arg_day, _arg_time, _arg_daylen, _arg_seconds, _seen_ids.size()])

func _process(delta: float) -> bool:
	if _city == null:
		return false
	_frames += 1
	var hour_bucket := int(_city.get("city_time") * 24.0)
	if hour_bucket != _last_hour_bucket:
		_last_hour_bucket = hour_bucket
		var ev: Variant = _city.get_node_or_null("CityEvents")
		var active := ""
		if ev != null:
			active = str(ev.get("_active_events").keys())
		print("WATCH hour t=%.1f day=%d city_time=%.3f peds=%d events=%s" % [_frames / 60.0, int(_city.get("city_day_count")), float(_city.get("city_time")), get_nodes_in_group("city_pedestrians").size(), active])
	if _frames > int(_arg_seconds * 60.0):
		print("WATCH done frames=%d max_jump=%.3f info=%s hidden=%d spawned=%d removed=%d peds=%d big_jumps=%d" % [
			_frames, _max_jump, _jump_info, _hidden_events, _spawned, _removed, get_nodes_in_group("city_pedestrians").size(), _big_jumps])
		_city.queue_free()
		return true
	var current: Dictionary = {}
	for p in get_nodes_in_group("city_pedestrians"):
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		var id := p.get_instance_id()
		current[id] = p
		if not _seen_ids.has(id):
			_seen_ids[id] = p
			_spawned += 1
			var is_ev := p.has_meta("event_type")
			if is_ev:
				_event_ids[id] = true
			print("WATCH spawned t=%.2f %s pos=%s event=%s" % [_frames / 60.0, p.name, str(p.global_position), str(is_ev)])
			continue
		var prev_pos: Variant = _prev.get(id)
		var pos: Vector3 = p.global_position
		if prev_pos is Vector3:
			var jump: float = pos.distance_to(prev_pos)
			if jump > 0.65:
				_big_jumps += 1
				print("WATCH BIGJUMP t=%.2f %s jump=%.3f from=%s to=%s vis=%s lod=%s event=%s" % [_frames / 60.0, p.name, jump, str(prev_pos), str(pos), str(p.visible), str(p.get("_lod_level")), str(p.has_meta("event_type"))])
			if jump > _max_jump:
				_max_jump = jump
				_jump_info = "%s t=%.2f %.3f->%.3f" % [p.name, _frames / 60.0, prev_pos.y, pos.y]
		_prev[id] = pos
		if not p.visible:
			_hidden_events += 1
			print("WATCH HIDDEN t=%.2f %s pos=%s" % [_frames / 60.0, p.name, str(pos)])
	for id in _seen_ids.keys():
		if not current.has(id):
			_removed += 1
			var old = _seen_ids[id]
			if is_instance_valid(old):
				print("WATCH removed t=%.2f %s pos=%s event=%s" % [_frames / 60.0, old.name, str(old.global_position), str(old.has_meta("event_type"))])
			_seen_ids.erase(id)
			_prev.erase(id)
	return false
