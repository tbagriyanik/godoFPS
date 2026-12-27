extends CharacterBody3D

const GroupCache := preload("res://scripts/group_cache.gd")
const EnemyAlarmScript := preload("res://scripts/enemy_alarm.gd")
const CombatMarkTexture := preload("res://assets/ui_icons/lightning_bolt.svg")

## Zehirli örümcek: madende kazmayla, dış dünyada ok/taşla öldürülür.
## Varyantlar: normal, fast (hızlı/düşük can), brute (iri/dayanıklı),
## bombardier (ölürken gaz bulutu), armored (kabuklu: kesici/delici işlemez,
## künt darbe kabuğu kırar).
##
## Hasar türleri Combat tablosundan gelir (bkz. scripts/combat.gd): ateş ve
## patlama örümcekleri yakar, zehir hiç işlemez.

var variant := "normal"
var hp: float = 3.0
var _attack_cd := 0.0
var _combat_mark: Sprite3D = null
var _speed := 2.6
var _dmg := 8.0
var _dmg_type: int = Combat.DamageType.PIERCE
var _poison_secs := 90.0
var _jump_cd := 0.0
var _player: Node3D = null
var _leg_nodes: Array = []
var _anim_t := 0.0
var _rustle_cd := 0.0
var _explodes := false
var _archetype := "spider"
# Kabuk (armored): künt darbe ile kırılana kadar kesici/deliciyi savuşturur.
var _armored := false
var _shell_broken := false
var _shell_mat: StandardMaterial3D = null
# Alarm: görünce ya da ısırılınca çığlık atar, sürü hâlinde kuşatır.
var _alert_timer := 0.0
var _alert_cd := 0.0
var _alert_pos := Vector3.ZERO

const SIGHT_RADIUS := 11.0
const ALERT_RADIUS := 17.0
const ALERT_DURATION := 9.0
const ALERT_COOLDOWN := 7.0
const ALERT_SPEED_MULT := 1.3
const HAZARD_FIRE_MARGIN := 2.2
const SHELL_BREAK_DAMAGE := 3.0

const VARIANTS := {
	"normal": {"hp": 3.0, "speed": 2.6, "dmg": 8.0, "poison": 90.0, "scale": 1.0, "color": Color(0.10, 0.08, 0.12), "eye": Color(0.2, 0.95, 0.2), "archetype": "spider"},
	"fast": {"hp": 2.0, "speed": 4.6, "dmg": 5.0, "poison": 90.0, "scale": 0.75, "color": Color(0.32, 0.20, 0.08), "eye": Color(1.0, 0.65, 0.15), "archetype": "fast_spider"},
	"brute": {"hp": 8.0, "speed": 1.7, "dmg": 16.0, "poison": 90.0, "scale": 1.45, "color": Color(0.22, 0.03, 0.06), "eye": Color(1.0, 0.12, 0.12), "archetype": "brute_spider"},
	"bombardier": {"hp": 4.0, "speed": 2.4, "dmg": 5.0, "poison": 90.0, "scale": 1.15, "color": Color(0.16, 0.10, 0.26), "eye": Color(0.75, 0.35, 1.0), "archetype": "spider"},
	"armored": {"hp": 12.0, "speed": 2.1, "dmg": 11.0, "poison": 90.0, "scale": 1.25, "color": Color(0.26, 0.28, 0.30), "eye": Color(0.55, 0.85, 1.0), "archetype": "armored_spider"},
}

const EXPLODE_RADIUS := 3.4

func _ready() -> void:
	add_to_group("mine_spiders")
	var v: Dictionary = VARIANTS.get(variant, VARIANTS["normal"])
	hp = float(v.hp)
	_speed = float(v.speed)
	_dmg = float(v.dmg)
	_poison_secs = float(v.poison)
	_explodes = variant == "bombardier"
	_archetype = str(v.get("archetype", "spider"))
	_armored = variant == "armored"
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
	_combat_mark = Sprite3D.new()
	_combat_mark.name = "CombatMark"
	_combat_mark.texture = CombatMarkTexture
	_combat_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_combat_mark.pixel_size = 0.02
	_combat_mark.modulate = Color(1.0, 0.88, 0.15)
	_combat_mark.position = Vector3(0.0, 1.15, 0.0)
	_combat_mark.visible = false
	add_child(_combat_mark)
	if _armored:
		_build_shell()

