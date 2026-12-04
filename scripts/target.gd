extends RigidBody3D

var _cooldown: float = 0.0

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)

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
