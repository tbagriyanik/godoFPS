extends CharacterBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Gezgin tüccar: gunduzleri haritada dolasir, ara sira kaybolup baska yerde belirir.
## Gece gizlenir. Oyuncu [E] ile ticaret arayuzunu acar.

const MD := preload("res://scripts/model_detail.gd")
var speed := 2.1
var _target := Vector3.ZERO
var _retarget_timer := 0.0
var _vanish_timer := 0.0
var _hidden_timer := 0.0
var _is_hidden := false
var _rng := RandomNumberGenerator.new()
var _world: Node = null
var _visual: Node3D = null
var _upper: Node3D = null
var _bob_time := 0.0
var _alert_timer := 0.0
var _alert_label: Label3D = null
var _chat_idx := 0
var _walk_time := 0.0
var _walk_distance := 0.0
var _arms: Array[Node3D] = []
var _arm_pivots: Array[Node3D] = []
var _arm_base_z: Array[float] = []
var _feet: Array[Node3D] = []
var _foot_base_y: Array[float] = []
var _legs: Array[MeshInstance3D] = []
var _leg_pivots: Array[Node3D] = []
## Ayakların dünya koordinatındaki durumu: basışta ayak dünyada SABİT kalır
## (kayma olmaz), kaldırmada bir sonraki basış noktasına doğru gider.
var _foot_anchor: Array[Vector3] = []
var _foot_target: Array[Vector3] = []
var _foot_prev_phase: Array[float] = []
var _last_safe_position := Vector3.ZERO
var _dialogue_action: String = ""

const NPC_ALERT_TIME := 20.0
## Bir tam adım döngüsünde (sol + sağ adım) kat edilen mesafe (metre).
## Adım ritmi hızdan bağımsız değil, bu mesafeden türetilir: yürüme hızı
## 2.1 m/s ve döngü 1.3 m ise bir adım ~0.65 m, adım frekansı ~3.2 adım/sn olur.
const STEP_CYCLE_DISTANCE := 1.3
## Adım döngüsünün zemine basışa (stance) ayrılan kısmı (0..1).
const STEP_STANCE_FRACTION := 0.55
## Basış anında ayağın kalçaya göre öne/arkaya savrulma yarı genişliği (metre).
## Değer döngü mesafesinin yarısıyla stance oranının çarpımıdır; böylece basış
## boyunca ayak dünyada sabit kalır (kayma olmaz).
const STEP_HALF_STRIDE := STEP_CYCLE_DISTANCE * STEP_STANCE_FRACTION * 0.5
## İleri atılan ayağın zeminden kalkma yüksekliği (metre).
const STEP_LIFT := 0.09
## Ayağın gövdeye göre taban yüksekliği (metre). 0.08 = ayak tabanı zeminde.
const FOOT_BASE_Y := 0.08
## Kalça pivotunun yerden yüksekliği (metre).
const LEG_HIP_HEIGHT := 0.92
## Bacak kapsülünün temel uzunluğu (ölçek bu değere göre ayarlanır).
const LEG_MESH_LENGTH := 0.78
## Kolların öne-arkaya sallanma genliği (radyan).
const ARM_SWING := 0.45

func _ready() -> void:
	add_to_group("merchant")
	collision_mask = 0
	_rng.randomize()
	_world = get_parent()
	_vanish_timer = _rng.randf_range(50.0, 100.0)
	_build_visual()
	_setup_npc_alert()
	_last_safe_position = global_position
	_pick_target()

func _world_night() -> bool:
	return _world != null and "time_of_day" in _world \
		and sin((_world.time_of_day - 0.25) * TAU) < -0.02

func _pick_target() -> void:
	# Nehir/göl içine hedef seçilmesini engelle; rastgele konum üreticisi
	# suya denk gelse bile birkaç alternatif dene.
	for _attempt in 8:
		var candidate := global_position + Vector3(_rng.randf_range(-12.0, 12.0), 0.0, _rng.randf_range(-12.0, 12.0))
		if _world and _world.has_method("_random_pos"):
			candidate = _world._random_pos(_rng)
		if not _is_water_point(candidate) and not _is_fire_point(candidate) and not _is_farm_point(candidate):
			# Ağacın/duvarın içi gibi engelli noktalara ışınlanma
			if _world.has_method("_npc_point_blocked") and _world._npc_point_blocked(candidate, 0.45, get_rid()):
				continue
			_target = candidate
			return
	_target = _last_safe_position

