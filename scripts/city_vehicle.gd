extends Node3D
## Şehir aracı: yol şeridi çevresinde ilerler, hızlanıp yavaşlar, köşelerde yavaşlar ve çarpışma kaçınır.

var route: Array[Vector3] = []
var max_speed := 5.0
var _idx := 0
var _wheels: Array[Node3D] = []
var _yaw_rate := 3.5
var _current_speed := 0.0
var _accel := 6.0
var _brake := 10.0
var _rng := RandomNumberGenerator.new()

func configure(points: Array, move_speed: float, seed: int = 0) -> void:
	route.clear()
	for p in points:
		route.append(p)
	max_speed = maxf(move_speed, 0.5)
	_rng.seed = seed
	if route.size() >= 2:
		global_position = route[0]
		_idx = 1
	for c in find_children("WheelPivot", "Node3D", true, false):
		_wheels.append(c)

func _process(delta: float) -> void:
	if route.size() < 2:
		return
	var target := route[_idx]
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.7:
		_idx = posmod(_idx + 1, route.size())
		target = route[_idx]
		to = target - global_position
		to.y = 0.0
		dist = to.length()
	if dist < 0.05:
		return
	var dir := to / dist

	# Köşe/geçiş noktası yakınında yavaşla (gerçekçi dönüş)
	var next := route[posmod(_idx + 1, route.size())]
	var turn_dir := (next - target)
	turn_dir.y = 0.0
	var turn_sharpness := absf(dir.dot(turn_dir.normalized()))
	var target_speed := max_speed
	if turn_sharpness < 0.5:
		target_speed = max_speed * 0.45  # keskin dönüşte çok yavaş
	elif turn_sharpness < 0.8:
		target_speed = max_speed * 0.7

	# Çarpışma kaçınma: diğer araçlar ve yayalar çok yakınsa fren
	var too_close := false
	for v in get_tree().get_nodes_in_group("city_vehicles"):
		if v == self or not is_instance_valid(v):
			continue
		var d := global_position.distance_to(v.global_position)
		if d < 4.5:
			too_close = true
			break
	if not too_close:
		for p in get_tree().get_nodes_in_group("city_pedestrians"):
			if not is_instance_valid(p):
				continue
			var d := global_position.distance_to(p.global_position)
			if d < 3.0:
				too_close = true
				break

	if too_close:
		target_speed = 0.0

	# Hızlanma / frenleme
	if _current_speed < target_speed:
		_current_speed = minf(_current_speed + _accel * delta, target_speed)
	else:
		_current_speed = maxf(_current_speed - _brake * delta, target_speed)

	global_position += dir * minf(_current_speed * delta, dist)
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * _yaw_rate * (0.5 + 0.5 * turn_sharpness), 0.0, 1.0))
	for w in _wheels:
		w.rotate_y(delta * _current_speed / 0.3)
