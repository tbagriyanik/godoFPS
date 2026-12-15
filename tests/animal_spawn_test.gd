extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var types := ["rabbit","bird","crab","squirrel","snake","duck","cat","dog","seagull","hedgehog","sheep","wolf","wild_dog"]
	var animals := []
	for i in types.size():
		var a := CharacterBody3D.new()
		a.set_script(load("res://scripts/animal.gd"))
		a.set("animal_type", types[i])
		a.position = Vector3(i * 3.0, 1.0, 0)
		world.add_child(a)
		animals.append(a)
		print("spawned ", types[i])
	print("waiting frames")
	for f in 60:
		await process_frame
	print("done waiting")
	for i in animals.size():
		var a = animals[i]
		var m: Node3D = a.get("model")
		var ap := AnimalModels.anim_player(m) if m else null
		print(i, " type=", a.get("animal_type"), " glb=", a.get("_use_glb"), " cur=", ap.current_animation if ap else "-")
	quit()
