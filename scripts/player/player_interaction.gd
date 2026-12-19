class_name PlayerInteraction
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const GroupCache := preload("res://scripts/group_cache.gd")

var player

func _init(g) -> void:
	player = g
func _interact_hint_text(target: Node) -> String:
	var key = InputBindings.label_for("interact")
	if target and target.has_method("interact_hint"):
		var hint = str(target.interact_hint())
		if hint == "":
			return ""
		return "[%s] %s" % [key, hint]
	return "[%s] %s" % [key, player._tr("hud.interact_action")]

func _find_prompt_target() -> Node:
	if player.raycast.is_colliding():
		var dist = player.camera.global_position.distance_to(player.raycast.get_collision_point())
		if dist <= player.interact_distance:
			var collider = player.raycast.get_collider()
			if collider and (collider.has_method("interact") or collider.has_method("interact_with_player")) and not (collider.has_method("is_npc_alerted") and collider.is_npc_alerted()):
				if collider.has_method("interact_with_player") and player._is_npc_node(collider):
					var aimed = player._pick_aimed_npc()
					if aimed != null and aimed != collider:
						return aimed
				return collider
	if player._drone == null or not is_instance_valid(player._drone):
		player._drone = player.get_node_or_null("../Drone") as Node3D
	if player._drone and player.global_position.distance_to(player._drone.global_position) <= player.interact_distance:
		return player._drone
	var tree: SceneTree = player.get_tree()
	for n in GroupCache.nodes_in_group(tree, "arena_npc", 0.25):
		if n is Node3D and player.global_position.distance_to(n.global_position) <= player.interact_distance and not (n.has_method("is_npc_alerted") and n.is_npc_alerted()):
			return n
	for n in GroupCache.nodes_in_group(tree, "girl_npc", 0.25):
		if n is Node3D and n.visible and player.global_position.distance_to(n.global_position) <= player.interact_distance and not (n.has_method("is_npc_alerted") and n.is_npc_alerted()):
			return n
	for n in GroupCache.nodes_in_group(tree, "merchant", 0.25):
		if n is Node3D and n.visible and player.global_position.distance_to(n.global_position) <= player.interact_distance and not (n.has_method("is_npc_alerted") and n.is_npc_alerted()):
			return n
	for n in GroupCache.nodes_in_group(tree, "city_pedestrians", 0.25):
		if n is Node3D and player.global_position.distance_to(n.global_position) <= player.interact_distance and n.has_method("interact_with_player"):
			return n
	return null

func _try_interact() -> void:
	if player.raycast.is_colliding():
		var dist = player.camera.global_position.distance_to(player.raycast.get_collision_point())
		if dist <= player.interact_distance:
			var collider = player.raycast.get_collider()
			if collider:
				if collider.has_method("interact_with_player"):
					# Yakındaki NPC'ler üst üste binebilir: nişangaha en yakın olana öncelik ver
					var target = collider
					if player._is_npc_node(collider):
						var aimed = player._pick_aimed_npc()
						if aimed != null and aimed != collider:
							target = aimed
					target.interact_with_player(player)
					return
				elif collider.has_method("interact"):
					collider.interact()
					return
	if player._drone == null or not is_instance_valid(player._drone):
		player._drone = player.get_node_or_null("../Drone") as Node3D
	if player._drone and player.global_position.distance_to(player._drone.global_position) <= player.interact_distance:
		if player._drone.has_method("interact_with_player"):
			player._drone.interact_with_player(player)
		return
	var tree: SceneTree = player.get_tree()
	for n in GroupCache.nodes_in_group(tree, "girl_npc", 0.25):
		if n is Node3D and player.global_position.distance_to(n.global_position) <= player.interact_distance:
			if n.has_method("interact_with_player"):
				n.interact_with_player(player)
			return
	for n in GroupCache.nodes_in_group(tree, "merchant", 0.25):
		if n is Node3D and n.visible and player.global_position.distance_to(n.global_position) <= player.interact_distance:
			if n.has_method("interact_with_player"):
				n.interact_with_player(player)
			return
	for n in GroupCache.nodes_in_group(tree, "city_pedestrians", 0.25):
		if n is Node3D and n.visible and player.global_position.distance_to(n.global_position) <= player.interact_distance and n.has_method("interact_with_player"):
			n.interact_with_player(player)
			return
	# Hiçbir hedef yoksa: su kenarındaysak iç
	if _near_drinkable_water():
		drink()

func _near_drinkable_water() -> bool:
	var world = player.get_parent()
	if world == null or not world.has_method("_is_in_water"):
		return false
	if world._is_in_water(player.global_position.x, player.global_position.z):
		return true
	for i in 8:
		var a = TAU * float(i) / 8.0
		var px = player.global_position.x + cos(a) * 2.0
		var pz = player.global_position.z + sin(a) * 2.0
		if world._is_in_water(px, pz):
			return true
	return false

func drink() -> void:
	if player.thirst >= 99.0:
		return
	player.thirst = minf(player.thirst + 45.0, 100.0)
	if player.thirst_bar:
		player.thirst_bar.value = player.thirst
	if player._water_splash_audio:
		player._water_splash_audio.stream = SFX.make_water_splash()
		player._water_splash_audio.play()
	player._show_toast(player._tr("notice.drink"))

