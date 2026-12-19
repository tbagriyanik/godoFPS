extends Node
## Terrain mesh duman testi: Terrain/TerrainMesh üretiliyor ve
## üçgen normalleri yukarı (+Y) bakıyor mu?

func _ready() -> void:
	await get_tree().process_frame
	var script: GDScript = load("res://scripts/world_gen.gd")
	var w: Node = script.new()
	add_child(w)
	await get_tree().process_frame
	var fail := 0
	var terrain := w.get_node_or_null("Terrain")
	print(("PASS " if terrain != null else "FAIL ") + "Terrain uretildi")
	if terrain == null:
		get_tree().quit(1)
		return
	var mi := terrain.get_node_or_null("TerrainMesh") as MeshInstance3D
	var ok_mesh: bool = mi != null and mi.mesh != null
	print(("PASS " if ok_mesh else "FAIL ") + "TerrainMesh var")
	if not ok_mesh:
		get_tree().quit(1)
		return
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	print("verts=%d normals=%d" % [verts.size(), norms.size()])
	var up := 0
	var down := 0
	for n in norms:
		if n.y > 0.5:
			up += 1
		elif n.y < -0.5:
			down += 1
	print("normals up=%d down=%d" % [up, down])
	if down > up:
		print("FAIL normaller asagi bakiyor")
		fail += 1
	else:
		print("PASS normaller yukari")
	print("FAILURES: %d" % fail)
	w.queue_free()
	get_tree().quit(1 if fail > 0 else 0)
