class_name EnvironmentParticles
extends Node3D

## Ortam etkisi parçacık yöneticisi: su kenarlarında sis, ateşten ateş
## gülleri ve yağmur su çarpmaları. Dünyada istediğiniz yere eklenebilir.

@export var mist_enabled: bool = true
@export var embers_enabled: bool = true
@export var rain_splash_enabled: bool = true
@export var fire_shader: Shader = null
@export var steam_shader: Shader = null

var emitters: Array[Node3D] = []

func _ready() -> void:
	if fire_shader == null:
		fire_shader = load("res://shaders/fire.gdshader")
	if steam_shader == null:
		steam_shader = load("res://shaders/steam.gdshader")

## Belirtilen bölgede su kenarında sis/buhar emitter'ları oluşturur.
func spawn_mist(positions: Array[Vector3], intensity: float = 0.7) -> Array[Node3D]:
	var created: Array[Node3D] = []
	for pos in positions:
		var emitter = SteamEmitter.new()
		emitter.intensity = intensity
		emitter.rise_speed = 0.9
		emitter.spread = 0.5
		emitter.lifetime = 3.0
		emitter.emission_rate = 10.0
		emitter.position = pos
		emitter.shader = steam_shader
		add_child(emitter)
		emitters.append(emitter)
		created.append(emitter)
	return created

## Ateş kaynağının etrafına ateş gülleri (embers) oluşturur.
func spawn_embers(positions: Array[Vector3], intensity: float = 0.8) -> Array[Node3D]:
	var created: Array[Node3D] = []
	for pos in positions:
		var emitter = GPUParticles3D.new()
		emitter.name = "FireEmbers"
		emitter.amount = 18
		emitter.lifetime = 1.4
		emitter.randomness = 0.5
		emitter.emitting = true
		emitter.local_coords = true
		emitter.position = pos + Vector3(0.0, 0.6, 0.0)
		emitter.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3.0, 3.0, 3.0))
		var process := ParticleProcessMaterial.new()
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = 0.2
		process.direction = Vector3(0.0, 1.0, 0.0)
		process.spread = 45.0
		process.initial_velocity_min = 0.4
		process.initial_velocity_max = 1.4
		process.gravity = Vector3(0.0, -0.35, 0.0)
		process.scale_min = 0.05
		process.scale_max = 0.18
		var alpha_curve := Curve.new()
		alpha_curve.add_point(Vector2(0.0, 0.0))
		alpha_curve.add_point(Vector2(0.3, 1.0))
		alpha_curve.add_point(Vector2(1.0, 0.0))
		var alpha_tex := CurveTexture.new()
		alpha_tex.curve = alpha_curve
		process.alpha_curve = alpha_tex
		process.color = Color(1.0, 0.5, 0.1, 0.9)
		emitter.process_material = process
		var mat := ShaderMaterial.new()
		mat.shader = fire_shader
		mat.set_shader_parameter("flame_color", Color(1.0, 0.4, 0.05, 0.9))
		mat.set_shader_parameter("core_color", Color(1.0, 0.9, 0.2, 1.0))
		mat.set_shader_parameter("flame_speed", 1.5)
		mat.set_shader_parameter("heat_shimmer", 0.5)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.18, 0.18)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		quad.material = m
		emitter.draw_pass_1 = quad
		add_child(emitter)
		emitters.append(emitter)
		created.append(emitter)
	return created

## Su yüzeyine düşen yağmur damlası çarparma parçacıkları.
func spawn_rain_splash(positions: Array[Vector3], intensity: float = 0.6) -> Array[Node3D]:
	var created: Array[Node3D] = []
	for pos in positions:
		var emitter = GPUParticles3D.new()
		emitter.name = "RainSplash"
		emitter.amount = 8
		emitter.lifetime = 0.5
		emitter.one_shot = true
		emitter.emitting = true
		emitter.local_coords = false
		emitter.position = pos
		emitter.visibility_aabb = AABB(Vector3(-0.5, -0.1, -0.5), Vector3(1.0, 0.6, 1.0))
		var process := ParticleProcessMaterial.new()
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = 0.1
		process.direction = Vector3(0.0, 1.0, 0.0)
		process.spread = 60.0
		process.initial_velocity_min = 0.5
		process.initial_velocity_max = 1.5
		process.gravity = Vector3(0.0, -6.0, 0.0)
		process.scale_min = 0.05
		process.scale_max = 0.12
		var alpha_curve := Curve.new()
		alpha_curve.add_point(Vector2(0.0, 0.9))
		alpha_curve.add_point(Vector2(1.0, 0.0))
		var alpha_tex := CurveTexture.new()
		alpha_tex.curve = alpha_curve
		process.alpha_curve = alpha_tex
		process.color = Color(0.7, 0.85, 1.0, 0.6)
		emitter.process_material = process
		var quad := QuadMesh.new()
		quad.size = Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.7, 0.85, 1.0, 0.6)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.material = m
		emitter.draw_pass_1 = quad
		add_child(emitter)
		emitters.append(emitter)
		created.append(emitter)
		# Tek seferlik çarparma: ömrü dolduğunda düğümü temizle.
		get_tree().create_timer(emitter.lifetime).timeout.connect(
			func():
				if is_instance_valid(emitter):
					emitter.queue_free()
		)
	return created

## Tüm ortam etkisi parçacıklarını durdurur ve temizler.
func clear_all() -> void:
	for e in emitters:
		if e and is_instance_valid(e):
			e.queue_free()
	emitters.clear()
