extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is Node3D:
		extra = " pos=" + str((n as Node3D).position) + " scale=" + str((n as Node3D).scale)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			extra += " aabb=" + str((n as MeshInstance3D).mesh.get_aabb())
	print("  ".repeat(depth) + n.name + " (" + n.get_class() + ")" + extra)
	for c in n.get_children():
		_dump(c, depth + 1)

func _run() -> void:
	for f in ["Grass.glb", "FlowerSingle1.glb", "FlowerGroup1.glb", "Fern.glb", "Tree1.glb", "Bush.glb", "Mushroom.glb"]:
		print("=== ", f)
		var ps: PackedScene = load("res://assets/models/nature/" + f)
		if ps == null:
			print("YUKLENEMEDI"); continue
		var inst := ps.instantiate()
		_dump(inst, 0)
		inst.free()
	for f in ["AppleGreen.glb", "Turnip.glb", "Plant1.glb", "PlantBig2.glb"]:
		print("=== ", f)
		var ps: PackedScene = load("res://assets/models/food/" + f)
		if ps == null:
			ps = load("res://assets/models/nature/" + f)
		if ps == null:
			print("YUKLENEMEDI"); continue
		var inst := ps.instantiate()
		_dump(inst, 0)
		inst.free()
	quit()
