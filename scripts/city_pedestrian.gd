extends Node3D

var _route: Array[Vector3] = []
var _target_index := 0
var _speed := 1.2
var _walk_time := 0.0
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []

func configure_route(points: Array[Vector3], start_index: int, walking_speed: float) -> void:
	_route = points.duplicate()
	if _route.size() < 2:
		return
	var start := posmod(start_index, _route.size())
	global_position = _route[start]
	_target_index = posmod(start + 1, _route.size())
	_speed = maxf(walking_speed, 0.1)

func _ready() -> void:
	for node_name in ["ArmLeft", "ArmRight"]:
		var arm := get_node_or_null(node_name) as Node3D
		if arm:
			_arms.append(arm)
	for node_name in ["LegLeft", "LegRight"]:
		var leg := get_node_or_null(node_name) as Node3D
		if leg:
			_legs.append(leg)

func _process(delta: float) -> void:
	if _route.size() < 2:
		return
	var target := _route[_target_index]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.04:
		_target_index = posmod(_target_index + 1, _route.size())
		target = _route[_target_index]
		to_target = target - global_position
		to_target.y = 0.0
	var direction := to_target.normalized()
	global_position = global_position.move_toward(
		Vector3(target.x, global_position.y, target.z),
		_speed * delta
	)
	if direction.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 5.0)
	_walk_time += delta * _speed * 5.0
	var step := sin(_walk_time)
	for i in _arms.size():
		_arms[i].rotation.z = 0.22 * step * (-1.0 if i == 0 else 1.0)
	for i in _legs.size():
		_legs[i].rotation.x = 0.3 * step * (1.0 if i == 0 else -1.0)
