extends CharacterBody3D

const Models := preload("res://scripts/models.gd")

@export var animal_type: String = "rabbit" # "rabbit" or "bird"

var is_meat: bool = false
var move_dir: Vector3 = Vector3.FORWARD
var change_timer: float = 0.0
var rng := RandomNumberGenerator.new()
var visual_root: Node3D
var model: Node3D
var body_pivot: Node3D
var head_pivot: Node3D
var tail_pivot: Node3D
var ear_pivots: Array[Node3D] = []
var ear_base_z: Array[float] = []
var leg_pivots: Array[Node3D] = []
var wing_pivots: Array[Node3D] = []
var anim_time: float = 0.0
var hop_phase: float = 0.0
var flap_phase: float = 0.0
var twitch_timer: float = 0.0
var twitch_amount: float = 0.0
var wander_points: Array[Vector3] = []
var wander_bias: float = 0.0
var orbit_center: Vector3 = Vector3.ZERO
var orbit_radius: float = 0.0
var orbit_speed: float = 0.0
var orbit_angle: float = 0.0
var push_velocity: Vector3 = Vector3.ZERO
var _planar_vel: Vector3 = Vector3.ZERO
var flee_timer: float = 0.0
var _cam_check_timer: float = 0.0
var _far_from_cam: bool = false
var night_active: bool = true
var _activity_hidden: bool = false
var _saved_layer: int = 1
var _saved_mask: int = 1

func set_night_hidden(hidden: bool) -> void:
	if is_meat or _activity_hidden == hidden:
		return
	_activity_hidden = hidden
	if hidden:
		_saved_layer = collision_layer
		_saved_mask = collision_mask
		velocity = Vector3.ZERO
		push_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		visible = false
		process_mode = PROCESS_MODE_DISABLED
	else:
		collision_layer = _saved_layer
		collision_mask = _saved_mask
		visible = true
		process_mode = PROCESS_MODE_INHERIT

func _ready() -> void:
	add_to_group("animals")
	# Hayvanlar ağaç/taş gibi dekor çarpışmalarına takılmaz; arazi yüksekliği
	# ve su kontrolleri hareketi yönetir. Oyuncu yine hayvana çarpabilir.
	collision_mask = 0
	rng.randomize()
	_pick_direction()
	_build_visual()

