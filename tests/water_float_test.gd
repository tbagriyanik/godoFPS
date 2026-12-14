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
	var box_river := _spawn_target(RIVER + Vector3(-2.0, 0.0, 0.0))
	await _drop_and_watch(box_river, RIVER + Vector3(-2.0, 0.0, 0.0), "target_box_river")

	# --- Mermi/taş suya değdiğinde dalga ---
	# Yüzen nesnelerin ürettiği dalgalarla karışmaması için nehrin ırmak
	# merkezine yakın ama diğer testlerden uzak iki noktada denenir.
	await _expect_projectile_ripple(Vector3(24.0, 3.5, -45.0), Vector3(0.0, -20.0, 0.0), 0.08, 0.6, "stone", Vector2(24.0, -45.0))
	await _expect_projectile_ripple(Vector3(24.0, 3.5, 45.0), Vector3(0.0, -35.0, 0.0), 0.05, 0.25, "arrow", Vector2(24.0, 45.0))

	print("TEST_DONE")
	quit(0)

func _expect_projectile_ripple(pos: Vector3, vel: Vector3, radius: float, mass: float, tag: String, expect_xz: Vector2) -> void:
	_world.world_builder._water_ripples.clear()
	var p := _spawn_projectile(pos, vel, radius, mass)
	# Dalga 1.2 sn'de söner; mermi ~0.2 sn'de suya değer. 45 kare (~0.75 sn)
	# beklemek taze dalgayı yakalar, 120 kareyi beklersek dalga silinir.
	for i in 45:
		await physics_frame
	var found := false
	for r in _world.world_builder._water_ripples:
		var rp: Vector2 = r["position"]
		if rp.distance_to(expect_xz) < 2.0 and float(r["strength"]) > 0.0 and float(r["age"]) < 1.0:
			found = true
			break
	print("TEST %s_ripple y=%.2f found=%s ripples=%d" % [
		tag, p.global_position.y, found, _world.world_builder._water_ripples.size()])
	if not found:
		print("TEST_FAIL no ripple from %s" % tag)
	else:
		print("TEST_PASS %s_ripple" % tag)
	p.queue_free()

func _spawn_target(pos: Vector3) -> RigidBody3D:
	var t = load("res://scripts/target.gd").new()
	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.35
	col.shape = cs
	t.add_child(col)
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
	# Su düzlemi sabit -0.5 varsayılır; karada bu nokta zeminin altına
	# düşebilir ve nesne heightfield'i deler. Zeminin en az 0.6 üstüne koy.
	var ground_y: float = _world._get_height(spot.x, spot.z)
	body.global_position = Vector3(spot.x, maxf(spot.y, ground_y + 0.6), spot.z)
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
