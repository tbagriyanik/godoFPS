extends CharacterBody3D

## Maden Muhafızı: madendeki koridorları bekleyen canlı taş yaratık.
##
## Savaş tasarımı: delici silahlar (ok, kazma) taşa işlemez; künt darbe (taş
## atışı, kılıcın ağır vuruşu) ve patlayıcı oklar onu kırar. Uzaktan kilitli
## hücum yapar, yakında yeri sarsarak alan hasarı verir. Sersemlediği anda
## 1.4 kat hasar alır (boss'larda olduğu gibi).

const EnemyAlarmScript := preload("res://scripts/enemy_alarm.gd")

var hp: float = 14.0
var max_hp: float = 14.0
var speed: float = 2.4
var _cooldown: float = 0.0
var _charge_cd: float = 5.0
var _stomp_timer: float = 0.0
var _charge_windup: float = 0.0
var _charge_timer: float = 0.0
var _charge_dir := Vector3.ZERO
var _charge_hit := false
var _stagger_timer: float = 0.0
var _alert_timer: float = 0.0
var _alert_cd: float = 0.0
var _flash: float = 0.0
var _anim_t: float = 0.0
var _player: Node3D = null

var _core_mat: StandardMaterial3D = null
var _core_light: OmniLight3D = null
var _body_root: Node3D = null
var _visual: Node3D = null
var _name_label: Label3D = null

const DETECT_RADIUS := 13.0
const ALERT_RADIUS := 22.0
const STOMP_RANGE := 2.9
const STOMP_RADIUS := 3.4
const STOMP_DAMAGE := 14.0
const STOMP_WINDUP := 0.55
const CHARGE_MIN_DIST := 4.0
const CHARGE_MAX_DIST := 13.0
const CHARGE_SPEED := 14.0
const CHARGE_DURATION := 0.62
const CHARGE_WINDUP := 0.55
const CHARGE_DAMAGE := 16.0
const STAGGER_TIME := 1.1
const STAGGER_DAMAGE_MULT := 1.4
const LOOT_MONEY := 35

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _ready() -> void:
	add_to_group("mine_guardians")
	add_to_group("enemies")
	add_to_group("mine_spiders") # örümcek sürüsü alarmı muhafızı da uyandırır
	hp = max_hp
	_build_visual()
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.62
	cs.height = 1.9
	col.shape = cs
	col.position.y = 0.95
	add_child(col)