func _build_visual() -> void:
	visual_root = Node3D.new()
	visual_root.name = "Visual"
	add_child(visual_root)

	var col := CollisionShape3D.new()
	var cshape := SphereShape3D.new()
	cshape.radius = 0.35
	col.shape = cshape
	col.position.y = 0.3
	add_child(col)

	if animal_type == "rabbit":
		model = Models.build_rabbit(rng)
	else:
		model = Models.build_bird(rng)
	visual_root.add_child(model)

	body_pivot = model.get_node_or_null("Body") as Node3D
	head_pivot = model.get_node_or_null("Body/Head") as Node3D
	tail_pivot = model.get_node_or_null("Body/Tail") as Node3D

	if animal_type == "rabbit":
		for ear_name in ["EarL", "EarR"]:
			var ear := model.get_node_or_null("Body/Head/" + ear_name) as Node3D
			if ear:
				ear_pivots.append(ear)
				ear_base_z.append(ear.rotation.z)
		for leg_name in ["LegFL", "LegFR", "LegBL", "LegBR"]:
			var leg := model.get_node_or_null("Body/" + leg_name) as Node3D
			if leg:
				leg_pivots.append(leg)
	else:
		for wing_name in ["WingL", "WingR"]:
			var wing := model.get_node_or_null("Body/" + wing_name) as Node3D
			if wing:
				wing_pivots.append(wing)

	# Uzak hayvanların mesh'leri çizilmesin (sis içinde zaten barely görünürler)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 90.0
		(mi as MeshInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func flee_from(danger_pos: Vector3) -> void:
	if is_meat or flee_timer > 0.5:
		return
	var away := global_position - danger_pos
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
	move_dir = away.normalized()
	flee_timer = rng.randf_range(2.8, 4.5)
	change_timer = flee_timer
	if orbit_radius > 0.0:
		orbit_radius = 0.0

func hit_by_drone(drone_pos: Vector3, drone_vel: Vector3) -> void:
	if flee_timer > 0.3 or is_meat:
		return
	flee_from(drone_pos)
	var away := global_position - drone_pos
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
	away = away.normalized()
	var shove := clampf(drone_vel.length() * 0.7, 3.0, 9.0)
	push_velocity = away * shove + Vector3(0.0, 1.5, 0.0)

func _alert_nearby(danger_pos: Vector3, radius: float = 12.0) -> void:
	for node in get_tree().get_nodes_in_group("animals"):
		if node == self or not is_instance_valid(node):
			continue
		if node.has_method("flee_from") and node.global_position.distance_to(danger_pos) <= radius:
			node.flee_from(danger_pos)

func _local_in_water(x: float, z: float) -> bool:
	# world_gen._is_in_water ile aynı matematik — metod çağrısına bağımlı olmamak için yerel kopya
	if Vector2(x + 28.0, z + 24.0).length() < 6.5:
		return true
	var river_x := 24.0 + sin(z * 0.07) * 5.0
	return absf(x - river_x) < 2.0

func _avoid_water() -> void:
	# Tavşanlar ve kuşlar suya çıkmamalı
	if animal_type == "rabbit":
		# Şu anki konum su içindeyse yönü ters çevir (0.5 sn'de bir, kare kare titreme yapmasın)
		if _local_in_water(global_position.x, global_position.z):
			if change_timer <= 0.05:
				move_dir = -move_dir.normalized()
				change_timer = 0.5
			return
		# 1.5 metre önde su varsa yeni rastgele yön seç
		var ahead := global_position + move_dir * 1.5
		if _local_in_water(ahead.x, ahead.z):
			var angle := rng.randf_range(0.0, TAU)
			move_dir = Vector3(cos(angle), 0.0, sin(angle))
			change_timer = rng.randf_range(1.0, 2.0)
	elif animal_type == "bird":
		if _local_in_water(global_position.x, global_position.z):
			var angle := rng.randf_range(0.0, TAU)
			move_dir = Vector3(cos(angle), 0.0, sin(angle))
			change_timer = rng.randf_range(1.0, 2.0)
			return
		var ahead := global_position + move_dir * 1.5
		if _local_in_water(ahead.x, ahead.z):
			var angle := rng.randf_range(0.0, TAU)
			move_dir = Vector3(cos(angle), 0.0, sin(angle))
			change_timer = rng.randf_range(1.0, 2.0)

func _pick_direction() -> void:
	if flee_timer > 0.0:
		change_timer = rng.randf_range(0.8, 1.6)
		return
	if orbit_radius > 0.0:
		orbit_angle = rng.randf_range(0.0, TAU)
		change_timer = rng.randf_range(3.0, 6.0)
		return
	if not wander_points.is_empty() and rng.randf() < wander_bias:
		var target: Vector3 = wander_points[rng.randi() % wander_points.size()]
		var to_target := target - global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.25:
			move_dir = to_target.normalized()
			change_timer = rng.randf_range(2.5, 5.5)
			return
	var angle := rng.randf_range(0.0, TAU)
	move_dir = Vector3(cos(angle), 0.0, sin(angle))
	change_timer = rng.randf_range(2.0, 4.5)

func _physics_process(delta: float) -> void:
	if is_meat:
		if not is_on_floor():
			velocity.y -= 9.8 * delta
			move_and_slide()
		return

	# Suyun 30 cm'den fazla içine giren hayvan boğulur (su düzlemi y=-0.35 → ölüm eşiği y=-0.65)
	if global_position.y < -0.65:
		hit_by_projectile(Vector3.ZERO, false)
		return

	if flee_timer > 0.0:
		flee_timer = maxf(flee_timer - delta, 0.0)

	change_timer -= delta
	if change_timer <= 0.0:
		_pick_direction()

	# Model hareket yönüne baksın
	var target_yaw := atan2(move_dir.x, move_dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 5.0, 0.0, 1.0))

	var fleeing := flee_timer > 0.0
	if animal_type == "rabbit":
		if not is_on_floor():
			velocity.y -= 9.8 * delta
		elif rng.randf() < delta * (2.4 if _planar_vel.length() > 0.4 else 0.5):
			velocity.y = 4.2 if fleeing else 3.2
		var speed := 4.8 if fleeing else 2.2
		var accel := 6.0 if fleeing else 3.2
		_planar_vel = _planar_vel.lerp(Vector3(move_dir.x * speed, 0.0, move_dir.z * speed), clampf(delta * accel, 0.0, 1.0))
	else:
		if orbit_radius > 0.0 and not fleeing:
			orbit_angle += orbit_speed * delta
			var desired := orbit_center + Vector3(cos(orbit_angle), 0.0, sin(orbit_angle)) * orbit_radius
			var to_desired := desired - global_position
			to_desired.y = 0.0
			if to_desired.length_squared() > 0.04:
				move_dir = to_desired.normalized()
			else:
				move_dir = Vector3(-sin(orbit_angle), 0.0, cos(orbit_angle)).normalized()
			var target_y := orbit_center.y + sin(Time.get_ticks_msec() * 0.003 + orbit_angle) * 0.35
			velocity.y = clampf((target_y - global_position.y) * 2.0, -1.5, 1.5)
		else:
			velocity.y = sin(Time.get_ticks_msec() * 0.004) * 0.6
		var speed := 7.0 if fleeing else 4.0
		var accel := 4.5 if fleeing else 2.5
		_planar_vel = _planar_vel.lerp(Vector3(move_dir.x * speed, 0.0, move_dir.z * speed), clampf(delta * accel, 0.0, 1.0))

	# Kuş ve tavşan su üzerindeyse veya suya doğru gidiyorsa yönü değiştir (toprakta kalırlar)
	_avoid_water()

	velocity.x = _planar_vel.x
	velocity.z = _planar_vel.z

	velocity += push_velocity
	push_velocity = push_velocity.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
	move_and_slide()

