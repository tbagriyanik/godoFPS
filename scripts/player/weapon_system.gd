class_name WeaponSystem
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const GroupCache := preload("res://scripts/group_cache.gd")

# --- Yakın dövüş (kılıç) ---
## Ağır saldırı için gereken basılı tutma süresi (sn).
const MELEE_HEAVY_CHARGE := 0.45
## Hasar birimleri mevcut silah ekonomisiyle aynıdır (1 birim ≈ eski 1 ok hasarı):
## taş 2, tam çekilmiş ok ~1.55, kazma 1.
const MELEE_LIGHT_DAMAGE := 2.2
const MELEE_HEAVY_DAMAGE := 4.5
## Hafif = kesme (SLASH), ağır = ezme (BLUNT): zırhlı kabukları kıran darbedir.
const MELEE_RANGE := 3.0
const MELEE_ARC_DOT := 0.32
const MELEE_COOLDOWN_LIGHT := 0.45
const MELEE_COOLDOWN_HEAVY := 0.9
const MELEE_KNOCKBACK_LIGHT := 1.5
const MELEE_KNOCKBACK_HEAVY := 3.5
const MELEE_MAX_TARGETS := 4

# --- Ok türleri ---
## Sıra Combat.DamageType ile uyumludur: 0 normal, 1 ateş, 2 zehir, 3 patlayıcı.
const AMMO_VARS: Array[String] = ["arrow_count", "fire_arrow_count", "poison_arrow_count", "explosive_arrow_count"]
const AMMO_DAMAGE_TYPES: Array[int] = [
	Combat.DamageType.PIERCE,
	Combat.DamageType.FIRE,
	Combat.DamageType.POISON,
	Combat.DamageType.EXPLOSIVE,
]
const AMMO_NAME_KEYS: Array[String] = ["ammo.plain", "ammo.fire", "ammo.poison", "ammo.explosive"]
const AMMO_COLORS: Array[Color] = [
	Color(1.00, 1.00, 1.00),
	Color(1.00, 0.55, 0.15),
	Color(0.55, 0.95, 0.35),
	Color(1.00, 0.38, 0.20),
]
## Patlayıcı ok: çarpma anında çevreye yayılan hasar ve etki yarıçapı.
const EXPLOSIVE_ARROW_DAMAGE := 6.0
const EXPLOSIVE_ARROW_RADIUS := 4.5

var player

func _init(g) -> void:
	player = g
func _weapon_name() -> String:
	if player.weapon_mode == 4:
		return player._tr("item.sword")
	if player.weapon_mode == 3:
		return player._tr("item.crossbow")
	return player._tr("item.stone") if player.weapon_mode == 1 else player._tr("item.arrow")

func _sync_weapon_view() -> void:
	if player._bow:
		player._bow.visible = (player.weapon_mode == 2)
	if player._crossbow:
		player._crossbow.visible = (player.weapon_mode == 3)
	if player._sword:
		# Kılıç yalnızca yakın dövüş modu seçiliyken görünür.
		player._sword.visible = (player.weapon_mode == 4) and not player.in_mine_mode \
			and not player.in_drone
	if player._pickaxe:
		# Sadece mında kazma göster
		player._pickaxe.visible = player.in_mine_mode and player.weapon_mode == 1 \
			and not player.in_drone

func _apply_recoil(amount: float) -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	player._recoil_pitch += amount * 0.04
	player._recoil_yaw += rng.randf_range(-amount * 0.02, amount * 0.02)

## Silah sallanması (sway): bakisa ters yonde hafif gecikme + nefes/yurume
## dalgasi. Silah degistirme animasyonu surerken uygulanmaz.
var _sway_offset := Vector2.ZERO
var _switch_tween: Tween = null

