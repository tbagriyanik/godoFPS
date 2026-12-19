extends CharacterBody3D

## Gece Yaratığı: yalnızca gece ortaya çıkan, gölgeden doğan avcı.
##
## Savaş tasarımı: karanlık hasara bağışık, oka neredeyse dirençli; ateş ve
## ışık onu dağıtır. Oyuncunun cep feneri (L) veya bir kamp ateşi yakınında
## tutmak onu yakar ve kaçırır — bu yüzden gece dolaşırken ışık hayat kurtarır.
## Pençesi karanlık hasarı verir ve oyuncuyu üşütür (yavaşlatır).

const GroupCache := preload("res://scripts/group_cache.gd")

var hp: float = 7.0
var max_hp: float = 7.0
var speed: float = 3.1
var _player: Node3D = null
var _attack_cd: float = 0.0
var _lunge_timer: float = 0.0
var _lunge_cd: float = 3.0
var _lunge_dir := Vector3.ZERO
var _lunge_hit := false
var _bob_t: float = 0.0
var _flash: float = 0.0
var _light_timer: float = 0.0
var _dissolving: bool = false
var _flee_timer: float = 0.0
var _whisper_cd: float = 2.0

var _body: Node3D = null
var _eye_mat: StandardMaterial3D = null
var _body_mat: StandardMaterial3D = null
var _glow: OmniLight3D = null
var _name_label: Label3D = null
var _trail: CPUParticles3D = null

const DETECT_RADIUS := 22.0
const ATTACK_RANGE := 1.7
const ATTACK_DAMAGE := 9.0
const CHILL_SECONDS := 4.0
const LUNGE_MIN := 3.5
const LUNGE_MAX := 13.0
const LUNGE_SPEED := 15.0
const LUNGE_DURATION := 0.55
const LUNGE_DAMAGE := 11.0
const LIGHT_RADIUS := 11.0
const FIRE_RADIUS := 5.5
const LIGHT_BURN_DPS := 1.6
const HOVER_HEIGHT := 0.85

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _ready() -> void:
	add_to_group("night_creatures")
	add_to_group("enemies")
	hp = max_hp
	_build_visual()
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.45
	cs.height = 1.6
	col.shape = cs
	col.position.y = 0.9
	add_child(col)
	SFX.play_3d_at(SFX.make_wraith_whisper(), global_position, 40.0)

