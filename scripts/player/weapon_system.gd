class_name WeaponSystem
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const GroupCache := preload("res://scripts/group_cache.gd")

var player

func _init(g) -> void:
	player = g
func _weapon_name() -> String:
	if player.weapon_mode == 3:
		return player._tr("item.crossbow")
	return player._tr("item.stone") if player.weapon_mode == 1 else player._tr("item.arrow")

func _sync_weapon_view() -> void:
	if player._bow:
		player._bow.visible = (player.weapon_mode == 2)
	if player._crossbow:
		player._crossbow.visible = (player.weapon_mode == 3)

func _apply_recoil(amount: float) -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	player._recoil_pitch += amount * 0.04
	player._recoil_yaw += rng.randf_range(-amount * 0.02, amount * 0.02)

func _show_hit_marker() -> void:
	if player._crosshair and player._crosshair.has_method("register_hit"):
		player._crosshair.register_hit()

## Hasar alan "etli" düşman hedefi mi? (kan + hit-stop geri bildirimi için)
func _is_combat_flesh(body: Node) -> bool:
	if body == null:
		return false
	if body.is_in_group("animals"):
		if body.get("is_meat") == true or body.get("is_guard_dog") == true:
			return false
		return str(body.get("animal_type")) not in ["cat", "dog", "sheep"]
	if body.is_in_group("mine_spiders"):
		return true
	return body.name.begins_with("Boss") or body.name.ends_with("Boss")

func _show_muzzle_flash() -> void:
	player._muzzle_timer = player.MUZZLE_FLASH_DURATION
	if player._muzzle_flash:
		player._muzzle_flash.color = Color(1.0, 0.9, 0.7, 0.5)
		player._muzzle_flash.visible = true

func _show_damage_number(amount: int, world_pos: Vector3) -> void:
	var hud = player.get_node_or_null("../HUD")
	if hud == null:
		return
	var lbl = Label.new()
	lbl.text = str(amount)
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.modulate = Color(1, 1, 1, 1)
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	# Dünya pozisyonunu ekran koordinatlarına dönüştür
	var cam = player.get_viewport().get_camera_3d()
	if cam:
		var screen_pos = cam.unproject_position(world_pos)
		var vp_size: Vector2 = player.get_viewport().size
		var offset = screen_pos - vp_size * 0.5
		lbl.offset_left = int(offset.x) - 10
		lbl.offset_top = int(offset.y) - 12
		lbl.offset_right = int(offset.x) + 10
		lbl.offset_bottom = int(offset.y) + 12
	hud.add_child(lbl)
	var tw = player.create_tween()
	tw.tween_property(lbl, "offset_top", lbl.offset_top - 40, 0.8)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lbl.queue_free)

func _set_weapon_mode(mode: int) -> void:
	if mode == 3 and not player.has_crossbow:
		return
	if player.weapon_mode == mode:
		return
	player.weapon_mode = mode
	_sync_weapon_view()
	player._is_zoomed = false
	if player._switch_audio:
		player._switch_audio.play()
	player._update_bag_ui()

func _npc_aim_score(n: Node) -> float:
	if not is_instance_valid(n) or not (n is Node3D) or not n.visible:
		return -1.0
	var to = (n as Node3D).global_position + Vector3(0.0, 1.0, 0.0) - player.camera.global_position
	var d = to.length()
	if d > player.interact_distance or d < 0.05:
		return -1.0
	var fwd = -player.camera.global_transform.basis.z
	return fwd.normalized().dot(to / d)

func _pick_aimed_npc() -> Node:
	var best: Node = null
	var best_score = 0.45
	var tree: SceneTree = player.get_tree()
	for g in player.NPC_INTERACT_GROUPS:
		for n in GroupCache.nodes_in_group(tree, g, 0.15):
			var s = _npc_aim_score(n)
			if s > best_score:
				best_score = s
				best = n
	return best

