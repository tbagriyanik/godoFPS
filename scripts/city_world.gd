extends Node3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)

const MD := preload("res://scripts/model_detail.gd")
const CityNPC := preload("res://scripts/city_npc.gd")
const CityTraffic := preload("res://scripts/city_traffic.gd")
const MapOverlayScript := preload("res://scripts/map_overlay.gd")
const SkySystemScript := preload("res://scripts/world/sky_system.gd")

var _returning_home := false

# Gün/gece döngüsü (city_time: 0.0=gece yarısı, 0.25=sabah, 0.5=öğle, 0.75=akşam)
var city_time: float = 0.3
var city_day_length: float = 300.0 # tam döngü süresi (saniye)
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun: DirectionalLight3D = null
var _lamp_lights: Array[OmniLight3D] = []
var _bulb_mat: StandardMaterial3D = null
var _city_mat_cache: Dictionary = {}
var _player_node: Node3D = null
var sky_system: SkySystem = null
var city_npc
var city_traffic
const LAMP_LIGHT_RANGE := 22.0

func _ready() -> void:
	city_npc = CityNPC.new(self)
	city_traffic = CityTraffic.new(self)
	_setup_city_environment()
	GameSettings.ensure_loaded()
	GraphicsQuality.apply(GameSettings.quality, self)
	sky_system = SkySystemScript.new()
	sky_system.setup(_env, _sun)
	_build_city()
	_update_day_night()
	var player := get_node_or_null("Player")
	var session := get_node_or_null("/root/GameSession")
	if player and session and session.has_method("restore_player"):
		session.restore_player(player)
		player.global_position = Vector3(0.0, 1.0, 5.5)
		if player.has_method("refresh_hud"):
			player.refresh_hud()
	var map_ui = MapOverlayScript.new()
	map_ui.name = "MapUI"
	map_ui.world_half = 62.0
	add_child(map_ui)
	if session:
		session.set("world_load_progress", 1.0)
		session.set("world_ready", true)
		if session.has_method("hide_loading"):
			session.call_deferred("hide_loading")
		if session.has_method("preload_game_scenes"):
			session.call_deferred("preload_game_scenes")

func _get_height(_x: float, _z: float) -> float:
	return 0.0

func _is_in_water(_x: float, _z: float) -> bool:
	return false

## Harita dışına düşen oyuncu için kurtarma noktası (şehre giriş noktası).
func nearest_rescue_point(_from_pos: Vector3) -> Vector3:
	return Vector3(0.0, 1.0, 5.5)

func _process(delta: float) -> void:
	city_time = fmod(city_time + delta / city_day_length, 1.0)
	_update_day_night()
	sky_system.tick(city_time)

# city_time: 0=gece yarısı, 0.25=sabah, 0.5=öğle, 0.75=akşam
func _update_day_night() -> void:
	if _sun == null or _env == null:
		return
	# Aynı faz SkySystem ile uyumlu: 0.25 şafak, 0.5 öğle.
	var sun_t := (city_time - 0.25) * TAU
	var elev := sin(sun_t) # -1 (gece) .. 1 (öğle)
	# Gündüz faktörü: alçak güneşte (şafak/alacakaranlık) yumuşak geçiş
	var day_f := clampf((elev + 0.18) / 0.4, 0.0, 1.0)
	var dusk_f := clampf(1.0 - absf(elev) * 3.0, 0.0, 1.0) * (1.0 if elev > -0.35 else 0.0)

	# Güneş / ay: elev>0 gündüz güneşi, elev<0 ay ışığı (soluk mavi)
	var night_f := 1.0 - day_f
	# Güneş açısı gün boyunca kesintisiz döner; sıçrama sadece gece yarısında olur.
	var yaw := lerpf(-115.0, 115.0, city_time)
	var pitch := -8.0 - 62.0 * elev
	_sun.rotation_degrees = Vector3(pitch, yaw, 0.0)
	if elev >= 0.0:
		# Alçakta turuncu, tepede beyaz-sıcak
		_sun.light_color = Color(1.0, 0.92, 0.78).lerp(Color(1.0, 0.55, 0.28), dusk_f * 0.85)
		_sun.light_energy = 1.15 * day_f
	else:
		_sun.light_color = Color(0.55, 0.68, 1.0)
		_sun.light_energy = 0.32 * night_f