func _is_water_point(point: Vector3) -> bool:
	return _world != null and _world.has_method("_is_in_water") and _world._is_in_water(point.x, point.z)

func _is_farm_point(point: Vector3) -> bool:
	return _world != null and _world.has_method("_is_in_farm_area") and _world._is_in_farm_area(point.x, point.z, 0.6)

func _is_fire_point(point: Vector3) -> bool:
	for fire in get_tree().get_nodes_in_group("fires"):
		if fire is Node3D and is_instance_valid(fire):
			var fire_pos: Vector3 = fire.global_position
			fire_pos.y = point.y
			if fire_pos.distance_to(point) < 3.0:
				return true
	return false

func _set_hidden(hidden: bool) -> void:
	_is_hidden = hidden
	visible = not hidden
	collision_layer = 0 if hidden else 1
	collision_mask = 0

func _reappear() -> void:
	_pick_target()
	if _is_water_point(_target) or _is_fire_point(_target):
		_target = _last_safe_position
	global_position = _target
	velocity = Vector3.ZERO
	_set_hidden(false)

func _physics_process(delta: float) -> void:
	if _world_night():
		if not _is_hidden:
			_set_hidden(true)
			_hidden_timer = -1.0 # gece boyu gizli
		return

	if _is_hidden:
		if _hidden_timer < 0.0:
			# Gece bitti: yeni yerde belir
			_reappear()
			return
		_hidden_timer -= delta
		if _hidden_timer <= 0.0:
			# Baska bir yerde belir
			_reappear()
		return

	# Kaybolma zamanlayicisi (sadece gorunurken)
	_vanish_timer -= delta
	if _vanish_timer <= 0.0:
		_set_hidden(true)
		_hidden_timer = _rng.randf_range(15.0, 40.0)
		_vanish_timer = _rng.randf_range(55.0, 115.0)
		return

	# Hedef sec / hedefe ilerle
	_retarget_timer -= delta
	var to := _target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 1.6 or _retarget_timer <= 0.0:
		_pick_target()
		_retarget_timer = _rng.randf_range(9.0, 18.0)
		to = _target - global_position
		to.y = 0.0
		dist = to.length()

	var dir := to / maxf(dist, 0.001)
	# Duvar/ağaç içinden geçmesin: yönü engellere göre saptır
	if _world and _world.has_method("_npc_steer_dir"):
		dir = _world._npc_steer_dir(global_position, dir, get_rid(), 0.9, 0.45)
	# Suya/çiftliğe doğru gitmesin; hem mevcut konumu hem de önündeki yolu kontrol et.
	if _is_water_point(global_position) or _is_fire_point(global_position) or _is_farm_point(global_position):
		global_position = _last_safe_position
		velocity = Vector3.ZERO
		_pick_target()
		return
	if _is_water_point(global_position + dir * 2.0) or _is_fire_point(global_position + dir * 2.0) or _is_farm_point(global_position + dir * 2.0) or _is_water_point(_target) or _is_fire_point(_target) or _is_farm_point(_target):
		_pick_target()
		return

	# Yer hizine oturt (gravity'siz, arazi yuksekligine yapiskan)
	var prev_pos := global_position
	velocity = Vector3(dir.x * speed, 0.0, dir.z * speed)
	move_and_slide()
	# Adım animasyonunun fazı gerçekten kat edilen mesafeye bağlıdır:
	# yürüme hızı ne olursa olsun ayak ritmi daima hızla uyumlu kalır.
	_walk_distance += Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length()
	if not _is_water_point(global_position) and not _is_fire_point(global_position):
		_last_safe_position = global_position
	else:
		global_position = _last_safe_position
		velocity = Vector3.ZERO
	if _world and _world.has_method("_get_height"):
		var gy: float = _world._get_height(global_position.x, global_position.z)
		global_position.y = lerpf(global_position.y, gy, clampf(delta * 10.0, 0.0, 1.0))

	if dist > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 4.0, 0.0, 1.0))

	_update_walk_anim(delta)

func _process(delta: float) -> void:
	_tick_npc_alert(delta)