func _update_weapon_sway(delta: float) -> void:
	if _switch_tween != null and _switch_tween.is_valid() and _switch_tween.is_running():
		return
	var node := _visible_weapon_node()
	if node == null:
		return
	var rest := _weapon_rest(node)
	var look: Vector2 = player._look_vel_sm
	var gain := 0.0010
	if player._is_zoomed:
		gain *= 0.25
	var target := Vector2(
		clampf(-look.x * gain, -0.05, 0.05),
		clampf(look.y * gain, -0.04, 0.04)
	)
	_sway_offset = _sway_offset.lerp(target, clampf(delta * 9.0, 0.0, 1.0))
	# Nefes dalgasi ve yurume adimi: silah hafifce canli gorunsun.
	var breathe := sin(Time.get_ticks_msec() * 0.0016) * 0.004
	var step := absf(sin(player._head_bob_timer)) * 0.010
	var pos: Vector3 = (rest["pos"] as Vector3) + Vector3(_sway_offset.x, _sway_offset.y + breathe + step, 0.0)
	var rot: Vector3 = (rest["rot"] as Vector3) + Vector3(_sway_offset.y * 180.0, _sway_offset.x * 260.0, _sway_offset.x * 90.0)
	var k := clampf(delta * 12.0, 0.0, 1.0)
	node.position = node.position.lerp(pos, k)
	node.rotation_degrees = node.rotation_degrees.lerp(rot, k)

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
	# Yeni düşman türleri: gece yaratığı ve görevliler.
	for g in ["night_creatures", "cave_npc", "girl_npc", "gul_npc", "merchant", "boran_npc"]:
		if body.is_in_group(g):
			return true
	return body.name.begins_with("Boss") or body.name.ends_with("Boss")

func _show_muzzle_flash() -> void:
	player._muzzle_timer = player.MUZZLE_FLASH_DURATION
	if player._muzzle_flash:
		player._muzzle_flash.color = Color(1.0, 0.9, 0.7, 0.5)
		player._muzzle_flash.visible = true

func _show_damage_number(amount: int, world_pos: Vector3) -> void:
	# Hasar sayısı, tüm uçan yazılarla aynı yolu kullanır (bkz. Player._show_floating_text).
	player._show_floating_text(str(amount), world_pos, Color(1.0, 0.35, 0.32), 24, 40.0)

## Silah görünüm düğümlerinin dinlenme transformları (değiştirme animasyonu için).
func _weapon_rest(node: Node3D) -> Dictionary:
	match node:
		player._bow: return {"pos": Vector3(0.34, -0.30, -0.58), "rot": Vector3(-8.0, -18.0, 6.0)}
		player._crossbow: return {"pos": Vector3(0.36, -0.32, -0.6), "rot": Vector3(-5.0, -15.0, 4.0)}
		player._sword: return {"pos": Vector3(0.40, -0.34, -0.62), "rot": Vector3(-14.0, -26.0, 22.0)}
	return {"pos": node.position, "rot": node.rotation_degrees}

## Değişim öncesi görünür silah düğümünü döndürür.
func _visible_weapon_node() -> Node3D:
	for n in [player._bow, player._crossbow, player._sword]:
		if n != null and is_instance_valid(n) and n.visible:
			return n
	return null

