extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/models/npcs/Knight.glb")
	var inst := ps.instantiate()
	var ap := NpcModels.anim_player(inst)
	print("ap=", ap)
	for p in ap.get_property_list():
		if "speed" in String(p.name) or "playback" in String(p.name):
			print("prop: ", p.name, " = ", ap.get(p.name))
	# animasyon uzunlukları
	for a in ap.get_animation_list().slice(0, 8):
		print("anim ", a, " len=", snappedf(ap.get_animation(a).length, 2))
	quit()
