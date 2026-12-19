extends CharacterBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Boss ayi: magara gecidinin ardindaki arenada oyuncuyla savasir.
## Oklar hit_by_projectile, taslar hit_by_stone ile hasar verir.

var health := 80.0
var max_health := 80.0
var move_speed := 4.6
var attack_range := 2.7
var attack_damage := 20.0
var attack_cooldown := 1.5
var arena_radius := 26.0

var _cooldown := 0.0
var _dead := false
var _player: Node3D = null
var _flash := 0.0
var _hit_shake := 0.0
var _hit_visual: Node3D = null
var _bear_mat: StandardMaterial3D = null
var _eye_mat: StandardMaterial3D = null
var _glow: OmniLight3D = null
var _hp_label: Label3D = null
var _arena_center := Vector3.ZERO
var _roar_timer: float = 0.0
var _roar_audio: AudioStreamPlayer3D = null
var _target_velocity: Vector3 = Vector3.ZERO
var _enraged := false
var _swipe_timer: float = 2.2
# Faz sistemi: %66 ve %33 can esiklerinde yeni davranislar acilir.
var _phase := 1
var _charge_timer: float = 5.0
var _dash_timer: float = 0.0
var _dash_dir := Vector3.ZERO
var _dash_hit_done := false
var _stagger_timer: float = 0.0
var _patrol_target := Vector3.ZERO
var _patrol_timer: float = 0.0
# İkinci faz çevre etkileşimi: tavan çökmesi (kaya yağmuru) ve arenadaki
# mangallar (bkz. arena_manager._build_arena_braziers).
var _rockfall_t: float = 9.0
var _brazier_hinted := false

## Silah hasarı "birim" olarak gelir (ok ~1.55, taş 2, kılıç 2.2/4.5).
## Boss kendi ölçeğinde hasar alır: bu tablo birim -> boss hasarı çevirir.
const TYPE_UNIT_SCALE := {
	Combat.DamageType.PIERCE: 22.0,
	Combat.DamageType.BLUNT: 4.5,
	Combat.DamageType.SLASH: 5.5,
	Combat.DamageType.FIRE: 18.0,
	Combat.DamageType.POISON: 6.0,
	Combat.DamageType.EXPLOSIVE: 7.0,
	Combat.DamageType.SHADOW: 6.0,
}
const ROCK_COUNT := 6
const ROCK_DAMAGE := 12.0
const ROCK_HEIGHT := 14.0

func _ready() -> void:
	add_to_group("boss_bear")
	add_to_group("enemies")
	_arena_center = global_position
	_build_visual()
	var w := get_parent()
	if w and w.has_method("register_gated_light") and _glow:
		w.register_gated_light(_glow, 45.0)
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.9
	cs.height = 2.3
	col.shape = cs
	col.position.y = 1.15
	add_child(col)

	# Rugan sesi
	_roar_audio = AudioStreamPlayer3D.new()
	_roar_audio.stream = SFX.make_bear_roar()
	_roar_audio.bus = SFX.BUS_SFX
	_roar_audio.max_distance = 40.0
	_roar_audio.volume_db = -2.0
	_roar_audio.unit_size = 8.0
	add_child(_roar_audio)

