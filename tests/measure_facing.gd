extends SceneTree
func _init() -> void:
	var files := ["Wolf","Husky","DogCW","Sheep2","Cat1","Hedgehog","Snake","Pigeon","CrabEnemy"]
	for f in files:
		var ps: PackedScene = load("res://assets/models/animals/%s.glb" % f)
		if ps == null:
			print(f, " YOK"); continue
		var inst := ps.instantiate() as Node3D
		root.add_child(inst)
		var ap: AnimationPlayer = null
		for n in inst.find_children("*", "AnimationPlayer", true, false):
			ap = n; break
		var skel: Skeleton3D = null
		for n in inst.find_children("*", "Skeleton3D", true, false):
			skel = n; break
		if ap and skel:
			var anim := ""
			for a in ap.get_animation_list():
				if String(a).ends_with("|Walk") or String(a).ends_with("Walk"):
					anim = a; break
			if anim == "":
				for a in ap.get_animation_list():
					if String(a).ends_with("Idle"):
						anim = a; break
			if anim == "": anim = ap.get_animation_list()[0]
			ap.play(anim)
			for i in 30:
				await process_frame
			var fl := -1; var bl := -1; var head := -1; var tail := -1
			for b in skel.get_bone_count():
				var nm := String(skel.get_bone_name(b)).to_lower()
				if nm.contains("frontleg") and fl < 0: fl = b
				if nm.contains("backleg") and bl < 0: bl = b
				if nm.contains("head") and head < 0 and not nm.contains("end") and not nm.contains("target"): head = b
				if nm.contains("tail") and tail < 0: tail = b
			var parts := []
			for pair in [["FL",fl],["BL",bl],["HEAD",head],["TAIL",tail]]:
				if pair[1] >= 0:
					var p := skel.get_bone_global_pose(pair[1]).origin
					parts.append("%s=(%.3f,%.3f,%.3f)" % [pair[0], p.x, p.y, p.z])
			print("%s %s" % [f, " ".join(parts)])
		else:
			print(f, " ap/skel yok")
		inst.queue_free()
	quit()
