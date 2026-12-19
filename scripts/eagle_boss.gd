extends CharacterBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Kartal boss: plato arenasinda oyuncunun etrafinda doner, ara sira dalar.
## Oklar hit_by_projectile, taslar hit_by_stone ile hasar verir.

var health := 140.0
var max_health := 140.0
var ground_y := -200.0
var cruise_height := 7.0
var dive_damage := 22.0
var arena_center := Vector3(-800.0, -200.0, -800.0)
var arena_radius := 55.0

var _dead := false
var _state := "circle" # circle | dive | recover
var _state_timer := 0.0
var _orbit_angle := 0.0
var _dive_target := Vector3.ZERO
var _player: Node3D = null
var _flash := 0.0
var _hit_shake := 0.0
var _hit_visual: Node3D = null
var _eagle_mat: StandardMaterial3D = null
var _flap_audio: AudioStreamPlayer3D = null
var _scream_audio: AudioStreamPlayer3D = null
var _flap_timer: float = 0.0
var _hp_label: Label3D = null
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _anim_time := 0.0
var _next_diveroll := 0.0
var _rng := RandomNumberGenerator.new()
var _home_pos := Vector3.ZERO
var _engaged := false
var _enraged := false
# Faz sistemi: %66 ve %33 can esiklerinde davranislar derinlesir.
var _phase := 1
var _strafe_timer: float = 6.0
var _strafe_dir := Vector3.ZERO
var _strafe_hit := false
var _strafe_speed := 24.0
var _orbit_speed := 0.85
var _orbit_radius := 9.0
var _dive_speed := 17.0
var _dive_min := 3.5
var _dive_max := 6.5
var _eye_mat: StandardMaterial3D = null
var _glow: OmniLight3D = null

func _ready() -> void:
	add_to_group("eagle_boss")
	_rng.randomize()
	_home_pos = global_position
	_next_diveroll = _rng.randf_range(_dive_min, _dive_max)
	_build_visual()
	var w := get_parent()
	if w and w.has_method("register_gated_light") and _glow:
		w.register_gated_light(_glow, 45.0)
	_flap_audio = AudioStreamPlayer3D.new()
	_flap_audio.stream = SFX.make_wing_flap()
	_flap_audio.bus = SFX.BUS_SFX
	_flap_audio.max_distance = 70.0
	_flap_audio.unit_size = 8.0
	add_child(_flap_audio)
	_scream_audio = AudioStreamPlayer3D.new()
	_scream_audio.stream = SFX.make_eagle_scream()
	_scream_audio.bus = SFX.BUS_SFX
	_scream_audio.max_distance = 120.0
	_scream_audio.unit_size = 10.0
	add_child(_scream_audio)
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 1.1
	cs.height = 1.6
	col.shape = cs
	add_child(col)

