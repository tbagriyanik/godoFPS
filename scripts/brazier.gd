class_name Brazier
extends StaticBody3D

## Arena mangalı: sönmüş hâlde duran taş mangal, ateşle yakıldığında çevresine
## yanan bir alan kurar. Boss ikinci fazda ateşten korkar (bkz. Combat PROFILES),
## bu yüzden oyuncuyu "ateşli ok / E ile yak" oyununa davet eder.
##
## Yakma yolları:
##   - Ateşli ok isabeti (weapon_system: light_with_fire)
##   - Yakınında E: elinde ateşli ok varsa bir tane harcayarak yakar.
##
## Yakıt bitince söner; tekrar yakılabilir.

const GroupCache := preload("res://scripts/group_cache.gd")

var lit: bool = false
var fuel: float = 0.0
var burn_radius: float = 4.2
var burn_dps: float = 1.6
var fuel_seconds: float = 26.0

var _flame: Node3D = null
var _light: OmniLight3D = null
var _wood_mat: StandardMaterial3D = null
var _tick_t: float = 0.0
var _flicker_t: float = 0.0

func _ready() -> void:
	add_to_group("braziers")
	add_to_group("interactable")
	collision_layer = 1
	collision_mask = 0
	_build()
	set_process(true)

func _build() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.34, 0.33, 0.31)
	stone.roughness = 0.95
	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_color = Color(0.28, 0.17, 0.09)
	_wood_mat.roughness = 0.9

	# Gövde: alçak taş kâse
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.3
	bm.height = 0.55
	bm.radial_segments = 12
	bm.material = stone
	bowl.mesh = bm
	bowl.position = Vector3(0.0, 0.28, 0.0)
	add_child(bowl)

	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.42
	rm.outer_radius = 0.5
	rm.rings = 12
	rm.ring_segments = 8
	rm.material = stone
	rim.mesh = rm
	rim.position = Vector3(0.0, 0.55, 0.0)
	add_child(rim)

	for i in 3:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.1, 0.3, 0.1)
		lm.material = stone
		leg.mesh = lm
		var a := TAU * float(i) / 3.0
		leg.position = Vector3(cos(a) * 0.28, 0.1, sin(a) * 0.28)
		leg.rotation_degrees = Vector3(0.0, rad_to_deg(a), 6.0)
		add_child(leg)

	# Odun yığını: yakıldığında alevle birlikte görünür kalır
	for i in 5:
		var log_mesh := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.05
		lm.bottom_radius = 0.06
		lm.height = 0.5
		lm.radial_segments = 6
		lm.material = _wood_mat
		log_mesh.mesh = lm
		var a2 := TAU * float(i) / 5.0
		log_mesh.position = Vector3(cos(a2) * 0.14, 0.58, sin(a2) * 0.14)
		log_mesh.rotation_degrees = Vector3(72.0, rad_to_deg(a2), 0.0)
		add_child(log_mesh)

	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.5
	cs.height = 0.9
	col.shape = cs
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)

func _process(delta: float) -> void:
	if not lit:
		return
	fuel = maxf(0.0, fuel - delta)
	_flicker_t += delta
	if _light:
		_light.light_energy = 2.2 + sin(_flicker_t * 11.0) * 0.35 + sin(_flicker_t * 4.3) * 0.2
	if _flame:
		_flame.scale = Vector3.ONE * (1.0 + sin(_flicker_t * 9.0) * 0.08)
	_tick_t += delta
	if _tick_t >= 0.5:
		_tick_t = 0.0
		_burn_targets(0.5)
	if fuel <= 0.0:
		extinguish()

## Ateşle yakma girişi: ateşli ok ya da elde ateş ocağı ile çağrılır.
func light_with_fire(seconds: float = -1.0) -> void:
	var add := seconds if seconds > 0.0 else fuel_seconds
	if lit:
		fuel = minf(fuel + add, fuel_seconds * 1.6)
		return
	lit = true
	fuel = maxf(fuel, add)
	_build_flame()
	SFX.play_3d_at(SFX.make_fire_whoosh(), global_position, 30.0)

func extinguish() -> void:
	lit = false
	fuel = 0.0
	# Alev/ışık hemen kaldırılır (queue_free bir kare gecikmeli siler; söndüğü
	# an görünmemeli).
	if _flame:
		_flame.free()
		_flame = null
	if _light:
		_light.free()
		_light = null