# Gökyüzü renkleri SkySystem tarafından yönetilir (sky_system.tick).
	# Ortam ışığı ve sis
	_env.ambient_light_energy = lerpf(0.14, 0.65, day_f)
	_env.ambient_light_color = Color(0.35, 0.42, 0.6).lerp(Color(0.72, 0.78, 0.9), day_f)
	_env.fog_light_color = Color(0.12, 0.15, 0.25).lerp(Color(0.62, 0.72, 0.84), day_f)
	_env.fog_density = lerpf(0.004, 0.0025, day_f)

	# Sokak lambaları: gece parlar, ampul emissive olur.
	# Işık yalnızca oyuncu yakındayken aktif (Forward+ maliyeti).
	if _player_node == null or not is_instance_valid(_player_node):
		_player_node = get_node_or_null("Player") as Node3D
	var lamp_pp := _player_node.global_position if _player_node else Vector3.INF
	var lamp_range_sq := LAMP_LIGHT_RANGE * LAMP_LIGHT_RANGE
	var lamps_on := night_f > 0.03
	for l in _lamp_lights:
		l.light_energy = 1.7 * night_f
		l.visible = lamps_on and (lamp_pp == Vector3.INF or l.global_position.distance_squared_to(lamp_pp) < lamp_range_sq)
	if _bulb_mat:
		_bulb_mat.emission_enabled = night_f > 0.5
		if _bulb_mat.emission_enabled:
			_bulb_mat.emission = Color(1.0, 0.78, 0.45)
			_bulb_mat.emission_energy_multiplier = 1.6 * night_f

func _return_home_from_city() -> void:
	if _returning_home:
		return
	_returning_home = true
	# Şehir NPC'si ve dükkânı aynı dönüş noktasını kullanır.
	var session := get_node_or_null("/root/GameSession")
	var player := get_node_or_null("Player")
	# Tacir yolculuk ücreti: dönüşte para varsa 10 altın alınır.
	if player and "money" in player and int(player.money) > 0:
		var fee: int = mini(10, int(player.money))
		player.money = int(player.money) - fee
		if player.has_method("refresh_hud"):
			player.refresh_hud()
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	if session and session.has_method("request_main_scene_resume_after_city"):
		session.request_main_scene_resume_after_city()
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "ReturnHomeFade"
	fade_layer.layer = 100
	var fade := ColorRect.new()
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)
	add_child(fade_layer)
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade, "color:a", 1.0, 0.65)
	tween.tween_interval(0.12)
	tween.tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://main.tscn")
	)

func _setup_city_environment() -> void:
	# Şehir haritası kendi gökyüzü, güneşi ve zemini olan bağımsız bir dünya.
	# Sahnedeki mevcut WorldEnvironment'ı kullan; ikinci bir dünya ortamı
	# eklemek sahnedeki ayarları geçersiz kılar ve gereksiz maliyet yaratır.
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null:
		env_node = WorldEnvironment.new()
		env_node.name = "CityEnvironment"
		add_child(env_node)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.68, 0.82, 0.96)
	sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.13)
	sky_mat.ground_horizon_color = Color(0.52, 0.58, 0.62)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.72, 0.78, 0.9)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.72, 0.84)
	env.fog_density = 0.0025
	env_node.environment = env
	_env = env
	_sky_mat = sky_mat

	# Aynı şekilde sahnedeki DirectionalLight3D'ı yeniden kullan.
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "CitySun"
		add_child(sun)
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	_sun = sun

	var ground := StaticBody3D.new()
	ground.name = "CityGround"
	var ground_mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(120.0, 0.25, 120.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.24, 0.34, 0.22)
	ground_mat.roughness = 1.0
	plane.material = ground_mat
	ground_mesh.mesh = plane
	ground_mesh.position.y = -0.14
	ground.add_child(ground_mesh)
	var ground_col := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(120.0, 0.25, 120.0)
	ground_col.shape = ground_shape
	ground_col.position.y = -0.14
	ground.add_child(ground_col)
	add_child(ground)

func _show_notice(text: String) -> void:
	var p := get_node_or_null("Player")
	if p and p.has_method("_show_toast"):
		p._show_toast(text)

# Harita overlay'inin şehir POI'leri: dükkân, eve dönüş NPC'si, panayır.
func map_markers() -> Array:
	var orange := Color(1.0, 0.55, 0.1)
	var out: Array = []
	for pair in [["MerchantShop", "map.shop"], ["CityReturnNpc", "map.return"], ["FairArea", "map.fair"]]:
		var n := get_node_or_null(str(pair[0])) as Node3D
		if n:
			out.append({"pos": n.global_position, "text": LanguageManager.t(str(pair[1])), "color": orange})
	return out

