extends SceneTree
## Kenar durumları: su yatağı _is_in_water'un dışında kalan alanlar.

var _world: Node = null

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_world = load("res://main.tscn").instantiate()
	root.add_child(_world)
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
	paused = false

	# Göl kenarı halkası: merkezden 7m (göl _is_in_water sınırı 6.5)
	await _probe(Vector3(-21.0, -0.5, -24.0), "lake_edge_d7")
	# Göl sınırı tam üstü
	await _probe(Vector3(-22.0, -0.5, -24.0), "lake_edge_d6")
	# Nehir kenarı: nehir merkezi z=0'da x=24; x=26.5 => dist 2.5 (>2.0)
	await _probe(Vector3(26.5, -0.5, 0.0), "river_edge_d2.5")
	# Nehir içi
	await _probe(Vector3(24.0, -0.5, 0.0), "river_center")
	# Şelale ağzı bölgesi
	await _probe(Vector3(28.0, -0.5, -55.0), "falls_mouth")

	print("TEST_DONE")
	quit(0)

func _probe(spot: Vector3, tag: String) -> void:
	var drop := RigidBody3D.new()
	drop.set_script(load("res://scripts/dropped_item.gd"))
	drop.call("setup", "wood_count", 1, "Tahta", "wood", Color(0.5, 0.35, 0.2))
	_world.add_child(drop)
	# Karada spot.y=-0.5 zeminin altına düşebilir; heightfield'i delmemesi için
	# zeminin en az 0.6 üstünden bırak.
	var ground_y: float = _world._get_height(spot.x, spot.z)
	drop.global_position = Vector3(spot.x, maxf(spot.y, ground_y + 0.6), spot.z)
	for i in 600:
		await physics_frame
	var iw: bool = _world._is_in_water(drop.global_position.x, drop.global_position.z)
	var gh: float = _world._get_height(drop.global_position.x, drop.global_position.z)
	print("TEST %s pos=(%.1f,%.1f) final_y=%.2f in_water=%s ground=%.2f" % [
		tag, drop.global_position.x, drop.global_position.z, drop.global_position.y, iw, gh])
	drop.queue_free()