## Zırhlı örümceğin metal plakalı kabuğu: kırıldığında plakalar düşer ve
## yaratık normal örümcek direncine döner.
func _build_shell() -> void:
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = Color(0.42, 0.45, 0.50)
	_shell_mat.metallic = 0.75
	_shell_mat.roughness = 0.35
	for i in 6:
		var plate := MeshInstance3D.new()
		plate.name = "ShellPlate%d" % i
		var pm := SphereMesh.new()
		pm.radius = 0.16 - float(i) * 0.012
		pm.height = 0.12
		pm.material = _shell_mat
		plate.mesh = pm
		plate.position = Vector3(0.0, 0.42 + sin(float(i) * 0.9) * 0.03, -0.1 + float(i) * 0.1)
		plate.scale = Vector3(1.5, 0.55, 1.05)
		add_child(plate)

## Hasar türüne göre savunma profili (bkz. scripts/combat.gd).
func combat_profile() -> Dictionary:
	# Kabuk kırıldığında zırh avantajı biter: normal örümcek profili geçerli.
	if _armored and not _shell_broken:
		return Combat.PROFILES["armored_spider"]
	return Combat.PROFILES.get(_archetype, Combat.NEUTRAL_PROFILE)

func combat_archetype_key() -> String:
	return "armored_spider" if (_armored and not _shell_broken) else _archetype

## Tür bazlı hasar girişi: zayıflık çarpanı Combat tarafından uygulanmış gelir.
func take_typed_damage(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		_source: Object = null) -> float:
	if hp <= 0.0:
		return 0.0
	if amount <= 0.0:
		return 0.0
	# Ağır künt darbe kabuğu çatlatır: sonrasında kesici silahlar da işler.
	if _armored and not _shell_broken and kind == Combat.DamageType.BLUNT \
			and amount >= SHELL_BREAK_DAMAGE:
		_break_shell()
	hp -= amount
	_flash_hit()
	if amount > 0.0:
		if _armored and not _shell_broken and kind != Combat.DamageType.EXPLOSIVE \
				and kind != Combat.DamageType.FIRE:
			# Kabuğa çarpan darbe metal gibi çınlar (direnç geri bildirimi).
			SFX.play_2d(SFX.make_metal_clang())
		else:
			SFX.play_2d(SFX.make_flesh_hit())
	if hp <= 0.0:
		_die()
	else:
		raise_alarm(true)
	return amount

## Kabuğu kır: plakalar düşer, çatlak sesi + taş parçacıkları.
func _break_shell() -> void:
	_shell_broken = true
	# Kabuk kırıldı: zırh avantajı biter, yaratık normal örümcek direncine döner.
	_archetype = "spider"
	for i in 6:
		var plate := get_node_or_null("ShellPlate%d" % i)
		if plate == null:
			continue
		var p := plate as Node3D
		var tw: Tween = create_tween()
		tw.tween_property(p, "position:y", p.position.y - 0.5, 0.5)
		tw.parallel().tween_property(p, "scale", Vector3.ONE * 0.1, 0.5)
		tw.tween_callback(p.queue_free)
	SFX.play_2d(SFX.make_armor_crack())
	SFX.spawn_dust_particles(global_position + Vector3(0.0, 0.5, 0.0))

## Vuruş anında kısa beyaz parlama (geri bildirim).
func _flash_hit() -> void:
	var flash := get_node_or_null("HitFlash") as OmniLight3D
	if flash == null:
		flash = OmniLight3D.new()
		flash.name = "HitFlash"
		flash.light_color = Color(1.0, 0.9, 0.85)
		flash.light_energy = 1.6
		flash.omni_range = 2.4
		flash.shadow_enabled = false
		flash.position = Vector3(0.0, 0.45, 0.0)
		add_child(flash)
	flash.light_energy = 1.6
	var tw: Tween = create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.18)

func receive_alarm(alarm_pos: Vector3, _from: Node = null) -> void:
	_alert_pos = alarm_pos
	_alert_timer = maxf(_alert_timer, ALERT_DURATION * 0.85)

## Çığlık at ve çevredeki örümcekleri uyandır (sürü hâlinde saldırı).
## by_hit: ısırılınca/saldırıya uğrayınca her zaman alarm verilir.
func raise_alarm(by_hit: bool = false, alarm_pos: Vector3 = Vector3.ZERO) -> void:
	if not by_hit and _alert_cd > 0.0:
		return
	_alert_timer = ALERT_DURATION
	_alert_cd = ALERT_COOLDOWN
	_alert_pos = alarm_pos if alarm_pos != Vector3.ZERO else (_player.global_position if _player != null and is_instance_valid(_player) else global_position)
	SFX.play_3d_at(SFX.make_spider_screech(), global_position, 5.0, 2.5)
	EnemyAlarmScript.broadcast(global_position, ALERT_RADIUS, self, ["mine_spiders"])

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

