extends Node3D
## Şehir aracı: yol şeridi çevresinde ilerler, hızlanıp yavaşlar, köşelerde yavaşlar,
## önündeki engellere göre yumuşakça fren yapar ve tekerlekleri kendi aksı etrafında döndürür.

const GroupCache := preload("res://scripts/group_cache.gd")

var route: Array[Vector3] = []
var max_speed := 5.0
var _idx := 0
var _wheels: Array[Node3D] = []
var _yaw_rate := 3.5
var _current_speed := 0.0
var _accel := 6.0
var _brake := 10.0
var _rng := RandomNumberGenerator.new()
var _wheel_radius := 0.3

func configure(points: Array, move_speed: float, seed: int = 0, start_t: float = 0.0) -> void:
	route.clear()
	for p in points:
		route.append(p)
	max_speed = maxf(move_speed, 0.5)
	_rng.seed = seed
	if route.size() >= 2:
		# Araçlar rotanın farklı noktalarından başlar; aynı noktada üst üste spawn olmaz.
		var scaled := clampf(start_t, 0.0, 0.9999) * float(route.size())
		var seg := int(scaled)
		var f := scaled - float(seg)
		global_position = route[seg].lerp(route[(seg + 1) % route.size()], f)
		global_position.y = 0.0
		_idx = (seg + 1) % route.size()
	_wheels.clear()
	for c in find_children("WheelPivot*", "Node3D", true, false):
		_wheels.append(c)
		# Tekerleğin gerçek yarıçapını ağdan oku (car: 0.28, bus: 0.34).
		if _wheel_radius <= 0.3 and c.get_child_count() > 0:
			var m := c.get_child(0) as MeshInstance3D
			if m and m.mesh is CylinderMesh:
				_wheel_radius = maxf((m.mesh as CylinderMesh).top_radius, 0.05)

func _process(delta: float) -> void:
	if route.size() < 2 or not is_inside_tree():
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

	# Çarpışma kaçınma: önümüzdeki, aynı şeritteki ve kavşakta kesişen araçlar.
	var forward := dir
	var right := forward.cross(Vector3.UP)
	var speed_limit := max_speed
	# Takip mesafesi gövde uzunluklarına ve hıza göre: araçlar birbirine giremez.
	var self_half := 3.9 if name == "Bus" else 2.3
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(forward)
		var lateral := absf(offset.dot(right))
		var v_forward := Vector3(sin(v.rotation.y), 0.0, cos(v.rotation.y))
		var crossing := v_forward.dot(forward) < 0.3
		# Kavşakta yandan geçen araçlarla gövde temasını önler, durdurmaz.
		if crossing and absf(ahead) < 3.0 and lateral < 2.4:
			speed_limit = minf(speed_limit, max_speed * 0.3)
		var lead_half := 3.9 if v.name == "Bus" else 2.3
		var min_gap := self_half + lead_half + 0.8
		var gap := maxf(min_gap, _current_speed)
		if ahead <= 0.2 or ahead > gap + 4.0:
			continue
		# Karşı şerit 2.8 ayrık olduğundan zaten dışarıda kalır; kavşak kesişimi 6 m'ye kadar izlenir.
		if crossing and ahead > 6.0:
			continue
		if lateral > 2.2:
			continue
		speed_limit = minf(speed_limit, max_speed * clampf((ahead - min_gap) / maxf(gap - min_gap, 0.6), 0.0, 1.0))
	for p in GroupCache.nodes_in_group(get_tree(), "city_pedestrians", 0.3):
		if not is_instance_valid(p):
			continue
		var offset: Vector3 = p.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(forward)
		if ahead <= 0.2 or ahead > 7.0:
			continue
		if absf(offset.dot(right)) > 2.6:
			continue
		# Yaya bize doğru yürüyorsa daha erken ve daha güçlü fren yap.
		var closing := 1.0
		if p.has_method("current_velocity"):
			var pv = p.call("current_velocity")
			if pv is Vector3:
				closing = clampf(1.0 - (pv as Vector3).dot(forward) * 0.25, 0.5, 1.5)
		var brake_gap := maxf(2.2, _current_speed * closing)
		speed_limit = minf(speed_limit, max_speed * clampf((ahead - 1.8) / maxf(brake_gap - 1.8, 0.6), 0.0, 1.0))
	target_speed = minf(target_speed, speed_limit)

	# Hızlanma / frenleme
	if _current_speed < target_speed:
		_current_speed = minf(_current_speed + _accel * delta, target_speed)
	else:
		_current_speed = maxf(_current_speed - _brake * delta, target_speed)

	global_position += dir * minf(_current_speed * delta, dist)
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * _yaw_rate * (0.5 + 0.5 * turn_sharpness), 0.0, 1.0))
	# Tekerlekler kendi aksları (yerel Y) etrafında döner; gövdenin Y ekseni etrafında değil.
	for w in _wheels:
		w.rotate_object_local(Vector3(0.0, 1.0, 0.0), -delta * _current_speed / _wheel_radius)
