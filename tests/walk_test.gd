extends Node3D
const NpcModels = preload("res://scripts/npc_models.gd")
func _ready() -> void:
	# sabit konumda yürüme animasyonu testi
	var m := NpcModels.spawn("Barbarian.glb", 1.7, self)
	m.position = Vector3(-0.8, 0, 0)
	NpcModels.play(m, "Walking_A")
	var m2 := NpcModels.spawn("Knight.glb", 1.7, self)
	m2.position = Vector3(0.8, 0, 0)
	NpcModels.play(m2, "Idle")
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(8, 0.2, 8)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.4, 0.45, 0.4)
	floor_mesh.material = fmat
	var fl := MeshInstance3D.new()
	fl.mesh = floor_mesh
	fl.position.y = -0.1
	add_child(fl)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.2, 4.5)
	cam.rotation_degrees.x = -6
	cam.fov = 50
	cam.current = true
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.75, 0.9)
	env.environment = e
	add_child(env)
