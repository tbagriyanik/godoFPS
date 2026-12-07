extends Node3D
## Model vitrini: tüm hayvan modellerini yan yana dizip görsel kontrol için
## kullanılır. Oyun akışına dahil değildir (yalnızca editörde açılıp
## render edilir).

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234

	var builders := [
		["Rabbit", "build_rabbit"],
		["Bird", "build_bird"],
		["Crab", "build_crab"],
		["Squirrel", "build_squirrel"],
		["Snake", "build_snake"],
		["Turtle", "build_turtle"],
		["Cat", "build_cat"],
		["Dog", "build_dog"],
		["Seagull", "build_seagull"],
		["Hedgehog", "build_hedgehog"],
		["Sheep", "build_sheep"],
	]

	var index := 0
	for entry in builders:
		var builder := String(entry[1])
		var node: Node3D = Models.new().call(builder, rng)
		node.name = String(entry[0])
		node.position = Vector3(float(index) * 1.6 - 8.0, 0.0, 0.0)
		add_child(node)
		index += 1

	# NPC modelleri: ayrı bir sırada, önde.
	var npc_specs := [
		["Seren", "res://scripts/girl_npc.gd", -3.0],
		["GulAna", "res://scripts/gul_npc.gd", 0.0],
		["TacirEren", "res://scripts/merchant.gd", 3.0],
	]
	for spec in npc_specs:
		var npc: Node3D = load(String(spec[1])).new()
		npc.name = String(spec[0])
		npc.position = Vector3(float(spec[2]), 0.0, 3.4)
		add_child(npc)
		npc.visible = true

	# Zemin
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(30.0, 0.2, 12.0)
	var floor_mat := MD.stone_material(Color(0.42, 0.45, 0.38))
	floor_mesh.material = floor_mat
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.position = Vector3(0.0, -0.1, 0.0)
	add_child(floor_node)

	# Kamera: modellerin önünden geçecek şekilde
	var cam := Camera3D.new()
	cam.name = "ShowcaseCamera"
	cam.position = Vector3(0.0, 1.25, 7.2)
	cam.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
	cam.fov = 55.0
	cam.current = true
	add_child(cam)

	var light := DirectionalLight3D.new()
	light.name = "ShowcaseLight"
	light.rotation_degrees = Vector3(-48.0, 38.0, 0.0)
	light.light_energy = 1.0
	light.shadow_enabled = true
	add_child(light)

	var fill := DirectionalLight3D.new()
	fill.name = "ShowcaseFill"
	fill.rotation_degrees = Vector3(-20.0, -140.0, 0.0)
	fill.light_energy = 0.25
	fill.light_color = Color(0.75, 0.85, 1.0)
	add_child(fill)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.48, 0.62)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.name = "ShowcaseEnvironment"
	we.environment = env
	add_child(we)