func _build_visual() -> void:
	_hit_visual = Node3D.new()
	_hit_visual.name = "HitVisual"
	add_child(_hit_visual)
	_eagle_mat = StandardMaterial3D.new()
	_eagle_mat.albedo_color = Color(0.35, 0.22, 0.1)
	_eagle_mat.roughness = 0.85
	var belly_mat := StandardMaterial3D.new()
	belly_mat.albedo_color = Color(0.9, 0.85, 0.7)
	belly_mat.roughness = 0.9
	var beak_mat := StandardMaterial3D.new()
	beak_mat.albedo_color = Color(0.9, 0.6, 0.1)
	beak_mat.roughness = 0.6
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.9, 0.1)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.8, 0.1)
	eye_mat.emission_energy_multiplier = 3.0

	# Govde
	var body := _mesh(SphereMesh.new(), _eagle_mat, Vector3(0, 0, 0))
	(body.mesh as SphereMesh).radius = 0.55
	(body.mesh as SphereMesh).height = 1.1
	body.scale = Vector3(0.9, 0.85, 1.3)
	var belly := _mesh(SphereMesh.new(), belly_mat, Vector3(0, -0.15, 0.1))
	(belly.mesh as SphereMesh).radius = 0.42
	(belly.mesh as SphereMesh).height = 0.84
	belly.scale = Vector3(0.8, 0.7, 1.1)

	# Boyun + kafa
	var neck := _mesh(CylinderMesh.new(), _eagle_mat, Vector3(0, 0.25, -0.75))
	(neck.mesh as CylinderMesh).top_radius = 0.16
	(neck.mesh as CylinderMesh).bottom_radius = 0.24
	(neck.mesh as CylinderMesh).height = 0.5
	neck.rotation.x = deg_to_rad(-35.0)
	var head := _mesh(SphereMesh.new(), _eagle_mat, Vector3(0, 0.5, -1.0))
	(head.mesh as SphereMesh).radius = 0.26
	(head.mesh as SphereMesh).height = 0.52
	# Gaga
	var beak := _mesh(CylinderMesh.new(), beak_mat, Vector3(0, 0.45, -1.45))
	(beak.mesh as CylinderMesh).top_radius = 0.0
	(beak.mesh as CylinderMesh).bottom_radius = 0.12
	(beak.mesh as CylinderMesh).height = 0.5
	beak.rotation.x = -PI / 2.0
	# Govde (alt) gaga
	var beak_low := _mesh(CylinderMesh.new(), beak_mat, Vector3(0, 0.33, -1.4))
	(beak_low.mesh as CylinderMesh).top_radius = 0.0
	(beak_low.mesh as CylinderMesh).bottom_radius = 0.07
	(beak_low.mesh as CylinderMesh).height = 0.3
	beak_low.rotation.x = -PI / 2.0
	for sx in [-0.14, 0.14]:
		var eye := _mesh(SphereMesh.new(), eye_mat, Vector3(sx, 0.58, -1.1))
		(eye.mesh as SphereMesh).radius = 0.05
		(eye.mesh as SphereMesh).height = 0.1
	_eye_mat = eye_mat

	# Kanatlar (pivot'lu)
	_wing_l = Node3D.new()
	_wing_l.position = Vector3(-0.4, 0.15, 0)
	_hit_visual.add_child(_wing_l)
	var wl := MeshInstance3D.new()
	var wlm := BoxMesh.new()
	wlm.size = Vector3(1.6, 0.06, 0.7)
	wlm.material = _eagle_mat
	wl.mesh = wlm
	wl.position = Vector3(-0.8, 0, 0.1)
	_wing_l.add_child(wl)
	var wl_tip := MeshInstance3D.new()
	var wtm := BoxMesh.new()
	wtm.size = Vector3(0.9, 0.04, 0.5)
	wtm.material = _eagle_mat
	wl_tip.mesh = wtm
	wl_tip.position = Vector3(-1.9, 0, 0.15)
	_wing_l.add_child(wl_tip)

	_wing_r = Node3D.new()
	_wing_r.position = Vector3(0.4, 0.15, 0)
	_hit_visual.add_child(_wing_r)
	var wr := MeshInstance3D.new()
	wr.mesh = wlm
	wr.position = Vector3(0.8, 0, 0.1)
	_wing_r.add_child(wr)
	var wr_tip := MeshInstance3D.new()
	wr_tip.mesh = wtm
	wr_tip.position = Vector3(1.9, 0, 0.15)
	_wing_r.add_child(wr_tip)

	# Kuyruk yelpazesi
	var tail := _mesh(BoxMesh.new(), _eagle_mat, Vector3(0, 0.05, 0.85))
	(tail.mesh as BoxMesh).size = Vector3(0.7, 0.05, 0.6)
	tail.rotation.x = deg_to_rad(15.0)

	# Patiler
	for sx in [-0.15, 0.15]:
		var claw := _mesh(CylinderMesh.new(), beak_mat, Vector3(sx, -0.55, -0.2))
		(claw.mesh as CylinderMesh).top_radius = 0.0
		(claw.mesh as CylinderMesh).bottom_radius = 0.07
		(claw.mesh as CylinderMesh).height = 0.25
		claw.rotation.x = PI

	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.7, 0.2)
	_glow.light_energy = 0.7
	_glow.omni_range = 8.0
	add_child(_glow)

	_hp_label = Label3D.new()
	_hp_label.text = _tr("boss.eagle_name")
	_hp_label.position = Vector3(0, 1.6, 0)
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.font_size = 44
	_hp_label.modulate = Color(1.0, 0.75, 0.3)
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
	_anim_time += delta
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		if _eagle_mat:
			_eagle_mat.emission_enabled = _flash > 0.0
			_eagle_mat.emission = Color(1.0, 0.85, 0.75)
			_eagle_mat.emission_energy_multiplier = _flash * 5.0
	# İsabet sallanması: yalnızca görsel düğümler oynar, çarpışma etkilenmez.
	if _hit_shake > 0.0:
		_hit_shake = maxf(_hit_shake - delta, 0.0)
		if _hit_visual:
			var k := _hit_shake * 0.5
			_hit_visual.position = Vector3(sin(_hit_shake * 90.0) * k, cos(_hit_shake * 70.0) * k * 0.5, 0.0)
	elif _hit_visual and _hit_visual.position != Vector3.ZERO:
		_hit_visual.position = Vector3.ZERO

	if _player == null:
		return

	var player_pos := _player.global_position

	# Savaş yalnızca kendi arenasında: oyuncu arena dışındaysa kartal
	# doğduğu yerde süzülür, kimseyi kovalamaz.
	_engaged = player_pos.distance_to(arena_center) < arena_radius
	if not _engaged:
		var hover := _home_pos + Vector3(sin(_anim_time * 0.5) * 1.6, sin(_anim_time * 0.9) * 0.7, cos(_anim_time * 0.4) * 1.6)
		var to_home := hover - global_position
		velocity = to_home.limit_length(3.0)
		move_and_slide()
		return

	_state_timer -= delta

	match _state:
		"circle":
			_next_diveroll -= delta
			_orbit_angle += delta * _orbit_speed
			var radius := _orbit_radius
			var bob := sin(_anim_time * 1.3) * 0.8
			var desired := player_pos + Vector3(cos(_orbit_angle) * radius, cruise_height + bob, sin(_orbit_angle) * radius)
			# Zemin sinirini asmadan
			desired.y = maxf(desired.y, ground_y + 3.5)
			var to := desired - global_position
			var cap := 10.0 if not _enraged else 13.5
			var speed := clampf(to.length() * 2.2, 4.0, cap)
			velocity = to.normalized() * minf(speed, to.length() / maxf(delta, 0.001))
			velocity = velocity.limit_length(cap)
			if _next_diveroll <= 0.0 and global_position.distance_to(player_pos) < 22.0:
				_state = "dive"
				_state_timer = 1.15
				_dive_target = player_pos + _predict_lead() + Vector3(0, 0.5, 0)
				if _scream_audio:
					_scream_audio.pitch_scale = _rng.randf_range(0.95, 1.05)
					_scream_audio.play()
			# Faz 2+: daire icinde arenasinin yanindan gecen hizli "stryfe" gecisi
			if _phase >= 2:
				_strafe_timer -= delta
				if _strafe_timer <= 0.0:
					_strafe_timer = randf_range(6.0, 9.0)
					var flat := player_pos - global_position
					flat.y = 0.0
					if flat.length() > 0.1:
						var side := Vector3(-flat.z, 0.0, flat.x).normalized()
						if _rng.randf() < 0.5:
							side = -side
						_strafe_dir = side
						_strafe_hit = false
						_state = "strafe"
						_state_timer = 1.15
						if _scream_audio:
							_scream_audio.pitch_scale = _rng.randf_range(1.15, 1.3)
							_scream_audio.play()
		"dive":
			_state_timer -= delta
			# Hedefe dogru sert dalis (faz 2+ oyuncu hizini onceden hesaplar)
			_dive_target = _player.global_position + _predict_lead() + Vector3.UP * 0.6
			var to_d := _dive_target - global_position
			velocity = to_d.normalized() * _dive_speed
			# Daliş sırasında oyuncuya cok yakinsa hasar
			if global_position.distance_to(_player.global_position) < 2.4 and _player.has_method("take_damage"):
				_player.take_damage(dive_damage, global_position)
				_state = "recover"
				_state_timer = 1.4
			elif _state_timer <= 0.0:
				_state = "recover"
				_state_timer = 1.2
		"recover":
			_state_timer -= delta
			var back := player_pos + Vector3(cos(_orbit_angle) * _orbit_radius, cruise_height + 2.0, sin(_orbit_angle) * _orbit_radius)
			var to_r := back - global_position
			velocity = to_r.normalized() * 8.0
			if _state_timer <= 0.0:
				# Ofke hali: %35 ihtimalle beklemeden tekrar dalar
				if _enraged and _rng.randf() < 0.35:
					_state = "dive"
					_state_timer = 1.0
					_dive_target = player_pos + _predict_lead() + Vector3(0, 0.6, 0)
					if _scream_audio:
						_scream_audio.pitch_scale = _rng.randf_range(1.1, 1.25)
						_scream_audio.play()
				else:
					_state = "circle"
					_next_diveroll = _rng.randf_range(_dive_min, _dive_max)
		"strafe":
			_state_timer -= delta
			# Alçaktan yan gecis: yakinlik hasari, sonra recover
			var strafe_y := maxf(ground_y + 2.2, player_pos.y + 1.0)
			velocity = _strafe_dir * (_strafe_speed if _phase >= 3 else _strafe_speed * 0.85)
			velocity.y = clampf((strafe_y - global_position.y) * 3.0, -8.0, 8.0)
			if not _strafe_hit and global_position.distance_to(_player.global_position) < 2.6 and _player.has_method("take_damage"):
				_strafe_hit = true
				_player.take_damage(dive_damage * 0.8, global_position)
			if _state_timer <= 0.0:
				_state = "recover"
				_state_timer = 1.0

	move_and_slide()

	# Oyuncuya dogru bak (kafa tarafi -Z)
	if global_position.distance_to(player_pos) > 0.5:
		look_at(player_pos + Vector3.UP * 1.0, Vector3.UP)

