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
var _bear_mat: StandardMaterial3D = null
var _hp_label: Label3D = null
var _arena_center := Vector3.ZERO

func _ready() -> void:
	add_to_group("boss_bear")
	_arena_center = global_position
	_build_visual()
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.9
	cs.height = 2.3
	col.shape = cs
	col.position.y = 1.15
	add_child(col)

func _build_visual() -> void:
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
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.15, 0.1)
	glow.light_energy = 0.8
	glow.omni_range = 7.0
	glow.position = Vector3(0, 1.7, -0.5)
	add_child(glow)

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
	add_child(mi)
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
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		if _bear_mat:
			_bear_mat.emission_enabled = _flash > 0.0
			_bear_mat.emission = Color(1.0, 0.2, 0.1)
			_bear_mat.emission_energy_multiplier = _flash * 6.0
	velocity.y -= 9.8 * delta

	if _player == null or not is_instance_valid(_player):
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta)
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

	var want_move := dist > attack_range * 0.75
	if want_move:
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 2.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 2.0 * delta)

	# Oyuncuya bak
	if dist > 0.5:
		look_at(_player.global_position + Vector3.UP * 1.2, Vector3.UP)

	# Saldiri
	if dist <= attack_range and _cooldown <= 0.0:
		_cooldown = attack_cooldown
		if _player.has_method("take_damage"):
			_player.take_damage(attack_damage)
		# lpme
		velocity.x += dir.x * 5.0
		velocity.z += dir.z * 5.0

	move_and_slide()

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	_damage(34.0, hit_pos)

func hit_by_stone(_vel: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	_damage(9.0, Vector3.ZERO)

func _damage(amount: float, hit_pos: Vector3) -> void:
	health = maxf(health - amount, 0.0)
	_flash = 0.12
	if _hp_label:
		_hp_label.text = _tr("boss.bear_hp") % [int(health), int(max_health)]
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