func _shoot(charge: float = 0.0) -> void:
	if player.is_underwater:
		return
	if player.weapon_mode == 2 or player.weapon_mode == 3:
		var is_crossbow = player.weapon_mode == 3
		# Yay ok, arbalet bolt harcar; cephane bitince atis yapilmaz
		if is_crossbow:
			if player.bolt_count <= 0:
				player._show_toast(player._tr("toast.no_bolt"))
				return
			player.bolt_count -= 1
		else:
			if player.arrow_count <= 0:
				return
			player.arrow_count -= 1
		player._update_bag_ui()
		# Yay gerilimi: charge -> 0..1 draw; tam cekis guclu ve duz ucus
		var draw = 0.0
		if not is_crossbow:
			draw = clampf(charge / 1.1, 0.0, 1.0)
		var dmg_mult = (1.5 if is_crossbow else lerpf(0.5, 1.55, draw)) * player.weapon_damage_mult(player.weapon_mode)
		var arrow = RigidBody3D.new()
		arrow.name = "StuckArrow"
		arrow.add_to_group("water_ripple_objects")
		arrow.set_script(load("res://scripts/water_entry_ripple.gd"))
		arrow.mass = 0.3 if is_crossbow else 0.25
		# Arbalet oklari neredeyse duz ucar; yayda tam cekis dart, yarim cekis yuksek egri
		arrow.gravity_scale = 0.06 if is_crossbow else lerpf(0.55, 0.16, draw)
		if is_crossbow:
			arrow.set_meta("is_bolt", true)
		arrow.contact_monitor = true
		arrow.max_contacts_reported = 2
		arrow.add_collision_exception_with(player)
		var stuck = {"v": false}
		arrow.body_entered.connect(func(body: Node) -> void:
			if stuck.v:
				return
			if body == player:
				return
			# hit_by_projectile() icinde queue_free() cagrilabilir; is kontrolunu
			# once yapip sonraya gondermek icin oncece al.
			var hit_body = body
			var is_body_node3d := is_instance_valid(hit_body) and hit_body is Node3D
			if body.has_method("hit_by_projectile"):
				# Cekis hasar carpani: hedef kendi meta'sindan okur
				var flesh := _is_combat_flesh(body)
				if dmg_mult != 1.0:
					body.set_meta("proj_damage_mult", dmg_mult)
				body.hit_by_projectile(arrow.global_position)
				if is_instance_valid(body) and body.has_meta("proj_damage_mult"):
					body.remove_meta("proj_damage_mult")
				_show_hit_marker()
				if flesh:
					# Ok/arbalet isabetinde geri bildirim tam olur ama kamera sarsıntısı düşük kalır.
					player._combat_hit_feedback(arrow.global_position, true, 0.07 if not is_crossbow else 0.1)
			# Ok saplanan nesneye yapışık kalır ve yakından geri alınabilir.
			stuck.v = true
			arrow.set_deferred("contact_monitor", false)
			arrow.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			arrow.freeze = true
			arrow.linear_velocity = Vector3.ZERO
			arrow.angular_velocity = Vector3.ZERO
			arrow.add_to_group("stuck_arrow")
			var gtf = arrow.global_transform
			if is_body_node3d:
				player.call_deferred("_stick_arrow_to_body", arrow, hit_body, gtf)
		)
		var mi = MeshInstance3D.new()
		var amesh = CylinderMesh.new()
		amesh.top_radius = 0.02
		amesh.bottom_radius = 0.025
		amesh.height = 0.7
		var amat = StandardMaterial3D.new()
		# Bolt'lar metalik koyu gorunumlu
		amat.albedo_color = Color(0.32, 0.34, 0.42) if is_crossbow else Color(0.55, 0.35, 0.18)
		if is_crossbow:
			amat.metallic = 0.7
			amat.roughness = 0.35
		amesh.material = amat
		mi.mesh = amesh
		mi.rotation.x = PI / 2.0
		arrow.add_child(mi)

		# Ok kuyruğu: konik siyah kuyruk (geriye doğru işaret eder)
		var tail = MeshInstance3D.new()
		var tmesh = CylinderMesh.new()
		tmesh.top_radius = 0.0
		tmesh.bottom_radius = 0.05
		tmesh.height = 0.18
		tmesh.material = StandardMaterial3D.new()
		tmesh.material.albedo_color = Color(0.25, 0.35, 0.6) if is_crossbow else Color(0.05, 0.05, 0.05)
		tail.mesh = tmesh
		tail.rotation.x = -PI / 2.0
		tail.position = Vector3(0.0, 0.0, -0.45)
		arrow.add_child(tail)

		var arrow_col = CollisionShape3D.new()
		var arrow_shape = SphereShape3D.new()
		arrow_shape.radius = 0.05
		arrow_col.shape = arrow_shape
		arrow.add_child(arrow_col)
		player.get_tree().current_scene.add_child(arrow)
		var arrow_forward = -player.camera.global_transform.basis.z.normalized()
		var arrow_hand_offset = player.camera.global_transform.basis.x * 0.35 - player.camera.global_transform.basis.y * 0.2 + arrow_forward * 0.6
		arrow.global_position = player.camera.global_position + arrow_hand_offset
		var arrow_spawn_pos = arrow.global_position
		var arrow_target_pos = player._get_aim_target(arrow_spawn_pos)
		var arrow_aim_dir = (arrow_target_pos - arrow_spawn_pos).normalized()
		arrow.look_at(arrow_target_pos, Vector3.UP)
		var arrow_power = 62.0 if is_crossbow else lerpf(18.0, 55.0, draw)
		var arrow_lift = 0.0 if is_crossbow else lerpf(0.9, 0.1, draw)
		arrow.linear_velocity = arrow_aim_dir * arrow_power + Vector3(0.0, arrow_lift, 0.0)
		SFX.play_2d(SFX.make_throw_sound())
		# Geri tepme ve muzzle flash (yayda hafif, arbalette belirgin)
		_apply_recoil(1.2 if is_crossbow else 0.35)
		# Nişan işareti atış anında açılır; arbalet zoomunda daha az.
		player._crosshair_kick(4.0 if is_crossbow else 7.0)
		_show_muzzle_flash()
		return

	var stone = RigidBody3D.new()
	stone.add_to_group("water_ripple_objects")
	stone.set_script(load("res://scripts/water_entry_ripple.gd"))
	stone.mass = 0.6
	stone.contact_monitor = true
	stone.max_contacts_reported = 2
	stone.body_entered.connect(func(body: Node) -> void:
		if not is_instance_valid(body):
			return
		if body == player:
			return
		var flesh := _is_combat_flesh(body)
		var stone_dmg_mult: float = float(player.weapon_damage_mult(1))
		if body.has_method("hit_by_stone"):
			if stone_dmg_mult != 1.0:
				body.set_meta("proj_damage_mult", stone_dmg_mult)
			body.hit_by_stone(stone.linear_velocity)
			if is_instance_valid(body) and body.has_meta("proj_damage_mult"):
				body.remove_meta("proj_damage_mult")
			_show_hit_marker()
			if flesh:
				player._combat_hit_feedback(stone.global_position, true, 0.06)
		elif body.has_method("hit_by_projectile"):
			body.hit_by_projectile()
			_show_hit_marker()
			if flesh:
				player._combat_hit_feedback(stone.global_position, true, 0.06)
		# Taş yere çarptığında duman efekti
		SFX.spawn_dust_particles(stone.global_position)
	)

	var stone_rng = RandomNumberGenerator.new()
	stone_rng.randomize()
	stone.add_child(Models.build_stone(stone_rng))

	var stone_col = CollisionShape3D.new()
	var stone_shape = SphereShape3D.new()
	stone_shape.radius = 0.08
	stone_col.shape = stone_shape
	stone.add_child(stone_col)

	player.get_tree().current_scene.add_child(stone)
	# Ok/arbalet oklarında olduğu gibi taş da atıcısına çarpmasın.
	# Aksi halde Jolt, taşı karakterin kapsülüne bastırıp oyuncuyu taşın
	# hızıyla birlikte fırlatıyor (aşağı bakarak atınca taş kapsülün
	# içinde doğduğu için oyuncu çok yükseğe uçuyordu).
	stone.add_collision_exception_with(player)
	var stone_forward = -player.camera.global_transform.basis.z.normalized()
	var stone_hand_offset = player.camera.global_transform.basis.x * 0.35 - player.camera.global_transform.basis.y * 0.25 + stone_forward * 0.5
	stone.global_position = player.camera.global_position + stone_hand_offset
	var stone_spawn_pos = stone.global_position
	var stone_target_pos = player._get_aim_target(stone_spawn_pos)
	var stone_aim_dir = (stone_target_pos - stone_spawn_pos).normalized()
	var stone_power = (14.0 + charge * 10.0) * player.stone_power_mult
	stone.linear_velocity = stone_aim_dir * stone_power + Vector3(0.0, 3.2, 0.0)
	SFX.play_2d(SFX.make_throw_sound())
	# Taş atışında kamera neredeyse hiç sarsılmasın
	_apply_recoil(0.4)
	player._crosshair_kick(5.0)
	_show_muzzle_flash()
	player.get_tree().create_timer(6.0).timeout.connect(stone.queue_free)