func _build_visual() -> void:
	_hit_visual = Node3D.new()
	_hit_visual.name = "HitVisual"
	add_child(_hit_visual)
	_bear_mat = StandardMaterial3D.new()
	_bear_mat.albedo_color = Color(0.16, 0.10, 0.06)
	_bear_mat.roughness = 0.95
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.05, 0.03, 0.02)
	dark_mat.roughness = 1.0
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.15, 0.1)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.1, 0.05)
	eye_mat.emission_energy_multiplier = 2.5

	var body := _mesh(SphereMesh.new(), _bear_mat, Vector3(0, 1.05, 0))
	(body.mesh as SphereMesh).radius = 0.75
	(body.mesh as SphereMesh).height = 1.5
	body.scale = Vector3(1.15, 0.9, 1.5)
	var hump := _mesh(SphereMesh.new(), _bear_mat, Vector3(0, 1.45, 0.35))
	(hump.mesh as SphereMesh).radius = 0.5
	(hump.mesh as SphereMesh).height = 1.0
	hump.scale = Vector3(1.1, 0.7, 1.0)

	# Bas (on taraf -Z)
	var head := _mesh(SphereMesh.new(), _bear_mat, Vector3(0, 1.6, -0.85))
	(head.mesh as SphereMesh).radius = 0.42
	(head.mesh as SphereMesh).height = 0.84
	var snout := _mesh(BoxMesh.new(), _bear_mat, Vector3(0, 1.42, -1.28))
	(snout.mesh as BoxMesh).size = Vector3(0.34, 0.26, 0.42)
	var nose := _mesh(SphereMesh.new(), dark_mat, Vector3(0, 1.5, -1.5))
	(nose.mesh as SphereMesh).radius = 0.07
	(nose.mesh as SphereMesh).height = 0.14
	for sx in [-0.16, 0.16]:
		var eye := _mesh(SphereMesh.new(), eye_mat, Vector3(sx, 1.72, -1.2))
		(eye.mesh as SphereMesh).radius = 0.05
		(eye.mesh as SphereMesh).height = 0.1
		_eye_mat = eye_mat
		var ear := _mesh(SphereMesh.new(), _bear_mat, Vector3(sx * 1.6, 1.98, -0.75))
		(ear.mesh as SphereMesh).radius = 0.13
		(ear.mesh as SphereMesh).height = 0.26
	# Cene/isik
	var jaw := _mesh(BoxMesh.new(), dark_mat, Vector3(0, 1.3, -1.15))
	(jaw.mesh as BoxMesh).size = Vector3(0.26, 0.1, 0.3)

	# Bacaklar
	for lx in [-0.42, 0.42]:
		for lz in [-0.5, 0.5]:
			var leg := _mesh(CylinderMesh.new(), _bear_mat, Vector3(lx, 0.45, lz))
			(leg.mesh as CylinderMesh).top_radius = 0.17
			(leg.mesh as CylinderMesh).bottom_radius = 0.15
			(leg.mesh as CylinderMesh).height = 0.9
	# Kuyruk
	var tail := _mesh(SphereMesh.new(), _bear_mat, Vector3(0, 0.9, 1.15))
	(tail.mesh as SphereMesh).radius = 0.12
	(tail.mesh as SphereMesh).height = 0.24

	# Kirmizi gozma isigi
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.15, 0.1)
	_glow.light_energy = 0.8
	_glow.omni_range = 7.0
	_glow.position = Vector3(0, 1.7, -0.5)
	add_child(_glow)

	_hp_label = Label3D.new()
	_hp_label.text = _tr("boss.bear_name")
	_hp_label.position = Vector3(0, 2.6, 0)
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.font_size = 48
	_hp_label.modulate = Color(1.0, 0.35, 0.3)
	_hp_label.outline_size = 12
	_hp_label.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(_hp_label)

