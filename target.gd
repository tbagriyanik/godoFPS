extends RigidBody3D

var _cooldown: float = 0.0

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)

func hit_by_projectile() -> void:
	if _cooldown > 0.0:
		return
	_cooldown = 0.5
	var player := get_tree().current_scene.get_node_or_null("Player")
	if player and player.has_method("collect_arrow_reward"):
		player.collect_arrow_reward(1)
	elif player and "arrow_count" in player:
		player.arrow_count += 1
		if player.has_method("_update_bag_ui"):
			player._update_bag_ui()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var base := Vector3(-9.287, 0.5, -7.0)
	global_position = base + Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(0.0, 1.5), rng.randf_range(-3.0, 3.0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