func _pickup_stuck_arrows(delta: float) -> void:
	player._arrow_pickup_cooldown = maxf(0.0, player._arrow_pickup_cooldown - delta)
	if player._arrow_pickup_cooldown > 0.0:
		return
	for a in GroupCache.nodes_in_group(player.get_tree(), "stuck_arrow", 0.15):
		if not is_instance_valid(a) or not (a is Node3D):
			continue
		var an = a as Node3D
		if player.global_position.distance_to(an.global_position) > player.pickup_radius:
			continue
		var is_bolt = an.has_meta("is_bolt")
		var var_name = "bolt_count" if is_bolt else "arrow_count"
		if not player._has_bag_room(var_name, 1):
			continue
		if is_bolt:
			player.collect_bolt_reward(1)
		else:
			player.collect_arrow_reward(1)
		player._arrow_pickup_cooldown = 0.2
		an.queue_free()
		return

func _stick_arrow_to_body(arrow: RigidBody3D, hit_body: Node3D, gtf: Transform3D) -> void:
	if not is_instance_valid(arrow) or arrow.is_queued_for_deletion() or not is_instance_valid(hit_body):
		return
	if hit_body.is_in_group("animals") and hit_body.is_queued_for_deletion():
		arrow.drop_from_body(arrow.get_parent())
		return
	if arrow.get_parent():
		arrow.get_parent().remove_child(arrow)
	hit_body.add_child(arrow)
	arrow.global_transform = gtf
	arrow.set_meta("stuck_collision_layer", arrow.collision_layer)
	arrow.set_meta("stuck_collision_mask", arrow.collision_mask)
	arrow.collision_layer = 0
	arrow.collision_mask = 0