## Verilen nokta örümceğin ölümüne yol açacak su veya ateşe çok yakın mı?
func _is_hazard_point(x: float, z: float) -> bool:
	var w := get_parent()
	if w and w.has_method("_is_in_water") and bool(w.call("_is_in_water", x, z)):
		return true
	var probe := Vector3(x, global_position.y, z)
	for f in GroupCache.nodes_in_group(get_tree(), "fires", 0.3):
		if not is_instance_valid(f) or not (f is Node3D):
			continue
		if probe.distance_to((f as Node3D).global_position) < HAZARD_FIRE_MARGIN:
			return true
	return false

## İstenen yönde ileride (yakın ve orta mesafede) tehlike var mı?
func _is_hazard_ahead(dir: Vector3) -> bool:
	for step in [1.2, 2.2]:
		var p := global_position + dir * float(step)
		if _is_hazard_point(p.x, p.z):
			return true
	return false

## İstenen yön tehlikeliyse hedefe göre sağa/sola açılı güvenli alternatif yön bulur.
func _find_alt_dir(desired: Vector3) -> Vector3:
	for deg in [35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 145.0, -145.0]:
		var cand := desired.rotated(Vector3.UP, deg_to_rad(float(deg)))
		if not _is_hazard_ahead(cand):
			return cand
	return Vector3.ZERO

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_alert_timer = maxf(0.0, _alert_timer - delta)
	_alert_cd = maxf(0.0, _alert_cd - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			_player = get_parent().get_node_or_null("Player") as Node3D

	# Avı seç: önce oyuncu, yoksa çevredeki ilk geçerli hayvan.
	var hunt_target: Node3D = null
	var hunt_dist := 9999.0
	var hunt_to := Vector3.ZERO

	if _player != null and is_instance_valid(_player):
		var to_p := _player.global_position - global_position
		to_p.y = 0.0
		var pd := to_p.length()
		if pd < SIGHT_RADIUS:
			hunt_target = _player
			hunt_dist = pd
			hunt_to = to_p

	if hunt_target == null:
		for n in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
			if n == self or not is_instance_valid(n) or n.get("is_meat"):
				continue
			var pos := (n as Node3D).global_position
			var d := global_position.distance_to(pos)
			if d < hunt_dist and d < SIGHT_RADIUS:
				hunt_dist = d
				hunt_target = n as Node3D
				hunt_to = pos - global_position
				hunt_to.y = 0.0

	# Çatışma göstergesi: hedefi olan/alarımlı/saldıran örümceğin üstünde şimşek.
	var in_combat := hunt_target != null or _alert_timer > 0.0 or _attack_cd > 0.0
	if _combat_mark != null and is_instance_valid(_combat_mark) and _combat_mark.visible != in_combat:
		_combat_mark.visible = in_combat

	if hunt_target == null:
		# Hedef yok: yavaşça dur, ama fizik ve ölüm kontrolleri sürer.
		velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 3.0, 0.0, 1.0))
	else:
		var vertical_gap := hunt_target.global_position.y - global_position.y
		# Hedefi gördüyse çığlık atar; sürü uyanır ve kuşatarak saldırır.
		if hunt_dist < SIGHT_RADIUS:
			raise_alarm(false, hunt_target.global_position)
		if hunt_dist < 3.8 and vertical_gap > 0.55 and _jump_cd <= 0.0 and is_on_floor():
			velocity.y = 4.2
			_jump_cd = 1.1
		if not is_on_floor() or velocity.y > 0.0:
			velocity.y -= 9.8 * delta
		elif velocity.y < 0.0:
			velocity.y = 0.0
		if hunt_dist < 12.0 and hunt_dist > 1.05:
			var dir := hunt_to.normalized()
			var speed := _speed
			if _alert_timer > 0.0:
				# Alarmdaki örümcek hızlanır ve yandan dolanır.
				speed *= ALERT_SPEED_MULT
				if hunt_dist > 3.0:
					var flank := EnemyAlarmScript.flank_target(self, hunt_target.global_position)
					var to_flank := flank - global_position
					to_flank.y = 0.0
					if to_flank.length() > 0.4:
						dir = to_flank.normalized()
			# Önde su veya ateş varsa düz gitmek yerine yandan dolanacak güvenli yön ara.
			if _is_hazard_ahead(dir):
				var alt_dir := _find_alt_dir(dir)
				if alt_dir.length_squared() > 0.0:
					dir = alt_dir
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 7.0, 0.0, 1.0))
			_rustle_cd -= delta
			if _rustle_cd <= 0.0:
				_rustle_cd = randf_range(1.2, 2.2)
				SFX.play_3d_at(SFX.make_spider_rustle(), global_position, 5.0, 2.5)
			# Dış dünyada örümcek ev ve çiftlik çitinin içine giremez.
			var ahead := global_position + dir * 0.6
			var w_farm := get_parent()
			var blocked_by_farm := false
			if w_farm and w_farm.has_method("_is_in_farm_area"):
				blocked_by_farm = bool(w_farm.call("_is_in_farm_area", ahead.x, ahead.z, 0.4)) and not bool(w_farm.call("_is_in_farm_area", global_position.x, global_position.z, 0.4))
			if w_farm and w_farm.has_method("_is_in_house") and bool(w_farm.call("_is_in_house", ahead.x, ahead.z, 0.3)) and not bool(w_farm.call("_is_in_house", global_position.x, global_position.z, 0.3)):
				blocked_by_farm = true
			if blocked_by_farm:
				velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
			else:
				velocity = velocity.lerp(dir * speed, clampf(delta * 6.0, 0.0, 1.0))
				move_and_slide()
		# Saldırı menzili.
		if hunt_dist <= 1.25 and _attack_cd <= 0.0:
			_attack_cd = 2.0
			if hunt_target == _player:
				if bool(_player.get("in_mine_mode")) and _player.has_method("apply_mine_poison"):
					_player.apply_mine_poison(_poison_secs)
			if hunt_target.has_method("take_damage"):
				hunt_target.take_damage(_dmg, global_position, _dmg_type)
				if hunt_target.has_method("apply_status"):
					hunt_target.apply_status(Combat.DamageType.POISON, 6.0, 0.6)
			elif hunt_target.has_method("flee_from"):
				hunt_target.flee_from(global_position)

	# Dış dünyada örümcek arazi yüksekliğine yapışsın.
	var w := get_parent()
	if w and w.has_method("_get_height"):
		global_position.y = float(w.call("_get_height", global_position.x, global_position.z))

	# Su ve ateşte ölme.
	var in_water := false
	if w and w.has_method("_is_in_water"):
		in_water = bool(w.call("_is_in_water", global_position.x, global_position.z))
	if in_water:
		queue_free()
		return
	# Ateş kontrolü.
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
	# Ölen örümcek de sürüyü uyarır: arkadaşları alarma geçip saldırır.
	raise_alarm(true)
	SFX.play_3d_at(SFX.make_flesh_hit(), global_position, 25.0)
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
			p.take_damage(_dmg * 1.6 * falloff, center, Combat.DamageType.EXPLOSIVE)
	for n in GroupCache.nodes_in_group(get_tree(), "mine_spiders", 0.2):
		if n == self or not is_instance_valid(n) or not (n is Node3D):
			continue
		var sp := n as Node3D
		if sp.global_position.distance_to(center) <= EXPLODE_RADIUS:
			# Zincirleme patlama: örümcekler patlayıcı hasara karşı zayıf.
			Combat.deliver(sp, 4.0, Combat.DamageType.EXPLOSIVE, center, p)
			Combat.attach_dot(sp, Combat.DamageType.FIRE, 2.0, 2.0, p)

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