func _try_grab_drone() -> void:
	if player._drone == null or not is_instance_valid(player._drone):
		player._drone = player.get_node_or_null("../Drone") as Node3D
	if player._drone == null or not is_instance_valid(player._drone):
		return
	if player.global_position.distance_to(player._drone.global_position) > player.grab_distance + 1.5:
		return
	player._grabbed_drone = player._drone
	if player._grab_label:
		player._grab_label.text = player._tr("grab.label")
		player._grab_label.visible = true
		player._grab_label.modulate.a = 1.0

func _try_grab() -> void:
	if player._grabbed or player._grabbed_drone:
		return
	if not player.raycast.is_colliding():
		_try_grab_drone()
		return
	var hit_point = player.raycast.get_collision_point()
	var dist = player.camera.global_position.distance_to(hit_point)
	if dist > player.grab_distance:
		_try_grab_drone()
		return
	var collider = player.raycast.get_collider()
	if collider and collider is RigidBody3D:
		var body = collider as RigidBody3D
		if body.freeze:
			return
		player._grabbed = body
		player._grabbed.freeze = false
		player._grabbed.linear_velocity = Vector3.ZERO
		player._grabbed.angular_velocity = Vector3.ZERO
		if player._grab_label:
			player._grab_label.text = player._tr("grab.label")
			player._grab_label.visible = true
			player._grab_label.modulate.a = 1.0
		return
	if collider and (collider.name == "Drone" or collider.has_method("_exit_drone")):
		player._grabbed_drone = collider as Node3D
		if player._grab_label:
			player._grab_label.text = player._tr("grab.label")
			player._grab_label.visible = true
			player._grab_label.modulate.a = 1.0
		return
	_try_grab_drone()

func _release_grab() -> void:
	if player._grabbed == null and player._grabbed_drone == null:
		return
	if player._grab_label:
		player._grab_label.visible = false
	player._grabbed = null
	player._grabbed_drone = null

func _holding_throwable() -> bool:
	return player._grabbed != null and is_instance_valid(player._grabbed)

func _get_aim_target(_spawn_pos: Vector3) -> Vector3:
	var viewport_size = player.get_viewport().get_visible_rect().size
	var center = viewport_size / 2.0
	var ray_origin = player.camera.project_ray_origin(center)
	var ray_dir = player.camera.project_ray_normal(center).normalized()
	var far_pos = ray_origin + ray_dir * 60.0

	var space_state = player.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(ray_origin, far_pos)
	query.exclude = [player]
	var result = space_state.intersect_ray(query)
	if result:
		return result.position
	return far_pos

func _throw_grabbed(charge: float) -> void:
	if not _holding_throwable():
		return
	var ball = player._grabbed
	_release_grab()
	if ball == null:
		return
	var forward = -player.camera.global_transform.basis.z.normalized()
	var power = 9.0 + charge * 16.0
	ball.linear_velocity = forward * power + Vector3(0.0, 2.2 + charge * 3.5, 0.0)
	ball.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	SFX.play_2d(SFX.make_throw_sound())

func _update_grab(delta: float) -> void:
	if player._grabbed_drone and is_instance_valid(player._grabbed_drone):
		var drone_cam_forward = -player.camera.global_transform.basis.z.normalized()
		var drone_hold_point = player.camera.global_position + drone_cam_forward * 3.0 + Vector3.UP * 0.5
		var drone_to_target = drone_hold_point - player._grabbed_drone.global_position
		var drone_dist = drone_to_target.length()
		if drone_dist > player.grab_distance * 2.5:
			_release_grab()
			return
		# Dronu sudan çek
		if player._grabbed_drone is CharacterBody3D:
			var d = player._grabbed_drone as CharacterBody3D
			d.velocity = drone_to_target * 3.5
			d.move_and_slide()
		else:
			player._grabbed_drone.global_position = player._grabbed_drone.global_position.lerp(drone_hold_point, clampf(delta * 4.0, 0.0, 1.0))
		if player._grab_label:
			player._grab_label.modulate.a = clampf(1.0 - drone_dist / (player.grab_distance * 2.0), 0.3, 1.0)
		return

	if not player._grabbed or not is_instance_valid(player._grabbed):
		player._grabbed = null
		if player._grab_label and player._grabbed_drone == null:
			player._grab_label.visible = false
		return
	var cam_forward = -player.camera.global_transform.basis.z.normalized()
	var hold_point = player.camera.global_position + cam_forward * 2.5
	var to_target = hold_point - player._grabbed.global_position
	var dist = to_target.length()
	if dist > player.grab_distance * 1.5:
		_release_grab()
		return
	var desired_velocity = to_target * player.grab_force
	var current_vel = player._grabbed.linear_velocity
	var force = (desired_velocity - current_vel) * player.grab_damping
	player._grabbed.apply_central_force(force)
	var ang_diff = -player._grabbed.angular_velocity * player.grab_damping * 0.5
	player._grabbed.apply_torque(ang_diff)
	if player._grab_label:
		player._grab_label.modulate.a = clampf(1.0 - dist / player.grab_distance, 0.3, 1.0)
