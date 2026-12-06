extends Node3D
## Şehir aracı: yol şeridi çevresinde durmadan ilerler.
## route waypoint'lerini sırayla takip eder, yönüne döner, tekerlekleri döndürür.

var route: Array[Vector3] = []
var speed := 5.0
var _idx := 0
var _wheels: Array[Node3D] = []
var _yaw_rate := 4.5

func configure(points: Array, move_speed: float) -> void:
	route.clear()
	for p in points:
		route.append(p)
	speed = maxf(move_speed, 0.5)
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
	global_position += dir * minf(speed * delta, dist)
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * _yaw_rate, 0.0, 1.0))
	for w in _wheels:
		w.rotate_y(delta * speed / 0.3)
