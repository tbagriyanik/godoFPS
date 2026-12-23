class_name PlayerMovement
extends RefCounted

## Oyuncu hareket fizikleri: çömelme, zıpla, sprint, stamina, düşme hasarı,
## harita dışı kurtarma, baş sallanması, geri tepme, FOV, ayak izleri.

const GroupCache := preload("res://scripts/group_cache.gd")

var player: Player

# --- Hareket sabitleri ---
const STAND_CAPSULE_HEIGHT := 1.8
const CROUCH_CAPSULE_HEIGHT := 1.05
const STAND_HEAD_Y := 1.6
const CROUCH_HEAD_Y := 0.9
const CROUCH_SPEED_MULT := 0.55
const FALL_SAFE_HEIGHT := 4.5
const FALL_DAMAGE_PER_M := 8.0
const HEAD_BOB_WALK_SPEED := 8.0
const HEAD_BOB_SPRINT_SPEED := 14.0
const HEAD_BOB_WALK_AMOUNT := 0.015
const HEAD_BOB_SPRINT_AMOUNT := 0.03
const RECOIL_DECAY_SPEED := 6.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const LAND_DIP_DECAY := 8.0
const STAMINA_SPRINT_RESUME := 30.0

# --- Durum ---
var _crouch_amount = 0.0
var _falling := false
var _fall_peak_y := 0.0
var _offmap_check_timer := 0.0
var _head_bob_timer = 0.0
var _head_bob_amount = 0.0
var _recoil_pitch = 0.0
var _recoil_yaw = 0.0
var _pickaxe_swing = 0.0
var _was_feet_wet = false
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _jump_held_prev := false
var _landing_dip := 0.0
var _was_on_floor := true
var _shake_rng: RandomNumberGenerator
var _stamina_exhausted := false
## Zemin yüzeyi tespiti (ışın + konum kontrolleri) 10 Hz'de bir yenilenir.
var _surface_timer := 0.0

func _init(p: CharacterBody3D) -> void:
	player = p
	_shake_rng = RandomNumberGenerator.new()
	_shake_rng.randomize()

## Çömelme, kapsül boyu, kafa yüksekliği.
func _update_crouch(delta: float, on_ladder: bool) -> void:
	var pressed := InputBindings.is_pressed("crouch")
	if pressed and player.is_on_floor() and not on_ladder:
		_crouch_amount = minf(1.0, _crouch_amount + delta * 8.0)
	elif _crouch_amount > 0.0 and _can_stand():
		_crouch_amount = maxf(0.0, _crouch_amount - delta * 8.0)
	if player._collision_shape and player._collision_shape.shape is CapsuleShape3D:
		var cap := player._collision_shape.shape as CapsuleShape3D
		cap.height = lerpf(STAND_CAPSULE_HEIGHT, CROUCH_CAPSULE_HEIGHT, _crouch_amount)
		player._collision_shape.position.y = cap.height * 0.5
	if player.head:
		player.head.position.y = lerpf(STAND_HEAD_Y, CROUCH_HEAD_Y, _crouch_amount)