## Yürüme animasyonu gövde hareketiyle aynı fizik karesinde hesaplanır,
## böylece adım ritmi yürüme hızıyla birebir uyumlu olur.
func _update_walk_anim(delta: float) -> void:
	if _visual == null or _is_hidden:
		return
	_bob_time += delta
	# Yürüme fazı kat edilen mesafeye bağlıdır: hız ne olursa olsun adım ritmi
	# mesafeyle birebir uyumlu kalır, ayaklar zeminde kaymaz.
	var walking := Vector2(velocity.x, velocity.z).length_squared() > 0.05
	# Adım döngüsünün ilerlemesi (0..1). İki ayak bu döngüde yarım faz kaydırmayla
	# birbirinin tersi adım atar.
	var cycle: float = (_walk_distance / STEP_CYCLE_DISTANCE) - floor(_walk_distance / STEP_CYCLE_DISTANCE)
	# Gövde salınımı adım fazına kilitli (her adımda bir düşüş/yükseliş).
	if walking:
		_visual.position.y = -absf(sin(cycle * TAU)) * 0.035
		_visual.rotation.z = sin(cycle * TAU) * 0.03
	else:
		_visual.position.y = sin(_bob_time * 2.4) * 0.02
		_visual.rotation.z = sin(_bob_time * 1.7) * 0.015
	for i in _arms.size():
		# Kol, aynı taraftaki ayağın tersi yönde sallanır: ayak basışta geriye
		# giderken kol öne çıkar, ayak kalkarken kol geriye gider.
		var foot_phase := cycle + (0.0 if i == 0 else 0.5)
		var arm_forward := -cos((foot_phase + 0.3) * TAU)
		if not walking:
			arm_forward = 0.0
		if i < _arm_pivots.size():
			# Model +Z yönüne baktığı için kolu öne götürmek -X dönüşü gerekir.
			_arm_pivots[i].rotation.x = -ARM_SWING * arm_forward
		_arms[i].rotation.z = _arm_base_z[i] + (0.10 if i == 0 else -0.10) * arm_forward
	var bob := _visual.position.y
	# Ayakların dünya koordinatındaki hedefleri.
	# Basışta ayak dünyada SABİT kalır; kaldırmada bir sonraki basış noktasına
	# doğru yumuşakça geçer. Böylece ayak ne kayar ne de gövdeyle döner.
	var fwd := Vector3(velocity.x, 0.0, velocity.z).normalized()
	# Aynı ayak bir sonraki basışına bir tam döngü mesafesinde geçer.
	var step_len := STEP_CYCLE_DISTANCE
	while _foot_anchor.size() < _feet.size():
		_foot_anchor.append(Vector3.ZERO)
		_foot_target.append(Vector3.ZERO)
		_foot_prev_phase.append(1.0)
	for i in _feet.size():
		# Sol ayak döngünün başında, sağ ayak yarım döngü sonra adım atar.
		var foot_cycle := cycle + (0.0 if i == 0 else 0.5)
		foot_cycle = foot_cycle - floor(foot_cycle)
		var prev: float = _foot_prev_phase[i]
		if prev >= 1.0:
			# İlk kare: ayaklar mevcut dünya konumlarında sabitlenir.
			_foot_anchor[i] = _feet[i].global_position
			_foot_target[i] = _feet[i].global_position + fwd * step_len
		elif foot_cycle < prev:
			# Faz sarma: kaldırma bitti, ayak yere bastı -> hedefe kilitlen.
			_foot_anchor[i] = _foot_target[i]
		elif prev < STEP_STANCE_FRACTION and foot_cycle >= STEP_STANCE_FRACTION:
			# Basış bitti, ayak kalkıyor -> bir adım ilerideki noktaya gidecek.
			_foot_target[i] = _foot_anchor[i] + fwd * step_len
		_foot_prev_phase[i] = foot_cycle
		# Basışta dünyada sabit; kaldırmada hedefe doğru yumuşak geçiş.
		var world_pos := _foot_anchor[i]
		if foot_cycle >= STEP_STANCE_FRACTION:
			var sw := (foot_cycle - STEP_STANCE_FRACTION) / (1.0 - STEP_STANCE_FRACTION)
			var smooth := sw * sw * (3.0 - 2.0 * sw)
			world_pos = _foot_anchor[i].lerp(_foot_target[i], smooth)
			world_pos.y += sin(sw * PI) * STEP_LIFT
		# Dünya konumundan yerel konuma çevir (gövde döndüğü için gerekli).
		var local_pos := _visual.to_local(world_pos)
		_feet[i].position.x = local_pos.x
		_feet[i].position.z = local_pos.z
		# Gövde salınımı ayakları yerden kaldırmasın: ayak zemine sabitlenir.
		var foot_y := FOOT_BASE_Y - bob + (local_pos.y - (global_position.y + FOOT_BASE_Y))
		_feet[i].position.y = foot_y
		# Bacak kalçadan ayağa uzanır: yön ve uzunluk her karede yeniden hesaplanır.
		if i < _leg_pivots.size() and i < _legs.size():
			var pivot := _leg_pivots[i]
			var hip := pivot.position
			var target := Vector3(hip.x, foot_y, local_pos.z)
			var dir := target - hip
			var len := dir.length()
			if len > 0.01:
				# Kapsülün yerel -Y ekseni ayağa bakmalı.
				var y_axis := -dir / len
				var x_axis := y_axis.cross(Vector3.FORWARD)
				if x_axis.length_squared() < 0.0001:
					x_axis = y_axis.cross(Vector3.RIGHT)
				x_axis = x_axis.normalized()
				var z_axis := x_axis.cross(y_axis).normalized()
				pivot.basis = Basis(x_axis, y_axis, z_axis)
				var leg := _legs[i]
				leg.scale.y = len / LEG_MESH_LENGTH
				leg.position.y = -len * 0.5