func _build_flame() -> void:
	_flame = Node3D.new()
	_flame.name = "BrazierFlame"
	_flame.position = Vector3(0.0, 0.72, 0.0)
	add_child(_flame)

	var outer := StandardMaterial3D.new()
	outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer.albedo_color = Color(1.0, 0.45, 0.08, 0.85)
	outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer.emission_enabled = true
	outer.emission = Color(1.0, 0.4, 0.05)
	outer.emission_energy_multiplier = 2.2

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.3
	cm.height = 0.85
	cm.radial_segments = 10
	cm.material = outer
	cone.mesh = cm
	cone.position = Vector3(0.0, 0.4, 0.0)
	_flame.add_child(cone)

	var inner_mat := outer.duplicate() as StandardMaterial3D
	inner_mat.albedo_color = Color(1.0, 0.9, 0.5, 0.9)
	var inner := MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = 0.0
	im.bottom_radius = 0.16
	im.height = 0.5
	im.radial_segments = 8
	im.material = inner_mat
	inner.mesh = im
	inner.position = Vector3(0.0, 0.25, 0.0)
	_flame.add_child(inner)

	_light = OmniLight3D.new()
	_light.name = "BrazierLight"
	_light.light_color = Color(1.0, 0.62, 0.26)
	_light.light_energy = 2.2
	_light.omni_range = 11.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.1, 0.0)
	add_child(_light)

	# Kor parçacıkları: ateşin canlı olduğunu uzaktan belli eder.
	var parts := CPUParticles3D.new()
	parts.name = "BrazierEmbers"
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.6, 0.2)
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.5, 0.1)
	mesh.material = pmat
	parts.mesh = mesh
	parts.amount = 22
	parts.lifetime = 1.3
	parts.direction = Vector3(0.0, 1.0, 0.0)
	parts.spread = 26.0
	parts.initial_velocity_min = 0.5
	parts.initial_velocity_max = 1.6
	parts.gravity = Vector3(0.0, 0.5, 0.0)
	parts.scale_amount_min = 0.4
	parts.scale_amount_max = 1.0
	_flame.add_child(parts)
	parts.position = Vector3(0.0, 0.3, 0.0)

## Yanan alan: çevredeki düşmanlara ve boss'a ateş hasarı verir.
func _burn_targets(dt: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var ids := {}
	for g in ["mine_spiders", "mine_guardians", "night_creatures", "animals", "boss_bear", "eagle_boss"]:
		for n in GroupCache.nodes_in_group(tree, str(g), 0.2):
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			var id := int(n.get_instance_id())
			if ids.has(id):
				continue
			ids[id] = true
			var nd := n as Node3D
			if nd.global_position.distance_to(global_position) > burn_radius:
				continue
			Combat.deliver(n, burn_dps * dt, Combat.DamageType.FIRE, global_position, null)
			if is_instance_valid(n):
				Combat.attach_dot(nd, Combat.DamageType.FIRE, 0.5, 2.0, null)

## E ile yakma: elinde ateşli ok varsa bir tane harcar.
func interact_with_player(player: Node) -> void:
	if lit:
		if player.has_method("_show_toast"):
			player.call("_show_toast", LanguageManager.t("brazier.already_lit"))
		return
	var has_fire: bool = int(player.get("fire_arrow_count")) > 0
	var has_flashlight: bool = int(player.get("flashlight_count")) > 0
	if has_fire:
		player.set("fire_arrow_count", int(player.get("fire_arrow_count")) - 1)
		light_with_fire()
		if player.has_method("_update_bag_ui"):
			player.call("_update_bag_ui")
	elif has_flashlight:
		# Fener ateş tutuşturmaz: oyuncuya doğru yolu göster.
		if player.has_method("_show_toast"):
			player.call("_show_toast", LanguageManager.t("brazier.need_fire"))
	else:
		if player.has_method("_show_toast"):
			player.call("_show_toast", LanguageManager.t("brazier.need_fire"))

## Etkileşim ipucu: oyuncuya ne yapması gerektiğini söyler.
func interact_hint() -> String:
	if lit:
		return LanguageManager.t("brazier.lit")
	return LanguageManager.t("brazier.hint")