func _mesh(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	_hit_visual.add_child(mi)
	return mi

func _find_player() -> void:
	if _player == null or not is_instance_valid(_player):
		var p := get_parent()
		_player = p.get_node_or_null("Player") if p else null

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_find_player()
	_cooldown = maxf(_cooldown - delta, 0.0)
	_roar_timer = maxf(_roar_timer - delta, 0.0)
	_swipe_timer = maxf(_swipe_timer - delta, 0.0)
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		if _bear_mat:
			_bear_mat.emission_enabled = _flash > 0.0
			_bear_mat.emission = Color(1.0, 0.85, 0.75)
			_bear_mat.emission_energy_multiplier = _flash * 6.0
	# İsabet sallanması: yalnızca görsel düğümler oynar, çarpışma etkilenmez.
	if _hit_shake > 0.0:
		_hit_shake = maxf(_hit_shake - delta, 0.0)
		if _hit_visual:
			var k := _hit_shake * 0.5
			_hit_visual.position = Vector3(sin(_hit_shake * 90.0) * k, cos(_hit_shake * 70.0) * k * 0.5, 0.0)
	elif _hit_visual and _hit_visual.position != Vector3.ZERO:
		_hit_visual.position = Vector3.ZERO
	velocity.y -= 9.8 * delta

	if _player == null or not is_instance_valid(_player):
		# Devriye: oyuncu yoksa arena icinde rastgele noktalara kosar.
		_patrol_timer -= delta
		if _patrol_timer <= 0.0 or _patrol_target == Vector3.ZERO:
			_patrol_timer = randf_range(3.0, 6.0)
			var a := randf() * TAU
			var r := randf_range(4.0, arena_radius * 0.7)
			_patrol_target = _arena_center + Vector3(cos(a) * r, 0.0, sin(a) * r)
		var to_patrol := _patrol_target - global_position
		to_patrol.y = 0.0
		if to_patrol.length() > 1.0:
			_target_velocity = _target_velocity.lerp(to_patrol.normalized() * move_speed * 0.45, delta * 4.0)
		else:
			_target_velocity = _target_velocity.lerp(Vector3.ZERO, delta * 4.0)
		velocity.x = _target_velocity.x
		velocity.z = _target_velocity.z
		move_and_slide()
		return

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var dir := to_player / maxf(dist, 0.001)

	# Arenadan cikmasin
	var from_center := global_position - _arena_center
	from_center.y = 0.0
	if from_center.length() > arena_radius:
		dir = -from_center.normalized()
		dist = arena_radius

	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	_charge_timer = maxf(_charge_timer - delta, 0.0)
	# İkinci faz: periyodik tavan çökmesi (çevre etkileşimi).
	if _phase >= 2:
		_rockfall_t = maxf(_rockfall_t - delta, 0.0)
		if _rockfall_t <= 0.0:
			_rockfall_t = randf_range(9.0, 13.0)
			_rockfall()
			if _roar_audio:
				_roar_audio.pitch_scale = randf_range(0.8, 0.95)
				_roar_audio.play()

	if _dash_timer > 0.0:
		# Hucum: kilitlenen yönde hızlı dalis; isabet sonrasi sersemleme.
		_dash_timer -= delta
		velocity.x = _dash_dir.x * 17.0
		velocity.z = _dash_dir.z * 17.0
		if not _dash_hit_done and _player.global_position.distance_to(global_position) < 1.9:
			_dash_hit_done = true
			if _player.has_method("take_damage"):
				_player.take_damage(attack_damage * 1.1, global_position)
		if _dash_timer <= 0.0:
			_stagger_timer = 1.25
			_target_velocity = Vector3.ZERO
	elif _stagger_timer > 0.0:
		# Sersemleme: kipirdamaz; hasar bonusu _damage icinde.
		_target_velocity = _target_velocity.lerp(Vector3.ZERO, delta * 8.0)
		velocity.x = _target_velocity.x
		velocity.z = _target_velocity.z
	else:
		var want_move := dist > attack_range * 0.75
		if want_move:
			_target_velocity = _target_velocity.lerp(dir * move_speed, delta * 6.0)
		else:
			_target_velocity = _target_velocity.lerp(Vector3.ZERO, delta * 8.0)

		velocity.x = _target_velocity.x
		velocity.z = _target_velocity.z

		# Faz 2+: orta-uzak mesafeden kilitli hucum hazirlik
		if _phase >= 2 and _charge_timer <= 0.0 and dist > attack_range * 1.8 and dist < arena_radius * 0.85:
			_charge_timer = randf_range(4.0, 6.5) if _phase == 2 else randf_range(2.8, 4.2)
			_dash_timer = 0.5
			_dash_dir = dir
			_dash_hit_done = false
			_target_velocity = Vector3.ZERO
			if _roar_audio:
				_roar_audio.pitch_scale = randf_range(0.85, 1.0)
				_roar_audio.play()

	# Oyuncuya bak
	if dist > 0.5 and _stagger_timer <= 0.0:
		var target_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))

	if _dash_timer <= 0.0 and _stagger_timer <= 0.0:
		# Saldiri oncesi rugan (cooldown'nin yarisinda)
		if dist <= attack_range and _cooldown <= 0.0:
			if _roar_timer <= 0.0:
				_roar_timer = 1.2 if not _enraged else 0.7
				if _roar_audio:
					_roar_audio.play()
			_cooldown = attack_cooldown
			if _player.has_method("take_damage"):
				_player.take_damage(attack_damage, global_position)
			# Saldiri icin hizli ileri hareket
			velocity.x += dir.x * 8.0
			velocity.z += dir.z * 8.0

		# Ofke hali: menzil disindan uzun erimli "patis" (swipe) saldirisi
		if _enraged and _swipe_timer <= 0.0 and _cooldown <= 0.0 and dist <= attack_range * 2.1 and dist > attack_range:
			_swipe_timer = randf_range(2.6, 4.0)
			_cooldown = attack_cooldown * 0.9
			if _player.has_method("take_damage"):
				_player.take_damage(attack_damage * 0.9, global_position)
			# Ustune atilma
			velocity.x += dir.x * 16.0
			velocity.z += dir.z * 16.0
			_roar_timer = 0.0
			if _roar_audio:
				_roar_audio.pitch_scale = randf_range(1.1, 1.3)
				_roar_audio.play()

	move_and_slide()

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	take_typed_damage(maxf(1.0, _meta_mult()), Combat.DamageType.PIERCE, hit_pos)