## Silah değiştirme animasyonu: yenisi alttan yukarı kalkar, eskisi aşağı süzülür.
func _animate_weapon_switch(old_node: Node3D, new_node: Node3D) -> void:
	if old_node != null and is_instance_valid(old_node) and old_node != new_node:
		var rest := _weapon_rest(old_node)
		var out_tw: Tween = old_node.create_tween()
		out_tw.tween_property(old_node, "position", (rest["pos"] as Vector3) + Vector3(0.0, -0.5, 0.25), 0.12)
		out_tw.parallel().tween_property(old_node, "rotation_degrees", (rest["rot"] as Vector3) + Vector3(45.0, 0.0, -25.0), 0.12)
		out_tw.tween_callback(func() -> void:
			if is_instance_valid(old_node):
				old_node.visible = false
				old_node.position = rest["pos"]
				old_node.rotation_degrees = rest["rot"]
		)
	if new_node != null and is_instance_valid(new_node):
		var rest2 := _weapon_rest(new_node)
		new_node.position = (rest2["pos"] as Vector3) + Vector3(0.0, -0.45, 0.2)
		new_node.rotation_degrees = (rest2["rot"] as Vector3) + Vector3(35.0, 0.0, -20.0)
		var in_tw: Tween = new_node.create_tween()
		in_tw.tween_property(new_node, "position", rest2["pos"], 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		in_tw.parallel().tween_property(new_node, "rotation_degrees", rest2["rot"], 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_switch_tween = in_tw

func _set_weapon_mode(mode: int) -> void:
	if mode == 3 and not player.has_crossbow:
		return
	if mode == 4 and not player.has_sword:
		return
	if player.weapon_mode == mode:
		return
	var old_node := _visible_weapon_node()
	player.weapon_mode = mode
	_sync_weapon_view()
	_animate_weapon_switch(old_node, _visible_weapon_node())
	player._is_zoomed = false
	if player._switch_audio:
		player._switch_audio.play()
	player._update_bag_ui()

## Küçük hayvanlar (köpek/kedi) için nişangâh merkezine daha yakın bir açı gerekir.
const ANIMAL_AIM_DOT := 0.78

func _npc_aim_score(n: Node) -> float:
	if not is_instance_valid(n) or not (n is Node3D) or not n.visible:
		return -1.0
	var is_animal := n.is_in_group("animals")
	# Etkileşim ipucu boşsa hayvan etkileşilebilir değildir (ör. sıradan tavşan).
	if is_animal and (not n.has_method("interact_hint") or str(n.interact_hint()) == ""):
		return -1.0
	var center_y := 0.4 if is_animal else 1.0
	var to = (n as Node3D).global_position + Vector3(0.0, center_y, 0.0) - player.camera.global_position
	var d = to.length()
	if d > player.interact_distance or d < 0.05:
		return -1.0
	var fwd = -player.camera.global_transform.basis.z
	var dot: float = fwd.normalized().dot(to / d)
	if is_animal and dot < ANIMAL_AIM_DOT:
		return -1.0
	return dot

func _pick_aimed_animal() -> Node:
	var best: Node = null
	var best_score := ANIMAL_AIM_DOT
	for n in GroupCache.nodes_in_group(player.get_tree(), "animals", 0.15):
		var s := _npc_aim_score(n)
		if s > best_score:
			best_score = s
			best = n
	return best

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
		# Seçili ok türü: 0 normal, 1 ateşli, 2 zehirli, 3 patlayıcı.
		var ammo_kind := 0
		if is_crossbow:
			if player.bolt_count <= 0:
				player._show_toast(player._tr("toast.no_bolt"))
				return
			player.bolt_count -= 1
		else:
			ammo_kind = clampi(player.ammo_type, 0, AMMO_VARS.size() - 1)
			if ammo_kind != 0 and int(player.get(AMMO_VARS[ammo_kind])) <= 0:
				player.ammo_type = 0
				ammo_kind = 0
				player._show_toast(player._tr("ammo.fallback"))
			if int(player.get(AMMO_VARS[ammo_kind])) <= 0:
				return
			player.set(AMMO_VARS[ammo_kind], int(player.get(AMMO_VARS[ammo_kind])) - 1)
		var damage_kind: int = AMMO_DAMAGE_TYPES[0] if is_crossbow else AMMO_DAMAGE_TYPES[ammo_kind]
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
			# Ok veya taş düşüş noktasında yakındaki hayvanları da kaçırır (alan etkisi).
			for a in GroupCache.nodes_in_group(player.get_tree(), "animals", 0.2):
				if is_instance_valid(a) and a is Node3D and a != body \
						and (a as Node3D).global_position.distance_to(arrow.global_position) < 4.0 \
						and a.has_method("flee_from"):
					a.flee_from(arrow.global_position)
			for p in GroupCache.nodes_in_group(player.get_tree(), "city_pedestrians", 0.2):
				if is_instance_valid(p) and p is Node3D \
						and (p as Node3D).global_position.distance_to(arrow.global_position) < 4.0 \
						and p.has_method("anger_at_player"):
					p.anger_at_player()
			# hit_by_projectile() icinde queue_free() cagrilabilir; is kontrolunu
			# once yapip sonraya gondermek icin oncece al.
			var hit_body = body
			var is_body_node3d := is_instance_valid(hit_body) and hit_body is Node3D
			var can_hit: bool = body.has_method("hit_by_projectile") \
				or body.has_method("take_typed_damage") or body.has_method("hit_by_melee")
			if can_hit:
				var flesh := _is_combat_flesh(body)
				# Hasar türü oka göre; zayıflık çarpanı Combat tarafından uygulanır.
				Combat.deliver(body, dmg_mult, damage_kind, arrow.global_position, player, true, dmg_mult)
				if is_instance_valid(body):
					_apply_ammo_effect(body, damage_kind, arrow.global_position)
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
		else:
			# Özel ok türlerinde gövde türün rengine boyanır.
			amat.albedo_color = amat.albedo_color.lerp(AMMO_COLORS[ammo_kind], 0.45) if ammo_kind > 0 else amat.albedo_color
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
		# Ses ve görünüm ok türüne göre değişir (ateş hışırtısı, zehir tıslaması).
		_decorate_arrow(arrow, damage_kind, is_crossbow)
		if damage_kind == Combat.DamageType.FIRE:
			SFX.play_2d(SFX.make_fire_whoosh())
		elif damage_kind == Combat.DamageType.POISON:
			SFX.play_2d(SFX.make_poison_hiss())
		else:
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
	# Araç gövdeleri (city_traffic VehicleCollider, katman 8) taşa çarpsın, içinden geçmesin.
	stone.collision_mask |= 8
	stone.body_entered.connect(_on_stone_body_entered.bind(stone))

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

func _on_stone_body_entered(body: Node, stone: RigidBody3D) -> void:
	if not is_instance_valid(body) or body == player:
		return
	for a in GroupCache.nodes_in_group(player.get_tree(), "animals", 0.2):
		if is_instance_valid(a) and a is Node3D and a != body \
				and (a as Node3D).global_position.distance_to(stone.global_position) < 4.0 \
				and a.has_method("flee_from"):
			a.flee_from(stone.global_position)
	for p in GroupCache.nodes_in_group(player.get_tree(), "city_pedestrians", 0.2):
		if is_instance_valid(p) and p is Node3D \
				and (p as Node3D).global_position.distance_to(stone.global_position) < 4.0 \
				and p.has_method("anger_at_player"):
			p.anger_at_player()
	var flesh := _is_combat_flesh(body)
	var stone_dmg_mult: float = float(player.weapon_damage_mult(1))
	if body.is_in_group("city_vehicle_colliders"):
		var hit_vehicle := body.get_parent()
		if hit_vehicle != null and hit_vehicle.has_method("push_from_player"):
			hit_vehicle.push_from_player(stone.linear_velocity, stone.linear_velocity.length() * 0.5)
	var can_hit: bool = body.has_method("hit_by_stone") \
			or body.has_method("take_typed_damage") or body.has_method("hit_by_melee")
	if can_hit:
		Combat.deliver(body, 2.0 * stone_dmg_mult, Combat.DamageType.BLUNT,
				stone.global_position, player, true, stone_dmg_mult)
		_show_hit_marker()
		if flesh:
			player._combat_hit_feedback(stone.global_position, true, 0.06)
	SFX.spawn_dust_particles(stone.global_position)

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
	if player.weapon_mode == 4 and not player._holding_throwable():
		# Kılıç: basılı tutmak ağır saldırıyı şarj eder.
		if player.cooldown_timer <= 0.0:
			player.is_charging = true
			player.charge_time = 0.0
		return
	if player._holding_throwable() or player.cooldown_timer <= 0.0:
		player.is_charging = true
		player.charge_time = 0.0

func virtual_fire_up() -> void:
	if not player.is_charging:
		return
	player.is_charging = false
	if player.weapon_mode == 4 and not player._holding_throwable():
		var heavy: bool = player.charge_time >= MELEE_HEAVY_CHARGE
		_melee_attack(heavy)
		player.cooldown_timer = MELEE_COOLDOWN_HEAVY if heavy else MELEE_COOLDOWN_LIGHT
		return
	if player._holding_throwable():
		player._throw_grabbed(player.charge_time)
	else:
		_shoot(player.charge_time)
		player.cooldown_timer = player.throw_cooldown

# --- Ok türü seçimi ---

func ammo_count(kind: int) -> int:
	return int(player.get(AMMO_VARS[clampi(kind, 0, AMMO_VARS.size() - 1)]))

func ammo_damage_kind() -> int:
	return AMMO_DAMAGE_TYPES[clampi(player.ammo_type, 0, AMMO_VARS.size() - 1)]

func ammo_name(kind: int) -> String:
	return player._tr(AMMO_NAME_KEYS[clampi(kind, 0, AMMO_NAME_KEYS.size() - 1)])

func ammo_color(kind: int) -> Color:
	return AMMO_COLORS[clampi(kind, 0, AMMO_COLORS.size() - 1)]

## Seçili ok türünü sırayla döndürür (boş türleri atlar).
func cycle_ammo_type() -> void:
	for i in AMMO_VARS.size():
		player.ammo_type = (player.ammo_type + 1) % AMMO_VARS.size()
		if player.ammo_type == 0 or ammo_count(player.ammo_type) > 0:
			break
	if player._switch_audio:
		player._switch_audio.play()
	player._show_toast(player._tr("ammo.selected") % [ammo_name(player.ammo_type), ammo_count(player.ammo_type)],
		ammo_color(player.ammo_type))
	player._update_bag_ui()

# --- Yakın dövüş: kılıç ---

func melee_damage(heavy: bool) -> float:
	var base := MELEE_HEAVY_DAMAGE if heavy else MELEE_LIGHT_DAMAGE
	return base * player.weapon_damage_mult(4)

## Hafif vuruş keser, ağır vuruş ezer: zırhlı düşmanlara ağır vuruş gerekir.
func melee_damage_kind(heavy: bool) -> int:
	return Combat.DamageType.BLUNT if heavy else Combat.DamageType.SLASH

func _melee_attack(heavy: bool) -> void:
	var kind := melee_damage_kind(heavy)
	var damage := melee_damage(heavy)
	var origin: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_transform.basis.z.normalized()
	_sword_swing(heavy, fwd)
	SFX.play_2d(SFX.make_heavy_swing() if heavy else SFX.make_sword_swing())
	player._crosshair_kick(7.0 if heavy else 4.5)
	_apply_recoil(0.6 if heavy else 0.3)
	var targets := _melee_targets(origin, fwd)
	var hit_any := false
	var last_pos := origin + fwd * 1.7
	for target in targets:
		var nd := target as Node3D
		var wp: Vector3 = nd.global_position + Vector3(0.0, 0.7, 0.0)
		# Kutular ve basketball: fiziksel kuvvet uygula
		if target.is_in_group("crates") or target.is_in_group("physics_objects"):
			if target is RigidBody3D:
				var rb := target as RigidBody3D
				rb.apply_central_impulse(fwd * (MELEE_KNOCKBACK_HEAVY if heavy else MELEE_KNOCKBACK_LIGHT) * 0.8)
				if heavy:
					rb.apply_central_impulse(Vector3.UP * 1.2)
			elif target is StaticBody3D:
				# Kutular (StaticBody3D) itilemez; sadece ses/efekt
				pass
			hit_any = true
			last_pos = nd.global_position
			continue
		last_pos = wp
		var mult := Combat.multiplier_for(target, kind)
		Combat.deliver(target, damage, kind, wp, player, true, 1.5 if heavy else 1.0)
		if is_instance_valid(target):
			# Savrulma: ağır vuruş düşmanı geri iter (zırh savuşturursa az).
			var kb := MELEE_KNOCKBACK_HEAVY if heavy else MELEE_KNOCKBACK_LIGHT
			if mult < Combat.RESIST_THRESHOLD:
				kb *= 0.45
			if "velocity" in target:
				var v: Vector3 = nd.get("velocity")
				v += fwd * kb
				if heavy:
					v.y += 1.1
				nd.set("velocity", v)
			if target.has_method("receive_alarm"):
				target.call("receive_alarm", origin, player)
		hit_any = true
	if hit_any:
		_show_hit_marker()
		player._combat_hit_feedback(last_pos, true, 0.45 if heavy else 0.22)
	else:
		# Boşa savurma: yalnızca hafif kamera tepmesi, hasar yok.
		if GameSettings.camera_shake:
			player._hit_shake = minf(player._hit_shake + (0.18 if heavy else 0.08), 1.0)

## Kılıcın önündeki koni içindeki düşmanları toplar.
func _melee_targets(origin: Vector3, fwd: Vector3) -> Array:
	var found: Array = []
	var tree: SceneTree = player.get_tree()
	if tree == null:
		return found
	# Canlı hedefler
	for g in ["mine_spiders", "night_creatures", "animals", "boss_bear", "eagle_boss", "cave_npc", "girl_npc", "gul_npc", "merchant", "boran_npc"]:
		# ttl 0: her savurmada taze liste (önbellek bayatlarsa yeni doğan
		# düşman ıskalanır). Savurma seyrektir, maliyeti önemsiz.
		for n in GroupCache.nodes_in_group(tree, str(g), 0.0):
			if found.size() >= MELEE_MAX_TARGETS:
				return found
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if not _is_combat_flesh(n):
				continue
			var nd := n as Node3D
			var to: Vector3 = nd.global_position + Vector3(0.0, 0.5, 0.0) - origin
			var d := to.length()
			if d > MELEE_RANGE or d < 0.05:
				continue
			if fwd.dot(to / d) < MELEE_ARC_DOT:
				continue
			if found.has(n):
				continue
			found.append(n)
	# Fiziksel nesneler: kutular ve basketball
	for g in ["crates", "physics_objects"]:
		for n in GroupCache.nodes_in_group(tree, str(g), 0.0):
			if found.size() >= MELEE_MAX_TARGETS:
				return found
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			var nd := n as Node3D
			var to: Vector3 = nd.global_position - origin
			var d := to.length()
			if d > MELEE_RANGE or d < 0.05:
				continue
			if fwd.dot(to / d) < MELEE_ARC_DOT:
				continue
			if found.has(n):
				continue
			found.append(n)
	return found

## Kılıç savurma animasyonu: görünüm modeli kamera önünde hedef yönünde yay çizer.
func _sword_swing(heavy: bool, aim_dir: Vector3) -> void:
	var sword: Node3D = player._sword
	if sword == null or not is_instance_valid(sword):
		return
	var rest_pos := Vector3(0.40, -0.34, -0.62)
	var rest_rot := Vector3(-14.0, -26.0, 22.0)
	# Hedef yönünü (kamera bakış açısı) swing rotasyonlarına yansıtarak
	# kılıcın ileri doğru, bakılan yönde sallanmasını sağla.
	var aim_yaw := atan2(aim_dir.x, aim_dir.z)
	var aim_pitch := atan2(-aim_dir.y, aim_dir.length())
	var aim_yaw_deg := rad_to_deg(aim_yaw) * 0.6
	var aim_pitch_deg := rad_to_deg(aim_pitch) * 0.6
	var tw: Tween = sword.create_tween()
	if heavy:
		# Ağır saldırı: omuzdan yukarı kalkıp aşağı ezen geniş yay.
		tw.tween_property(sword, "rotation_degrees", rest_rot + Vector3(75.0 + aim_pitch_deg, 35.0 - aim_yaw_deg, 130.0), 0.07)
		tw.parallel().tween_property(sword, "position", rest_pos + Vector3(0.14, 0.06, 0.06), 0.07)
		tw.tween_property(sword, "rotation_degrees", rest_rot + Vector3(-60.0 + aim_pitch_deg, -22.0 - aim_yaw_deg, 140.0), 0.1)
		tw.parallel().tween_property(sword, "position", rest_pos + Vector3(-0.18, -0.2, -0.1), 0.1)
		tw.tween_property(sword, "rotation_degrees", rest_rot, 0.15)
		tw.parallel().tween_property(sword, "position", rest_pos, 0.15)
	else:
		tw.tween_property(sword, "rotation_degrees", rest_rot + Vector3(-45.0 + aim_pitch_deg, -14.0 - aim_yaw_deg, 75.0), 0.06)
		tw.parallel().tween_property(sword, "position", rest_pos + Vector3(-0.11, -0.07, -0.04), 0.06)
		tw.tween_property(sword, "rotation_degrees", rest_rot, 0.13)
		tw.parallel().tween_property(sword, "position", rest_pos, 0.13)

# --- Kazma (pickaxe) animasyonu ---
## Kazma: dik zemine çarptığında hasar verir, kırılabilir zeminleri kırar.
## Kılıçtan farklı olarak zemine doğru yatık bir hareket yapar.
func _pickaxe_swing(aim_dir: Vector3) -> void:
	var pickaxe: Node3D = player._pickaxe
	if pickaxe == null or not is_instance_valid(pickaxe):
		return
	var rest_pos := Vector3(0.40, -0.34, -0.62)
	var rest_rot := Vector3(-14.0, -26.0, 22.0)
	# Hedef yönünü (kamera bakış açısı) swing rotasyonlarına yansıtarak
	# kazma ileri doğru, bakılan yönde sallanmasını sağla.
	var aim_yaw := atan2(aim_dir.x, aim_dir.z)
	var aim_pitch := atan2(-aim_dir.y, aim_dir.length())
	var aim_yaw_deg := rad_to_deg(aim_yaw) * 0.8
	var aim_pitch_deg := rad_to_deg(aim_pitch) * 0.8
	var tw: Tween = pickaxe.create_tween()
	# Kazma: dik aşağı çarpma hareketi
	tw.tween_property(pickaxe, "rotation_degrees", rest_rot + Vector3(90.0 + aim_pitch_deg, 0.0, 45.0 + aim_yaw_deg), 0.08)
	tw.parallel().tween_property(pickaxe, "position", rest_pos + Vector3(0.0, -0.15, 0.1), 0.08)
	tw.tween_property(pickaxe, "rotation_degrees", rest_rot + Vector3(-90.0 + aim_pitch_deg, -26.0, -45.0 - aim_yaw_deg), 0.12)
	tw.parallel().tween_property(pickaxe, "position", rest_pos, 0.12)

# --- Ok türü efektleri ---

## Oku türüne göre süsler: alev, zehir bulutu, patlayıcı fitil.
func _decorate_arrow(arrow: RigidBody3D, kind: int, is_crossbow: bool) -> void:
	if is_crossbow or kind == 0:
		return
	var col := ammo_color(kind)
	var parts := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.06 if kind != 3 else 0.09
	mesh.height = mesh.radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.4
	mesh.material = mat
	parts.mesh = mesh
	parts.amount = 10 if kind != 3 else 6
	parts.lifetime = 0.45
	parts.direction = Vector3(0.0, 0.0, 1.0)
	parts.spread = 22.0
	parts.initial_velocity_min = 0.4
	parts.initial_velocity_max = 1.1
	parts.gravity = Vector3(0.0, 0.4, 0.0) if kind == 1 else Vector3(0.0, -0.4, 0.0)
	parts.scale_amount_min = 0.4
	parts.scale_amount_max = 0.9
	arrow.add_child(parts)
	parts.position = Vector3(0.0, 0.0, -0.35)
	if kind == Combat.DamageType.FIRE:
		var light := OmniLight3D.new()
		light.light_color = col
		light.light_energy = 1.4
		light.omni_range = 5.0
		light.shadow_enabled = false
		light.position = Vector3(0.0, 0.0, -0.3)
		arrow.add_child(light)

## İsabet sonrası ok türü etkisi: yanma, zehir, patlama.
func _apply_ammo_effect(body: Node, kind: int, pos: Vector3) -> void:
	match kind:
		Combat.DamageType.FIRE:
			Combat.attach_dot(body as Node3D, Combat.DamageType.FIRE, 1.0, 4.0, player)
			SFX.spawn_sparkle_particles(pos, ammo_color(1), 12)
		Combat.DamageType.POISON:
			Combat.attach_dot(body as Node3D, Combat.DamageType.POISON, 0.6, 6.0, player)
		Combat.DamageType.EXPLOSIVE:
			_explode_arrow(pos)
		_:
			pass

## Patlayıcı ok: çevreye yayılan hasar, alev bulutu ve sarsıntı.
func _explode_arrow(pos: Vector3) -> void:
	SFX.play_2d(SFX.make_explosion_sound())
	SFX.spawn_dust_particles(pos)
	_spawn_explosion_burst(pos)
	player._impact_freeze(0.5, 0.07)
	player._crosshair_kick(9.0)
	if GameSettings.camera_shake:
		player._hit_shake = minf(player._hit_shake + 0.6, 1.0)
	var tree: SceneTree = player.get_tree()
	if tree == null:
		return
	var hit_ids := {}
	for g in ["mine_spiders", "night_creatures", "animals", "boss_bear", "eagle_boss"]:
		for n in GroupCache.nodes_in_group(tree, str(g), 0.0):
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			var id := int(n.get_instance_id())
			if hit_ids.has(id):
				continue
			hit_ids[id] = true
			var nd := n as Node3D
			var d := nd.global_position.distance_to(pos)
			if d > EXPLOSIVE_ARROW_RADIUS:
				continue
			var falloff := clampf(1.0 - d / EXPLOSIVE_ARROW_RADIUS, 0.35, 1.0)
			Combat.deliver(n, EXPLOSIVE_ARROW_DAMAGE * falloff, Combat.DamageType.EXPLOSIVE, pos, player)
			if is_instance_valid(n):
				Combat.attach_dot(nd, Combat.DamageType.FIRE, 0.8, 3.0, player)

func _spawn_explosion_burst(pos: Vector3) -> void:
	var parent: Node = player.get_tree().current_scene
	if parent == null:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.35
	mesh.height = 0.7
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.62, 0.2, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	var parts := CPUParticles3D.new()
	parts.name = "ExplosiveArrowBurst"
	parts.mesh = mesh
	parts.one_shot = true
	parts.explosiveness = 0.95
	parts.amount = 38
	parts.lifetime = 0.6
	parts.direction = Vector3(0.0, 1.0, 0.0)
	parts.spread = 180.0
	parts.initial_velocity_min = 2.0
	parts.initial_velocity_max = 7.0
	parts.gravity = Vector3(0.0, -6.0, 0.0)
	parts.scale_amount_min = 0.08
	parts.scale_amount_max = 0.2
	parts.color = Color(1.0, 0.6, 0.2)
	parts.emitting = true
	parent.add_child(parts)
	parts.global_position = pos
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 4.0
	light.omni_range = 9.0
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = pos
	var tw: Tween = light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_callback(light.queue_free)
	player.get_tree().create_timer(1.0).timeout.connect(parts.queue_free)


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