func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	# Üst gövde (gövde, kollar, baş) ayrı bir düğümde: yürüyüş salınımı ve
	# eğilme sadece buraya uygulanır, ayaklar dünyada sabit kalır.
	_upper = Node3D.new()
	_upper.name = "Upper"
	_visual.add_child(_upper)

	# Yeni malzeme kutusu: triplanar renk varyasyonu + normal + rim.
	var robe_mat := MD.fabric_material(Color(0.35, 0.22, 0.45), 0.9)
	var robe_trim := MD.fabric_material(Color(0.62, 0.48, 0.2), 0.7)
	var skin_mat := MD.skin_material(Color(0.85, 0.68, 0.52), 0.72)
	var hat_mat := MD.leather_material(Color(0.55, 0.4, 0.22), 0.85)
	var pack_mat := MD.leather_material(Color(0.45, 0.32, 0.18), 0.9)
	var shoe_mat := MD.leather_material(Color(0.12, 0.08, 0.06), 0.45)

	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.7
	col.shape = cs
	col.position.y = 0.85
	add_child(col)

	# Pantolon + bacaklar (etek yok)
	var pants_mat := MD.fabric_material(Color(0.28, 0.24, 0.32), 0.95)
	for sx in [-1.0, 1.0]:
		# Kalça pivotu: bacak ve ayak bu pivotun etrafında döner, böylece ayak
		# yerdeyken gövde ilerler ve bacak da ayağıla birlikte savrulur.
		var pivot := Node3D.new()
		pivot.name = "LegPivotLeft" if sx < 0.0 else "LegPivotRight"
		pivot.position = Vector3(0.13 * sx, LEG_HIP_HEIGHT, 0.0)
		_visual.add_child(pivot)
		_leg_pivots.append(pivot)
		var leg := MeshInstance3D.new()
		var leg_m := CapsuleMesh.new()
		leg_m.radius = 0.11
		leg_m.height = LEG_MESH_LENGTH
		leg_m.material = pants_mat
		leg.mesh = leg_m
		leg.position = Vector3(0.0, -LEG_MESH_LENGTH * 0.5, 0.0)
		pivot.add_child(leg)
		_legs.append(leg)
		var boot := MeshInstance3D.new()
		var boot_m := BoxMesh.new()
		boot_m.size = Vector3(0.16, 0.16, 0.3)
		boot_m.material = shoe_mat
		boot.mesh = boot_m
		boot.name = "FootLeft" if sx < 0.0 else "FootRight"
		boot.position = Vector3(0.13 * sx, FOOT_BASE_Y, 0.0)
		_visual.add_child(boot)
		_feet.append(boot)
	var hips := MeshInstance3D.new()
	var hips_m := BoxMesh.new()
	hips_m.size = Vector3(0.42, 0.2, 0.26)
	hips_m.material = pants_mat
	hips.mesh = hips_m
	hips.position = Vector3(0.0, 0.92, 0.0)
	_visual.add_child(hips)
	var belt := MeshInstance3D.new()
	var belt_m := BoxMesh.new()
	belt_m.size = Vector3(0.46, 0.08, 0.3)
	belt_m.material = robe_trim
	belt.mesh = belt_m
	belt.position = Vector3(0.0, 1.02, 0.0)
	_visual.add_child(belt)
	var buckle := MeshInstance3D.new()
	var buckle_m := BoxMesh.new()
	buckle_m.size = Vector3(0.08, 0.07, 0.03)
	buckle_m.material = MD.metal_material(Color(0.95, 0.82, 0.35), 0.35)
	buckle.mesh = buckle_m
	buckle.position = Vector3(0.0, 1.02, 0.16)
	_visual.add_child(buckle)

	# Govde + yaka
	var torso := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.24
	tm.bottom_radius = 0.28
	tm.height = 0.5
	tm.material = robe_mat
	torso.mesh = tm
	torso.position.y = 1.35
	_visual.add_child(torso)
	var collar := MeshInstance3D.new()
	var collar_m := BoxMesh.new()
	collar_m.size = Vector3(0.36, 0.08, 0.2)
	collar_m.material = robe_trim
	collar.mesh = collar_m
	collar.position = Vector3(0.0, 1.58, 0.08)
	_visual.add_child(collar)

	# Kollar, eller ve yürüyen ayaklar.
	for sx in [-1.0, 1.0]:
		# Kol omuz pivotundan sarkar; el kola bağlıdır, böylece kol sallanınca
		# el de onunla birlikte hareket eder.
		var shoulder := Node3D.new()
		shoulder.name = "ShoulderLeft" if sx < 0.0 else "ShoulderRight"
		shoulder.position = Vector3(0.30 * sx, 1.55, 0.02)
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.055
		arm_mesh.height = 0.48
		arm_mesh.material = robe_mat
		arm.mesh = arm_mesh
		arm.name = "ArmLeft" if sx < 0.0 else "ArmRight"
		arm.position = Vector3(0.0, -0.21, 0.0)
		arm.rotation.z = deg_to_rad(-10.0 * sx)
		shoulder.add_child(arm)
		_arms.append(arm)
		_arm_base_z.append(arm.rotation.z)
		var hand := MeshInstance3D.new()
		var hand_m := SphereMesh.new()
		hand_m.radius = 0.055
		hand_m.height = 0.11
		hand_m.material = skin_mat
		hand.mesh = hand_m
		hand.position = Vector3(0.09 * sx, -0.24, 0.04)
		arm.add_child(hand)

	# Bas
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.19
	hm.height = 0.38
	hm.material = skin_mat
	head.mesh = hm
	head.position.y = 1.78
	_visual.add_child(head)
	# Kulaklar / burun / bıyık
	for sx in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var ear_m := SphereMesh.new()
		ear_m.radius = 0.035
		ear_m.height = 0.07
		ear_m.material = skin_mat
		ear.mesh = ear_m
		ear.position = Vector3(0.19 * sx, 1.78, 0.0)
		_visual.add_child(ear)
	var nose := MeshInstance3D.new()
	var nose_m := SphereMesh.new()
	nose_m.radius = 0.035
	nose_m.height = 0.07
	nose_m.material = skin_mat
	nose.mesh = nose_m
	nose.position = Vector3(0.0, 1.75, 0.18)
	_visual.add_child(nose)
	var mustache := MeshInstance3D.new()
	var must_m := BoxMesh.new()
	must_m.size = Vector3(0.16, 0.03, 0.05)
	var must_mat := StandardMaterial3D.new()
	must_mat.albedo_color = Color(0.25, 0.18, 0.12)
	mustache.mesh = must_m
	mustache.material_override = must_mat
	mustache.position = Vector3(0.0, 1.7, 0.17)
	_visual.add_child(mustache)

	# Gozler (katmanli: sklera + iris + pupila + parlaklik)
	for sx in [-0.07, 0.07]:
		MD.add_eye(_visual, "Eye%s" % ("L" if sx < 0.0 else "R"), Vector3(sx, 1.8, 0.16), 0.028)

	# Kaslar
	var brow_mat := StandardMaterial3D.new()
	brow_mat.albedo_color = Color(0.3, 0.2, 0.12)
	brow_mat.roughness = 1.0
	for sx in [-0.07, 0.07]:
		var brow := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.015, 0.02)
		bm.material = brow_mat
		brow.mesh = bm
		brow.position = Vector3(sx, 1.88, 0.17)
		_visual.add_child(brow)

	# Sapka (genis brimu)
	var hat := MeshInstance3D.new()
	var hatm := CylinderMesh.new()
	hatm.top_radius = 0.16
	hatm.bottom_radius = 0.42
	hatm.height = 0.16
	hatm.material = hat_mat
	hat.mesh = hatm
	hat.position.y = 1.98
	_visual.add_child(hat)
	var hat_band := MeshInstance3D.new()
	var band_m := CylinderMesh.new()
	band_m.top_radius = 0.175
	band_m.bottom_radius = 0.2
	band_m.height = 0.04
	band_m.material = robe_trim
	hat_band.mesh = band_m
	hat_band.position.y = 1.94
	_visual.add_child(hat_band)
	var hat_top := MeshInstance3D.new()
	var htm := SphereMesh.new()
	htm.radius = 0.15
	htm.height = 0.3
	htm.material = hat_mat
	hat_top.mesh = htm
	hat_top.position.y = 2.05
	hat_top.scale.y = 0.6
	_visual.add_child(hat_top)

	# Sirt cantasi + cep
	var pack := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.34, 0.42, 0.18)
	pm.material = pack_mat
	pack.mesh = pm
	pack.position = Vector3(0, 1.35, -0.3)
	_visual.add_child(pack)
	var pouch := MeshInstance3D.new()
	var pouch_m := BoxMesh.new()
	pouch_m.size = Vector3(0.12, 0.14, 0.08)
	pouch_m.material = pack_mat
	pouch.mesh = pouch_m
	pouch.position = Vector3(0.22, 1.0, 0.18)
	_visual.add_child(pouch)

	var label := Label3D.new()
	label.text = _tr("merchant.title")
	label.position = Vector3(0, 2.35, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.modulate = Color(1.0, 0.9, 0.6)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.7)
	_visual.add_child(label)

