extends SceneTree

const Veh := preload("res://scripts/city_vehicle.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const ROUTE: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 200)]

func _spawn(pos: Vector3, yaw: float, seed: int) -> Node3D:
	var v := Node3D.new()
	v.set_script(Veh)
	root.add_child(v)
	v.add_to_group("city_vehicles")
	v.configure(ROUTE, 5.0, seed)
	v.global_position = pos
	v.rotation.y = yaw
	v._idx = 1
	return v

func _run(v: Node3D, frames: int) -> void:
	for i in frames:
		v._process(0.05)

func _initialize() -> void:
	call_deferred("_run_probe")

func _run_probe() -> void:
	# 1) Aynı şeritte art arda: takılmamalılar, ikisi de ilerlemeli.
	var lead := _spawn(Vector3(0, 0, 10), 0.0, 1)
	var follow := _spawn(Vector3(0, 0, 6), 0.0, 2)
	var lead_start := lead.global_position.z
	var follow_start := follow.global_position.z
	var min_gap := lead_start - follow_start
	for i in 300:
		lead._process(0.05)
		follow._process(0.05)
		min_gap = minf(min_gap, lead.global_position.z - follow.global_position.z)
	print("art arda -> lead ilerleme: %.2f, follow ilerleme: %.2f, mesafe: %.2f" % [
		lead.global_position.z - lead_start, follow.global_position.z - follow_start,
		lead.global_position.z - follow.global_position.z])
	assert(lead.global_position.z - lead_start > 1.0 and follow.global_position.z - follow_start > 1.0)
	assert(min_gap >= 3.99)
	lead.free()
	follow.free()
	GroupCache.clear()

	# 2) Karşı şerit: zıt yönde, yan yana. İkisi de geçebilmeli.
	var a := _spawn(Vector3(-1.4, 0, 50), 0.0, 3)
	var b := _spawn(Vector3(1.4, 0, 50), PI, 4)
	a.route.assign([Vector3(-1.4, 0, 0), Vector3(-1.4, 0, 200)])
	b.route.assign([Vector3(1.4, 0, 200), Vector3(1.4, 0, -200)])
	var a_start := a.global_position.z
	var b_start := b.global_position.z
	for i in 300:
		a._process(0.05)
		b._process(0.05)
	print("karşı şerit -> a ilerleme: %.2f, b ilerleme: %.2f" % [
		a.global_position.z - a_start, b.global_position.z - b_start])
	assert(a.global_position.z - a_start > 1.0 and b.global_position.z - b_start < -1.0)
	quit()