func _build_visual() -> void:
	_body_root = Node3D.new()
	_body_root.name = "GuardianBody"
	add_child(_body_root)
	_visual = _body_root

	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.30, 0.29, 0.27)
	rock.roughness = 0.95
	var dark_rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.18, 0.17, 0.16)
	dark_rock.albedo_color = Color(0.17, 0.16, 0.15)
	dark_rock.roughness = 1.0
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(1.0, 0.52, 0.12)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.45, 0.10)
	_core_mat.emission_energy_multiplier = 1.4

	# Gövde: iri kaya blokları
	var torso := _mesh(BoxMesh.new(), rock, Vector3(0.0, 1.35, 0.0))
	(torso.mesh as BoxMesh).size = Vector3(1.15, 1.0, 0.85)
	torso.rotation_degrees = Vector3(0.0, 12.0, 3.0)
	var chest := _mesh(BoxMesh.new(), rock, Vector3(0.0, 1.95, -0.05))
	(chest.mesh as BoxMesh).size = Vector3(0.95, 0.5, 0.75)
	chest.rotation_degrees = Vector3(-8.0, -6.0, 0.0)

	# Kafa: kaba blok + kızgın çekirdek gözler
	var head := _mesh(BoxMesh.new(), dark_rock, Vector3(0.0, 2.3, -0.2))
	(head.mesh as BoxMesh).size = Vector3(0.62, 0.5, 0.6)
	head.rotation_degrees = Vector3(4.0, 18.0, 0.0)
	for sx in [-0.16, 0.16]:
		var eye := _mesh(SphereMesh.new(), _core_mat, Vector3(sx, 2.35, -0.5))
		(eye.mesh as SphereMesh).radius = 0.07
		(eye.mesh as SphereMesh).height = 0.14

	# Göğüs çekirdeği: vurulabilir, parlayan kalp
	var core := _mesh(SphereMesh.new(), _core_mat, Vector3(0.0, 1.5, -0.46))
	(core.mesh as SphereMesh).radius = 0.19
	(core.mesh as SphereMesh).height = 0.38
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(1.0, 0.5, 0.15)
	_core_light.light_energy = 1.5
	_core_light.omni_range = 7.0
	_core_light.shadow_enabled = false
	_core_light.position = Vector3(0.0, 1.5, -0.5)
	_body_root.add_child(_core_light)

	# Kollar: ağır kaya yumruklar
	for side in [-1.0, 1.0]:
		var upper := _mesh(BoxMesh.new(), rock, Vector3(side * 0.78, 1.55, 0.0))
		(upper.mesh as BoxMesh).size = Vector3(0.36, 0.85, 0.36)
		upper.rotation_degrees = Vector3(0.0, 0.0, side * -6.0)
		var fist := _mesh(BoxMesh.new(), dark_rock, Vector3(side * 0.86, 0.95, -0.08))
		(fist.mesh as BoxMesh).size = Vector3(0.5, 0.45, 0.5)
		fist.rotation_degrees = Vector3(10.0, side * 12.0, 0.0)

	# Bacaklar: kısa, kalın taş sütunlar
	for side in [-1.0, 1.0]:
		var leg := _mesh(BoxMesh.new(), rock, Vector3(side * 0.33, 0.42, 0.05))
		(leg.mesh as BoxMesh).size = Vector3(0.42, 0.85, 0.45)

	_name_label = Label3D.new()
	_name_label.text = _tr("enemy.guardian")
	_name_label.position = Vector3(0.0, 2.95, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 34
	_name_label.modulate = Color(1.0, 0.72, 0.35)
	_name_label.outline_size = 10
	_name_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	add_child(_name_label)

func _mesh(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	_body_root.add_child(mi)
	return mi

# --- Savaş API'si (bkz. scripts/combat.gd) ---

func combat_archetype_key() -> String:
	return "mine_guardian"

func take_typed_damage(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		source: Object = null) -> float:
	if hp <= 0.0 or amount <= 0.0:
		return 0.0
	var dealt := amount * (STAGGER_DAMAGE_MULT if _stagger_timer > 0.0 else 1.0)
	hp -= dealt
	_flash = 0.16
	_popup(int(round(dealt)), Combat.type_color(kind), hit_pos)
	if hp <= 0.0:
		_die()
	else:
		raise_alarm(true)
	return dealt

func hit_by_melee(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO, source: Object = null) -> bool:
	take_typed_damage(amount, kind, hit_pos, source)
	return hp > 0.0

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> bool:
	# Eski çağrılar delici sayılır (ok/arbalet).
	take_typed_damage(maxf(1.0, _meta_mult()), Combat.DamageType.PIERCE, hit_pos)
	return hp > 0.0

func hit_by_stone(_vel: Vector3 = Vector3.ZERO) -> bool:
	take_typed_damage(2.0 * _meta_mult(), Combat.DamageType.BLUNT, global_position)
	return hp > 0.0

func hit_by_pickaxe() -> bool:
	take_typed_damage(1.0, Combat.DamageType.PIERCE, global_position)
	return hp > 0.0

func _meta_mult() -> float:
	var m := 1.0
	if has_meta("proj_damage_mult"):
		m = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	return m

func receive_alarm(pos: Vector3, _from: Node = null) -> void:
	_alert_timer = maxf(_alert_timer, 10.0)
	# Uyanan muhafız doğrudan oyuncunun son bilinen konumuna yönelir.
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		var to := pos - global_position
		to.y = 0.0
		if to.length() > 0.3:
			rotation.y = atan2(to.x, to.z)

func raise_alarm(by_hit: bool = false) -> void:
	if not by_hit and _alert_cd > 0.0:
		return
	_alert_timer = 12.0
	_alert_cd = 8.0
	SFX.play_3d_at(SFX.make_stone_stomp(), global_position, 45.0)
	EnemyAlarmScript.broadcast(global_position, ALERT_RADIUS, self, ["mine_guardians"])

func _popup(amount: int, color: Color, pos: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = str(amount)
	lbl.font_size = 30
	lbl.modulate = color
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = (pos - global_position).limit_length(1.6) + Vector3(0.0, 1.6, 0.0)
	add_child(lbl)
	var tw: Tween = lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.2, 0.7)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.7)
	tw.tween_callback(lbl.queue_free)

# --- Yapay zeka ---

func _physics_process(delta: float) -> void:
	_anim_t += delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	_charge_cd = maxf(_charge_cd - delta, 0.0)
	_alert_cd = maxf(_alert_cd - delta, 0.0)
	_alert_timer = maxf(_alert_timer - delta, 0.0)
	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
	if _core_mat:
		var base_energy := 1.2 + _flash * 6.0
		if _charge_windup > 0.0 or _stomp_timer > 0.0:
			base_energy += 1.6 # hazırlık parlaması: saldırı sinyali
		_core_mat.emission_energy_multiplier = base_energy
	if _core_light:
		_core_light.light_energy = 1.4 + _flash * 3.0 + (1.4 if _charge_windup > 0.0 else 0.0)

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			_player = get_parent().get_node_or_null("Player") as Node3D

	velocity.y -= 9.8 * delta if not is_on_floor() else 0.0
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = 0.0

	if _player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir := to_p / maxf(dist, 0.001)
	if dist < DETECT_RADIUS:
		raise_alarm(false)

	# Sersemleme: hareketsiz, hasar bonusu alır.
	if _stagger_timer > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	# Yer sarsma hazırlığı ve vuruşu
	if _stomp_timer > 0.0:
		_stomp_timer -= delta
		if _stomp_timer <= 0.0:
			_do_stomp()
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	# Hücum hazırlığı: kilitlenir, kırmızı parlar, sonra dalar.
	if _charge_windup > 0.0:
		_charge_windup -= delta
		if _core_mat:
			_core_mat.emission = Color(1.0, 0.22, 0.08)
		velocity.x = 0.0
		velocity.z = 0.0
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0.0, 1.0))
		if _charge_windup <= 0.0:
			_charge_timer = CHARGE_DURATION
			_charge_dir = dir
			_charge_hit = false
			if _core_mat:
				_core_mat.emission = Color(1.0, 0.45, 0.10)
			SFX.play_3d_at(SFX.make_stone_stomp(), global_position, 30.0)
		move_and_slide()
		return

	# Hücum: kilitlenen yönde hızlı dalış, isabet sonrası sersemleme.
	if _charge_timer > 0.0:
		_charge_timer -= delta
		velocity.x = _charge_dir.x * CHARGE_SPEED
		velocity.z = _charge_dir.z * CHARGE_SPEED
		if not _charge_hit and dist < 2.2 and _player.has_method("take_damage"):
			_charge_hit = true
			_player.take_damage(CHARGE_DAMAGE, global_position, Combat.DamageType.BLUNT)
			SFX.spawn_dust_particles(global_position)
			if GameSettings.camera_shake:
				_player._hit_shake = minf(_player._hit_shake + 0.6, 1.0)
		if _charge_timer <= 0.0:
			_stagger_timer = STAGGER_TIME
		move_and_slide()
		return

	# Normal av: ağırdan yaklaş, yakında yeri sars.
	if dist > STOMP_RANGE * 0.7:
		velocity.x = lerpf(velocity.x, dir.x * speed, clampf(delta * 3.5, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * speed, clampf(delta * 3.5, 0.0, 1.0))
		if _anim_t > 0.6:
			_anim_t = 0.0
			SFX.play_3d_at(SFX.make_stone_stomp(), global_position, 16.0)
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		if _cooldown <= 0.0:
			_cooldown = 2.6
			_stomp_timer = STOMP_WINDUP
			# Hazırlık sırasında gövde hafifçe yükselir (okunabilir sinyal).
			if _body_root:
				var tw: Tween = _body_root.create_tween()
				tw.tween_property(_body_root, "position:y", 0.35, STOMP_WINDUP * 0.8)
				tw.tween_property(_body_root, "position:y", 0.0, 0.16)

	# Orta mesafede kilitli hücum
	if _charge_cd <= 0.0 and dist > CHARGE_MIN_DIST and dist < CHARGE_MAX_DIST:
		_charge_cd = randf_range(5.5, 8.0)
		_charge_windup = CHARGE_WINDUP

	if dist > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 4.0, 0.0, 1.0))
	move_and_slide()

	# Yürürken ağır sallanma
	if _body_root:
		var step := 0.05 * sin(float(Time.get_ticks_msec()) * 0.006)
		_body_root.rotation.z = lerp(_body_root.rotation.z, step, 0.2)