func _process(delta: float) -> void:
	if model == null:
		return
	_cam_check_timer -= delta
	if _cam_check_timer <= 0.0:
		_cam_check_timer = 0.25
		var cam := get_viewport().get_camera_3d()
		_far_from_cam = cam != null and global_position.distance_squared_to(cam.global_position) > 6400.0
	if _far_from_cam:
		return
	anim_time += delta
	if animal_type == "rabbit":
		_animate_rabbit(delta)
	else:
		_animate_bird(delta)

func _animate_rabbit(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var move_amount := clampf(planar_speed / 2.2, 0.0, 1.0)
	var airborne := not is_on_floor()

	hop_phase += delta * (1.6 + move_amount * 5.0)
	var hop := sin(hop_phase * 2.0)

	if body_pivot:
		body_pivot.position.y = -0.03 + hop * 0.022 * move_amount
		var target_pitch := 0.0
		if airborne:
			target_pitch = -0.28 if velocity.y > 0.0 else 0.18
		else:
			target_pitch = -0.08 * move_amount * absf(hop)
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, target_pitch, clampf(delta * 8.0, 0.0, 1.0))
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, hop * 0.05 * move_amount, clampf(delta * 8.0, 0.0, 1.0))

	# Kulaklar: ara sıra seğirme, havada geriye yatma
	twitch_timer -= delta
	if twitch_timer <= 0.0:
		twitch_timer = rng.randf_range(1.6, 4.5)
		twitch_amount = rng.randf_range(0.0, 0.22)
	for i in ear_pivots.size():
		var ear := ear_pivots[i]
		var base_z: float = ear_base_z[i]
		var side := 1.0 if base_z >= 0.0 else -1.0
		ear.rotation.z = base_z + side * twitch_amount * sin(anim_time * 18.0)
		var target_x := -0.55 if airborne else 0.0
		ear.rotation.x = lerpf(ear.rotation.x, target_x, clampf(delta * 6.0, 0.0, 1.0))

	# Bacaklar zıplama ritmiyle
	for i in leg_pivots.size():
		var leg := leg_pivots[i]
		var offset := 0.0 if i < 2 else PI
		leg.rotation.x = sin(hop_phase * 2.0 + offset) * 0.45 * move_amount

	if head_pivot:
		head_pivot.rotation.y = sin(anim_time * 0.8) * 0.14 * (1.0 - move_amount * 0.5)
		head_pivot.rotation.x = -0.05 * move_amount + hop * 0.03

	if tail_pivot:
		tail_pivot.rotation.y = sin(anim_time * 5.5) * 0.25

