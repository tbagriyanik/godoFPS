extends CharacterBody3D

const GroupCache := preload("res://scripts/group_cache.gd")

## Zehirli örümcek: madende kazmayla, dış dünyada ok/taşla öldürülür.
## Varyantlar: normal, fast (hızlı/düşük can), brute (iri/dayanıklı).

var variant := "normal"
var hp := 3
var _attack_cd := 0.0
var _speed := 2.6
var _dmg := 8.0
var _poison_secs := 90.0
var _jump_cd := 0.0
var _player: Node3D = null
var _leg_nodes: Array = []
var _anim_t := 0.0
var _rustle_cd := 0.0
var _explodes := false

const VARIANTS := {
	"normal": {"hp": 3, "speed": 2.6, "dmg": 8.0, "poison": 90.0, "scale": 1.0, "color": Color(0.10, 0.08, 0.12), "eye": Color(0.2, 0.95, 0.2)},
	"fast": {"hp": 2, "speed": 4.6, "dmg": 5.0, "poison": 90.0, "scale": 0.75, "color": Color(0.32, 0.20, 0.08), "eye": Color(1.0, 0.65, 0.15)},
	"brute": {"hp": 8, "speed": 1.7, "dmg": 16.0, "poison": 90.0, "scale": 1.45, "color": Color(0.22, 0.03, 0.06), "eye": Color(1.0, 0.12, 0.12)},
	"bombardier": {"hp": 4, "speed": 2.4, "dmg": 5.0, "poison": 90.0, "scale": 1.15, "color": Color(0.16, 0.10, 0.26), "eye": Color(0.75, 0.35, 1.0)},
}

const EXPLODE_RADIUS := 3.4

func _ready() -> void:
	add_to_group("mine_spiders")
	var v: Dictionary = VARIANTS.get(variant, VARIANTS["normal"])
	hp = int(v.hp)
	_speed = float(v.speed)
	_dmg = float(v.dmg)
	_poison_secs = float(v.poison)
	_explodes = variant == "bombardier"
	var body_color: Color = v.color
	var eye_color: Color = v.eye

	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	col.shape = sh
	col.position.y = 0.35
	add_child(col)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.roughness = 0.7

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = eye_color
	eye_mat.emission_enabled = true
	eye_mat.emission = eye_color
	eye_mat.emission_energy_multiplier = 1.5

	var marking_mat := StandardMaterial3D.new()
	marking_mat.albedo_color = Color(0.7, 0.1, 0.06)
	marking_mat.roughness = 0.6

	# Karın ve baş (prosoma) + üstünde kırmızı işaret
	var abd := MeshInstance3D.new()
	var am := SphereMesh.new(); am.radius = 0.3; am.height = 0.5; am.material = body_mat
	abd.mesh = am; abd.position = Vector3(0.0, 0.32, 0.18)
	add_child(abd)

	var mark := MeshInstance3D.new()
	var mm := SphereMesh.new(); mm.radius = 0.09; mm.height = 0.18; mm.material = marking_mat
	mark.mesh = mm; mark.position = Vector3(0.0, 0.55, 0.1); mark.scale = Vector3(1.0, 0.45, 1.0)
	add_child(mark)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new(); hm.radius = 0.19; hm.height = 0.3; hm.material = body_mat
	head.mesh = hm; head.position = Vector3(0.0, 0.3, -0.22)
	add_child(head)

	# 8 göz: 2 büyük ön, 6 küçük
	var eye_specs := [
		[Vector3(-0.06, 0.42, -0.4), 0.04],
		[Vector3(0.06, 0.42, -0.4), 0.04],
		[Vector3(-0.13, 0.4, -0.36), 0.028],
		[Vector3(0.13, 0.4, -0.36), 0.028],
		[Vector3(-0.04, 0.46, -0.34), 0.024],
		[Vector3(0.04, 0.46, -0.34), 0.024],
		[Vector3(-0.1, 0.44, -0.3), 0.02],
		[Vector3(0.1, 0.44, -0.3), 0.02],
	]
	for spec in eye_specs:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new(); em.radius = spec[1]; em.height = spec[1] * 2.0; em.material = eye_mat
		eye.mesh = em; eye.position = spec[0]
		add_child(eye)

	# Zehirli dişler ve pedipalpler
	for s in [-1.0, 1.0]:
		add_child(_seg(Vector3(s * 0.05, 0.2, -0.34), Vector3(s * 0.03, 0.1, -0.44), 0.012, marking_mat))
		add_child(_seg(Vector3(s * 0.07, 0.22, -0.36), Vector3(s * 0.13, 0.15, -0.48), 0.016, body_mat))

	# 8 eklemli bacak: kalça (pivot) -> diz -> ayak
	for side in [-1.0, 1.0]:
		for i in 4:
			var hip := Vector3(side * 0.1, 0.3, -0.32 + float(i) * 0.1)
			var knee := Vector3(side * 0.42, 0.44, hip.z + 0.02)
			var foot := Vector3(side * 0.62, 0.02, hip.z + (float(i) - 1.5) * 0.12)
			var leg := Node3D.new()
			leg.position = hip
			add_child(leg)
			leg.add_child(_seg(Vector3.ZERO, knee - hip, 0.025, body_mat))
			leg.add_child(_seg(knee - hip, foot - hip, 0.018, body_mat))
			leg.set_meta("base_rot", Vector3.ZERO)
			_leg_nodes.append(leg)

	scale = Vector3.ONE * float(v.scale)

