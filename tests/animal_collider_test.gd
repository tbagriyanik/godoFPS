extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var types := ["rabbit","snake","duck","wolf","seagull","sheep"]
	for i in types.size():
		var a := CharacterBody3D.new()
		a.set_script(load("res://scripts/animal.gd"))
		a.set("animal_type", types[i])
		a.position = Vector3(i * 3.0, 0.5, 0)
		world.add_child(a)
		for c in a.get_children():
			if c is CollisionShape3D:
				var cs := (c as CollisionShape3D).shape as SphereShape3D
				print(types[i], " glb=", a.get("_use_glb"), " radius=", snappedf(cs.radius, 0.01), " col=", (c as CollisionShape3D).position)
	quit()