func _setup_npc_alert() -> void:
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 72
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 14
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 2.55, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func is_npc_alerted() -> bool:
	return _alert_timer > 0.0

func _trigger_npc_alert() -> void:
	_alert_timer = NPC_ALERT_TIME
	if _alert_label:
		_alert_label.visible = true

func _tick_npc_alert(delta: float) -> void:
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> void:
	_trigger_npc_alert()
	# Ok yiyince tüccar oyuncudan uzaklaşır
	var away := global_position - hit_pos
	away.y = 0.0
	if away.length_squared() > 0.01:
		_target = global_position + away.normalized() * 14.0
		_retarget_timer = 999.0

func hit_by_stone(_vel: Vector3) -> void:
	_trigger_npc_alert()
	_retarget_timer = 0.0

func _npc_alert_notice() -> void:
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(LanguageManager.t("notice.npc_angry"))

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return LanguageManager.t("hint.merchant")

func dialog_line() -> String:
	if _chat_idx == 0:
		return LanguageManager.t("merchant.greet")
	var keys := ["merchant.chat1", "merchant.chat2", "merchant.chat3"]
	return LanguageManager.t(keys[(_chat_idx - 1) % keys.size()])

func next_chat_line() -> String:
	_chat_idx += 1
	return dialog_line()