## İki nokta arasında (yerel koordinat) silindirik bacak/diş parçası üretir.
static func _seg(a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = a.distance_to(b) + radius * 2.0
	cm.material = mat
	m.mesh = cm
	m.transform = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), (a + b) * 0.5)
	return m

func _process(delta: float) -> void:
	_anim_t += delta
	var wig := sin(_anim_t * 16.0) * 5.0
	for i in _leg_nodes.size():
		var leg := _leg_nodes[i] as Node3D
		var base: Vector3 = leg.get_meta("base_rot")
		leg.rotation_degrees = Vector3(base.x, base.y, base.z + wig * (1.0 if i % 2 == 0 else -1.0))

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			_player = get_parent().get_node_or_null("Player") as Node3D
	if _player == null:
		return
	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var vertical_gap := _player.global_position.y - global_position.y
	if dist < 3.8 and vertical_gap > 0.55 and _jump_cd <= 0.0 and is_on_floor():
		velocity.y = 4.2
		_jump_cd = 1.1
	if not is_on_floor() or velocity.y > 0.0:
		velocity.y -= 9.8 * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	if dist < 12.0 and dist > 1.05:
		var dir := to_p.normalized()
		look_at(global_position + dir, Vector3.UP)
		_rustle_cd -= delta
		if _rustle_cd <= 0.0:
			_rustle_cd = randf_range(1.2, 2.2)
			SFX.play_2d(SFX.make_spider_rustle())
		# Dış dünyada örümcek ev ve çiftlik çitinin içine giremez (zaten içindeyse çıkabilir).
		var ahead := global_position + dir * 0.6
		var w_farm := get_parent()
		var blocked_by_farm := false
		if w_farm and w_farm.has_method("_is_in_farm_area"):
			blocked_by_farm = bool(w_farm.call("_is_in_farm_area", ahead.x, ahead.z, 0.4)) and not bool(w_farm.call("_is_in_farm_area", global_position.x, global_position.z, 0.4))
		if w_farm and w_farm.has_method("_is_in_house") and bool(w_farm.call("_is_in_house", ahead.x, ahead.z, 0.3)) and not bool(w_farm.call("_is_in_house", global_position.x, global_position.z, 0.3)):
			blocked_by_farm = true
		if blocked_by_farm:
			velocity = Vector3.ZERO
		else:
			velocity = dir * _speed
			move_and_slide()
	# Saldırı menzili hareket eşiğinden daha geniş: ayrı kontrol edilmezse
	# 1.05-1.25 aralığındaki saldırı dalı hiçbir zaman çalışmaz.
	if dist <= 1.25 and _attack_cd <= 0.0:
		_attack_cd = 2.0
		# Ölümcül zehir yalnızca madende geçerli; dışarıda sadece hasar.
		if bool(_player.get("in_mine_mode")) and _player.has_method("apply_mine_poison"):
			_player.apply_mine_poison(_poison_secs)
		if _player.has_method("take_damage"):
			_player.take_damage(_dmg, global_position)
	# Dış dünyada örümcek arazi yüksekliğine yapışsın (madende _get_height yok).
	var w := get_parent()
	if w and w.has_method("_get_height"):
		global_position.y = float(w.call("_get_height", global_position.x, global_position.z))

	# Su ve ateşte ölme: örümcek suya düşerse veya ateşe girer anında yok olur.
	var in_water := false
	if w and w.has_method("_is_in_water"):
		in_water = bool(w.call("_is_in_water", global_position.x, global_position.z))
	if in_water:
		queue_free()
		return
	# Ateş kontrolü: yakınındaki herhangi bir ateş düğümü ölüme neden olur.
	for f in GroupCache.nodes_in_group(get_tree(), "fires", 0.3):
		if not is_instance_valid(f) or not (f is Node3D):
			continue
		if global_position.distance_to((f as Node3D).global_position) < 1.6:
			_die(false)
			return

