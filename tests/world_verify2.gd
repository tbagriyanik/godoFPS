extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _aabb_world(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a := m.mesh.get_aabb()
		var xf := m.global_transform
		for i in 8:
			var c := a.position + Vector3(a.size.x * (i & 1), a.size.y * ((i >> 1) & 1), a.size.z * ((i >> 2) & 1))
			var p: Vector3 = xf * c
			if first:
				out = AABB(p, Vector3.ZERO); first = false
			else:
				out = out.expand(p)
	return out

func _run() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	var waited := 0.0
	while waited < 240.0:
		await process_frame
		waited += 1.0 / 60.0
		if main.get("tree_nodes") is Array and main.tree_nodes.size() >= 80:
			for f in 60:
				await process_frame
			break
	# Örneklem: ilk ağaç, çam, çalı, mantar, elma, tarla bitkisi, hayvan
	var t: Node3D = main.tree_nodes[0]
	var va := _aabb_world(t)
	print("AGAC boy=", snappedf(va.size.y, 0.01), " miny=", snappedf(va.position.y, 0.01))
	# çalı: Terrain altındaki GLB'li Node3D
	var t3d: Node3D = main.get_node_or_null("Terrain")
	var bush: Node3D = null
	var shroom: Node3D = null
	var count_b := 0
	for c in t3d.get_children():
		if c is Node3D and c.find_children("*", "MeshInstance3D", true, false).size() > 0:
			count_b += 1
			if bush == null and count_b > 3:
				bush = c
	print("glb_dugum_sayisi=", count_b)
	if bush:
		var vb := _aabb_world(bush)
		print("ORNEK_GLB boy=", snappedf(vb.size.y, 0.01), " miny=", snappedf(vb.position.y, 0.01), " pos=", bush.global_position)
	# hayvan örnekleri
	for a in get_nodes_in_group("animals"):
		if a.get("animal_type") in ["wolf", "sheep", "rabbit", "snake", "duck"]:
			var vv := _aabb_world(a)
			print("HAYVAN ", a.get("animal_type"), " boy=", snappedf(vv.size.y, 0.01), " uzunluk=", snappedf(vv.size.z, 0.01))
	# tarla
	for p in get_nodes_in_group("farm_plots"):
		var plant := p.get_node_or_null("Plant")
		if plant:
			var vp := _aabb_world(plant)
			print("EKIN ", p.get("crop_type"), " ", p.get("_state"), " boy=", snappedf(vp.size.y, 0.01))
			break
	# elmalar
	var apples := get_nodes_in_group("burnable")
	var apple_count := 0
	for ap in apples:
		if ap.name == "Apple":
			apple_count += 1
			if apple_count == 1:
				var va2 := _aabb_world(ap)
				print("ELMA boy=", snappedf(va2.size.y, 0.01))
	print("elma_sayisi=", apple_count)
	quit()
