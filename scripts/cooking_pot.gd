extends StaticBody3D
## Kamp ateşi: çiğ eti pişirir. [E] ile et koyulur, COOK_TIME sonra pişmiş et envantere eklenir.

const COOK_TIME := 4.0

var is_cooking := false
var cook_timer := 0.0
var recipe: String = "" # "meat" | "meal"
var flame: MeshInstance3D
var light: OmniLight3D
var steam: GPUParticles3D
var cooking_audio: AudioStreamPlayer3D
var _player: Node3D = null
var _light_check_t: float = 0.0
const POT_LIGHT_RANGE := 18.0

func _ready() -> void:
	_build_visuals()
	cooking_audio = AudioStreamPlayer3D.new()
	cooking_audio.name = "CookingSizzle"
	cooking_audio.stream = SFX.make_cooking_loop()
	cooking_audio.bus = SFX.BUS_AMBIENT
	cooking_audio.max_distance = 14.0
	cooking_audio.volume_db = -11.0
	cooking_audio.autoplay = false
	add_child(cooking_audio)
	cooking_audio.stop()

func _build_visuals() -> void:
	var log_mat := StandardMaterial3D.new()
	log_mat.albedo_color = Color(0.35, 0.22, 0.12)
	var log_mesh := BoxMesh.new()
	log_mesh.size = Vector3(0.09, 0.09, 0.8)
	log_mesh.material = log_mat
	for i in 3:
		var log_mi := MeshInstance3D.new()
		log_mi.mesh = log_mesh
		log_mi.rotation.y = i * TAU / 3.0 + 0.4
		log_mi.position.y = 0.12
		add_child(log_mi)

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.45, 0.43, 0.40)
	for i in 5:
		var stone := MeshInstance3D.new()
		var smesh := SphereMesh.new()
		smesh.radius = 0.11
		smesh.height = 0.18
		smesh.material = stone_mat
		stone.mesh = smesh
		var a := i * TAU / 5.0
		stone.position = Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55)
		add_child(stone)

	flame = MeshInstance3D.new()
	flame.name = "Flame"
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = 0.0
	fmesh.bottom_radius = 0.35
	fmesh.height = 0.8
	fmesh.radial_segments = 10
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.4, 0.08, 0.85)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.35, 0.05)
	fmat.emission_energy_multiplier = 2.2
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmesh.material = fmat
	flame.mesh = fmesh
	flame.position.y = 0.5
	add_child(flame)

	# 3 demir çubuk (tripod) - ocak bunların üstünde
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.28, 0.28, 0.30)
	iron_mat.metallic = 0.85
	iron_mat.roughness = 0.35
	for i in 3:
		var a := i * TAU / 3.0
		var base_pos := Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42)
		var top_pos := Vector3(cos(a) * 0.10, 1.35, sin(a) * 0.10)
		var dir := top_pos - base_pos
		var rod := MeshInstance3D.new()
		var rmesh := CylinderMesh.new()
		rmesh.top_radius = 0.025
		rmesh.bottom_radius = 0.025
		rmesh.height = dir.length()
		rmesh.material = iron_mat
		rod.mesh = rmesh
		rod.position = (base_pos + top_pos) * 0.5
		# Cylinder varsayılan olarak Y ekseninde; yönü hizala
		var y_axis := Vector3.UP
		var d := dir.normalized()
		var axis := y_axis.cross(d)
		if axis.length_squared() > 0.0001:
			axis = axis.normalized()
			var ang := acos(clampf(y_axis.dot(d), -1.0, 1.0))
			rod.basis = Basis(axis, ang)
		add_child(rod)

	var pot_mi := MeshInstance3D.new()
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 0.42
	pmesh.bottom_radius = 0.36
	pmesh.height = 0.3
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.32, 0.34, 0.38)
	pmat.metallic = 0.7
	pmat.roughness = 0.45
	pmesh.material = pmat
	pot_mi.mesh = pmesh
	pot_mi.position.y = 1.45
	add_child(pot_mi)

	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 0.8
	light.omni_range = 7.0
	light.position.y = 1.7
	add_child(light)

	steam = GPUParticles3D.new()
	steam.amount = 10
	steam.lifetime = 1.1
	steam.emitting = false
	steam.position = Vector3(0.0, 1.8, 0.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.0, 0.4, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	steam.process_material = pm
	var steam_mesh := SphereMesh.new()
	steam_mesh.radius = 0.07
	steam_mesh.height = 0.14
	var steam_mat := StandardMaterial3D.new()
	steam_mat.albedo_color = Color(0.9, 0.9, 0.92, 0.3)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mesh.material = steam_mat
	steam.draw_pass_1 = steam_mesh
	add_child(steam)

	# Mutfak simgeleri (patates/mısır)
	var icon := Label3D.new()
	icon.name = "PotIcons"
	icon.text = "🥔  🌽  🍖"
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.font_size = 42
	icon.position = Vector3(0.0, 2.15, 0.0)
	add_child(icon)

	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 0.7
	cshape.height = 1.6
	col.shape = cshape
	col.position.y = 0.8
	add_child(col)

func interact_hint() -> String:
	if is_cooking:
		if recipe == "meal":
			return LanguageManager.t("cooking.hint.cooking_meal")
		return LanguageManager.t("cooking.hint.cooking_meat")
	var p := get_node_or_null("../Player")
	if p == null:
		return ""
	var has_meat := int(p.get("meat_count")) > 0
	var has_meal_ingredients := int(p.get("potato_count")) >= 1 and int(p.get("corn_count")) >= 1
	var has_corn := int(p.get("corn_count")) >= 2
	if has_meal_ingredients:
		return LanguageManager.t("cooking.hint.meal")
	if has_corn:
		return LanguageManager.t("cooking.hint.corn")
	if has_meat:
		return LanguageManager.t("hint.pot")
	return ""

func interact_with_player(player: Node) -> void:
	if is_cooking:
		return
	if player == null:
		return
	# Öncelik: patates+mısır yemeği, sonra 2 mısır, sonra et
	var has_meal_ingredients := int(player.get("potato_count")) >= 1 and int(player.get("corn_count")) >= 1
	var has_corn := int(player.get("corn_count")) >= 2
	var has_meat := int(player.get("meat_count")) > 0
	if has_meal_ingredients:
		player.potato_count = int(player.potato_count) - 1
		player.corn_count = int(player.corn_count) - 1
		if player.has_method("refresh_hud"):
			player.refresh_hud()
		recipe = "meal"
		is_cooking = true
		cook_timer = 0.0
		if cooking_audio and not cooking_audio.playing:
			cooking_audio.play()
		return
	if has_corn:
		player.corn_count = int(player.corn_count) - 2
		if player.has_method("refresh_hud"):
			player.refresh_hud()
		recipe = "meal"
		is_cooking = true
		cook_timer = 0.0
		if cooking_audio and not cooking_audio.playing:
			cooking_audio.play()
		return
	if has_meat and player.has_method("collect_meat"):
		player.collect_meat(-1)
		recipe = "meat"
		is_cooking = true
		cook_timer = 0.0
		if cooking_audio and not cooking_audio.playing:
			cooking_audio.play()

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	# Işık yalnızca oyuncu yakındayken aktif (Forward+ maliyeti)
	_light_check_t -= delta
	if _light_check_t <= 0.0:
		_light_check_t = 0.3
		if light:
			if _player == null or not is_instance_valid(_player):
				_player = get_node_or_null("../Player") as Node3D
			light.visible = _player != null \
				and global_position.distance_squared_to(_player.global_position) < POT_LIGHT_RANGE * POT_LIGHT_RANGE
	if is_cooking:
		cook_timer += delta
		var flick := 1.0 + sin(now * 20.0) * 0.15 + sin(now * 43.0) * 0.08
		if flame:
			flame.scale = Vector3(flick, 1.0 + (flick - 1.0) * 0.6, flick)
		if light:
			light.light_energy = 1.8 * flick
		if cook_timer >= COOK_TIME:
			_finish_cooking()
	else:
		if flame:
			flame.scale = Vector3(0.6 + sin(now * 10.0) * 0.05, 0.55, 0.6)
		if light:
			light.light_energy = 0.8 + sin(now * 13.0) * 0.1
	if steam:
		steam.emitting = is_cooking
	if cooking_audio:
		if is_cooking and not cooking_audio.playing:
			cooking_audio.play()
		elif not is_cooking and cooking_audio.playing:
			cooking_audio.stop()

func _finish_cooking() -> void:
	is_cooking = false
	cook_timer = 0.0
	var p := get_node_or_null("../Player")
	if p == null:
		recipe = ""
		return
	if recipe == "meal":
		if "meal_count" in p:
			p.meal_count = int(p.meal_count) + 1
			if p.has_method("refresh_hud"):
				p.refresh_hud()
			SFX.play_2d(SFX.make_craft_sound())
	elif p.has_method("collect_cooked_meat"):
		p.collect_cooked_meat(1)
	recipe = ""