func hit_by_stone(_vel: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	take_typed_damage(2.0 * _meta_mult(), Combat.DamageType.BLUNT, global_position)

func _meta_mult() -> float:
	var m := 1.0
	if has_meta("proj_damage_mult"):
		m = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	return m

func hit_by_melee(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO) -> void:
	take_typed_damage(amount, kind, hit_pos)

func combat_archetype_key() -> String:
	return "bear"

## Tür bazlı hasar: gelen "birim" değeri boss ölçeğine çevrilir, zayıflık
## çarpanı Combat tarafından zaten uygulanmıştır (ateş ikinci fazda altın değerinde).
func take_typed_damage(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		_source: Object = null) -> float:
	if _dead:
		return 0.0
	var scale: float = float(TYPE_UNIT_SCALE.get(kind, 5.0))
	var dmg := amount * scale
	_damage(dmg, hit_pos)
	_show_damage_number(int(round(dmg)), hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.5, 0))
	return dmg

func _show_damage_number(amount: int, world_pos: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = str(amount)
	lbl.font_size = 32
	lbl.modulate = Color(1.0, 0.3, 0.3)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = world_pos + Vector3(0, 2.0, 0)
	add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.5, 0.8)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lbl.queue_free)

func _enrage() -> void:
	_enraged = true
	move_speed = 6.4
	attack_cooldown = 0.85
	attack_damage = 30.0
	_swipe_timer = 1.6
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = 6.5
	if _glow:
		_glow.light_energy = 1.8
		_glow.light_color = Color(1.0, 0.05, 0.02)
	if _hp_label:
		_hp_label.modulate = Color(1.0, 0.1, 0.08)
	if _roar_audio:
		_roar_audio.pitch_scale = 1.25
		_roar_audio.play()

func _on_phase_change() -> void:
	if _roar_audio:
		_roar_audio.pitch_scale = 0.9 + _phase * 0.15
		_roar_audio.play()
	if _phase == 3:
		move_speed = maxf(move_speed, 7.0)
		attack_cooldown = minf(attack_cooldown, 0.7)
	# İkinci faz: arena yıkılmaya başlar (tavan çökmesi) ve ateş önem kazanır.
	if _phase >= 2:
		_rockfall_t = 4.0
		_rockfall()
		_announce_phase_two()

## İkinci faz duyurusu + mangal ipucu (oyuncuya çevre etkileşimini öğretir).
func _announce_phase_two() -> void:
	var p := _player
	if p == null or not is_instance_valid(p):
		return
	if p.has_method("_show_floating_text"):
		p.call("_show_floating_text", _tr("boss.phase2") % _hp_label_name(),
			global_position + Vector3(0.0, 2.4, 0.0), Color(1.0, 0.45, 0.25), 34, 70.0)
	if p.hud != null and p.has_method("hud"):
		p.hud.flash_screen(Color(1.0, 0.35, 0.15), 0.3, 0.6)
	if p.has_method("_impact_freeze"):
		p.call("_impact_freeze", 0.5, 0.1)
	SFX.spawn_sparkle_particles(global_position + Vector3(0.0, 2.0, 0.0), Color(1.0, 0.5, 0.2), 24)
	if not _brazier_hinted:
		_brazier_hinted = true
		if p.has_method("_show_toast"):
			p.call("_show_toast", _tr("boss.brazier_hint"), Color(1.0, 0.7, 0.3))

