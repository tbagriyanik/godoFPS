extends RigidBody3D

var _cooldown: float = 0.0
var _water_time := 0.0
var _bob_phase := 0.0
var _base_linear_damp := 0.0
var _base_angular_damp := 0.0
const WATER_LEVEL := -0.35

func _ready() -> void:
	add_to_group("water_ripple_objects")
	add_to_group("water_floaters")
	_bob_phase = randf() * TAU
	_base_linear_damp = linear_damp
	_base_angular_damp = angular_damp

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)

func _physics_process(delta: float) -> void:
	_water_time += delta
	var world := get_tree().current_scene
	var in_water: bool = world != null and world.has_method("_is_in_water") \
		and world._is_in_water(global_position.x, global_position.z) \
		and global_position.y < WATER_LEVEL + 0.75
	if in_water:
		gravity_scale = 0.0
		sleeping = false
		WaterFloater.update_rigid_vertical(self, delta, _bob_phase, 0.30, 0.03, 1.8)
		linear_damp = lerpf(linear_damp, 1.0, clampf(delta * 3.0, 0.0, 1.0))
		angular_damp = lerpf(angular_damp, 1.5, clampf(delta * 3.0, 0.0, 1.0))
	else:
		gravity_scale = 1.0
		linear_damp = lerpf(linear_damp, _base_linear_damp, clampf(delta * 3.0, 0.0, 1.0))
		angular_damp = lerpf(angular_damp, _base_angular_damp, clampf(delta * 3.0, 0.0, 1.0))

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = 0.5
	# Ok etkiye saplar ve oyuncu üzerinden geri toplanır; hedef otomatik ok vermez.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var base := Vector3(-9.287, 0.5, -7.0)
	global_position = base + Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(0.0, 1.5), rng.randf_range(-3.0, 3.0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