func _die(drop_loot: bool = true) -> void:
	var w := get_parent()
	if w and w.has_method("report_event"):
		w.report_event("spider_kill")
	if drop_loot:
		_drop_venom()
	if _explodes:
		_explode()
	queue_free()

## Patlayıcı örümcek: ölümünde zehirli gaz bulutu saçar; oyuncuya ve yakındaki
## örümceklere hasar verir (zincirleme patlama mümkün).
func _explode() -> void:
	var center := global_position + Vector3(0.0, 0.4, 0.0)
	_spawn_burst(center)
	SFX.play_2d(SFX.make_explosion_sound())
	var p := _player
	if p == null or not is_instance_valid(p):
		p = get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		var pd := p.global_position.distance_to(center)
		if pd <= EXPLODE_RADIUS and p.has_method("take_damage"):
			var falloff := 1.0 - (pd / EXPLODE_RADIUS) * 0.55
			if bool(p.get("in_mine_mode")) and p.has_method("apply_mine_poison"):
				p.apply_mine_poison(_poison_secs)
			p.take_damage(_dmg * 1.6 * falloff, center)
	for n in GroupCache.nodes_in_group(get_tree(), "mine_spiders", 0.2):
		if n == self or not is_instance_valid(n) or not (n is Node3D):
			continue
		var sp := n as Node3D
		if sp.global_position.distance_to(center) <= EXPLODE_RADIUS and sp.has_method("hit_by_projectile"):
			sp.call("hit_by_projectile", center)

func _spawn_burst(pos: Vector3) -> void:
	var w := get_parent()
	if w == null:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.62, 0.95, 0.35, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	var parts := CPUParticles3D.new()
	parts.name = "SpiderBurst"
	parts.mesh = mesh
	parts.one_shot = true
	parts.explosiveness = 0.95
	parts.amount = 42
	parts.lifetime = 0.65
	parts.direction = Vector3(0.0, 1.0, 0.0)
	parts.spread = 180.0
	parts.initial_velocity_min = 1.8
	parts.initial_velocity_max = 6.5
	parts.gravity = Vector3(0.0, -5.0, 0.0)
	parts.scale_amount_min = 0.06
	parts.scale_amount_max = 0.16
	parts.color = Color(0.55, 0.95, 0.3)
	parts.emitting = true
	w.add_child(parts)
	parts.global_position = pos
	get_tree().create_timer(1.2).timeout.connect(parts.queue_free)

func _drop_venom() -> void:
	var w := get_parent()
	if w == null:
		return
	var drop := RigidBody3D.new()
	drop.set_script(load("res://scripts/dropped_item.gd"))
	drop.call("setup", "venom_count", 1, LanguageManager.t("item.venom"), "res://assets/venom.svg", Color(0.45, 0.9, 0.25))
	w.add_child(drop)
	drop.global_position = global_position + Vector3(0.0, 0.5, 0.0)

func hit_by_pickaxe() -> bool:
	if hp <= 0:
		return false
	hp -= 1
	SFX.play_2d(SFX.make_craft_sound())
	if hp <= 0:
		_die()
	return true

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> bool:
	if hp <= 0:
		return false
	var mult := 1.0
	if has_meta("proj_damage_mult"):
		mult = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	hp -= maxi(1, int(round(mult)))
	SFX.play_2d(SFX.make_craft_sound())
	if hp <= 0:
		_die()
	return true

func hit_by_stone(vel: Vector3 = Vector3.ZERO) -> bool:
	if hp <= 0 or vel.length() < 3.0:
		return false
	var mult := 1.0
	if has_meta("proj_damage_mult"):
		mult = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	hp -= maxi(1, int(round(2.0 * mult)))
	SFX.play_2d(SFX.make_craft_sound())
	if hp <= 0:
		_die()
	return true
