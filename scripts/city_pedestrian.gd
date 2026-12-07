extends Node3D

var _route: Array[Vector3] = []
var _target_index := 0
var _base_speed := 1.2
var _speed := 1.2
var _walk_time := 0.0
var _wait_timer := 0.0
var _waiting := false
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()

func configure_route(points: Array[Vector3], start_index: int, walking_speed: float, seed: int = 0) -> void:
	_route = points.duplicate()
	if _route.size() < 2:
		return
	_rng.seed = seed
	var start := posmod(start_index, _route.size())
	global_position = _route[start]
	_target_index = posmod(start + 1, _route.size())
	_base_speed = maxf(walking_speed, 0.1)
	_speed = _base_speed * _rng.randf_range(0.85, 1.15)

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
	# Basit çarpışma kaçınma: diğer yayalara çok yakınsa yavaşla/dur
	var avoid := Vector3.ZERO
	var too_close := false
	for p in get_tree().get_nodes_in_group("city_pedestrians"):
		if p == self or not is_instance_valid(p):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < 1.6:
			too_close = true
			var rep: Vector3 = (global_position - p.global_position).normalized()
			avoid += rep * (1.6 - d)
	if _waiting:
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			_waiting = false
			_speed = _base_speed * _rng.randf_range(0.85, 1.15)
		return
	if too_close:
		_speed = lerp(_speed, 0.0, delta * 3.0)
		avoid = avoid.normalized() * 0.5
	else:
		# Noktaya ulaştığında rastgele kısa bekleme (çevreye bakış simülasyonu)
		_speed = lerp(_speed, _base_speed * _rng.randf_range(0.85, 1.15), delta * 2.0)
	var target := _route[_target_index]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.09:
		_target_index = posmod(_target_index + 1, _route.size())
		# Rastgele bekleme (0 - 2.5 sn)
		if _rng.randf() < 0.35:
			_waiting = true
			_wait_timer = _rng.randf_range(0.5, 2.5)
			_speed = 0.0
		return
	var direction := (to_target + avoid).normalized()
	global_position = global_position.move_toward(
		Vector3(target.x, global_position.y, target.z),
		_speed * delta
	)
	if direction.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 4.0)
	_walk_time += delta * maxf(_speed, 0.1) * 5.0
	var step := sin(_walk_time)
	for i in _arms.size():
		_arms[i].rotation.z = 0.22 * step * (-1.0 if i == 0 else 1.0)
	for i in _legs.size():
		_legs[i].rotation.x = 0.3 * step * (1.0 if i == 0 else -1.0)
