extends Node

const GroupCache := preload("res://scripts/group_cache.gd")
const STREET_COORDS: Array[float] = [-16.0, 0.0, 16.0]
const ROAD_WIDTH := 9.0

var _signal_routes := {}
var _timers := {}
var _phase := 0.0

func _process(delta: float) -> void:
	_phase = fmod(_phase + delta, 48.0)
	for id in _timers.keys():
		_timers[id] = maxf(0.0, float(_timers[id]) - delta)

func pedestrian_must_wait(person: Node3D, forward: Vector3) -> bool:
	var axis := "x" if absf(forward.x) > absf(forward.z) else "z"
	if (_phase >= 20.0 and _phase < 26.0) or _phase >= 44.0:
		return true
	var projected := person.global_position + forward.normalized() * 1.0
	for street: float in STREET_COORDS:
		var along := projected.x if axis == "x" else projected.z
		var cross := projected.z if axis == "x" else projected.x
		if absf(along - street) < ROAD_WIDTH * 0.5 + 0.3 and absf(cross) < 40.0:
			return true
	return false

func request_pedestrian_crossing(vehicle: Node3D, axis: String) -> void:
	var street_x := STREET_COORDS[0]
	var street_z := STREET_COORDS[0]
	for street: float in STREET_COORDS:
		if absf(vehicle.global_position.x - street) < absf(vehicle.global_position.x - street_x):
			street_x = street
		if absf(vehicle.global_position.z - street) < absf(vehicle.global_position.z - street_z):
			street_z = street
	var key := "%s:%d:%d" % [axis, int(street_x), int(street_z)]
	var signal_node := _signal_routes.get(key) as Node
	if signal_node and signal_node.has_method("request_walk_phase"):
		signal_node.call("request_walk_phase")
	_timers[vehicle.get_instance_id()] = 3.0

func vehicle_must_stop(vehicle: Node3D, forward: Vector3, distance: float = 6.0) -> bool:
	for id in _timers:
		if float(_timers[id]) <= 0.0:
			continue
		var actors := GroupCache.nodes_in_group(vehicle.get_tree(), "city_vehicles", 0.3)
		for actor in actors:
			if is_instance_valid(actor) and actor.get_instance_id() == int(id):
				var toward: Vector3 = actor.global_position - vehicle.global_position
				toward.y = 0.0
				if toward.dot(forward) > 0.0 and toward.length() < distance:
					return true
	var axis := "x" if absf(forward.x) > absf(forward.z) else "z"
	for street: float in STREET_COORDS:
		var coordinate: float = vehicle.global_position.z if axis == "x" else vehicle.global_position.x
		if absf(coordinate - street) > ROAD_WIDTH * 0.5 + distance:
			continue
		for node in get_tree().get_nodes_in_group("city_traffic_signals"):
			if is_instance_valid(node) and node.has_method("vehicle_must_stop") and node.call("vehicle_must_stop", vehicle, forward, distance):
				return true
	return false