func _build_visual() -> void:
	_body = Node3D.new()
	_body.name = "WraithBody"
	add_child(_body)
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.06, 0.05, 0.10, 0.88)
	_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_body_mat.roughness = 0.9
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.72, 0.42, 1.0)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(0.62, 0.30, 1.0)
	_eye_mat.emission_energy_multiplier = 3.0

	# Gövde: yarı saydam duman kütlesi
	var torso := _mesh(SphereMesh.new(), _body_mat, Vector3(0.0, 1.15, 0.0))
	(torso.mesh as SphereMesh).radius = 0.42
	(torso.mesh as SphereMesh).height = 0.84
	torso.scale = Vector3(1.0, 1.35, 0.85)
	var hood := _mesh(SphereMesh.new(), _body_mat, Vector3(0.0, 1.72, 0.0))
	(hood.mesh as SphereMesh).radius = 0.3
	(hood.mesh as SphereMesh).height = 0.6
	hood.scale = Vector3(1.0, 1.15, 1.0)

	# Gözler: parlayan mor çiftler
	for sx in [-0.11, 0.11]:
		var eye := _mesh(SphereMesh.new(), _eye_mat, Vector3(sx, 1.74, -0.26))
		(eye.mesh as SphereMesh).radius = 0.045
		(eye.mesh as SphereMesh).height = 0.09

	# Uzun pençe kolları: yarı saydam ama uçları keskin
	for side in [-1.0, 1.0]:
		var arm := _mesh(BoxMesh.new(), _body_mat, Vector3(side * 0.34, 1.0, -0.12))
		(arm.mesh as BoxMesh).size = Vector3(0.12, 0.7, 0.12)
		arm.rotation_degrees = Vector3(18.0, 0.0, side * 16.0)
		for k in 3:
			var claw := _mesh(CylinderMesh.new(), _eye_mat, Vector3(side * 0.42, 0.6, -0.3 - float(k) * 0.06))
			(claw.mesh as CylinderMesh).top_radius = 0.0
			(claw.mesh as CylinderMesh).bottom_radius = 0.02
			(claw.mesh as CylinderMesh).height = 0.16
			claw.rotation_degrees = Vector3(-70.0, 0.0, 0.0)

	# Etek: alta doğru dağılan duman dilimleri
	for i in 6:
		var a := TAU * float(i) / 6.0
		var wisp := _mesh(SphereMesh.new(), _body_mat, Vector3(cos(a) * 0.22, 0.72, sin(a) * 0.22))
		(wisp.mesh as SphereMesh).radius = 0.17
		(wisp.mesh as SphereMesh).height = 0.4
		wisp.scale = Vector3(1.0, 1.5, 1.0)

	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.62, 0.35, 1.0)
	_glow.light_energy = 0.9
	_glow.omni_range = 6.0
	_glow.shadow_enabled = false
	_glow.position = Vector3(0.0, 1.5, 0.0)
	_body.add_child(_glow)

	# Arkada kalan duman izi
	_trail = CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.4, 0.25, 0.6, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	_trail.mesh = mesh
	_trail.amount = 16
	_trail.lifetime = 0.9
	_trail.direction = Vector3(0.0, 0.4, 0.0)
	_trail.spread = 35.0
	_trail.initial_velocity_min = 0.2
	_trail.initial_velocity_max = 0.7
	_trail.gravity = Vector3(0.0, 0.35, 0.0)
	_trail.scale_amount_min = 0.5
	_trail.scale_amount_max = 1.4
	_body.add_child(_trail)

	_name_label = Label3D.new()
	_name_label.text = _tr("enemy.night_creature")
	_name_label.position = Vector3(0.0, 2.35, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 30
	_name_label.modulate = Color(0.75, 0.6, 1.0)
	_name_label.outline_size = 10
	_name_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	add_child(_name_label)

func _mesh(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	_body.add_child(mi)
	return mi

# --- Savaş API'si ---

func combat_archetype_key() -> String:
	return "night_creature"

func take_typed_damage(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		source: Object = null) -> float:
	if hp <= 0.0 or amount <= 0.0:
		return 0.0
	hp -= amount
	_flash = 0.18
	_popup(int(round(amount)), Combat.type_color(kind), hit_pos)
	if hp <= 0.0:
		_die()
	else:
		# Vurulunca kaçmaya çalışır: anlık ürkme.
		_flee_timer = 1.1
	return amount

func hit_by_melee(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO, source: Object = null) -> bool:
	take_typed_damage(amount, kind, hit_pos, source)
	return hp > 0.0

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> bool:
	take_typed_damage(maxf(1.0, _meta_mult()) * 0.5, Combat.DamageType.PIERCE, hit_pos)
	return hp > 0.0

func hit_by_stone(_vel: Vector3 = Vector3.ZERO) -> bool:
	take_typed_damage(2.0 * _meta_mult(), Combat.DamageType.BLUNT, global_position)
	return hp > 0.0

func hit_by_pickaxe() -> bool:
	take_typed_damage(1.0, Combat.DamageType.SLASH, global_position)
	return hp > 0.0

func _meta_mult() -> float:
	var m := 1.0
	if has_meta("proj_damage_mult"):
		m = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	return m

func receive_alarm(_pos: Vector3, _from: Node = null) -> void:
	# Gece yaratıkları sürü hâlinde değil, tek tek avlanır.
	pass

func _popup(amount: int, color: Color, pos: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = str(amount)
	lbl.font_size = 28
	lbl.modulate = color
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 2.0, 0.0)
	add_child(lbl)
	var tw: Tween = lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.1, 0.65)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(lbl.queue_free)

# --- Yapay zeka ---

func _physics_process(delta: float) -> void:
	_bob_t += delta
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_lunge_cd = maxf(_lunge_cd - delta, 0.0)
	_flee_timer = maxf(_flee_timer - delta, 0.0)
	_whisper_cd = maxf(_whisper_cd - delta, 0.0)
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
	if _dissolving:
		_dissolve_tick(delta)
		return
	if _body:
		_body.position.y = sin(_bob_t * 2.1) * 0.09
		_body.rotation.y = sin(_bob_t * 1.3) * 0.06
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = 2.6 + _flash * 6.0

	# Gündüz olunca dağılır (gece yaratığı ışığa dayanamaz).
	if not _is_night():
		dissolve()
		return
	if _whisper_cd <= 0.0:
		_whisper_cd = randf_range(6.0, 11.0)
		SFX.play_3d_at(SFX.make_wraith_whisper(), global_position, 30.0)

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			_player = get_parent().get_node_or_null("Player") as Node3D

	# Işık kaynağı yakınında yanar ve kaçar.
	var near_light := _light_exposure()
	if near_light:
		take_typed_damage(LIGHT_BURN_DPS * delta, Combat.DamageType.FIRE, global_position)
		if hp <= 0.0:
			return
		_flee_timer = maxf(_flee_timer, 0.4)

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

	# Işıktan kaçış: oyuncudan ve ışıktan uzaklaşır.
	if _flee_timer > 0.0:
		velocity.x = lerpf(velocity.x, -dir.x * speed * 1.5, clampf(delta * 6.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, -dir.z * speed * 1.5, clampf(delta * 6.0, 0.0, 1.0))
		move_and_slide()
		_float_on_ground(delta)
		return

	# Hücum: kilitlenip dalar.
	if _lunge_timer > 0.0:
		_lunge_timer -= delta
		velocity.x = _lunge_dir.x * LUNGE_SPEED
		velocity.z = _lunge_dir.z * LUNGE_SPEED
		if not _lunge_hit and dist < 1.9 and _player.has_method("take_damage"):
			_lunge_hit = true
			_player.take_damage(LUNGE_DAMAGE, global_position, Combat.DamageType.SHADOW)
			_apply_chill()
		move_and_slide()
		_float_on_ground(delta)
		return

	if dist < DETECT_RADIUS and _lunge_cd <= 0.0 and dist > LUNGE_MIN and dist < LUNGE_MAX:
		_lunge_cd = randf_range(4.5, 7.0)
		_lunge_timer = LUNGE_DURATION
		_lunge_dir = dir
		_lunge_hit = false
		SFX.play_3d_at(SFX.make_wraith_whisper(), global_position, 20.0)

	if dist > ATTACK_RANGE * 0.9:
		velocity.x = lerpf(velocity.x, dir.x * speed, clampf(delta * 3.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * speed, clampf(delta * 3.0, 0.0, 1.0))
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if _attack_cd <= 0.0:
			_attack_cd = 1.9
			if _player.has_method("take_damage"):
				_player.take_damage(ATTACK_DAMAGE, global_position, Combat.DamageType.SHADOW)
				_apply_chill()

	if dist > 0.4:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0.0, 1.0))
	move_and_slide()
	_float_on_ground(delta)

## Oyuncuyu üşütür: hareket yavaşlar ve kısa süre karanlık hasarı alır.
func _apply_chill() -> void:
	if _player.has_method("apply_status"):
		_player.call("apply_status", Combat.DamageType.SHADOW, CHILL_SECONDS, 0.5)

## Yüzeyde arazi yüksekliğinin biraz üstünde süzülür.
func _float_on_ground(delta: float) -> void:
	var w := get_parent()
	if w and w.has_method("_get_height"):
		var target_y: float = float(w.call("_get_height", global_position.x, global_position.z)) + HOVER_HEIGHT
		global_position.y = lerpf(global_position.y, target_y, clampf(delta * 4.0, 0.0, 1.0))
	elif w and w.has_method("_is_in_water") and bool(w.call("_is_in_water", global_position.x, global_position.z)):
		# Su üstünde süzülür (gece yaratığı suya girmez).
		global_position.y = lerpf(global_position.y, 0.6, clampf(delta * 4.0, 0.0, 1.0))

## Oyuncunun feneri, madde lambası veya yakındaki ateş onu yakıyor mu?
func _light_exposure() -> bool:
	if _player != null and is_instance_valid(_player):
		var d := _player.global_position.distance_to(global_position)
		var flashlight: bool = bool(_player.get("flashlight_on")) and d < LIGHT_RADIUS
		var lamp: bool = bool(_player.get("in_mine_mode")) and d < LIGHT_RADIUS * 0.8
		if flashlight or lamp:
			return true
	for f in GroupCache.nodes_in_group(get_tree(), "fires", 0.3):
		if f is Node3D and (f as Node3D).global_position.distance_to(global_position) < FIRE_RADIUS:
			return true
	return false

func _is_night() -> bool:
	var w := get_parent()
	if w and w.get("time_of_day") != null:
		return sin((float(w.get("time_of_day")) - 0.25) * TAU) < -0.02
	return true

## Gün doğunca veya çağrıldığında duman olup dağılır.
func dissolve() -> void:
	if _dissolving:
		return
	_dissolving = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	if _name_label:
		_name_label.visible = false
	SFX.play_3d_at(SFX.make_wraith_whisper(), global_position, 25.0)

func _dissolve_tick(delta: float) -> void:
	if _body_mat:
		_body_mat.albedo_color.a = maxf(0.0, _body_mat.albedo_color.a - delta * 0.7)
	if _glow:
		_glow.light_energy = maxf(0.0, _glow.light_energy - delta * 1.6)
	global_position.y += delta * 1.2
	if _body_mat == null or _body_mat.albedo_color.a <= 0.02:
		queue_free()

func _die() -> void:
	SFX.spawn_blood_particles(global_position + Vector3(0.0, 1.0, 0.0))
	SFX.play_3d_at(SFX.make_wraith_whisper(), global_position, 25.0)
	var p := _player
	if p == null or not is_instance_valid(p):
		p = get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.has_method("_show_floating_text"):
		p.call("_show_floating_text", "+1 👻", global_position + Vector3(0.0, 1.6, 0.0),
			Color(0.72, 0.55, 1.0), 26, 50.0)
	dissolve()
