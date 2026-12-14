extends SceneTree
## Su yüzdürme testi: main.tscn yüklenir, nesneler göl/nehire bırakılır,
## fizik kareleri ilerletilip yükseklikleri izlenir.
## Çalıştırma: godot --headless -s res://tests/water_float_test.gd

const LAKE := Vector3(-28.0, -0.5, -24.0)
const RIVER := Vector3(26.0, -0.5, 0.0)

var _world: Node = null

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed = load("res://main.tscn")
	_world = packed.instantiate()
	root.add_child(_world)
	# target.gd/_is_in_water gibi çağrılar için mevcut sahne olarak ayarla.
	current_scene = _world
	var gs = root.get_node_or_null("GameSession")
	var waited := 0.0
	while gs == null or gs.get("world_ready") != true:
		await process_frame
		waited += 1.0 / 60.0
		if waited > 180.0:
			print("TEST_FAIL world_ready timeout")
			quit(1)
			return
	print("world ready")
	paused = false  # menü ağacı duraklatmış olabilir

	# Fizik gerçekten işliyor mu? Oyuncunun gravity'si var mı diye
	# basit bir RigidBody düşürüp kontrol et.
	var probe := RigidBody3D.new()
	var pcol := CollisionShape3D.new()
	var pcs := SphereShape3D.new()
	pcs.radius = 0.2
	pcol.shape = pcs
	probe.add_child(pcol)
	_world.add_child(probe)
	probe.global_position = Vector3(0.0, 5.0, 0.0)
	for i in 30:
		await physics_frame
	print("PROBE y=%.2f vy=%.2f (düşmeli)" % [probe.global_position.y, probe.linear_velocity.y])
	probe.queue_free()

	var ball := _find_by_group("basketball")
	if ball == null:
		print("TEST_FAIL basketball not found")
	else:
		await _drop_and_watch(ball, LAKE, "basketball_lake")

	# --- Taşıbabilir kutu (hedef) göle ---
	var box_lake := _spawn_target(LAKE + Vector3(3.0, 0.0, 0.0))
	await _drop_and_watch(box_lake, LAKE + Vector3(3.0, 0.0, 0.0), "target_box_lake")

	var drop := RigidBody3D.new()
	drop.set_script(load("res://scripts/dropped_item.gd"))
	drop.call("setup", "wood_count", 3, "Tahta", "wood", Color(0.5, 0.35, 0.2))
	_world.add_child(drop)
	await _drop_and_watch(drop, LAKE + Vector3(2.0, 0, 1.0), "dropped_item_lake")

	var drop2 := RigidBody3D.new()
	drop2.set_script(load("res://scripts/dropped_item.gd"))
	drop2.call("setup", "meat_count", 1, "Et", "meat", Color(0.7, 0.2, 0.2))
	_world.add_child(drop2)
	await _drop_and_watch(drop2, RIVER, "dropped_item_river")

	# --- Taşıbabilir kutu (hedef) nehre ---
	var box_river := _spawn_target(RIVER + Vector3(3.0, 0.0, 0.0))
	await _drop_and_watch(box_river, RIVER + Vector3(3.0, 0.0, 0.0), "target_box_river")

	# --- Taş suya değdiğinde dalga ---
	var stone := _spawn_projectile(RIVER + Vector3(0.0, 4.0, 0.0), Vector3(0.0, -25.0, 0.0), 0.08, 0.6)
	var stone_before := int(_world.world_builder._water_ripples.size())
	for i in 90:
		await physics_frame
	var stone_after := int(_world.world_builder._water_ripples.size())
	print("TEST stone_ripple before=%d after=%d y=%.2f" % [stone_before, stone_after, stone.global_position.y])
	if stone_after <= stone_before:
		print("TEST_FAIL no ripple from stone")
	else:
		print("TEST_PASS stone_ripple")

	# --- Ok suya değdiğinde dalga ---
	var arrow := _spawn_projectile(RIVER + Vector3(0.0, 4.0, 0.0), Vector3(0.0, -40.0, 0.0), 0.05, 0.25)
	var arrow_before := int(_world.world_builder._water_ripples.size())
	for i in 90:
		await physics_frame
	var arrow_after := int(_world.world_builder._water_ripples.size())
	print("TEST arrow_ripple before=%d after=%d y=%.2f" % [arrow_before, arrow_after, arrow.global_position.y])
	if arrow_after <= arrow_before:
		print("TEST_FAIL no ripple from arrow")
	else:
		print("TEST_PASS arrow_ripple")

	print("TEST_DONE")
	quit(0)

func _spawn_target(pos: Vector3) -> RigidBody3D:
	var t = load("res://scripts/target.gd").new()
	_world.add_child(t)
	t.global_position = pos
	if t is RigidBody3D:
		(t as RigidBody3D).linear_velocity = Vector3.ZERO
	return t

func _spawn_projectile(pos: Vector3, vel: Vector3, radius: float, mass: float) -> RigidBody3D:
	var p = RigidBody3D.new()
	p.add_to_group("water_ripple_objects")
	p.set_script(load("res://scripts/water_entry_ripple.gd"))
	p.mass = mass
	p.contact_monitor = true
	p.max_contacts_reported = 2
	var col = CollisionShape3D.new()
	var cs = SphereShape3D.new()
	cs.radius = radius
	col.shape = cs
	p.add_child(col)
	_world.add_child(p)
	p.global_position = pos
	p.linear_velocity = vel
	return p

func _find_by_group(g: String) -> Node:
	for n in _world.get_tree().get_nodes_in_group(g):
		return n
	return null

func _drop_and_watch(body: Node3D, spot: Vector3, tag: String) -> void:
	body.global_position = spot
	if body is RigidBody3D:
		(body as RigidBody3D).linear_velocity = Vector3.ZERO
		(body as RigidBody3D).angular_velocity = Vector3.ZERO
	var min_y := 999.0
	for i in 600:  # ~10 sn fizik
		await physics_frame
		min_y = minf(min_y, body.global_position.y)
	var in_water: bool = _world.has_method("_is_in_water") and _world._is_in_water(body.global_position.x, body.global_position.z)
	var ground: float = _world._get_height(body.global_position.x, body.global_position.z)
	var gscale: float = (body as RigidBody3D).gravity_scale if body is RigidBody3D else -1.0
	print("TEST %s final_y=%.2f min_y=%.2f in_water=%s ground=%.2f gscale=%.2f" % [
		tag, body.global_position.y, min_y, in_water, ground, gscale])
	if body.global_position.y < ground + 0.05:
		print("TEST_FAIL %s sank to bottom (y=%.2f ground=%.2f)" % [tag, body.global_position.y, ground])
	elif body.global_position.y < -0.6:
		print("TEST_FAIL %s submerged (y=%.2f)" % [tag, body.global_position.y])
	else:
		print("TEST_PASS %s floats at y=%.2f" % [tag, body.global_position.y])
