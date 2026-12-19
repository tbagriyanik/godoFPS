class_name UnderwaterBubbles
extends Node3D

## Oyuncu su altında iken kameraya eklenen kabarcık etkisi.
## player_hud.gd'deki varsayılan kabarcık sisteminin shader tabanlı genişletilmiş sürümüdür.

@export var intensity: float = 1.0
@export var emission_rate: float = 20.0
@export var lifetime: float = 1.8
@export var rise_speed: float = 1.0
@export var spread: float = 25.0
@export var color: Color = Color(0.85, 0.92, 1.00, 0.50)
@export var rim: Color = Color(1.00, 1.00, 1.00, 0.90)
@export var shader: Shader = null

var particles: GPUParticles3D = null
var _active: bool = false

func set_emitting(value: float) -> void:
	intensity = value
	if particles:
		particles.emitting = value > 0.0

func _ready() -> void:
	if shader == null:
		shader = load("res://shaders/water_bubbles.gdshader")
	_build_particles()

func _build_particles() -> void:
	if particles != null:
		particles.queue_free()
		particles = null

	particles = GPUParticles3D.new()
	particles.name = "UnderwaterBubbles"
	particles.amount = int(emission_rate * lifetime * 1.5)
	particles.lifetime = lifetime
	particles.randomness = 0.6
	particles.emitting = _active
	particles.local_coords = true
	particles.visibility_aabb = AABB(Vector3(-1.0, -0.5, -1.0), Vector3(2.0, 2.5, 2.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.5, 0.3, 0.5)
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = spread
	process.initial_velocity_min = 0.4 * rise_speed
	process.initial_velocity_max = 1.1 * rise_speed
	process.gravity = Vector3(0.0, -0.25, 0.0)
	process.scale_min = 0.02
	process.scale_max = 0.07
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.5))
	scale_curve.add_point(Vector2(0.4, 1.0))
	scale_curve.add_point(Vector2(1.0, 1.35))
	var scale_tex := CurveTexture.new()
	scale_tex.curve = scale_curve
	process.scale_curve = scale_tex
	var alpha_curve := Curve.new()
	alpha_curve.add_point(Vector2(0.0, 0.0))
	alpha_curve.add_point(Vector2(0.15, 0.9))
	alpha_curve.add_point(Vector2(0.85, 0.7))
	alpha_curve.add_point(Vector2(1.0, 0.0))
	var alpha_tex := CurveTexture.new()
	alpha_tex.curve = alpha_curve
	process.alpha_curve = alpha_tex
	process.color = color
	particles.process_material = process

	# Kabarcık shader'ı: cam kabuğu kenar parlaklığı ve küresel highlights.
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("bubble_color", color)
	mat.set_shader_parameter("bubble_rim", rim)
	mat.set_shader_parameter("bubble_speed", 1.5)
	mat.set_shader_parameter("bubble_wobble", 0.6)
	mat.set_shader_parameter("bubble_shine", 0.85)

	var sphere := SphereMesh.new()
	sphere.radius = 0.04
	sphere.height = 0.08
	sphere.material = mat
	particles.draw_pass_1 = sphere
	add_child(particles)

func _process(_delta: float) -> void:
	if particles:
		particles.amount_ratio = clampf(intensity, 0.0, 1.0)
