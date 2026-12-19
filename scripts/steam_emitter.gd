class_name SteamEmitter
extends Node3D

## Su kenarları, çömlekler, sıcak kaynaklar ve buhar odalarından yükselen
## buhar / sis etkisi. fire.gd'deki GPUParticles3D kalıbına uygun olarak
## tamamen kod üzerinden oluşturulur (dış kaynak bağımlılığı yok).

@export var intensity: float = 1.0
@export var emission_rate: float = 14.0
@export var rise_speed: float = 1.2
@export var spread: float = 0.7
@export var lifetime: float = 2.6
@export var color: Color = Color(0.85, 0.88, 0.92, 0.55)
@export var tint: Color = Color(0.55, 0.60, 0.70, 0.35)
@export var shader: Shader = null

var particles: GPUParticles3D = null
var _active: bool = true

func set_emitting(value: float) -> void:
	intensity = value
	if particles:
		particles.emitting = value > 0.0

func _ready() -> void:
	if shader == null:
		shader = load("res://shaders/steam.gdshader")
	_build_particles()

func _build_particles() -> void:
	if particles != null:
		particles.queue_free()
		particles = null

	particles = GPUParticles3D.new()
	particles.name = "Steam"
	particles.amount = int(emission_rate * lifetime * 1.5)
	particles.lifetime = lifetime
	particles.randomness = 0.5
	particles.emitting = _active
	particles.local_coords = true
	particles.visibility_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 7.0, 4.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.25
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = spread * 45.0
	process.initial_velocity_min = 0.35 * rise_speed
	process.initial_velocity_max = 1.0 * rise_speed
	process.gravity = Vector3(0.0, -0.12, 0.0)
	process.scale_min = 0.35
	process.scale_max = 0.95
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.4))
	scale_curve.add_point(Vector2(0.5, 1.0))
	scale_curve.add_point(Vector2(1.0, 1.6))
	var scale_tex := CurveTexture.new()
	scale_tex.curve = scale_curve
	process.scale_curve = scale_tex
	var alpha_curve := Curve.new()
	alpha_curve.add_point(Vector2(0.0, 0.0))
	alpha_curve.add_point(Vector2(0.2, 0.85))
	alpha_curve.add_point(Vector2(0.75, 0.55))
	alpha_curve.add_point(Vector2(1.0, 0.0))
	var alpha_tex := CurveTexture.new()
	alpha_tex.curve = alpha_curve
	process.alpha_curve = alpha_tex
	process.color = color
	particles.process_material = process

	# Shader ile renkli, yarı saydam buhar külleri.
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("steam_color", color)
	mat.set_shader_parameter("steam_tint", tint)
	mat.set_shader_parameter("steam_speed", 0.8)
	mat.set_shader_parameter("steam_scale", 0.4)
	mat.set_shader_parameter("steam_rise", rise_speed)
	mat.set_shader_parameter("steam_spread", spread)
	mat.set_shader_parameter("steam_dissipate", 0.8)

	# Kameraya dönük, merkezten kenara doğru solunan quad; shader
	# kendi içinde gürültülü buhar şeklini üretir (dış doku gerekmez).
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = mat
	particles.draw_pass_1 = quad
	add_child(particles)

func _process(_delta: float) -> void:
	if particles:
		particles.amount_ratio = clampf(intensity, 0.0, 1.0)