func _animate_bird(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var move_amount := clampf(planar_speed / 4.0, 0.0, 1.0)

	flap_phase += delta * (5.0 + move_amount * 4.0)
	var flap := sin(flap_phase)
	var lift := 0.2 + flap * 0.75

	if body_pivot:
		body_pivot.position.y = sin(anim_time * 1.6) * 0.02
		body_pivot.rotation.z = flap * 0.05
		body_pivot.rotation.x = -0.05 * move_amount

	for i in wing_pivots.size():
		var wing := wing_pivots[i]
		var side := 1.0 if i == 0 else -1.0
		wing.rotation.z = lift * side
		wing.rotation.x = -0.1 - absf(flap) * 0.08

	if head_pivot:
		head_pivot.rotation.x = -0.08 + flap * 0.04
		head_pivot.rotation.y = sin(anim_time * 0.7) * 0.10

	if tail_pivot:
		tail_pivot.rotation.y = sin(anim_time * 3.0) * 0.15
		tail_pivot.rotation.x = 0.3 + sin(anim_time * 2.2) * 0.08

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO, count_kill: bool = true) -> void:
	if is_meat:
		return
	_alert_nearby(global_position)
	var w := get_parent()
	if count_kill and w and w.has_method("report_event") and animal_type == "rabbit":
		w.report_event("rabbit_kill")
	is_meat = true

	var meat := RigidBody3D.new()
	meat.set_script(load("res://scripts/meat.gd"))
	meat.mass = 0.5

	var meat_mat := StandardMaterial3D.new()
	meat_mat.albedo_color = Color(0.75, 0.18, 0.18)
	meat_mat.albedo_texture = load("res://assets/meat_texture.svg")
	meat_mat.roughness = 0.82
	var mmesh := SphereMesh.new()
	mmesh.radius = 0.22
	mmesh.height = 0.18
	mmesh.material = meat_mat
	var mi := MeshInstance3D.new()
	mi.mesh = mmesh
	meat.add_child(mi)

	var col := CollisionShape3D.new()
	var cshape := SphereShape3D.new()
	cshape.radius = 0.22
	col.shape = cshape
	meat.add_child(col)

	get_parent().add_child(meat)
	# Okla vurulunca et okla aynı yerde düşsün
	if hit_pos != Vector3.ZERO:
		meat.global_position = hit_pos
	else:
		meat.global_position = global_position + Vector3(0.0, 0.2, 0.0)
	meat.add_to_group("pickup_meat")
	queue_free()

func interact_hint() -> String:
	if not is_meat:
		return ""
	return LanguageManager.t("hint.meat")

func interact_with_player(player: CharacterBody3D) -> void:
	if not is_meat:
		return
	if player.has_method("collect_meat"):
		player.collect_meat(1)
	queue_free()
