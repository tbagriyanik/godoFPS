extends RigidBody3D

const WATER_LEVEL := -0.35
var _bob_phase := 0.0

func _ready() -> void:
	add_to_group("water_ripple_objects")
	add_to_group("water_floaters")
	_bob_phase = randf() * TAU

func _physics_process(delta: float) -> void:
	var world := get_parent()
	var in_water: bool = world != null and world.has_method("_is_in_water") \
		and world._is_in_water(global_position.x, global_position.z) \
		and global_position.y < WATER_LEVEL + 0.4
	if in_water:
		gravity_scale = 0.0
		sleeping = false
		WaterFloater.update_rigid_vertical(self, delta, _bob_phase, 0.10, 0.02, 2.0)
		linear_velocity.x = move_toward(linear_velocity.x, 0.0, 1.2 * delta)
		linear_velocity.z = move_toward(linear_velocity.z, 0.0, 1.2 * delta)
	else:
		gravity_scale = 1.0

func interact_hint() -> String:
	return LanguageManager.t("hint.meat")

func interact_with_player(player: CharacterBody3D) -> void:
	if player.has_method("collect_meat") and not player.collect_meat(1):
		return
	queue_free()
