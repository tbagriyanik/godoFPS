extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	# Dünya kurulumu bitene kadar bekle (ağaçlar + çamlar = 80 düğüm)
	var waited := 0.0
	while waited < 240.0:
		await process_frame
		waited += 1.0 / 60.0
		if main.get("tree_nodes") is Array and main.tree_nodes.size() >= 80:
			# birkaç frame daha (hayvanlar/bitkiler de tamamlansın)
			for f in 120:
				await process_frame
			break
	print("=== DUNYA DOGRULAMA ===")
	print("tree_nodes=", main.tree_nodes.size(), " tree_positions=", main.tree_positions.size())
	# Ağaç görselleri: her ağaç düğümünde MeshInstance3D torunu var mı
	var with_vis := 0
	var total_meshes := 0
	for t in main.tree_nodes:
		var meshes: Array = t.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() > 0:
			with_vis += 1
			total_meshes += meshes.size()
	print("agac_gorselli=", with_vis, " toplam_mesh=", total_meshes)
	var t3d: Node3D = main.get_node_or_null("Terrain")
	if t3d:
		var names := {}
		for c in t3d.get_children():
			names[c.name] = names.get(c.name, 0) + 1
		print("terrain_cocuklar=", names)
	# Hayvanlar
	var animals := get_nodes_in_group("animals")
	var glb_count := 0
	for a in animals:
		if a.get("_use_glb") == true:
			glb_count += 1
	print("hayvan=", animals.size(), " glb=", glb_count)
	# Tarla parselleri
	var plots := get_nodes_in_group("farm_plots")
	print("tarla=", plots.size())
	_check_npc_ground()
	quit()

## Her NPC'nin altında bir zemin (fizik yüzeyi) olup olmadığını kontrol eder.
func _check_npc_ground() -> void:
	var space := root.get_world_3d().direct_space_state
	var bad := 0
	var checked := 0
	for group in ["girl_npc", "merchant", "arena_npc"]:
		for n in get_nodes_in_group(group):
			if not (n is Node3D):
				continue
			checked += 1
			var from: Vector3 = n.global_position + Vector3.UP * 3.0
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0)
			q.collide_with_areas = false
			if space.intersect_ray(q).is_empty():
				bad += 1
				print("KONUM_HATA zemin yok: ", group, " ", n.name, " ", n.global_position)
	print("npc_konum_kontrol=", checked, " zeminsiz=", bad)