## Üstte yeterli yer var mı?
func _can_stand() -> bool:
	if player == null or player.get_world_3d() == null:
		return true
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return true
	var from = player.global_position + Vector3(0.0, CROUCH_CAPSULE_HEIGHT, 0.0)
	var to = player.global_position + Vector3(0.0, STAND_CAPSULE_HEIGHT + 0.2, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 0xFFFFFFFF
	q.exclude = [player.get_rid()]
	return space.intersect_ray(q).is_empty()

## Aşağıda yürünebilir zemin var mı?
func _has_ground_below() -> bool:
	if player == null or player.get_world_3d() == null:
		return true
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return true
	var from = player.global_position + Vector3(0.0, 0.2, 0.0)
	var to = player.global_position + Vector3(0.0, -60.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 0xFFFFFFFF
	q.exclude = [player.get_rid()]
	return not space.intersect_ray(q).is_empty()

## Harita dışına düşüldüyse kurtar.
func _check_off_map() -> void:
	if player.global_position.y < -450.0 or not _has_ground_below():
		_rescue_from_off_map()

func _rescue_from_off_map() -> void:
	var world := player.get_parent()
	var target := Vector3.INF
	if world and world.has_method("nearest_rescue_point"):
		target = world.nearest_rescue_point(player.global_position)
	if not target.is_finite():
		target = Vector3(0.0, 1.0, 0.0)
	player.velocity = Vector3.ZERO
	_falling = false
	_fall_peak_y = 0.0
	if world and world.has_method("_teleport_player"):
		world._teleport_player(target)
	else:
		player.global_position = target
	player._show_toast(player._tr("notice.rescued"))

## Merdiven üstünde mi?
func _is_on_ladder() -> bool:
	for n in GroupCache.nodes_in_group(player.get_tree(), "ladder", 0.5):
		if n is Area3D and n.overlaps_body(player):
			return true
	return false

## Fizik hareket döngüsü. Player._physics_process'tan çağrılır.
func _physics_process(delta: float) -> void:
	if player.in_drone:
		player._update_underwater_fx(delta)
		return

	var on_ladder := _is_on_ladder()
	# Zıplama tamponu ve coyote time: tuş zamanlaması affedilir.
	var jump_held := InputBindings.is_pressed("jump") or player.touch_jump
	if player.is_on_floor():
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	if jump_held:
		_jump_buffer_timer = JUMP_BUFFER_TIME
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if on_ladder:
		player.velocity.y = 0.0
		if InputBindings.move_pressed("move_forward") or InputBindings.is_pressed("jump"):
			player.velocity.y = 3.2
		elif InputBindings.move_pressed("move_back"):
			player.velocity.y = -2.8
	elif not player.is_on_floor():
		player.velocity.y -= player.gravity * delta

	_update_crouch(delta, on_ladder)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not on_ladder and _crouch_amount < 0.5:
		player.velocity.y = player.jump_velocity * (0.5 if player.is_underwater else 1.0)
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
	# Kısa basış = alçak zıplama: tuş bırakılınca yükselme kesilir.
	if not jump_held and _jump_held_prev and player.velocity.y > 0.0 and not on_ladder:
		player.velocity.y *= 0.5
	_jump_held_prev = jump_held

	var input_dir := Vector2.ZERO
	if InputBindings.move_pressed("move_forward"):
		input_dir.y -= 1.0
	if InputBindings.move_pressed("move_back"):
		input_dir.y += 1.0
	if InputBindings.move_pressed("move_left"):
		input_dir.x -= 1.0
	if InputBindings.move_pressed("move_right"):
		input_dir.x += 1.0
	input_dir += Vector2(player.touch_move.x, -player.touch_move.y)
	# Gamepad sol analog: x=sağ, y=aşağı (SDL); yukarı itme y=-1 → ileri
	input_dir += player.gp_move
	input_dir = input_dir.limit_length(1.0)

	var direction = (player.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var is_crouching := bool(_crouch_amount > 0.5)
	var wants_sprint = (InputBindings.is_pressed("sprint") or player.touch_move.length() > 0.85 or player.gp_move.length() > 0.92) and not on_ladder and not is_crouching
	# Stamina bitince sprint tamamen kesilir; Shift basılı kalsa bile normal
	# hızda yürünür. Tekrar sprint için stamina eşiğe kadar dolmalı — aksi
	# halde hız sprint/yürüyüş arasında sürekli titrer.
	if _stamina_exhausted:
		if player.stamina >= STAMINA_SPRINT_RESUME:
			_stamina_exhausted = false
		wants_sprint = false
	elif wants_sprint and player.stamina <= 1.0:
		wants_sprint = false
		_stamina_exhausted = true
	var is_sprinting = wants_sprint and direction != Vector3.ZERO
	# Zırh ağırlığı ve durum etkileri (soğuk) hızı çarpar; görev/ev bonusu
	# move_speed_mult içinde ayrı kalır.
	var base_mult: float = player.move_speed_mult * player.armor_speed_mult * player.status_speed_mult
	var current_speed = player.speed * base_mult
	if is_crouching:
		current_speed *= CROUCH_SPEED_MULT
	if is_sprinting:
		current_speed = player.speed * 1.8 * base_mult
	if player.is_underwater:
		current_speed *= 0.5
	# Son %10 açlık/susuzlukta yürüş yavaşlar
	if player.hunger <= 10.0 or player.thirst <= 10.0:
		current_speed *= 0.7

	if direction != Vector3.ZERO:
		var target_velocity = direction * current_speed
		player.velocity.x = move_toward(player.velocity.x, target_velocity.x, player.acceleration * delta)
		player.velocity.z = move_toward(player.velocity.z, target_velocity.z, player.acceleration * delta)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, player.deceleration * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, player.deceleration * delta)

	var fall_speed := -player.velocity.y
	player.move_and_slide()
	_push_city_obstacles(direction, current_speed)

	# İniş yumuşatma: yere temas anında kamera kısa süre aşağı iner.
	var now_on_floor := player.is_on_floor()
	if now_on_floor and not _was_on_floor and not on_ladder:
		_landing_dip = clampf(fall_speed * 0.006, 0.0, 0.08)
	_was_on_floor = now_on_floor
	_landing_dip = lerpf(_landing_dip, 0.0, clampf(delta * LAND_DIP_DECAY, 0.0, 1.0))

	# Düşme hasarı
	if player.is_on_floor():
		if _falling:
			_falling = false
			var drop = _fall_peak_y - player.global_position.y
			if drop > FALL_SAFE_HEIGHT:
				var dmg = (drop - FALL_SAFE_HEIGHT) * FALL_DAMAGE_PER_M
				player.take_damage(dmg)
				player._show_toast(player._tr("notice.fall_damage") % int(round(dmg)))
	else:
		if _falling:
			_fall_peak_y = maxf(_fall_peak_y, player.global_position.y)
		else:
			_falling = true
			_fall_peak_y = player.global_position.y

	# Harita dışı
	if not player.is_on_floor():
		_offmap_check_timer += delta
		if _offmap_check_timer >= 0.2:
			_offmap_check_timer = 0.0
			_check_off_map()
	else:
		_offmap_check_timer = 0.0

	# Stamina
	if is_sprinting:
		player.stamina = maxf(0.0, player.stamina - 22.0 * delta)
	else:
		player.stamina = minf(player.max_stamina, player.stamina + 12.0 * delta)
	if player.stamina_bar:
		player.stamina_bar.value = player.stamina

	# Açlık / susuzluk
	var drain_mult := 1.6 if is_sprinting else 1.0
	player.hunger = maxf(0.0, player.hunger - 0.18 * drain_mult * delta)
	player.thirst = maxf(0.0, player.thirst - 0.32 * drain_mult * delta)
	player._survival_warn_cd = maxf(0.0, player._survival_warn_cd - delta)

	# Kaz sallanması
	if _pickaxe_swing > 0.0:
		_pickaxe_swing = maxf(0.0, _pickaxe_swing - delta)
		if player._mine_pickaxe:
			var t := sin((_pickaxe_swing / 0.25) * PI)
			player._mine_pickaxe.rotation_degrees.x = -t * 55.0
	elif player._mine_pickaxe:
		player._mine_pickaxe.rotation_degrees.x = 0.0

	# Açlık/susuzluk sıfırında hasar
	if player.hunger <= 0.0:
		player.take_damage(1.2 * delta)
		if player._survival_warn_cd <= 0.0:
			player._show_toast(player._tr("player.hunger_warning"))
			player._survival_warn_cd = 5.0
	if player.thirst <= 0.0:
		player.take_damage(3.0 * delta)
		if player._survival_warn_cd <= 0.0:
			player._show_toast(player._tr("player.thirst_warning"))
			player._survival_warn_cd = 5.0

	# Son %10'da uyarı (hasardan önce, daha erken)
	if (player.hunger <= 10.0 or player.thirst <= 10.0) and player._survival_warn_cd <= 0.0:
		if player.hunger <= 10.0:
			player._show_toast(player._tr("player.hunger_low"))
		elif player.thirst <= 10.0:
			player._show_toast(player._tr("player.thirst_low"))
		player._survival_warn_cd = 5.0

	# Su altı
	var world := player.get_parent()
	player.is_underwater = false
	if world and world.has_method("_is_in_lake"):
		var in_lake = world._is_in_lake(player.global_position.x, player.global_position.z)
		var water_surface_y := -0.35
		var head_y = player.camera.global_position.y
		if in_lake and head_y < water_surface_y:
			player.is_underwater = true
			player.take_damage(delta * 12.0)
			if player._survival_warn_cd <= 0.0:
				player._show_toast(player._tr("player.underwater_warning"))
				player._survival_warn_cd = 5.0
	if world and world.has_method("_is_in_water"):
		var in_water = world._is_in_water(player.global_position.x, player.global_position.z)
		if in_water:
			player.thirst = minf(100.0, player.thirst + 30.0 * delta)
		# Su seviyesi -0.35; _get_height arazi yüksekliği olduğundan derinlik
		# araziye göre değil su yüzeyine göre hesaplanmalı.
		var water_depth := -0.35 - player.global_position.y
		player._feet_wet = in_water and water_depth > -0.3
		if in_water and water_depth > 0.0 and water_depth <= player.water_damage_depth and not player.is_underwater:
			if player._step_dist >= 2.4 and player._water_splash_audio:
				player._water_splash_audio.stream = SFX.make_water_splash()
				player._water_splash_audio.play()
	if _was_feet_wet and not player._feet_wet:
		player._wet_feet_timer = 30.0
		player._last_footprint_pos = player.global_position
	_was_feet_wet = player._feet_wet

	# Islak ayak izleri
	var hspeed: float
	hspeed = Vector2(player.velocity.x, player.velocity.z).length()
	if player._wet_feet_timer > 0.0:
		player._wet_feet_timer = maxf(0.0, player._wet_feet_timer - delta)
		player._footprint_timer -= delta
		if player.is_on_floor() and hspeed > 0.6 and not player.is_underwater and not player._feet_wet and player._footprint_timer <= 0.0:
			player._footprint_timer = 0.45
			player._spawn_wet_footprint(player.global_position)
	elif player._footprint_timer > 0.0:
		player._footprint_timer -= delta
	# Yol izinde toz
	if player._current_surface == player.SURFACE_STONE and player.is_on_floor() and hspeed > 1.0 and not player.is_underwater and player._footprint_timer <= 0.0:
		player._footprint_timer = 0.4
		player._spawn_dust_puff(player.global_position)
	if player._current_surface == player.SURFACE_SAND and player.is_on_floor() and hspeed > 0.6 and not player.is_underwater and not player._feet_wet and player._footprint_timer <= 0.0:
		player._footprint_timer = 0.5
		player._spawn_wet_footprint(player.global_position, Color(0.36, 0.27, 0.15, 0.7), 6.0)

	# Baş sallanması
	hspeed = Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor() and hspeed > 1.0:
		var bob_speed := HEAD_BOB_WALK_SPEED
		var bob_amount := HEAD_BOB_WALK_AMOUNT
		if is_sprinting:
			bob_speed = HEAD_BOB_SPRINT_SPEED
			bob_amount = HEAD_BOB_SPRINT_AMOUNT
		if player.camera:
			var target_fov = player._base_fov + (8.0 if wants_sprint else 0.0)
			if player._is_zoomed:
				target_fov = 45.0
			if absf(player.camera.fov - target_fov) > 0.1:
				player.camera.fov = lerpf(player.camera.fov, target_fov, clampf(delta * 10.0, 0.0, 1.0))
		_head_bob_timer += delta * bob_speed
		_head_bob_amount = lerpf(_head_bob_amount, bob_amount, delta * 5.0)
		var bob_x := float(sin(_head_bob_timer * 2.0) * _head_bob_amount * 0.5)
		var bob_y := float(absf(sin(_head_bob_timer)) * _head_bob_amount) - _landing_dip
		player.camera.position = Vector3(bob_x, bob_y, 0.0)
	else:
		if player.camera and not player._is_zoomed:
			if absf(player.camera.fov - player._base_fov) > 0.1:
				player.camera.fov = lerpf(player.camera.fov, player._base_fov, clampf(delta * 10.0, 0.0, 1.0))
		if player.camera:
			player.camera.position = player.camera.position.lerp(Vector3(0.0, -_landing_dip, 0.0), delta * 8.0)
		_head_bob_timer = 0.0
		_head_bob_amount = 0.0

	# Geri tepme ve hasar sallanması azalması
	if _recoil_pitch != 0.0 or _recoil_yaw != 0.0 or player._damage_shake > 0.0 or player._hit_shake > 0.0:
		_recoil_pitch = lerpf(_recoil_pitch, 0.0, delta * RECOIL_DECAY_SPEED)
		_recoil_yaw = lerpf(_recoil_yaw, 0.0, delta * RECOIL_DECAY_SPEED)
		player._damage_shake = maxf(0.0, player._damage_shake - delta * 6.0)
		player._hit_shake = maxf(0.0, player._hit_shake - delta * 9.0)
		if absf(_recoil_pitch) < 0.001:
			_recoil_pitch = 0.0
		if absf(_recoil_yaw) < 0.001:
			_recoil_yaw = 0.0
		if player.camera:
			var shake_mag := 0.0
			if GameSettings.camera_shake:
				shake_mag = (player._damage_shake + player._hit_shake * 0.8) * (GameSettings.shake_intensity / 100.0)
			var shake_x := _shake_rng.randf_range(-1.0, 1.0) * shake_mag * 0.6
			var shake_y := _shake_rng.randf_range(-1.0, 1.0) * shake_mag * 0.6
			player.camera.rotation.x = _recoil_pitch + shake_x
			player.camera.rotation.y = _recoil_yaw + shake_y

	player._pickup_stuck_arrows(delta)

	# Bulunulan yüzey (çim, taş, ahşap, metal, su, kar, beton): 10 Hz'de
	# güncellenir. Eskiden yalnızca her 2.4 m'de bir yenilenirdi; bu yüzden
	# toz/ayak izi efektleri yanlış zeminde tetikleniyordu.
	if player.is_on_floor():
		_surface_timer -= delta
		if _surface_timer <= 0.0:
			_surface_timer = 0.1
			player._current_surface = player._detect_surface()
		if hspeed > 1.0:
			player._step_dist += hspeed * delta
			if player._step_dist >= 2.4:
				player._step_dist = 0.0
				player._play_footstep_for_surface(player._current_surface)
	else:
		player._step_dist = 0.0
		_surface_timer = 0.0

func _push_city_obstacles(push_direction: Vector3, push_speed: float) -> void:
	var direction := push_direction
	direction.y = 0.0
	if direction.length_squared() < 0.01 or push_speed < 0.5:
		return
	direction = direction.normalized()

	for collision_index in player.get_slide_collision_count():
		var collider := player.get_slide_collision(collision_index).get_collider() as Node
		while collider != null and collider != player:
			if collider.is_in_group("city_vehicles"):
				if collider.has_method("push_from_player"):
					collider.call("push_from_player", direction, push_speed)
				break
			collider = collider.get_parent()

	# AnimatableBody çarpışması slide listesine yansımadığında da oyuncu
	# araca değer değmez itebilsin diye yakınlık yedeği.
	for vehicle in GroupCache.nodes_in_group(player.get_tree(), "city_vehicles", 0.2):
		if not is_instance_valid(vehicle) or not vehicle.has_method("push_from_player"):
			continue
		var v_offset: Vector3 = vehicle.global_position - player.global_position
		v_offset.y = 0.0
		var v_distance := v_offset.length()
		if v_distance > 1.5 or v_distance < 0.01:
			continue
		if direction.dot(v_offset / v_distance) < 0.35:
			continue
		vehicle.call("push_from_player", direction, push_speed)

	for walker in GroupCache.nodes_in_group(player.get_tree(), "city_walkers", 0.2):
		if walker == player or not is_instance_valid(walker) or not walker.has_method("push_from_player"):
			continue
		var offset: Vector3 = walker.global_position - player.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > 1.5 or distance < 0.01:
			continue
		if direction.dot(offset / distance) < 0.35:
			continue
		walker.call("push_from_player", direction, push_speed)