## Eski API: kazma = delici. Tür bazlı yola devreder.
func hit_by_pickaxe() -> bool:
	if hp <= 0.0:
		return false
	take_typed_damage(1.0, Combat.DamageType.PIERCE, global_position)
	return hp > 0.0

func _meta_mult() -> float:
	var mult := 1.0
	if has_meta("proj_damage_mult"):
		mult = float(get_meta("proj_damage_mult"))
		remove_meta("proj_damage_mult")
	return mult

## Eski API: ok/arbalet = delici (çekiş çarpanı meta ile gelir).
func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> bool:
	if hp <= 0.0:
		return false
	take_typed_damage(maxf(1.0, _meta_mult()), Combat.DamageType.PIERCE, hit_pos)
	return hp > 0.0

## Eski API: taş = künt (zırhlı örümceği kırar).
func hit_by_stone(vel: Vector3 = Vector3.ZERO) -> bool:
	if hp <= 0.0 or vel.length() < 3.0:
		return false
	take_typed_damage(2.0 * _meta_mult(), Combat.DamageType.BLUNT, global_position)
	return hp > 0.0

## Yakın dövüş: kılıç keser, balta ağır darbesi ezer (tür Combat'tan gelir).
func hit_by_melee(amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		source: Object = null) -> bool:
	if hp <= 0.0:
		return false
	take_typed_damage(amount, kind, hit_pos, source)
	return hp > 0.0
