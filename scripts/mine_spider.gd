extends CharacterBody3D
## Maden içi zehirli örümcek: kazma ile öldürülür, oyuncuyu ısırırsa 60 sn zehirler.

var hp := 3
var _attack_cd := 0.0
var _speed := 2.6
var _player: Node3D = null

func _ready() -> void:
	add_to_group("mine_spiders")
	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	col.shape = sh
	col.position.y = 0.35
	add_child(col)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.1, 0.08, 0.12)
	body_mat.roughness = 0.7

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.2, 0.95, 0.2)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.2, 0.95, 0.2)
	eye_mat.emission_energy_multiplier = 1.5

	var abd := MeshInstance3D.new()
	var am := SphereMesh.new(); am.radius = 0.32; am.height = 0.45; am.material = body_mat
	abd.mesh = am; abd.position = Vector3(0.0, 0.32, 0.15)
	add_child(abd)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new(); hm.radius = 0.2; hm.height = 0.3; hm.material = body_mat
	head.mesh = hm; head.position = Vector3(0.0, 0.3, -0.22)
	add_child(head)

	for sx in [-0.08, 0.08]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new(); em.radius = 0.04; em.height = 0.08; em.material = eye_mat
		eye.mesh = em; eye.position = Vector3(sx, 0.35, -0.38)
		add_child(eye)

	for side in [-1.0, 1.0]:
		for i in 4:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new(); lm.size = Vector3(0.45, 0.04, 0.04); lm.material = body_mat
			leg.mesh = lm
			leg.position = Vector3(side * 0.32, 0.22, -0.15 + float(i) * 0.14)
			leg.rotation_degrees = Vector3(0.0, side * (-15.0 + float(i) * 10.0), side * -25.0)
			add_child(leg)

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_parent().get_node_or_null("Player") as Node3D
	if _player == null:
		return
	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	if dist < 12.0 and dist > 1.05:
		var dir := to_p.normalized()
		velocity = dir * _speed
		look_at(global_position + dir, Vector3.UP)
		move_and_slide()
	# Saldırı menzili hareket eşiğinden daha geniş: ayrı kontrol edilmezse
	# 1.05-1.25 aralığındaki saldırı dalı hiçbir zaman çalışmaz.
	if dist <= 1.25 and _attack_cd <= 0.0:
		_attack_cd = 2.0
		if _player.has_method("apply_mine_poison"):
			_player.apply_mine_poison(60.0)
		if _player.has_method("take_damage"):
			_player.take_damage(8.0)

func hit_by_pickaxe() -> void:
	hp -= 1
	SFX.play_2d(SFX.make_craft_sound())
	if hp <= 0:
		queue_free()
