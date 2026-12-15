extends SceneTree
## Geçici: hayvan GLB'lerinin doğal AABB ölçülerini yazdırır.

func _init() -> void:
	var nature_files := [
		"Tree1","Tree2","Tree3","Tree4","Tree5","Pine1","Pine2","Pine3","Pine4","Pine5","Bush","BushFlowers","FlowerSingle1","FlowerSingle2","FlowerGroup1","FlowerGroup2","Grass","Grass2","PlantBig1","Plant1","PlantBig2","Plant2","Fern","Mushroom","Mushroom2","Trees","BirchTrees","MapleTrees","PalmTrees","DeadTrees1","DeadTrees2","Rocks","FlowerBushes","Flowers","Bushes",
	]
	var files := [
		"Wolf", "Husky", "ShibaInu", "DogCW", "Fox", "Sheep2", "Sheep", "Cat1", "Cat2", "Pug",
		"Rabbit1", "RabbitGrey", "RabbitBlond", "Hedgehog", "Snake", "Bird", "Pigeon",
		"Duck1", "Duck2", "Seagull1", "Seagull2", "CrabEnemy", "Crab1", "Crab2",
		"SquirrelLP", "SquirrelLP2", "Squirrel", "Deer", "Llama", "Pig", "Zebra", "Raccoon",
		"RabbitA", "RabbitB", "RabbitE", "RabbitF",
	]
	var nature := [
	]
	for f in files:
		var ps: PackedScene = load("res://assets/models/animals/%s.glb" % f)
		if ps == null:
			print(f, " YUKLENEMEDI")
			continue
		var inst := ps.instantiate() as Node3D
		root.add_child(inst)
		var aabb := _aabb_of(inst)
		print("%s size=(%.2f, %.2f, %.2f) min_y=%.2f" % [f, aabb.size.x, aabb.size.y, aabb.size.z, aabb.position.y])
		inst.queue_free()
	for f in nature_files:
		var ps2: PackedScene = load("res://assets/models/nature/%s.glb" % f)
		if ps2 == null:
			print(f, " YUKLENEMEDI"); continue
		var i2 := ps2.instantiate() as Node3D
		root.add_child(i2)
		var a2 := _aabb_of(i2)
		print("N %s size=(%.2f, %.2f, %.2f) min_y=%.2f" % [f, a2.size.x, a2.size.y, a2.size.z, a2.position.y])
		i2.queue_free()
	var food := ["AppleGreen","Banana","Carrot","Tomato2","Pumpkin","Turnip","Broccoli","PepperGreen","Avocado","Eggplant"]
	for f in food:
		var ps3: PackedScene = load("res://assets/models/food/%s.glb" % f)
		if ps3 == null:
			print(f, " YUKLENEMEDI"); continue
		var i3 := ps3.instantiate() as Node3D
		root.add_child(i3)
		var a3 := _aabb_of(i3)
		print("F %s size=(%.2f, %.2f, %.2f) min_y=%.2f" % [f, a3.size.x, a3.size.y, a3.size.z, a3.position.y])
		i3.queue_free()
	quit()

func _aabb_of(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a := m.mesh.get_aabb()
		var xf := _global_xform(m, node)
		var corners := [
			a.position, a.position + Vector3(a.size.x, 0, 0),
			a.position + Vector3(0, a.size.y, 0), a.position + Vector3(0, 0, a.size.z),
			a.position + Vector3(a.size.x, a.size.y, 0), a.position + Vector3(a.size.x, 0, a.size.z),
			a.position + Vector3(0, a.size.y, a.size.z), a.end,
		]
		for c in corners:
			var p: Vector3 = xf * c
			if first:
				out = AABB(p, Vector3.ZERO); first = false
			else:
				out = out.expand(p)
	return out

func _global_xform(node: Node3D, stop_at: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != stop_at and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
