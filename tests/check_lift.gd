extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var vis := NatureModels.instantiate("Bush.glb")
	print("vis=", vis)
	var a := NatureModels.aabb_of(vis)
	print("aabb=", a)
	print("scale_oncesi=", vis.scale)
	NatureModels.fit_height(vis, 1.0)
	print("scale_sonrasi=", vis.scale)
	print("lift=", NatureModels.ground_lift(vis))
	var meshes := vis.find_children("*", "MeshInstance3D", true, false)
	print("mesh_sayisi=", meshes.size())
	for mi in meshes:
		print("  mi=", mi.name, " mesh_aabb=", (mi as MeshInstance3D).mesh.get_aabb())
	quit()