## Yer sarsma: çevredeki herkese künt hasar + toz ve sarsıntı.
func _do_stomp() -> void:
	SFX.play_3d_at(SFX.make_stone_stomp(), global_position, 40.0)
	SFX.spawn_dust_particles(global_position + Vector3(0.0, 0.1, 0.0))
	_spawn_shockwave()
	var p := _player
	if p != null and is_instance_valid(p) and p.has_method("take_damage"):
		var pd := p.global_position.distance_to(global_position)
		if pd <= STOMP_RADIUS:
			var falloff := clampf(1.0 - pd / STOMP_RADIUS * 0.5, 0.4, 1.0)
			p.take_damage(STOMP_DAMAGE * falloff, global_position, Combat.DamageType.BLUNT)
			if GameSettings.camera_shake:
				p._hit_shake = 1.0

func _spawn_shockwave() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.75
	torus.rings = 12
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 0.75, 0.55, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = mat
	ring.mesh = torus
	parent.add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.12, 0.0)
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(4.5, 0.6, 4.5), 0.45)
	tw.parallel().tween_property(ring, "transparency", 1.0, 0.45)
	tw.tween_callback(ring.queue_free)

func _die() -> void:
	# Çöküş: taş parçaları dökülür, ödül verilir, sürü alarma geçer.
	raise_alarm(true)
	SFX.play_3d_at(SFX.make_armor_crack(), global_position, 35.0)
	SFX.spawn_dust_particles(global_position + Vector3(0.0, 0.6, 0.0))
	var p := _player
	if p == null or not is_instance_valid(p):
		p = get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		if "money" in p:
			p.set("money", int(p.get("money")) + LOOT_MONEY)
		if p.has_method("_show_floating_text"):
			p.call("_show_floating_text", "+%d 🪙" % LOOT_MONEY,
				global_position + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.86, 0.28), 32, 70.0)
		if p.has_method("_impact_freeze"):
			p.call("_impact_freeze", 0.4, 0.06)
		if p.has_method("hud") and p.hud != null:
			p.hud.flash_screen(Color(1.0, 0.8, 0.35), 0.2, 0.5)
		SFX.play_2d(SFX.make_coin_sound())
		SFX.spawn_sparkle_particles(global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.82, 0.3), 26)
	if _name_label:
		_name_label.visible = false
	collision_layer = 0
	collision_mask = 0
	var tw: Tween = create_tween()
	tw.tween_property(_body_root, "scale", Vector3(1.15, 0.15, 1.15), 0.7).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_body_root, "position:y", -0.35, 0.7)
	if _core_light:
		tw.parallel().tween_property(_core_light, "light_energy", 0.0, 0.7)
	tw.tween_callback(queue_free)