func _hp_label_name() -> String:
	return _tr("boss.bear_name")

## Tavan çökmesi: oyuncunun çevresine kaya yağdırır. Her kaya düşmeden önce
## yerde kırmızı uyarı halkası belirir (kaçmak için zaman tanır).
func _rockfall() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var center := global_position
	if _player != null and is_instance_valid(_player):
		center = _player.global_position
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in ROCK_COUNT:
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.5, 8.0)
		var pos := center + Vector3(cos(a) * r, 0.0, sin(a) * r)
		pos.y = _arena_center.y + 0.06
		_spawn_rock_warning(pos, rng.randf_range(0.75, 1.5), rng)
	if _player != null and is_instance_valid(_player) and _player.has_method("_show_toast"):
		_player.call("_show_toast", _tr("boss.rockfall"), Color(1.0, 0.5, 0.35))

func _spawn_rock_warning(pos: Vector3, delay: float, rng: RandomNumberGenerator) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.75
	torus.rings = 14
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.22, 0.15, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = mat
	ring.mesh = torus
	parent.add_child(ring)
	ring.global_position = pos + Vector3(0.0, 0.05, 0.0)
	ring.rotation.x = 0.0
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(0.25, 0.25, 0.25), delay)
	tw.tween_callback(ring.queue_free)
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		_spawn_falling_rock(pos, rng)
	)

func _spawn_falling_rock(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var rock := RigidBody3D.new()
	rock.name = "FallingRock"
	rock.mass = 40.0
	rock.gravity_scale = 1.6
	rock.contact_monitor = true
	rock.max_contacts_reported = 2
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rng.randf_range(0.55, 0.95)
	sm.height = sm.radius * 1.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.26, 0.25, 0.24)
	mat.roughness = 0.95
	sm.material = mat
	mi.mesh = sm
	mi.scale = Vector3(1.0, rng.randf_range(0.7, 1.2), 1.0)
	mi.rotate_y(rng.randf() * TAU)
	rock.add_child(mi)
	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = sm.radius * 0.9
	col.shape = cs
	rock.add_child(col)
	rock.body_entered.connect(func(body: Node) -> void:
		if body == null or not is_instance_valid(body):
			return
		if body.has_method("take_damage") and body.is_in_group("player"):
			var d: float = body.global_position.distance_to(rock.global_position)
			if d < 2.0:
				body.take_damage(ROCK_DAMAGE, rock.global_position, Combat.DamageType.BLUNT)
				if GameSettings.camera_shake:
					body.set("_hit_shake", 0.8)
		SFX.spawn_dust_particles(rock.global_position)
	)
	parent.add_child(rock)
	rock.global_position = pos + Vector3(0.0, ROCK_HEIGHT, 0.0)
	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if is_instance_valid(rock):
			SFX.spawn_dust_particles(rock.global_position)
			rock.queue_free()
	)

func _damage(amount: float, _hit_pos: Vector3) -> void:
	if _stagger_timer > 0.0:
		amount *= 1.5
	health = maxf(health - amount, 0.0)
	_flash = 0.12
	_hit_shake = 0.12
	if _hp_label:
		_hp_label.text = _tr("boss.bear_hp") % [int(health), int(max_health)]
	var new_phase := 1
	if health <= max_health * 0.33:
		new_phase = 3
	elif health <= max_health * 0.66:
		new_phase = 2
	if new_phase > _phase:
		_phase = new_phase
		_on_phase_change()
	if not _enraged and health <= max_health * 0.5:
		_enrage()
	if health <= 0.0:
		_die()

func _die(silent: bool = false) -> void:
	if _dead:
		return
	_dead = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	# Tepeden ileri devril
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "rotation:x", -PI / 2.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "position:y", position.y - 0.4, 0.7)
	if not silent:
		var w := get_parent()
		if w and w.has_method("_on_boss_defeated"):
			w._on_boss_defeated()
