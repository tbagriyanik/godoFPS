extends Node3D
## Geçici doğrulama sahnesi: indirilen hayvan/doğa/meyve GLB'lerini dizer.
## Pencere açık çalıştırılır, ekran görüntüsü PNG olarak kaydedilir.

const ANIMAL_DIR := "res://assets/models/animals/"
const NATURE_DIR := "res://assets/models/nature/"
const FOOD_DIR := "res://assets/models/food/"

var _frame := 0

func _ready() -> void:
	var animals := [
		"Wolf.glb", "Husky.glb", "ShibaInu.glb", "DogCW.glb", "Fox.glb",
		"Sheep2.glb", "Sheep.glb", "Cat1.glb", "Cat2.glb", "Pug.glb",
		"Rabbit1.glb", "RabbitGrey.glb", "RabbitBlond.glb", "Hedgehog.glb", "Snake.glb",
		"Bird.glb", "Pigeon.glb", "Duck1.glb", "Duck2.glb", "Seagull1.glb",
		"Seagull2.glb", "CrabEnemy.glb", "Crab1.glb", "SquirrelLP.glb", "SquirrelLP2.glb",
	]
	# İki sıra: öndeki küçükler, arkadaki büyükler
	var per_row := 13
	var i := 0
	for name in animals:
		var row := i / per_row
		var col := i % per_row
		var inst := _spawn_scaled(ANIMAL_DIR + name, 0.55)
		if inst == null:
			print("MODEL YUKLENEMEDI: ", name)
			continue
		inst.position = Vector3((col - per_row * 0.5) * 1.1, 0.0, row * 1.6 - 0.8)
		# İsim etiketi
		var label := Label3D.new()
		label.text = name.get_basename()
		label.font_size = 48
		label.pixel_size = 0.004
		label.position = Vector3(0, 0.75, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		inst.add_child(label)
		i += 1

	# Doğa örnekleri (arka sıra)
	var nature := ["Tree1.glb", "Tree2.glb", "Tree3.glb", "Pine1.glb", "Bush.glb",
		"BushFlowers.glb", "FlowerSingle1.glb", "FlowerGroup1.glb", "Grass.glb",
		"PlantBig1.glb", "Fern.glb", "Mushroom.glb"]
	for j in nature.size():
		var inst := _spawn_scaled(NATURE_DIR + nature[j], 1.6)
		if inst == null:
			continue
		inst.position = Vector3((j - nature.size() * 0.5) * 1.8, 0.0, 2.6)
		var label := Label3D.new()
		label.text = nature[j].get_basename()
		label.font_size = 48
		label.pixel_size = 0.004
		label.position = Vector3(0, 2.2, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		inst.add_child(label)

	# Meyveler
	var food := ["AppleGreen.glb", "Banana.glb", "Carrot.glb", "Tomato2.glb",
		"Pumpkin.glb", "Turnip.glb", "Broccoli.glb", "PepperGreen.glb", "Avocado.glb", "Eggplant.glb"]
	for j in food.size():
		var inst := _spawn_scaled(FOOD_DIR + food[j], 0.28)
		if inst == null:
			continue
		inst.position = Vector3((j - food.size() * 0.5) * 0.8, 0.35, 4.2)

	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(60.0, 30.0)
	ground.mesh = gm
	ground.name = "Ground"
	add_child(ground)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	light.light_energy = 1.3
	add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30.0, 150.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.65, 0.78, 0.92)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.85)
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)

	var cam := Camera3D.new()
	cam.fov = 50
	cam.current = true
	add_child(cam)
	cam.position = Vector3(0.0, 3.2, -14.0)
	cam.look_at(Vector3(0.0, 0.4, 1.0))

	await _capture()

func _spawn_scaled(path: String, target_height: float) -> Node3D:
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	# AABB ölç
	var aabb := _aabb_of(inst)
	if aabb.size.y > 0.001:
		inst.scale = Vector3.ONE * (target_height / aabb.size.y)
	else:
		var s := target_height / maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		inst.scale = Vector3.ONE * s
	add_child(inst)
	return inst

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
			a.position,
			a.position + Vector3(a.size.x, 0, 0),
			a.position + Vector3(0, a.size.y, 0),
			a.position + Vector3(0, 0, a.size.z),
			a.position + Vector3(a.size.x, a.size.y, 0),
			a.position + Vector3(a.size.x, 0, a.size.z),
			a.position + Vector3(0, a.size.y, a.size.z),
			a.end,
		]
		for c in corners:
			var p: Vector3 = xf * c
			if first:
				out = AABB(p, Vector3.ZERO)
				first = false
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

func _capture() -> void:
	# birkaç kare bekle (animasyonlar otursun)
	for n in 30:
		await get_tree().process_frame
		_frame += 1
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/model_lineup.png")
	print("ONIZLEME KAYDEDILDI model_lineup.png")
	get_tree().quit()
