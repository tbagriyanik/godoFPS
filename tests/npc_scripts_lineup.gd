extends Node3D
## Gecici doğrulama sahnesi: NPC scriptlerinin yeni KayKit modellerini dizer.

const NpcModels := preload("res://scripts/npc_models.gd")

func _ready() -> void:
	var xs := [-4.0, -2.4, -0.8, 0.8, 2.4, 4.0]
	# 0: Seren (kız çocuğu)
	var girl: CharacterBody3D = load("res://scripts/girl_npc.gd").new()
	girl.name = "Seren"
	girl.position = Vector3(xs[0], 0.0, 0.0)
	add_child(girl)
	girl.visible = true
	# 1: Gül Ana
	var gul: StaticBody3D = load("res://scripts/gul_npc.gd").new()
	gul.name = "GulAna"
	gul.position = Vector3(xs[1], 0.0, 0.0)
	add_child(gul)
	# 2: Tacir
	var merchant: CharacterBody3D = load("res://scripts/merchant.gd").new()
	merchant.name = "Merchant"
	merchant.position = Vector3(xs[2], 0.0, 0.0)
	add_child(merchant)
	# 3: Yaya (şehir NPC'si)
	var ped := Node3D.new()
	ped.set_script(load("res://scripts/city_pedestrian.gd"))
	ped.name = "Pedestrian"
	ped.position = Vector3(xs[3], 0.0, 0.0)
	add_child(ped)
	NpcModels.spawn("Barbarian.glb", 2.3, ped)
	ped.scale = Vector3(0.75, 0.75, 0.75)
	var route: Array[Vector3] = [Vector3(xs[3], 0, -2), Vector3(xs[3], 0, 2)]
	ped.call("configure_route", route, 0, 1.2, 7)
	# 4: Şehir dönüş NPC'si
	var ret := StaticBody3D.new()
	ret.set_script(load("res://scripts/city_return_npc.gd"))
	ret.name = "CityReturn"
	ret.position = Vector3(xs[4], 0.0, 0.0)
	add_child(ret)
	var rm := NpcModels.spawn("Knight.glb", 1.75, ret)
	if rm:
		NpcModels.play(rm, "Idle")
	# 5: Şirin Dayı
	var sirin := StaticBody3D.new()
	sirin.set_script(load("res://scripts/cave_npc.gd"))
	sirin.name = "Sirin"
	sirin.position = Vector3(xs[5], 0.0, 0.0)
	add_child(sirin)
	var sm := NpcModels.spawn("Barbarian.glb", 1.7, sirin)
	if sm:
		NpcModels.play(sm, "Idle")
		sirin.set("kaykit_model", sm)

	# zemin
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(24, 0.2, 12)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.4, 0.45, 0.4)
	floor_mesh.material = fmat
	var fl := MeshInstance3D.new()
	fl.mesh = floor_mesh
	fl.position.y = -0.1
	add_child(fl)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.4, 7.0)
	cam.rotation_degrees.x = -7
	cam.fov = 55
	cam.current = true
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_energy = 0.4
	add_child(fill)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.75, 0.9)
	env.environment = e
	add_child(env)
