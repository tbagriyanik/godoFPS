extends SceneTree

const Animal := preload("res://scripts/animal.gd")

class Ground extends Node3D:
	func _get_height(_x: float, _z: float) -> float:
		return 0.0
	func _is_in_water(_x: float, _z: float) -> bool:
		return false
	func _is_on_road(_x: float, _z: float) -> bool:
		return false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var city := Ground.new()
	root.add_child(city)
	var route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 10), Vector3(10, 0, 10), Vector3(10, 0, 0)]

	for t in ["cat", "dog"]:
		var pet := CharacterBody3D.new()
		pet.set_script(Animal)
		pet.animal_type = t
		pet.sidewalk_route = route.duplicate()
		pet.sidewalk_index = 1
		pet.position = Vector3(0, 0, 5)
		pet.add_to_group("city_animals")
		city.add_child(pet)
		# Combat._legacy_call'in yaptığını taklit et: meta + hit_by_stone.
		pet.set_meta("last_hit_pos", Vector3(2, 0, 5))
		pet.set_meta("proj_damage_mult", 1.0)
		pet.hit_by_stone(Vector3(0, 0, -12))
		pet.remove_meta("last_hit_pos")
		pet.remove_meta("proj_damage_mult")
		assert(pet.flee_timer > 0.0, "%s should flee after stone hit" % t)
		# Uzaklaşma yönü: tehlike (2,0,5) pet'in (0,0,5) sağında → -x yönüne kaçmalı.
		var start: Vector3 = pet.global_position
		for i in 200:
			pet._physics_process(0.05)
		var moved := pet.global_position - start
		print(t, " moved=", moved, " flee_timer=", pet.flee_timer)
		assert(moved.x < -1.0, "%s should run away from the stone" % t)
		# Kaçış bitince rotaya geri döner: uzaklaşsan da kısıt konumu ışınlamaz.
		for i in 400:
			pet._physics_process(0.05)
		var back := _seg_dist(pet.global_position, route[0], route[1])
		print(t, " after_return dist_to_route=", back, " pos=", pet.global_position)
		pet.free()

	# Meta olmadan da çalışmalı (eski çağrı yolları)
	var pet2 := CharacterBody3D.new()
	pet2.set_script(Animal)
	pet2.animal_type = "cat"
	pet2.sidewalk_route = route.duplicate()
	pet2.sidewalk_index = 1
	city.add_child(pet2)
	pet2.hit_by_stone(Vector3(0, 0, -12))
	assert(pet2.flee_timer > 0.0, "cat should flee without meta too")
	pet2.free()

	print("stone flee tests passed.")
	city.free()
	quit()

func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var seg := Vector2(b.x - a.x, b.z - a.z)
	var t := clampf((Vector2(p.x, p.z) - Vector2(a.x, a.z)).dot(seg) / seg.length_squared(), 0.0, 1.0)
	return (Vector2(p.x, p.z) - (Vector2(a.x, a.z) + seg * t)).length()