func virtual_fire_down() -> void:
	if player._holding_throwable() or player.cooldown_timer <= 0.0:
		player.is_charging = true
		player.charge_time = 0.0

func virtual_fire_up() -> void:
	if player.is_charging:
		player.is_charging = false
		if player._holding_throwable():
			player._throw_grabbed(player.charge_time)
		else:
			_shoot(player.charge_time)
			player.cooldown_timer = player.throw_cooldown

func _virtual_secondary(down: bool) -> void:
	# Arbalet: sağ tuş basılı tutulduğu sürece zoom, bırakınca FOV geri döner.
	# Zoom modu nesne tutmaz; ama önceki moddan taşınan nesne varsa bırak.
	if player.weapon_mode == 3:
		player._is_zoomed = down
		if not down and (player._grabbed or player._grabbed_drone):
			player._release_grab()
		return
	# Yay: sağ tuş nesne tutma yapmaz; ama yay moduna geçmeden önce
	# tutuluyorsa bırakma yine de çalışsın.
	if player.weapon_mode == 2:
		if not down and (player._grabbed or player._grabbed_drone):
			player._release_grab()
		return
	# Diğer modlarda: sağ tuş basılı tutulduğu sürece nesne/dron tutulur,
	# tuş bırakıldığında bırakılır (hold-to-hold).
	if down:
		if not player.is_charging and not player._grabbed and not player._grabbed_drone:
			player._try_grab()
	else:
		player._is_zoomed = false
		if player._grabbed or player._grabbed_drone:
			player._release_grab()