func _build_city() -> void:
	var road_mat := _city_material(Color(0.16, 0.17, 0.19), 0.98)
	var pavement_mat := _city_material(Color(0.48, 0.49, 0.47), 0.9)
	var marking_mat := _city_material(Color(0.88, 0.76, 0.38), 0.8)
	_build_roads(road_mat, pavement_mat, marking_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var house_index := 0
	for house_z: float in [-24.0, -7.0, 7.0, 24.0]:
		for house_x: float in [-29.0, -22.0, -8.0, 8.0, 22.0, 29.0]:
			if absf(house_x) == 8.0 and absf(house_z) == 7.0:
				continue
			_build_residential_house(house_index, Vector3(house_x, 0.0, house_z), rng, pavement_mat)
			house_index += 1

	_build_city_park(Vector3(-8.0, 0.0, 8.0), 4.2)
	_build_city_park(Vector3(8.0, 0.0, -8.0), 4.2)
	_build_city_park(Vector3(-8.0, 0.0, -8.0), 4.2)
	_build_shop()
	_build_return_npc()
	_build_street_lamps()
	city_npc._spawn_pedestrians(rng)
	city_npc._spawn_city_pets(rng)
	city_traffic._spawn_city_vehicles(rng)
	_build_fair_area(rng)

	var city_label := Label3D.new()
	city_label.text = LanguageManager.t("city.name")
	city_label.position = Vector3(0.0, 3.5, 0.0)
	city_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	city_label.font_size = 32
	city_label.modulate = Color(1.0, 0.85, 0.45)
	add_child(city_label)

func _city_material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	# Binalar da artik dokulu: duvar = siva, tas = tas, ahsap = ahsap.
	var key := "%s|%.2f" % [color.to_html(), roughness]
	if _city_mat_cache.has(key):
		return _city_mat_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = MD.noise_albedo("stone", color, 0.09, 0.09)
	material.roughness = roughness
	material.metallic_specular = 0.15
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(2.5, 2.5, 2.5)
	material.normal_enabled = true
	material.normal_texture = MD.noise_normal("stone", 0.1, 1.2)
	material.normal_scale = 0.45
	_city_mat_cache[key] = material
	return material

func _add_city_box(parent: Node, box_name: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.name = box_name
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance

func _build_roads(asphalt: Material, pavement: Material, marking: Material) -> void:
	# Yollar iki araç yan yana geçecek genişlikte; yayalar için yol kenarlarında kaldırım var.
	# Ev çevresindeki kaldırımlar da (bkz. _build_house_sidewalk) korunur.
	for street_z: float in [-16.0, 0.0, 16.0]:
		var width := 6.0
		_add_city_box(self, "StreetZ_%s" % street_z, Vector3(82.0, 0.05, width), Vector3(0.0, 0.025, street_z), asphalt)
		for side: float in [-1.0, 1.0]:
			var sidewalk_z := street_z + side * (width * 0.5 + 0.7)
			_add_city_box(self, "SidewalkZ_%s_%s" % [street_z, side], Vector3(82.0, 0.12, 1.4), Vector3(0.0, 0.07, sidewalk_z), pavement)
		for x in range(-36, 37, 8):
			if absf(float(x)) < 4.0 or absf(absf(float(x)) - 16.0) < 4.0:
				continue
			_add_city_box(self, "CenterMarkZ_%s_%s" % [street_z, x], Vector3(2.2, 0.015, 0.09), Vector3(float(x), 0.058, street_z), marking)

	for street_x: float in [-16.0, 0.0, 16.0]:
		var width := 6.0
		_add_city_box(self, "StreetX_%s" % street_x, Vector3(width, 0.05, 82.0), Vector3(street_x, 0.03, 0.0), asphalt)
		for side: float in [-1.0, 1.0]:
			var sidewalk_x := street_x + side * (width * 0.5 + 0.7)
			_add_city_box(self, "SidewalkX_%s_%s" % [street_x, side], Vector3(1.4, 0.12, 82.0), Vector3(sidewalk_x, 0.07, 0.0), pavement)
		for z in range(-36, 37, 8):
			if absf(float(z)) < 4.0 or absf(absf(float(z)) - 16.0) < 4.0:
				continue
			_add_city_box(self, "CenterMarkX_%s_%s" % [street_x, z], Vector3(0.09, 0.015, 2.2), Vector3(street_x, 0.063, float(z)), marking)

func _build_house_sidewalk(house: Node, width: float, depth: float, pavement: Material) -> void:
	# Kaldırım yollar boyunca uzanmaz; sadece evin önü, arkası ve yanlarında olur.
	# Evin child'ı olduğu için evin dönüşüyle birlikte yönelir.
	var m := 1.0
	var walk_y := 0.07
	_add_city_box(house, "SidewalkFront", Vector3(width + m * 2.0, 0.12, m), Vector3(0.0, walk_y, depth * 0.5 + m * 0.5), pavement)
	_add_city_box(house, "SidewalkBack", Vector3(width + m * 2.0, 0.12, m), Vector3(0.0, walk_y, -depth * 0.5 - m * 0.5), pavement)
	for side: float in [-1.0, 1.0]:
		_add_city_box(house, "SidewalkSide_%s" % side, Vector3(m, 0.12, depth), Vector3(side * (width * 0.5 + m * 0.5), walk_y, 0.0), pavement)

func _build_residential_house(index: int, at: Vector3, rng: RandomNumberGenerator, pavement: Material) -> void:
	var wall_colors := [
		Color(0.78, 0.66, 0.52), Color(0.62, 0.72, 0.74),
		Color(0.76, 0.55, 0.43), Color(0.66, 0.7, 0.55),
		Color(0.82, 0.77, 0.64), Color(0.62, 0.58, 0.68),
	]
	var roof_colors := [
		Color(0.28, 0.12, 0.1), Color(0.16, 0.22, 0.29),
		Color(0.35, 0.2, 0.12), Color(0.2, 0.27, 0.2),
	]
	var width := rng.randf_range(5.0, 5.8)
	var depth := rng.randf_range(4.5, 5.1)
	var height := rng.randf_range(4.5, 5.4)
	var wall_mat := _city_material(wall_colors[index % wall_colors.size()])
	var roof_mat := _city_material(roof_colors[index % roof_colors.size()])
	var trim_mat := _city_material(Color(0.25, 0.16, 0.1))
	var stone_mat := _city_material(Color(0.38, 0.37, 0.34))
	var glass_mat := MD.glass_material(Color(0.28, 0.55, 0.68, 0.5))
	var door_mat := _city_material(Color(0.22, 0.1, 0.055))

	var house := StaticBody3D.new()
	house.name = "House_%02d" % index
	house.position = at
	house.rotation.y = PI if at.z > 0.0 else 0.0
	var collision := CollisionShape3D.new()
	var collision_shape := BoxShape3D.new()
	collision_shape.size = Vector3(width, height + 1.0, depth)
	collision.shape = collision_shape
	collision.position.y = (height + 1.0) * 0.5
	house.add_child(collision)
	add_child(house)
	_build_house_sidewalk(house, width, depth, pavement)

	_add_city_box(house, "StoneFoundation", Vector3(width + 0.25, 0.35, depth + 0.25), Vector3(0.0, 0.18, 0.0), stone_mat)
	_add_city_box(house, "Facade", Vector3(width, height, depth), Vector3(0.0, height * 0.5 + 0.35, 0.0), wall_mat)
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(width + 0.8, 1.25, depth + 0.8)
	roof_mesh.material = roof_mat
	var roof := MeshInstance3D.new()
	roof.name = "PitchedRoof"
	roof.mesh = roof_mesh
	roof.position = Vector3(0.0, height + 1.05, 0.0)
	house.add_child(roof)
	_add_city_box(house, "FrontEave", Vector3(width + 0.45, 0.18, 0.24), Vector3(0.0, height + 0.2, depth * 0.5 + 0.14), trim_mat)

	for column_x: float in [-width * 0.43, width * 0.43]:
		_add_city_box(house, "FacadeColumn", Vector3(0.16, height - 0.5, 0.18), Vector3(column_x, height * 0.5 + 0.35, depth * 0.5 + 0.1), trim_mat)

	for storey in 2:
		var window_y := 1.55 + float(storey) * 2.05
		for window_side: float in [-1.0, 1.0]:
			var window_x := window_side * width * 0.27
			var window_z := depth * 0.5 + 0.13
			_add_city_box(house, "WindowFrame", Vector3(1.15, 1.05, 0.16), Vector3(window_x, window_y, window_z), trim_mat)
			_add_city_box(house, "WindowGlass", Vector3(0.86, 0.76, 0.08), Vector3(window_x, window_y, window_z + 0.1), glass_mat)
			_add_city_box(house, "WindowMullion", Vector3(0.07, 0.78, 0.09), Vector3(window_x, window_y, window_z + 0.16), stone_mat)
			_add_city_box(house, "WindowSill", Vector3(1.3, 0.12, 0.28), Vector3(window_x, window_y - 0.58, window_z + 0.13), stone_mat)

	_add_city_box(house, "DoorFrame", Vector3(1.15, 2.25, 0.2), Vector3(0.0, 1.48, depth * 0.5 + 0.13), trim_mat)
	_add_city_box(house, "FrontDoor", Vector3(0.88, 2.0, 0.12), Vector3(0.0, 1.38, depth * 0.5 + 0.25), door_mat)
	var door_handle := SphereMesh.new()
	door_handle.radius = 0.07
	door_handle.height = 0.14
	door_handle.material = _city_material(Color(0.88, 0.68, 0.3), 0.25)
	var handle := MeshInstance3D.new()
	handle.mesh = door_handle
	handle.position = Vector3(0.28, 1.42, depth * 0.5 + 0.34)
	house.add_child(handle)
	_add_city_box(house, "FrontStep", Vector3(1.5, 0.18, 0.55), Vector3(0.0, 0.1, depth * 0.5 + 0.4), stone_mat)

	if index % 3 == 0:
		var balcony_y := 2.72
		var balcony_z := depth * 0.5 + 0.62
		_add_city_box(house, "BalconyFloor", Vector3(2.7, 0.16, 0.9), Vector3(0.0, balcony_y, balcony_z), stone_mat)
		_add_city_box(house, "BalconyRail", Vector3(2.7, 0.09, 0.1), Vector3(0.0, balcony_y + 0.48, balcony_z + 0.39), trim_mat)
		for rail_x: float in [-1.25, -0.8, -0.35, 0.35, 0.8, 1.25]:
			_add_city_box(house, "Baluster", Vector3(0.07, 0.48, 0.07), Vector3(rail_x, balcony_y + 0.24, balcony_z + 0.39), trim_mat)

	_add_city_box(house, "Chimney", Vector3(0.55, 1.45, 0.58), Vector3(width * 0.3, height + 1.75, -depth * 0.22), stone_mat)
	_add_city_box(house, "ChimneyCap", Vector3(0.75, 0.14, 0.78), Vector3(width * 0.3, height + 2.5, -depth * 0.22), trim_mat)

	# Köşe taşları (quoin): duvarların köşelerinde taş blok dizisi.
	var quoin_mat := _city_material(Color(0.62, 0.6, 0.56))
	for corner_x: float in [-width * 0.5 + 0.12, width * 0.5 - 0.12]:
		var row := 0
		while row < int(height / 0.45):
			var qy := 0.35 + 0.45 * float(row) + 0.22
			if qy < height + 0.3:
				for corner_z: float in [-depth * 0.5 + 0.12, depth * 0.5 - 0.12]:
					_add_city_box(house, "Quoin_%s_%d" % [corner_x, row],
						Vector3(0.34, 0.4, 0.34), Vector3(corner_x, qy, corner_z), quoin_mat)
			row += 1

	# Çatı sırtı (ridge) ve çatı olukları.
	_add_city_box(house, "RoofRidge", Vector3(width + 0.9, 0.16, 0.3),
		Vector3(0.0, height + 1.63, 0.0), trim_mat)
	for eave_side: float in [-1.0, 1.0]:
		_add_city_box(house, "Gutter_%s" % eave_side, Vector3(width + 0.85, 0.12, 0.16),
			Vector3(0.0, height + 0.16, eave_side * (depth * 0.5 + 0.42)), trim_mat)

	# Kapı üstü sundurma + iki sütun.
	var porch_z := depth * 0.5 + 0.42
	_add_city_box(house, "PorchRoof", Vector3(2.3, 0.16, 0.95), Vector3(0.0, 2.32, porch_z), roof_mat)
	for px: float in [-1.05, 1.05]:
		_add_city_box(house, "PorchPost", Vector3(0.16, 2.2, 0.16), Vector3(px, 1.2, porch_z + 0.34), trim_mat)

	# Penjantlar (kanatlar) ve kapı üstü lamba.
	var shutter_mat := _city_material(Color(0.24, 0.32, 0.36))
	for storey in 2:
		var window_y := 1.55 + float(storey) * 2.05
		for window_side: float in [-1.0, 1.0]:
			var window_x := window_side * width * 0.27
			for shutter_side: float in [-1.0, 1.0]:
				_add_city_box(house, "WindowShutter",
					Vector3(0.34, 1.0, 0.07),
					Vector3(window_x + shutter_side * 0.78, window_y, depth * 0.5 + 0.2), shutter_mat)

	# Bahçe saksısı ve çalı.
	var planter_mat := _city_material(Color(0.4, 0.28, 0.2))
	var bush_mat := MD.fur_material(Color(0.22, 0.38, 0.2), 0.95)
	_add_city_box(house, "Planter", Vector3(0.7, 0.34, 0.5), Vector3(-width * 0.42, 0.5, depth * 0.5 + 0.45), planter_mat)
	var bush := MD.soft_sphere(0.3, 0.55, bush_mat, 16, 10)
	bush.name = "Bush"
	bush.position = Vector3(-width * 0.42, 0.9, depth * 0.5 + 0.45)
	bush.scale = Vector3(1.0, 0.85, 1.0)
	house.add_child(bush)

	# Kapı lambası (sıcak ışık).
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 0.9
	lamp.omni_range = 3.4
	lamp.position = Vector3(0.0, 2.1, depth * 0.5 + 0.5)
	house.add_child(lamp)
	var lamp_body := MD.soft_sphere(0.11, 0.2, MD.metal_material(Color(0.2, 0.16, 0.1), 0.4), 14, 8)
	lamp_body.name = "DoorLamp"
	lamp_body.position = Vector3(0.0, 2.12, depth * 0.5 + 0.42)
	house.add_child(lamp_body)

func _build_shop() -> void:
	var shop := StaticBody3D.new()
	shop.name = "MerchantShop"
	shop.set_script(load("res://scripts/city_shop.gd"))
	shop.position = Vector3(8.0, 0.0, 8.0)
	shop.rotation.y = -PI * 0.5
	var wall_mat := _city_material(Color(0.72, 0.48, 0.27))
	var trim_mat := _city_material(Color(0.22, 0.12, 0.07))
	var awning_colors := [_city_material(Color(0.7, 0.12, 0.1)), _city_material(Color(0.96, 0.84, 0.61))]
	var glass_mat := MD.glass_material(Color(0.24, 0.56, 0.68, 0.55))
	var wood_mat := MD.wood_material(Color(0.45, 0.3, 0.16), 0.85)
	var stone_mat := MD.stone_material(Color(0.5, 0.48, 0.44), 0.95)
	var shop_size := Vector3(5.6, 3.4, 4.6)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = shop_size
	collision.shape = shape
	collision.position.y = shop_size.y * 0.5
	shop.add_child(collision)
	_add_city_box(shop, "ShopFacade", shop_size, Vector3(0.0, shop_size.y * 0.5, 0.0), wall_mat)
	_add_city_box(shop, "ShopBase", Vector3(5.9, 0.32, 4.9), Vector3(0.0, 0.16, 0.0), trim_mat)
	_add_city_box(shop, "ShopRoof", Vector3(6.2, 0.28, 5.2), Vector3(0.0, 3.55, 0.0), trim_mat)
	_add_city_box(shop, "ShopDoor", Vector3(1.0, 2.2, 0.16), Vector3(0.0, 1.25, 2.39), trim_mat)
	_add_city_box(shop, "ShopDoorPanel", Vector3(0.7, 0.9, 0.06), Vector3(0.0, 1.6, 2.49), wood_mat)
	_add_city_box(shop, "ShopStep", Vector3(1.5, 0.14, 0.5), Vector3(0.0, 0.07, 2.7), stone_mat)
	for x: float in [-1.55, 1.55]:
		_add_city_box(shop, "ShopWindowFrame", Vector3(1.35, 1.4, 0.14), Vector3(x, 1.8, 2.39), trim_mat)
		_add_city_box(shop, "ShopWindowGlass", Vector3(1.1, 1.15, 0.08), Vector3(x, 1.8, 2.49), glass_mat)
		_add_city_box(shop, "ShopWindowSill", Vector3(1.45, 0.1, 0.22), Vector3(x, 1.05, 2.45), stone_mat)
		# Tezgah: camın önündeki masa ve üstündeki kasa
		_add_city_box(shop, "CounterTop", Vector3(1.5, 0.1, 0.4), Vector3(x, 0.95, 2.65), wood_mat)
		_add_city_box(shop, "CounterBase", Vector3(1.4, 0.9, 0.34), Vector3(x, 0.5, 2.65), trim_mat)
		_add_city_box(shop, "Crate", Vector3(0.42, 0.34, 0.36), Vector3(x + 0.4, 1.17, 2.65), wood_mat)
	# Sundurma direkleri
	for x: float in [-2.5, 2.5]:
		_add_city_box(shop, "AwningPost", Vector3(0.14, 2.6, 0.14), Vector3(x, 1.3, 3.2), trim_mat)
	# Tabelâ levhası
	_add_city_box(shop, "SignBoard", Vector3(2.6, 0.42, 0.1), Vector3(0.0, 3.05, 2.6), wood_mat)
	for i in 8:
		var stripe := _add_city_box(shop, "AwningStripe", Vector3(0.7, 0.18, 1.0), Vector3(-2.45 + float(i) * 0.7, 2.75, 2.8), awning_colors[i % 2])
		stripe.rotation.x = -0.12
	var shop_sign := Label3D.new()
	shop_sign.text = LanguageManager.t("city.shop")
	shop_sign.position = Vector3(0.0, 3.15, 2.62)
	shop_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shop_sign.font_size = 28
	shop_sign.modulate = Color(1.0, 0.85, 0.45)
	shop.add_child(shop_sign)

	var shop_icon := Label3D.new()
	shop_icon.text = "🛒"
	shop_icon.position = Vector3(0.0, 3.75, 2.62)
	shop_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shop_icon.font_size = 56
	shop.add_child(shop_icon)
	add_child(shop)

func _build_return_npc() -> void:
	var return_npc := StaticBody3D.new()
	return_npc.name = "CityReturnNpc"
	return_npc.set_script(load("res://scripts/city_return_npc.gd"))
	return_npc.position = Vector3(-4.0, 0.0, 1.8)
	var coat_mat := _city_material(Color(0.2, 0.36, 0.58))
	var skin_mat := _city_material(Color(0.76, 0.55, 0.42))
	var trim_mat := _city_material(Color(0.12, 0.1, 0.08))
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.3
	body_mesh.height = 1.15
	body_mesh.material = coat_mat
	body.mesh = body_mesh
	body.position.y = 0.78
	return_npc.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head_mesh.material = skin_mat
	head.mesh = head_mesh
	head.position.y = 1.5
	return_npc.add_child(head)
	var hair := MeshInstance3D.new()
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.225
	hair_mesh.height = 0.23
	hair_mesh.material = trim_mat
	hair.mesh = hair_mesh
	hair.position = Vector3(0.0, 1.68, 0.0)
	return_npc.add_child(hair)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.7
	collision.shape = shape
	collision.position.y = 0.85
	return_npc.add_child(collision)
	var label := Label3D.new()
	label.text = LanguageManager.t("city.return_npc_title")
	label.position = Vector3(0.0, 2.0, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 18
	return_npc.add_child(label)
	add_child(return_npc)

func _build_street_lamps() -> void:
	var pole_mat := _city_material(Color(0.12, 0.13, 0.15), 0.45)
	var bulb_mat := _city_material(Color(1.0, 0.82, 0.48), 0.25)
	for at in [Vector3(-4.2, 0.0, -4.2), Vector3(4.2, 0.0, -4.2), Vector3(-4.2, 0.0, 4.2), Vector3(4.2, 0.0, 4.2), Vector3(-19.0, 0.0, -19.0), Vector3(19.0, 0.0, 19.0)]:
		var lamp := Node3D.new()
		lamp.name = "StreetLamp"
		lamp.position = at
		var pole := CylinderMesh.new()
		pole.top_radius = 0.045
		pole.bottom_radius = 0.08
		pole.height = 4.2
		pole.material = pole_mat
		var post := MeshInstance3D.new()
		post.mesh = pole
		post.position.y = 2.1
		lamp.add_child(post)
		_add_city_box(lamp, "LampArm", Vector3(0.8, 0.07, 0.07), Vector3(0.34, 4.05, 0.0), pole_mat)
		var bulb := MeshInstance3D.new()
		var bulb_mesh := SphereMesh.new()
		bulb_mesh.radius = 0.16
		bulb_mesh.height = 0.32
		bulb_mesh.material = bulb_mat
		bulb.mesh = bulb_mesh
		bulb.position = Vector3(0.65, 3.9, 0.0)
		lamp.add_child(bulb)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.78, 0.46)
		light.light_energy = 0.0
		light.omni_range = 7.0
		light.position = Vector3(0.65, 3.8, 0.0)
		lamp.add_child(light)
		_lamp_lights.append(light)
		_bulb_mat = bulb_mat
		add_child(lamp)

func _build_fair_area(_rng: RandomNumberGenerator) -> void:
	var base := Vector3(0.0, 0.0, 26.0)
	var fair := Node3D.new()
	fair.name = "FairArea"
	fair.position = base
	add_child(fair)

	var wood := _city_material(Color(0.55, 0.35, 0.2), 0.9)
	var cloth_red := _city_material(Color(0.85, 0.2, 0.2), 0.85)
	var cloth_white := _city_material(Color(0.95, 0.93, 0.88), 0.85)
	var dark := _city_material(Color(0.18, 0.14, 0.12), 0.9)

	# Zemin platform
	_add_city_box(fair, "FairFloor", Vector3(10.0, 0.12, 8.0), Vector3(0.0, 0.06, 0.0), _city_material(Color(0.35, 0.28, 0.2), 0.95))

	# Balon patlatma standı
	var booth := Node3D.new()
	booth.name = "BalloonBooth"
	booth.position = Vector3(0.0, 0.0, -1.5)
	fair.add_child(booth)
	_add_city_box(booth, "Counter", Vector3(4.2, 0.9, 1.0), Vector3(0.0, 0.45, 0.0), wood)
	_add_city_box(booth, "BackBoard", Vector3(4.2, 2.2, 0.15), Vector3(0.0, 1.5, -0.55), dark)
	for i in 4:
		var pole_x := -1.8 + float(i) * 1.2
		_add_city_box(booth, "Pole", Vector3(0.1, 2.4, 0.1), Vector3(pole_x, 1.2, 0.2), wood)
	# Tente şeritleri
	for i in 6:
		var stripe := _add_city_box(booth, "Stripe", Vector3(0.72, 0.18, 1.2), Vector3(-1.8 + float(i) * 0.72, 2.45, -0.1), cloth_red if i % 2 == 0 else cloth_white)
		stripe.rotation.x = -0.18

	# Tabela
	var sign_label := Label3D.new()
	sign_label.text = _tr("city.fair_name")
	sign_label.position = Vector3(0.0, 2.9, 0.2)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font_size = 30
	sign_label.modulate = Color(1.0, 0.9, 0.3)
	sign_label.outline_size = 8
	fair.add_child(sign_label)

	# Balonlar (arka panoya dizili)
	var colors := [Color(0.95,0.2,0.2), Color(0.2,0.7,1.0), Color(0.2,0.9,0.35), Color(1.0,0.85,0.2), Color(0.9,0.4,0.9), Color(1.0,0.55,0.2)]
	var idx := 0
	for row in 2:
		for col_i in 5:
			var bpos := base + Vector3(-1.6 + float(col_i) * 0.8, 1.2 + float(row) * 0.7, -2.0)
			_spawn_balloon(fair, bpos - base, colors[idx % colors.size()])
			idx += 1

	# Dekor: bayrak ipi
	for i in 7:
		var flag := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.25, 0.35, 0.02)
		fm.material = cloth_red if i % 2 == 0 else _city_material(Color(0.2, 0.6, 1.0), 0.85)
		flag.mesh = fm
		flag.position = Vector3(-2.4 + float(i) * 0.8, 2.75, 0.8)
		flag.rotation.z = 0.2
		fair.add_child(flag)
	_add_city_box(fair, "FlagLine", Vector3(5.2, 0.03, 0.03), Vector3(0.0, 2.9, 0.8), dark)

	# Küçük ödül masası
	_add_city_box(fair, "PrizeTable", Vector3(1.4, 0.75, 0.8), Vector3(3.0, 0.38, 0.8), wood)
	var prize_label := Label3D.new()
	prize_label.text = _tr("city.fair_prize")
	prize_label.position = Vector3(3.0, 1.1, 0.8)
	prize_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prize_label.font_size = 20
	prize_label.modulate = Color(0.9, 1.0, 0.8)
	fair.add_child(prize_label)

func _spawn_balloon(parent: Node3D, local_pos: Vector3, color: Color) -> void:
	var b := StaticBody3D.new()
	b.set_script(load("res://scripts/balloon.gd"))
	b.position = local_pos
	b.name = "Balloon"
	parent.add_child(b)

	var mesh_root := Node3D.new()
	mesh_root.name = "Mesh"
	b.add_child(mesh_root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.35
	var balloon := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.22
	bm.height = 0.56
	bm.material = mat
	balloon.mesh = bm
	balloon.position = Vector3(0.0, 0.0, 0.0)
	mesh_root.add_child(balloon)

	var knot := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = 0.01
	km.bottom_radius = 0.03
	km.height = 0.06
	km.material = mat
	knot.mesh = km
	knot.position = Vector3(0.0, -0.3, 0.0)
	mesh_root.add_child(knot)

	var string_mesh := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.008
	sm.bottom_radius = 0.008
	sm.height = 0.35
	sm.material = _city_material(Color(0.9, 0.9, 0.85), 0.9)
	string_mesh.mesh = sm
	string_mesh.position = Vector3(0.0, -0.5, 0.0)
	mesh_root.add_child(string_mesh)

	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.24
	col.shape = sh
	col.name = "CollisionShape3D"
	b.add_child(col)

func _build_city_park(center: Vector3, radius: float) -> void:
	var grass := MeshInstance3D.new(); var gm := CylinderMesh.new(); gm.top_radius = radius; gm.bottom_radius = radius; gm.height = 0.08
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color(0.18, 0.42, 0.2); gm.material = gmat; grass.mesh = gm; grass.position = center + Vector3(0.0, 0.04, 0.0); add_child(grass)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var tree := MeshInstance3D.new(); var trunk := CylinderMesh.new(); trunk.top_radius = 0.12; trunk.bottom_radius = 0.16; trunk.height = 1.1
		var trunk_mat := StandardMaterial3D.new(); trunk_mat.albedo_color = Color(0.28, 0.15, 0.07); trunk.material = trunk_mat; tree.mesh = trunk; tree.position = center + Vector3(cos(a) * radius * 0.72, 0.55, sin(a) * radius * 0.72); add_child(tree)
		var crown := MeshInstance3D.new(); var crown_mesh := SphereMesh.new(); crown_mesh.radius = 0.65; crown_mesh.height = 1.3; var leaf_mat := StandardMaterial3D.new(); leaf_mat.albedo_color = Color(0.15, 0.38, 0.16); crown_mesh.material = leaf_mat; crown.mesh = crown_mesh; crown.position = tree.position + Vector3(0.0, 0.7, 0.0); add_child(crown)
	var bench_mat := StandardMaterial3D.new(); bench_mat.albedo_color = Color(0.36, 0.2, 0.09)
	for zoff in [-1.2, 1.2]:
		var bench := MeshInstance3D.new(); var bench_mesh := BoxMesh.new(); bench_mesh.size = Vector3(2.0, 0.18, 0.45); bench_mesh.material = bench_mat; bench.mesh = bench_mesh; bench.position = center + Vector3(0.0, 0.45, zoff); add_child(bench)