func _open_trade_ui(player: Node) -> void:
	var tu := get_node_or_null("../TradeUI")
	if tu and tu.has_method("open"):
		tu.open(player)

# "Ada hakkında" seçeneği: hikâye ilerlemesine göre bağlamsal ipucu verir.
func _story_hint_line() -> String:
	var w := get_parent()
	if w == null:
		return LanguageManager.t("merchant.hint_default")
	if w.get("eagle_defeated") == true:
		return LanguageManager.t("merchant.hint_final")
	if w.get("boss_defeated") == true:
		if w.get("eagle_unlocked") == true:
			return LanguageManager.t("merchant.hint_eagle")
		return LanguageManager.t("merchant.hint_mid")
	if w.get("boss_unlocked") == true:
		return LanguageManager.t("merchant.hint_arena")
	if w.get("boss_unlocked") != true and int(w.get("rabbit_kills")) > 0:
		return LanguageManager.t("merchant.hint_hunt")
	return LanguageManager.t("merchant.hint_start")

func _travel_to_city() -> void:
	var w := get_parent()
	if w and w.has_method("_travel_to_city"):
		w._travel_to_city()

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var w := get_parent()
	if w == null:
		return
	if is_npc_alerted():
		_npc_alert_notice()
		return
	_dialogue_action = ""
	DialogueManager.passed_cue.connect(_on_merchant_passed_cue)
	DialogueFlow.start_dialogue("res://dialogues/merchant.dialogue", "start", player, [w], func() -> void:
		DialogueManager.passed_cue.disconnect(_on_merchant_passed_cue)
		if _dialogue_action == "trade":
			_open_trade_ui(player)
		elif _dialogue_action == "city":
			_travel_to_city()
		_dialogue_action = ""
	)

func _on_merchant_passed_cue(cue: String) -> void:
	if cue == "trade" or cue == "city":
		_dialogue_action = cue
