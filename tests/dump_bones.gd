extends SceneTree
func _init() -> void:
	var f := "Wolf"
	var ps: PackedScene = load("res://assets/models/animals/%s.glb" % f)
	var inst := ps.instantiate() as Node3D
	root.add_child(inst)
	var ap: AnimationPlayer = null
	for n in inst.find_children("*", "AnimationPlayer", true, false):
		ap = n; break
	var skel: Skeleton3D = null
	for n in inst.find_children("*", "Skeleton3D", true, false):
		skel = n; break
	var anim := ""
	for a in ap.get_animation_list():
		if String(a).ends_with("Walk"):
			anim = a; break
	ap.play(anim)
	for i in 30:
		await process_frame
	for b in skel.get_bone_count():
		var p := skel.get_bone_global_pose(b).origin
		print("%-20s (%.3f, %.3f, %.3f)" % [skel.get_bone_name(b), p.x, p.y, p.z])
	quit()