func _predict_lead() -> Vector3:
	var pv := Vector3.ZERO
	if _player is CharacterBody3D:
		pv = (_player as CharacterBody3D).velocity
	return pv * (0.4 if _phase >= 2 else 0.15)

func _process(delta: float) -> void:
	if _wing_l and _wing_r:
		var flap := sin(_anim_time * (9.0 if _state == "dive" else 5.0)) * (0.55 if _state == "dive" else 0.35)
		_wing_l.rotation.z = flap
		_wing_r.rotation.z = -flap
	# Normalde kanat çırpma sesi, dalışta daha sık
	if not _dead and _flap_audio:
		_flap_timer -= delta
		if _flap_timer <= 0.0:
			_flap_audio.pitch_scale = randf_range(0.9, 1.05) if _state != "dive" else randf_range(1.05, 1.2)
			_flap_audio.volume_db = -6.0 if _state == "dive" else -10.0
			_flap_audio.play()
			_flap_timer = 0.22 if _state == "dive" else 0.45

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	take_typed_damage(maxf(1.0, _meta_mult()), Combat.DamageType.PIERCE, hit_pos)

func hit_by_stone(_vel: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	take_typed_damage(2.0 * _meta_mult(), Combat.DamageType.BLUNT, global_position)

func hit_by_melee(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO) -> void:
	take_typed_damage(amount, kind, hit_pos)

func _meta_mult() -> float:
	var m := 1.0
	if has_meta("proj_damage_mult"):
		m = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	return m

func combat_archetype_key() -> String:
	return "eagle"

## Tür bazlı hasar: gelen "birim" değeri boss ölçeğine çevrilir. Ateş ve
## delici silahlar kartala daha çok işler (bkz. Combat PROFILES "eagle").
func take_typed_damage(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		_source: Object = null) -> float:
	if _dead:
		return 0.0
	var scale: float = 19.0 if kind == Combat.DamageType.PIERCE else 5.0
	if kind == Combat.DamageType.FIRE:
		scale = 12.0
	elif kind == Combat.DamageType.EXPLOSIVE:
		scale = 6.0
	var dmg := amount * scale
	_damage(dmg, hit_pos)
	_show_damage_number(int(round(dmg)), hit_pos if hit_pos != Vector3.ZERO else global_position)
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
	_orbit_speed = 1.35
	_orbit_radius = 7.0
	_dive_speed = 22.0
	dive_damage = 32.0
	_dive_min = 1.6
	_dive_max = 3.0
	cruise_height = 5.5
	if _eye_mat:
		_eye_mat.emission = Color(1.0, 0.15, 0.05)
		_eye_mat.emission_energy_multiplier = 6.0
	if _glow:
		_glow.light_color = Color(1.0, 0.1, 0.05)
		_glow.light_energy = 1.7
	if _hp_label:
		_hp_label.modulate = Color(1.0, 0.15, 0.1)
	if _scream_audio:
		_scream_audio.pitch_scale = 1.2
		_scream_audio.play()

func _damage(amount: float, _hit_pos: Vector3) -> void:
	health = maxf(health - amount, 0.0)
	_flash = 0.12
	_hit_shake = 0.12
	# Dalis iptal, biraz geri cekil
	if _state == "dive":
		_state = "recover"
		_state_timer = 0.8
	if _hp_label:
		_hp_label.text = _tr("boss.eagle_hp") % [int(health), int(max_health)]
	var new_phase := 1
	if health <= max_health * 0.33:
		new_phase = 3
	elif health <= max_health * 0.66:
		new_phase = 2
	if new_phase > _phase:
		_phase = new_phase
		if _scream_audio:
			_scream_audio.pitch_scale = 1.1 + _phase * 0.1
			_scream_audio.play()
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
	# Asagya dusup yerde kalma animasyonu
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "position:y", ground_y + 0.4, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation:x", deg_to_rad(75.0), 1.2)
	if _wing_l:
		tw.parallel().tween_property(_wing_l, "rotation:z", deg_to_rad(80.0), 1.2)
	if _wing_r:
		tw.parallel().tween_property(_wing_r, "rotation:z", deg_to_rad(-80.0), 1.2)
	if not silent:
		var w := get_parent()
		if w and w.has_method("_on_eagle_defeated"):
			w._on_eagle_defeated()
