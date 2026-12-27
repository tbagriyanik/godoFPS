@tool
class_name WorldBuilder
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const NatureModels := preload("res://scripts/nature_models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const MapLookScript := preload("res://scripts/world/map_look.gd")
const SteamEmitter := preload("res://scripts/steam_emitter.gd")

var gen: WorldGen
var water_material: ShaderMaterial = null

## Su dalgalanma ayarları: eşzamanlı dalga sayısı ve ömrü (saniye).
const RIPPLE_MAX := 12
const WATER_LEVEL := -0.35

## Yağmur damgaları dalgaları için: timer ve etkileşim pozisyonları
var _rain_ripple_timer: float = 0.0
var _rain_impact_positions: Array[Vector2] = []
const RAIN_RIPPLE_INTERVAL := 0.15  # Yağmurdan dalga oluşturma aralığı (saniye)
# Mantarlar oyuncu gövdesiyle (katman 1) çarpışmaz; etkileşim ray'i bu katmanı tarar.
const MUSHROOM_LAYER := 1 << 1

## Su yüzeyindeki dalgalanmaları takip eder: {position: Vector2, strength: float, age: float}
var _water_ripples: Array = []
var _water_ripple_timer: float = 0.0
var _water_had_source: bool = false

func _init(g: WorldGen) -> void:
	gen = g
func _make_tile_texture() -> Texture2D:
	var size = 128
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base = Color(0.78, 0.42, 0.28, 1.0)
	var grout = Color(0.42, 0.24, 0.16, 1.0)
	img.fill(base)
	var rows = 8
	var cols = 4
	var tile_h = int(float(size) / float(rows))
	var tile_w = int(float(size) / float(cols))
	for y in size:
		for x in size:
			var row = int(float(y) / float(tile_h))
			var offset = 0
			if row % 2 == 1:
				offset = int(tile_w / 2.0)
			var local_x = (x + offset) % size
			var local_y = y % tile_h
			var local_col = local_x % tile_w
			var edge = 2
			var on_grout = local_y < edge or local_y >= tile_h - edge or local_col < edge or local_col >= tile_w - edge
			if on_grout:
				img.set_pixel(x, y, grout)
			else:
				# Hafif ton varyasyonu
				var n = fmod(sin(float(x * 17 + y * 31 + row * 13)) * 43758.5453, 1.0)
				var shade = 0.96 + 0.08 * n
				img.set_pixel(x, y, Color(base.r * shade, base.g * shade, base.b * shade, 1.0))
	return ImageTexture.create_from_image(img)

func _apply_wall_textures() -> void:
	# gen sahne köküdür (Main); Building onun altındadır. "../" kökün
	# dışına çıktığı için bu yol hep null döner, doku hiç uygulanmazdı.
	var walls = gen.get_node_or_null("Building/Walls")
	if walls == null:
		return
	var shader = load("res://shaders/wall_plaster.gdshader")
	var mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("base_color", Color(0.85, 0.82, 0.78, 1))
	mat.set_shader_parameter("line_color", Color(0.72, 0.69, 0.64, 1))
	mat.set_shader_parameter("tile_u", 2.2)
	mat.set_shader_parameter("tile_v", 4.4)
	mat.set_shader_parameter("mortar", 0.025)
	# Tüm duvar meshlerine uygula
	for wall in walls.get_children():
		for child in wall.get_children():
			if child is MeshInstance3D:
				child.material_override = mat

func _build_cooking_pot() -> void:
	var pot = StaticBody3D.new()
	pot.name = "CookingPot"
	pot.set_script(load("res://scripts/cooking_pot.gd"))
	pot.position = Vector3(3.4, 0.0, -8.2)
	gen.add_child(pot)

func _build_basketball() -> void:
	# Mini basketbol sahası: direk + pota tahtası + çember + top
	var court = Node3D.new()
	court.name = "Basketball"

	var pole_pos = Vector3(-10.0, 0.0, -2.0)
	pole_pos.y = _get_height(pole_pos.x, pole_pos.z)
	# Çembere dönük yön (saha ortasına/spawna doğru)
	var to_center = Vector3(-pole_pos.x, 0.0, -pole_pos.z).normalized()
	var rim_pos = pole_pos + to_center * 0.55 + Vector3(0.0, 2.85, 0.0)

	# Zemin çizgisi (basit çember)
	var line_mi = MeshInstance3D.new()
	var line_mesh = TorusMesh.new()
	line_mesh.inner_radius = 1.6
	line_mesh.outer_radius = 1.62
	line_mesh.rings = 48
	line_mesh.ring_segments = 6
	var line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.5)
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mesh.material = line_mat
	line_mi.mesh = line_mesh
	line_mi.position = Vector3(pole_pos.x + to_center.x * 1.4, pole_pos.y + 0.02, pole_pos.z + to_center.z * 1.4)
	court.add_child(line_mi)

	# Direk
	var pole = StaticBody3D.new()
	pole.position = pole_pos
	var pole_mi = MeshInstance3D.new()
	var pole_mesh = CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.09
	pole_mesh.height = 3.3
	var pole_mat = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.35, 0.37, 0.42)
	pole_mat.metallic = 0.6
	pole_mat.roughness = 0.4
	pole_mesh.material = pole_mat
	pole_mi.mesh = pole_mesh
	pole_mi.position.y = 1.65
	pole.add_child(pole_mi)
	var pole_col = CollisionShape3D.new()
	var pole_cs = CylinderShape3D.new()
	pole_cs.radius = 0.1
	pole_cs.height = 3.3
	pole_col.shape = pole_cs
	pole_col.position.y = 1.65
	pole.add_child(pole_col)
	court.add_child(pole)

	# Pota tahtası (çemberin arkasında)
	var board_pos = rim_pos + to_center * -0.28 + Vector3(0.0, 0.35, 0.0)
	var board = StaticBody3D.new()
	board.transform = Transform3D(Basis.looking_at(to_center, Vector3.UP), board_pos)
	var board_size = Vector3(1.15, 0.75, 0.05)
	var board_mi = MeshInstance3D.new()
	var board_mesh = BoxMesh.new()
	board_mesh.size = board_size
	var board_mat = StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.92, 0.92, 0.95)
	board_mesh.material = board_mat
	board_mi.mesh = board_mesh
	board.add_child(board_mi)
	var board_col = CollisionShape3D.new()
	var board_cs = BoxShape3D.new()
	board_cs.size = board_size
	board_col.shape = board_cs
	board.add_child(board_col)
	court.add_child(board)

	# Çember (rim)
	var rim = MeshInstance3D.new()
	var rim_mesh = TorusMesh.new()
	rim_mesh.inner_radius = 0.21
	rim_mesh.outer_radius = 0.28
	rim_mesh.rings = 24
	rim_mesh.ring_segments = 10
	var rim_mat = StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.95, 0.45, 0.10)
	rim_mat.metallic = 0.4
	rim_mat.roughness = 0.5
	rim_mesh.material = rim_mat
	rim.mesh = rim_mesh
	rim.position = rim_pos
	court.add_child(rim)

	# Skor bölgesi: çemberin hemen altındaki silindir; top aşağı geçerse sayı
	var score_zone = Area3D.new()
	score_zone.collision_layer = 0
	score_zone.collision_mask = 1
	var sz_col = CollisionShape3D.new()
	var sz_cs = CylinderShape3D.new()
	sz_cs.radius = 0.42
	sz_cs.height = 0.55
	sz_col.shape = sz_cs
	score_zone.add_child(sz_col)
	score_zone.position = rim_pos + Vector3(0.0, -0.32, 0.0)
	court.add_child(score_zone)
	score_zone.body_entered.connect(_on_basketball_score_zone)

	gen.add_child(court)

	# Top: sahanın ortasında, yere yakın
	var ball = RigidBody3D.new()
	ball.set_script(load("res://scripts/basketball.gd"))
	ball.add_to_group("basketball")
	ball.add_to_group("physics_objects")
	ball.position = rim_pos + to_center * 1.3
	ball.position.y = _get_height(ball.position.x, ball.position.z) + 0.25
	gen.add_child(ball)

	# Pota zili sesi
	var bell = AudioStreamPlayer3D.new()
	bell.stream = SFX.make_ding()
	bell.bus = SFX.BUS_SFX
	bell.max_distance = 18.0
	bell.volume_db = -4.0
	bell.position = rim_pos
	court.add_child(bell)
	court.set_meta("bell", bell)

func _on_basketball_score_zone(body: Node) -> void:
	if not (body is RigidBody3D) or not body.is_in_group("basketball"):
		return
	# Yalnızca yukarıdan aşağı geçiş sayı sayılır
	if body.linear_velocity.y > -0.8:
		return
	var court = gen.get_node_or_null("Basketball")
	var bell: AudioStreamPlayer3D = null
	if court:
		bell = court.get_meta("bell") as AudioStreamPlayer3D
	if bell:
		bell.play()
	gen.score += 2
	gen._update_score_label()
	gen._show_notice(gen._tr("notice.basket") % 2)

func _build_house_furniture() -> void:
	# Ev içi mobilyalar (Building (0,-14) merkezli, iç alan x:-4..4, z:-18..-10)
	var chest: StaticBody3D = load("res://scripts/chest.gd").new()
	chest.name = "Chest"
	chest.position = Vector3(-2.6, 0.0, -16.8)
	gen.add_child(chest)

	var bed: StaticBody3D = load("res://scripts/bed.gd").new()
	bed.name = "Bed"
	bed.position = Vector3(-2.6, 3.6, -16.8)
	gen.add_child(bed)

	var phone: StaticBody3D = load("res://scripts/phone.gd").new()
	phone.name = "Phone"
	phone.position = Vector3(-1.0, 3.6, -16.8)
	gen.add_child(phone)

	var phone_ui: CanvasLayer = load("res://scripts/phone_ui.gd").new()
	phone_ui.name = "PhoneUI"
	gen.add_child(phone_ui)

	# Uyku karartma katmanı
	var fade_layer = CanvasLayer.new()
	fade_layer.name = "SleepFade"
	fade_layer.layer = 20
	var fade = ColorRect.new()
	fade.name = "SleepFadeRect"
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.visible = false
	fade_layer.add_child(fade)
	gen.add_child(fade_layer)
	_apply_house_level()
	_decorate_house_lamps()

func _apply_house_level() -> void:
	for n in gen.get_tree().get_nodes_in_group("house_decor"):
		if is_instance_valid(n):
			n.queue_free()
	if gen.house_level <= 0:
		return
	var holder = Node3D.new()
	holder.name = "HouseDecor"
	holder.add_to_group("house_decor")
	gen.add_child(holder)

	var wood = StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	wood.roughness = 0.85
	var wood_dark = StandardMaterial3D.new()
	wood_dark.albedo_color = Color(0.3, 0.2, 0.12)
	wood_dark.roughness = 0.9
	var fabric = StandardMaterial3D.new()
	fabric.albedo_color = Color(0.55, 0.2, 0.2)
	fabric.roughness = 1.0
	var leaf = StandardMaterial3D.new()
	leaf.albedo_color = Color(0.2, 0.5, 0.25)
	leaf.roughness = 0.9

	var _box = func(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
		var m = MeshInstance3D.new()
		var bm = BoxMesh.new()
		bm.size = size
		bm.material = mat
		m.mesh = bm
		m.position = pos
		holder.add_child(m)
		return m

	# Seviye 1: yemek masası + tabureler (merdivenin dışına, merkezi bölge)
	if gen.house_level >= 1:
		_box.call(Vector3(1.5, 0.78, -13.5), Vector3(1.6, 0.08, 0.9), wood)
		for lx in [-0.6, 0.6]:
			_box.call(Vector3(1.5 + lx, 0.36, -13.5), Vector3(0.08, 0.72, 0.08), wood_dark)
		_box.call(Vector3(0.9, 0.25, -13.5), Vector3(0.4, 0.5, 0.4), wood_dark)
		_box.call(Vector3(2.1, 0.25, -13.5), Vector3(0.4, 0.5, 0.4), wood_dark)
	# Seviye 2: kitaplık + halı
	if gen.house_level >= 2:
		_box.call(Vector3(-3.6, 1.0, -11.9), Vector3(0.5, 2.0, 1.4), wood_dark)
		for i in 3:
			_box.call(Vector3(-3.6, 0.55 + i * 0.55, -11.9), Vector3(0.54, 0.06, 1.3), wood)
		_box.call(Vector3(0.0, 0.02, -14.0), Vector3(3.2, 0.04, 2.2), fabric)
	# Seviye 3: avize + saksı bitkisi + şömine önlüğü
	if gen.house_level >= 3:
		# Avize: tavan dibine sıkı bir daire, ince zincir aşağı, altta ampul
		_box.call(Vector3(0.0, 2.7, -14.0), Vector3(0.7, 0.1, 0.7), wood_dark)   # tavan düğmesi
		_box.call(Vector3(0.0, 2.25, -14.0), Vector3(0.05, 0.45, 0.05), wood_dark) # ince zincir (aşağı doğru)
		_box.call(Vector3(0.0, 1.95, -14.0), Vector3(0.18, 0.18, 0.18), wood)      # ampul gövdesi
		_box.call(Vector3(0.0, 1.85, -14.0), Vector3(0.08, 0.2, 0.08), wood_dark)  # ampul altı
		# Saksı bitkisi (şömine yanında)
		_box.call(Vector3(3.8, 0.3, -16.5), Vector3(0.5, 0.6, 0.5), wood_dark)
		_box.call(Vector3(3.8, 0.75, -16.5), Vector3(0.3, 0.3, 0.3), leaf)

	# İstatistikleri doğrudan burada yazmayın: seviye bonuslarıyla çakışıyordu.
	# QuestSystem hem seviye hem ev bonuslarını birlikte hesaplar.
	if gen.has_method("_sync_player_stats"):
		gen._sync_player_stats()

func _decorate_house_lamps() -> void:
	var lamp_names = ["Building/Lights/RoomLight", "Building/Lights/AtticLight"]
	for path in lamp_names:
		var light = gen.get_node_or_null(path) as Node3D
		if light == null:
			continue
		if light.get_node_or_null("LampBulb") != null:
			continue
		var bulb = MeshInstance3D.new()
		bulb.name = "LampBulb"
		var m = SphereMesh.new()
		m.radius = 0.12
		m.height = 0.24
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.95, 0.8)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.9, 0.6)
		mat.emission_energy_multiplier = 1.8
		m.material = mat
		bulb.mesh = m
		light.add_child(bulb)

func _setup_targets() -> void:
	var targets_node = gen.get_node_or_null("Targets")
	if targets_node == null:
		return
	var target_script = load("res://scripts/target.gd")
	for child in targets_node.get_children():
		if child is RigidBody3D:
			child.set_script(target_script)

func _is_in_water(x: float, z: float) -> bool:
	var lake_dist = Vector2(x + 28.0, z + 24.0).length()
	if lake_dist < 6.5:
		return true
	var river_x = 24.0 + sin(z * 0.07) * 5.0
	if absf(x - river_x) < 2.0:
		return true
	# Kıyı halkası: su yatağı _get_height ile su düzleminin (-0.35) altına
	# iner ama yukarıdaki eşiklerin dışında kalır. Batık arazinin tamamı
	# sudur; yoksa kıyıya yakın nesneler su altında kalıp dibe batar.
	return _get_height(x, z) < WATER_LEVEL - 0.02

func _is_in_lake(x: float, z: float) -> bool:
	var lake_dist = Vector2(x + 28.0, z + 24.0).length()
	return lake_dist < 6.5

func _get_height(x: float, z: float) -> float:
	# Keep area around player spawn (0,0) and building (0,-14) flat
	var dist_spawn = Vector2(x, z).length()
	var dist_house = Vector2(x, z + 14.0).length()
	var flat_factor = clampf((dist_spawn - 4.0) / 5.0, 0.0, 1.0)
	flat_factor = minf(flat_factor, clampf((dist_house - 7.0) / 5.0, 0.0, 1.0))
	var h = gen.noise.get_noise_2d(x, z) * gen.hill_height * flat_factor + 0.2
	var lake_dist = Vector2(x + 28.0, z + 24.0).length()
	var river_dist = absf(x - (24.0 + sin(z * 0.07) * 5.0))
	if lake_dist < 8.0:
		var t = clampf((8.0 - lake_dist) / 2.5, 0.0, 1.0)
		h = lerpf(h, -2.35, t)
	if river_dist < 3.0:
		var t = clampf((3.0 - river_dist) / 1.5, 0.0, 1.0)
		h = lerpf(h, -1.0, t)
	var edge_dist = maxf(absf(x), absf(z))
	if edge_dist > 55.0:
		var mt = clampf((edge_dist - 55.0) / 15.0, 0.0, 1.0)
		h += mt * mt * (14.0 + absf(gen.noise.get_noise_2d(x * 1.5, z * 1.5)) * 10.0)
	# Su yatakları dışında arazi su düzleminin (-0.35) altına inmesin:
	# karada rastgele su birikintisi/glitch olmasın
	if lake_dist >= 8.0 and river_dist >= 3.0:
		h = maxf(h, -0.1)
	# Şelale kaynağı: nehrin kuzey ucu (z<-55) dağlarda dik bir kaynağa dönüşür
	if river_dist < 4.5 and z < -55.0:
		var ct = clampf((-55.0 - z) / 3.0, 0.0, 1.0)
		var cw = clampf((4.5 - river_dist) / 1.5, 0.0, 1.0)
		h = lerpf(h, -1.0 + ct * ct * 7.5, cw)
	return h

## Eğimli arazide bitki/nesne havada kalmasın diye merkezin ve çevresinin
## en alçak arazi yüksekliğini döndürür. Terrain mesh'i grid köşelerinde
## _get_height örnekler ve üçgenler doğrusal interpolasyon yapar; noise
## pürüzlü olduğu için arazi çoğu yerde analitik yüksekliğin altında kalır.
func _ground_y_low(x: float, z: float, r: float) -> float:
	var h := _get_height(x, z)
	h = minf(h, _get_height(x + r, z))
	h = minf(h, _get_height(x - r, z))
	h = minf(h, _get_height(x, z + r))
	h = minf(h, _get_height(x, z - r))
	return h

func _is_on_road(x: float, z: float) -> bool:
	# Main path from spawn (0, 2) to house door (0, -10) and branching
	if absf(x - sin(z * 0.15) * 1.2) < 1.3 and z > -11.0 and z < 16.0:
		return true
	if absf(z - cos(x * 0.12) * 1.5 - 2.0) < 1.2 and x > -18.0 and x < 18.0:
		return true
	# Toprak izler ve kulübe avlusu da "yol" sayılır: bitkiler ve yeşillik buraya dikilmez.
	return _is_dirt_ground(x, z)

## Toprak yol izleri: spawn'dan Gül Ana kulübesine uzanan patika (polyline).
const TRAIL_POINTS: Array[Vector2] = [Vector2(0.0, 2.0), Vector2(14.0, 12.0), Vector2(30.0, 26.0), Vector2(48.0, 44.0)]
const TRAIL_HALF_WIDTH := 1.4
## Gül Ana kulübesinin çevresindeki toprak avlu (merkez, yarıçap).
const HUT_YARD_CENTER := Vector2(48.0, 44.0)
const HUT_YARD_RADIUS := 7.0

func _trail_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for i in range(TRAIL_POINTS.size() - 1):
		var a: Vector2 = TRAIL_POINTS[i]
		var b: Vector2 = TRAIL_POINTS[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

func _is_trail(x: float, z: float) -> bool:
	return _trail_distance(x, z) < TRAIL_HALF_WIDTH

## Toprak yol veya kulübe avlusu: NPC'lerin dolaşacağı toprak zemin.
func _is_dirt_ground(x: float, z: float) -> bool:
	return _is_trail(x, z) or Vector2(x, z).distance_to(HUT_YARD_CENTER) < HUT_YARD_RADIUS or _is_on_bridge(x, z)

## Köprü yürüyüş hattı (nehir üstü, z = -17): tacir de buradan geçebilir.
const BRIDGE_ROUTE: Array[Vector2] = [Vector2(13.0, -17.0), Vector2(26.0, -17.0)]

func _is_on_bridge(x: float, z: float) -> bool:
	var rx := 24.0 + sin(-17.0 * 0.07) * 5.0
	return absf(z + 17.0) < 1.3 and absf(x - rx) < 4.3

## Köprü yürüyüş yüzeyi yüksekliği: tabliye ~0.62 (çarpışma üstü),
## rampalar araziye doğru eğimli alçalır. Yalnız _is_on_bridge içi çağrılır.
const BRIDGE_DECK_Y := 0.55
const BRIDGE_HALF_LEN := 3.5
const BRIDGE_RAMP_LEN := 3.4

func _bridge_height_at(x: float, z: float) -> float:
	var rx := 24.0 + sin(-17.0 * 0.07) * 5.0
	var ax := absf(x - rx)
	if ax <= BRIDGE_HALF_LEN:
		return BRIDGE_DECK_Y + 0.07
	var dir := signf(x - rx)
	if dir == 0.0:
		dir = 1.0
	var t := clampf((ax - BRIDGE_HALF_LEN) / BRIDGE_RAMP_LEN, 0.0, 1.0)
	var end_x := rx + dir * (BRIDGE_HALF_LEN + BRIDGE_RAMP_LEN)
	var outer_y := maxf(_get_height(end_x, -17.0) - 0.06, -0.2)
	return lerpf(BRIDGE_DECK_Y, outer_y, t) + 0.05

## NPC/hayvan yürüyüş yüksekliği: köprü üstünde tabliye/rampa yüksekliği,
## değilse arazi yüksekliği. Ajanlar _get_height yerine bunu kullanır.
func _walk_height(x: float, z: float) -> float:
	if _is_on_bridge(x, z):
		return _bridge_height_at(x, z)
	return _get_height(x, z)

## Su kenarı: suya 2 m'den daha yakın kara (çamur şeridi, çimen yok).
func _is_shore(x: float, z: float) -> bool:
	if _is_in_water(x, z):
		return false
	for i in 8:
		var a := TAU * float(i) / 8.0
		if _is_in_water(x + cos(a) * 2.0, z + sin(a) * 2.0):
			return true
	return false

## Rastgele bir yol izi noktası (yolun üstünde, hafif sapmalı). Yaklaşık
## %20 ihtimalle köprü hattı seçilir.
func _random_trail_point(rng: RandomNumberGenerator) -> Vector3:
	var a: Vector2
	var b: Vector2
	if rng.randf() < 0.2:
		a = BRIDGE_ROUTE[0]
		b = BRIDGE_ROUTE[1]
	else:
		var i := rng.randi_range(0, TRAIL_POINTS.size() - 2)
		a = TRAIL_POINTS[i]
		b = TRAIL_POINTS[i + 1]
	var p := a.lerp(b, rng.randf()) + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
	return Vector3(p.x, _get_height(p.x, p.y), p.y)

# Terrain3D: 2x2 bölge (2 x 256 m) = 512 m kapsama, 1 m / piksel çözünürlük.
# Oynanabilir harita yine aynı (_get_height); dışarıdaki dağ kuşağı bölgeleri
# doldurarak Terrain3D'nin bölge sınırında boşluk bırakmasını engelliyoruz.
const T3D_EXTENT := 512.0
const T3D_RES := 512
const T3D_ORIGIN := -256.0

func _ground_color_at(wx: float, wz: float, n: float) -> Color:
	var edge_dist = maxf(absf(wx), absf(wz))
	if edge_dist > 52.0:
		# Dağlık kenar: yeşil → kaya grisi → zirvede kar beyazı
		var rock_t = clampf((edge_dist - 56.0) / 8.0, 0.0, 1.0)
		var snow_t = clampf((edge_dist - 63.0) / 6.0, 0.0, 1.0)
		var gcol = Color(0.14 + n, 0.34 + n, 0.11 + n)
		var rcol = Color(0.30 + n * 0.5, 0.29 + n * 0.5, 0.27 + n * 0.5)
		var scol = Color(0.82 + n * 0.3, 0.82 + n * 0.3, 0.83 + n * 0.3)
		return gcol.lerp(rcol, rock_t * 0.8).lerp(scol, snow_t * 0.9)
	# Renk haritası ve yükseklik haritası aynı _get_height fonksiyonundan
	# üretiliyor; _is_in_water yedek kontrolü göl/nehir kenarını kaçırıyordu.
	if _get_height(wx, wz) < -0.35:
		# Su kenarı: kum değil, koyu nemli toprak/su geçiş rengi
		return Color(0.14 + n, 0.23 + n, 0.32 + n)
	if _is_shore(wx, wz) and not _is_dirt_ground(wx, wz):
		# Sığ kıyı: kum
		return Color(0.80 + n, 0.72 + n, 0.50 + n)
	if _is_on_road(wx, wz) or _is_dirt_ground(wx, wz):
		# Yol izi / avlu: taşlı toprak (gri çakıl lekeleri + kahverengi toprak)
		var h := sin(wx * 12.9898 + wz * 78.233) * 43758.5453
		var pebble := h - floorf(h)
		if _is_dirt_ground(wx, wz) and not _is_on_road(wx, wz):
			return Color(0.52 + n, 0.43 + n, 0.28 + n)
		if pebble > 0.62:
			return Color(0.46 + n, 0.45 + n, 0.42 + n)
		return Color(0.42 + n, 0.34 + n, 0.22 + n)
	# Çimen: yeşil zeminde yumuşak lekeli değişim
	var patch := sin(wx * 0.55) * sin(wz * 0.43) * 0.035
	return Color(0.17 + n, 0.40 + n + patch, 0.14 + n)

## Eski zemin görünümünü üreten renk haritası. origin dünya koordinatıdır;
## res x res piksel, world_size metrelik alanı kaplar.
func _create_ground_color_image(res: int, origin: float, world_size: float) -> Image:
	var img = Image.create(res, res, false, Image.FORMAT_RGBA8)
	var tex_noise = FastNoiseLite.new()
	tex_noise.seed = 101
	tex_noise.frequency = 0.15
	var step = world_size / float(res)

	for py in res:
		var wz = origin + float(py) * step
		for px in res:
			var wx = origin + float(px) * step
			var n = tex_noise.get_noise_2d(wx, wz) * 0.06
			var col := _ground_color_at(wx, wz, n)
			# Alfa 0.5 = pürüzlülük değişimi yok (Terrain3D renk haritası kuralı)
			img.set_pixel(px, py, Color(col.r, col.g, col.b, 0.5))
	return img

func _create_ground_texture() -> ImageTexture:
	var img := _create_ground_color_image(128, -gen.terrain_size * 0.5, gen.terrain_size)
	img.convert(Image.FORMAT_RGB8)
	return ImageTexture.create_from_image(img)

## Kare döşenen (tileable) değer gürültüsü ızgarası üretir. Izgaranın son
## satır/sütunu örneklerken başa sarıldığı için doku kenarları kusursuz eşleşir.
func _value_grid(gx: int, gy: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(gx * gy)
	for i in gx * gy:
		g[i] = rng.randf()
	return g

## Sarmalı iki-doğrusal değer gürültüsü örnekler. u, v ∈ [0, 1);
## grid gx x gy rastgele değerlerden oluşur ve kenarlarda başa sarar.
func _value_noise(grid: PackedFloat32Array, gx: int, gy: int, u: float, v: float) -> float:
	var x := u * float(gx)
	var y := v * float(gy)
	var x0 := int(floorf(x))
	var y0 := int(floorf(y))
	var fx := x - float(x0)
	var fy := y - float(y0)
	# Yumuşak geçiş: keskin ızgara kenarlarını gizler.
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var ix0 := posmod(x0, gx)
	var ix1 := posmod(x0 + 1, gx)
	var iy0 := posmod(y0, gy) * gx
	var iy1 := posmod(y0 + 1, gy) * gx
	var a: float = grid[iy0 + ix0]
	var b: float = grid[iy0 + ix1]
	var c: float = grid[iy1 + ix0]
	var d: float = grid[iy1 + ix1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

## Terrain3D zemin dokusu: renk haritasının üzerine çarpılan çok oktavlı gren.
## Çok ölçekli (geniş leke + orta + ince) ve hafif renk kaymalı: düz boya
## görünümünü kırar. Kare döşenir, UV ölçeğiyle 4-5 m'de bir tekrarlar.
func _create_ground_detail_texture() -> ImageTexture:
	const SIZE := 256
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var coarse := _value_grid(8, 8, rng)
	var mid := _value_grid(32, 32, rng)
	var fine := _value_grid(64, 64, rng)
	for y in SIZE:
		var v := float(y) / float(SIZE)
		for x in SIZE:
			var u := float(x) / float(SIZE)
			var c := _value_noise(coarse, 8, 8, u, v)
			var m := _value_noise(mid, 32, 32, u, v)
			var f := _value_noise(fine, 64, 64, u, v)
			# Parlaklık: ortalama 0.88 çevresinde geniş + orta leke ve az ince gren.
			# İnce gren bilinçli olarak çok zayıf: uzaktan minify edilince
			# moire/titreşim yapıyor, yakında ise kum gibi görünüyor.
			var bright := 0.72 + c * 0.16 + m * 0.11 + f * 0.02
			# Renk kayması: lekeler hafif sarıya kaçar (kuru/yaş çim ayrımı)
			var warm := (c - 0.5) * 0.20
			img.set_pixel(x, y, Color(bright * (1.0 + warm), bright, bright * (1.0 - warm * 0.7)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Zemine mikro kabartma: kare döşenen normal haritası. Yükseklik alanı
## iki oktav değer gürültüsünden gelir; normaller sarmalı merkezi farkla
## hesaplanır ve doku normal haritası olarak kullanılır.
func _create_ground_normal_texture() -> ImageTexture:
	const SIZE := 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var big := _value_grid(20, 20, rng)
	var small := _value_grid(48, 48, rng)
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	for y in SIZE:
		var v := float(y) / float(SIZE)
		for x in SIZE:
			var u := float(x) / float(SIZE)
			heights[y * SIZE + x] = _value_noise(big, 20, 20, u, v) * 0.65 + _value_noise(small, 48, 48, u, v) * 0.35
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var strength := 1.6
	for y in SIZE:
		var y_up := posmod(y - 1, SIZE) * SIZE
		var y_dn := posmod(y + 1, SIZE) * SIZE
		var row := y * SIZE
		for x in SIZE:
			var x_l := posmod(x - 1, SIZE)
			var x_r := posmod(x + 1, SIZE)
			var dx := float(heights[row + x_r]) - float(heights[row + x_l])
			var dy := float(heights[y_dn + x]) - float(heights[y_up + x])
			var n := Vector3(-dx * strength, -dy * strength, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _create_flat_normal_texture() -> ImageTexture:
	var size = 64
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	# Standart normal map: Y yönlü 1.0, X ve Z sıfır (yukarı bakış)
	# Mobile cihazlarda doğru örneklem için renk aralığını 0-1 aralığına sınırla
	img.fill(Color(0.5, 0.5, 1.0, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _create_terrain_height_image() -> Image:
	var img = Image.create_empty(T3D_RES, T3D_RES, false, Image.FORMAT_RF)
	var step = T3D_EXTENT / float(T3D_RES)
	for py in T3D_RES:
		var wz = T3D_ORIGIN + float(py) * step
		for px in T3D_RES:
			var wx = T3D_ORIGIN + float(px) * step
			img.set_pixel(px, py, Color(_get_height(wx, wz), 0.0, 0.0, 1.0))
	return img

func _build_terrain() -> void:
	var terrain := StaticBody3D.new()
	terrain.name = "Terrain"
	gen.add_child(terrain)
	gen.terrain3d = terrain

	const GRID_N := 128
	const TERRAIN_SPAN := 192.0
	var half_span := TERRAIN_SPAN * 0.5
	var step := TERRAIN_SPAN / float(GRID_N)
	var v_count := GRID_N + 1

	var heights := PackedFloat32Array()
	heights.resize(v_count * v_count)
	var colors := PackedColorArray()
	colors.resize(v_count * v_count)

	for gz in v_count:
		var wz := -half_span + float(gz) * step
		for gx in v_count:
			var wx := -half_span + float(gx) * step
			var idx := gz * v_count + gx
			heights[idx] = _get_height(wx, wz)
			var n: float = float(gen.noise.get_noise_2d(wx * 2.0, wz * 2.0) * 0.04)
			colors[idx] = _ground_color_at(wx, wz, n)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gz in GRID_N:
		for gx in GRID_N:
			var i00 := gz * v_count + gx
			var i10 := i00 + 1
			var i01 := (gz + 1) * v_count + gx
			var i11 := i01 + 1

			var x0 := -half_span + float(gx) * step
			var x1 := x0 + step
			var z0 := -half_span + float(gz) * step
			var z1 := z0 + step

			var u0 := float(gx) / float(GRID_N)
			var u1 := float(gx + 1) / float(GRID_N)
			var v0 := float(gz) / float(GRID_N)
			var v1 := float(gz + 1) / float(GRID_N)

			# Triangle 1: (00, 10, 01) - front face (visible from above)
			st.set_color(colors[i00]); st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, heights[i00], z0))
			st.set_color(colors[i10]); st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3(x1, heights[i10], z0))
			st.set_color(colors[i01]); st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(x0, heights[i01], z1))
			# Triangle 2: (10, 11, 01) - front face (visible from above)
			st.set_color(colors[i10]); st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3(x1, heights[i10], z0))
			st.set_color(colors[i11]); st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, heights[i11], z1))
			st.set_color(colors[i01]); st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(x0, heights[i01], z1))

	st.generate_normals()
	# Normal haritası için teğet uzayı gerekli (UV'ler zaten girildi).
	st.generate_tangents()
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	mesh_inst.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	# Düşük specular: gökyüzü yansıması çimi plastik gibi parlatmasın.
	mat.metallic_specular = 0.22
	mat.albedo_texture = _create_ground_detail_texture()
	# Mikro kabartma: uzaktan düz görünen zemine yüzey detayı katar.
	mat.normal_enabled = true
	mat.normal_texture = _create_ground_normal_texture()
	mat.normal_scale = 0.55
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Yamaçlarda düzlemsel UV dokuyu uzatıp "erimiş" gösteriyordu; üç düzlemli
	# (triplanar) eşleme ile doku her eğimde aynı ölçekte kalır.
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	# Dünya uzayında ~5 m'de bir tekrar: ayak altında görünür detay.
	mat.uv1_scale = Vector3(0.2, 0.2, 0.2)
	mesh_inst.material_override = mat
	terrain.add_child(mesh_inst)

	var col_shape := CollisionShape3D.new()
	col_shape.name = "TerrainCollision"
	var hm := HeightMapShape3D.new()
	hm.map_width = v_count
	hm.map_depth = v_count
	hm.map_data = heights
	col_shape.shape = hm
	col_shape.scale = Vector3(step, 1.0, step)
	terrain.add_child(col_shape)

func _build_water() -> void:
	var wmi = MeshInstance3D.new()
	wmi.name = "Water"
	var pmesh = PlaneMesh.new()
	pmesh.size = Vector2(gen.terrain_size, gen.terrain_size)
	pmesh.subdivide_width = 96
	pmesh.subdivide_depth = 96
	var wmat = ShaderMaterial.new()
	wmat.shader = _water_shader()
	water_material = wmat
	pmesh.material = wmat
	wmi.mesh = pmesh
	wmi.position.y = -0.35
	gen.add_child(wmi)

	var water_stream = SFX.make_water_loop()
	for wpos in [Vector3(-28.0, 0.0, -24.0), Vector3(24.0, 0.0, -10.0)]:
		var wa = AudioStreamPlayer3D.new()
		wa.stream = water_stream
		wa.bus = SFX.BUS_AMBIENT
		wa.position = wpos
		wa.max_distance = 18.0
		wa.volume_db = -12.0
		wa.autoplay = true
		gen.add_child(wa)

	# Su kenarlarında ortam buhar/sis etkisi: daha canlı bir su ortamı.
	var ts := gen.terrain_size
	var steam_positions = [
		Vector3(-ts * 0.45, -0.35, 0.0),
		Vector3(ts * 0.45, -0.35, 0.0),
		Vector3(0.0, -0.35, -ts * 0.45),
	]
	for spos in steam_positions:
		var steam = SteamEmitter.new()
		steam.name = "WaterSteam"
		steam.intensity = 0.6
		steam.emission_rate = 10.0
		steam.rise_speed = 1.0
		steam.spread = 0.55
		steam.lifetime = 3.2
		steam.position = spos
		gen.add_child(steam)

func _build_bridge() -> void:
	# Eve yakın nehir geçişi: z=-17'de nehir merkezi x≈19.4
	var z = -17.0
	var rx = 24.0 + sin(z * 0.07) * 5.0
	var deck_y = 0.55
	var deck_half_len = 3.5
	var ramp_len = 3.4
	var width = 2.4
	var body = StaticBody3D.new()
	body.name = "Bridge"
	gen.add_child(body)

	var wood_mat = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.3, 0.18)
	wood_mat.roughness = 0.9
	var dark_wood_mat = StandardMaterial3D.new()
	dark_wood_mat.albedo_color = Color(0.3, 0.2, 0.12)
	dark_wood_mat.roughness = 0.95

	# Ana kiriş
	var beam = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(deck_half_len * 2.0, 0.18, 0.18)
	bm.material = dark_wood_mat
	beam.mesh = bm
	beam.position = Vector3(rx, deck_y - 0.16, z)
	body.add_child(beam)

	# Tahta döşeme (9 plank, yürüyüş yönüne dik)
	for i in 9:
		var plank = MeshInstance3D.new()
		var pm = BoxMesh.new()
		pm.size = Vector3(0.72, 0.07, width)
		pm.material = wood_mat
		plank.mesh = pm
		plank.position = Vector3(rx - deck_half_len + 0.4 + i * 0.78, deck_y + 0.02, z)
		body.add_child(plank)

	# Korkuluklar + direkler
	for sz in [-1.0, 1.0]:
		var rail = MeshInstance3D.new()
		var rm = BoxMesh.new()
		rm.size = Vector3(deck_half_len * 2.0, 0.07, 0.07)
		rm.material = dark_wood_mat
		rail.mesh = rm
		rail.position = Vector3(rx, deck_y + 0.55, z + sz * (width * 0.5 - 0.06))
		body.add_child(rail)
		for sx in [-1, 1]:
			var rp = MeshInstance3D.new()
			var rpm = BoxMesh.new()
			rpm.size = Vector3(0.08, 0.6, 0.08)
			rpm.material = dark_wood_mat
			rp.mesh = rpm
			rp.position = Vector3(rx + sx * (deck_half_len - 0.15), deck_y + 0.28, z + sz * (width * 0.5 - 0.06))
			body.add_child(rp)

	# Suya inen ayaklar
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.22, 0.15, 0.1)
	post_mat.roughness = 1.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post = MeshInstance3D.new()
			var pom = CylinderMesh.new()
			pom.top_radius = 0.11
			pom.bottom_radius = 0.13
			pom.height = 2.4
			pom.material = post_mat
			post.mesh = pom
			post.position = Vector3(rx + sx * (deck_half_len - 0.3), deck_y - 1.0, z + sz * (width * 0.5 - 0.2))
			body.add_child(post)

	# Çarpışma: ana güverte
	var deck_col = CollisionShape3D.new()
	var dcs = BoxShape3D.new()
	dcs.size = Vector3(deck_half_len * 2.0, 0.2, width)
	deck_col.shape = dcs
	deck_col.position = Vector3(rx, deck_y, z)
	body.add_child(deck_col)

	# Çarpışma: iki eğimli rampa — uçlar arazi yüksekliğine oturtulup hafifçe gömülür
	for dir in [-1.0, 1.0]:
		var end_x: float = rx + float(dir) * (deck_half_len + ramp_len)
		var ground_y: float = _get_height(end_x, z)
		var outer_y = maxf(ground_y - 0.06, -0.2)
		var rise_i = deck_y - outer_y
		var angle_i = atan2(rise_i, ramp_len)
		var ramp_center_x: float = rx + float(dir) * (deck_half_len + ramp_len * 0.5)
		var ramp_col = CollisionShape3D.new()
		var rcs = BoxShape3D.new()
		rcs.size = Vector3(ramp_len + 0.3, 0.15, width)
		ramp_col.shape = rcs
		ramp_col.position = Vector3(ramp_center_x, (deck_y + outer_y) * 0.5, z)
		ramp_col.rotation.z = -float(dir) * angle_i
		body.add_child(ramp_col)
		# Rampa tahtaları (görsel)
		var steps = 4
		for i in steps:
			var t = float(i) / float(steps - 1)
			var px: float = rx + float(dir) * (deck_half_len + t * ramp_len)
			var py: float = lerpf(deck_y, outer_y, t) + 0.04
			var step_plank = MeshInstance3D.new()
			var spm = BoxMesh.new()
			spm.size = Vector3(ramp_len / steps + 0.05, 0.07, width)
			spm.material = wood_mat
			step_plank.mesh = spm
			step_plank.position = Vector3(px, py, z)
			step_plank.rotation.z = -float(dir) * angle_i
			body.add_child(step_plank)

func _build_waterfall() -> void:
	# Nehrin kuzey kaynağı: dağdan güneye dökülen şelale.
	# Perde, dik kaya yüzeyinin eğimine oturtulur; böylece üstü kayaya,
	# altı nehir suyuna gömülür ve kopuk görünmez.
	var z_top = -58.7   # üst dudak (yüksek taraf, kuzey)
	var z_bot = -55.9   # alt uç (nehir suyu seviyesi)
	var z_mid = (z_top + z_bot) * 0.5
	var rx = 24.0 + sin(z_mid * 0.07) * 5.0
	var h_top = _get_height(rx, z_top)
	var h_bot = _get_height(rx, z_bot)
	var run = z_bot - z_top
	var drop = h_top - h_bot
	var theta = atan2(drop, run)              # yüzeyin yatayla açısı
	var face_len = sqrt(run * run + drop * drop) + 1.6  # uçlar kayaya/ suya gömünsün
	var center = Vector3(rx, (h_top + h_bot) * 0.5, z_mid)
	var normal = Vector3(0.0, cos(theta), sin(theta))  # güney (+z) ve hafif yukarı bakan yüzey normali
	center += normal * 0.3                     # yüzeyle çakışmayı önle

	var fall_mat = ShaderMaterial.new()
	fall_mat.shader = _waterfall_shader()
	var stream_mat = ShaderMaterial.new()
	stream_mat.shader = _stream_shader()

	# Ana perde: kaya yüzeyine paralel, akan shader'lı
	var fall = MeshInstance3D.new()
	fall.name = "Waterfall"
	var fm = PlaneMesh.new()
	fm.size = Vector2(4.4, face_len)
	fm.subdivide_width = 16
	fm.subdivide_depth = 36
	fm.material = fall_mat
	fall.mesh = fm
	fall.position = center
	fall.rotation.x = theta
	gen.add_child(fall)

	# Önünde ikinci, daha dar ve parlak perde (derinlik hissi)
	var fall2 = MeshInstance3D.new()
	fall2.name = "WaterfallCore"
	var fm2 = PlaneMesh.new()
	fm2.size = Vector2(2.4, face_len * 0.94)
	fm2.subdivide_width = 10
	fm2.subdivide_depth = 28
	fm2.material = fall_mat
	fall2.mesh = fm2
	fall2.position = center + normal * 0.22
	fall2.rotation.x = theta
	gen.add_child(fall2)

	# Düşüş ağzı: nehir yüzeyine yayılan hareketli su bandı (şelale->nehir birleşimi)
	var apron_z = z_bot + 0.4
	for i in 3:
		var az = apron_z + float(i) * 1.5
		var ax = 24.0 + sin(az * 0.07) * 5.0
		var seg = MeshInstance3D.new()
		seg.name = "FallsApron"
		var am = PlaneMesh.new()
		am.size = Vector2(2.8, 1.7)
		am.material = stream_mat
		seg.mesh = am
		seg.position = Vector3(ax, -0.335, az)
		gen.add_child(seg)

	# Kaynak akıntısı: şelalenin üstündeki dağ yatağında akan ince su şeridi
	for i in 6:
		var zc = -59.2 - float(i) * 1.45
		var xc = 24.0 + sin(zc * 0.07) * 5.0
		var seg_len = 1.7
		var h_n = _get_height(xc, zc - seg_len * 0.5)
		var h_s = _get_height(xc, zc + seg_len * 0.5)
		var seg = MeshInstance3D.new()
		seg.name = "SourceStream"
		var sm = PlaneMesh.new()
		sm.size = Vector2(2.3, seg_len + 0.4)
		sm.material = stream_mat
		seg.mesh = sm
		seg.position = Vector3(xc, (h_n + h_s) * 0.5 + 0.07, zc)
		seg.rotation.x = atan2(h_n - h_s, seg_len)
		gen.add_child(seg)

	# Çarpma noktası: yukarı sıçrayan su parçacıkları
	var splash = GPUParticles3D.new()
	splash.name = "FallsSplash"
	splash.amount = 70
	splash.lifetime = 0.85
	splash.position = Vector3(rx, -0.1, z_bot + 0.9)
	var pm = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.35)
	pm.spread = 38.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 4.6
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	pm.color = Color(0.85, 0.93, 1.0, 0.9)
	splash.process_material = pm
	splash.custom_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(8.0, 7.0, 8.0))
	var drop_mesh = SphereMesh.new()
	drop_mesh.radius = 0.05
	drop_mesh.height = 0.1
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 4
	splash.draw_pass_1 = drop_mesh
	gen.add_child(splash)

	# Dibinde köpük tabakası
	var foam = MeshInstance3D.new()
	foam.name = "FallsFoam"
	var fmesh = CylinderMesh.new()
	fmesh.top_radius = 3.6
	fmesh.bottom_radius = 4.1
	fmesh.height = 0.06
	fmesh.radial_segments = 20
	var foam_mat = StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.55)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.roughness = 0.6
	fmesh.material = foam_mat
	foam.mesh = fmesh
	foam.position = Vector3(rx, -0.32, z_bot + 0.7)
	gen.add_child(foam)

	# Dudak kenarlarında kayalar
	var rng = RandomNumberGenerator.new()
	rng.seed = 909
	for i in 3:
		var side = -1.0 if i == 0 else 1.0
		var bx = rx + side * rng.randf_range(3.6, 4.6)
		var bz = z_top + rng.randf_range(-0.6, 0.6)
		var rock = StaticBody3D.new()
		rock.position = Vector3(bx, _get_height(bx, bz), bz)
		var rm = Models.build_rock(rng, rng.randf_range(0.5, 0.9))
		rm.position.y = 0.15
		rock.add_child(rm)
		gen.add_child(rock)

	# Şelale sesi
	var fall_audio = AudioStreamPlayer3D.new()
	fall_audio.stream = SFX.make_water_loop()
	fall_audio.bus = SFX.BUS_AMBIENT
	fall_audio.position = Vector3(rx, 1.5, z_mid)
	fall_audio.max_distance = 30.0
	fall_audio.volume_db = -6.0
	fall_audio.autoplay = true
	gen.add_child(fall_audio)

	# Şelale dibinde (kıyıda, su üstünde) minik altın hazine sandığı
	var chest_x = rx + 2.6
	var chest_z = z_bot + 2.0
	var wchest = StaticBody3D.new()
	wchest.name = "WaterfallChest"
	wchest.set_script(load("res://scripts/waterfall_chest.gd"))
	wchest.position = Vector3(chest_x, maxf(_get_height(chest_x, chest_z), -0.15), chest_z)
	wchest.rotation_degrees.y = -35.0
	gen.add_child(wchest)

func _waterfall_shader() -> Shader:
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 water_color : source_color = vec3(0.60, 0.84, 0.95);
uniform vec3 foam_color : source_color = vec3(0.97, 0.99, 1.0);
uniform float speed = 1.9;

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	// İki farklı frekansta akan şeritler: ince dokulu, kırılmayan akış
	float s1 = sin(uv.x * 52.0 + sin(uv.y * 8.0 - t * 3.2) * 2.4);
	float s2 = sin(uv.x * 21.0 - uv.y * 4.0 + t * 1.6);
	float streak = s1 * 0.62 + s2 * 0.38;
	float surge = smoothstep(0.1, 0.9, fract(uv.y * 3.0 - t)) * 0.3;
	float edge = smoothstep(0.0, 0.1, uv.x) * smoothstep(1.0, 0.9, uv.x);
	// Dibe doğru yoğunlaşan gövde + köpük bandı
	float body = 0.4 + streak * 0.16 + surge;
	float foam = smoothstep(0.68, 1.0, uv.y);
	float a = clamp((body + foam * 0.5) * edge, 0.0, 0.93);
	vec3 col = mix(water_color, foam_color, foam * 0.9);
	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = 0.3;
	SPECULAR = 0.7;
}
"""
	return sh

func _stream_shader() -> Shader:
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 water_color : source_color = vec3(0.55, 0.8, 0.92);
uniform float speed = 1.3;

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float s1 = sin(uv.x * 30.0 + sin(uv.y * 6.0 - t * 2.5) * 1.8);
	float s2 = sin(uv.y * 14.0 - t * 2.0 + uv.x * 3.0);
	float streak = s1 * 0.6 + s2 * 0.4;
	float edge = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x);
	float head = smoothstep(0.0, 0.15, uv.y) * smoothstep(1.0, 0.8, uv.y);
	float a = clamp((0.4 + streak * 0.2) * edge * head, 0.0, 0.85);
	ALBEDO = water_color * (0.9 + streak * 0.12);
	ALPHA = a;
	ROUGHNESS = 0.25;
	SPECULAR = 0.7;
}
"""
	return sh

func _water_shader() -> Shader:
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.28, 0.60, 0.66);
uniform vec3 deep_color : source_color = vec3(0.05, 0.24, 0.36);
uniform float wave_height = 0.045;
uniform float wave_speed = 1.4;
uniform float base_alpha = 0.78;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

// Suya giren nesnelerden kaynaklanan dalgalanma (en fazla 12 eşzamanlı)
uniform vec2 ripple_pos_1 = vec2(0, 0);
uniform float ripple_strength_1 = 0;
uniform float ripple_age_1 = 0;
uniform vec2 ripple_pos_2 = vec2(0, 0);
uniform float ripple_strength_2 = 0;
uniform float ripple_age_2 = 0;
uniform vec2 ripple_pos_3 = vec2(0, 0);
uniform float ripple_strength_3 = 0;
uniform float ripple_age_3 = 0;
uniform vec2 ripple_pos_4 = vec2(0, 0);
uniform float ripple_strength_4 = 0;
uniform float ripple_age_4 = 0;
uniform vec2 ripple_pos_5 = vec2(0, 0);
uniform float ripple_strength_5 = 0;
uniform float ripple_age_5 = 0;
uniform vec2 ripple_pos_6 = vec2(0, 0);
uniform float ripple_strength_6 = 0;
uniform float ripple_age_6 = 0;
uniform vec2 ripple_pos_7 = vec2(0, 0);
uniform float ripple_strength_7 = 0;
uniform float ripple_age_7 = 0;
uniform vec2 ripple_pos_8 = vec2(0, 0);
uniform float ripple_strength_8 = 0;
uniform float ripple_age_8 = 0;
uniform vec2 ripple_pos_9 = vec2(0, 0);
uniform float ripple_strength_9 = 0;
uniform float ripple_age_9 = 0;
uniform vec2 ripple_pos_10 = vec2(0, 0);
uniform float ripple_strength_10 = 0;
uniform float ripple_age_10 = 0;
uniform vec2 ripple_pos_11 = vec2(0, 0);
uniform float ripple_strength_11 = 0;
uniform float ripple_age_11 = 0;
uniform vec2 ripple_pos_12 = vec2(0, 0);
uniform float ripple_strength_12 = 0;
uniform float ripple_age_12 = 0;

float ripple_wave(vec2 center, float strength, float age, vec2 point_xz) {
	if (strength <= 0.0) {
		return 0.0;
	}
	float d = distance(point_xz, center);
	float r = 0.5 + age * 4.0;
	if (d >= r) {
		return 0.0;
	}
	return sin(d * 10.0 - age * 15.0) * exp(-age * 4.0) * strength * (1.0 - d / r);
}

varying vec3 world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(wp.x * 0.8 + TIME * wave_speed)
		+ sin(wp.z * 1.1 - TIME * wave_speed * 0.75) * 0.6
		+ sin((wp.x * 0.6 + wp.z * 0.8) + TIME * wave_speed * 0.5) * 0.5;
	VERTEX.y += w * wave_height;
	world_pos = wp;
}

void fragment() {
	float r1 = sin(world_pos.x * 2.3 + TIME * 1.6) * cos(world_pos.z * 2.0 - TIME * 1.2);
	float r2 = sin(world_pos.x * 5.1 - TIME * 2.4) * cos(world_pos.z * 4.3 + TIME * 2.0);
	float r3 = sin((world_pos.x + world_pos.z) * 3.7 + TIME * 3.1);
	vec3 ripple = vec3(r1 * 0.10 + r3 * 0.04, 0.0, r2 * 0.08 - r1 * 0.03);

	// Suya giren nesnelerden kaynaklanan dalgalanmalar
	vec2 wp_xz = world_pos.xz;
	float interaction = ripple_wave(ripple_pos_1, ripple_strength_1, ripple_age_1, wp_xz)
		+ ripple_wave(ripple_pos_2, ripple_strength_2, ripple_age_2, wp_xz)
		+ ripple_wave(ripple_pos_3, ripple_strength_3, ripple_age_3, wp_xz)
		+ ripple_wave(ripple_pos_4, ripple_strength_4, ripple_age_4, wp_xz)
		+ ripple_wave(ripple_pos_5, ripple_strength_5, ripple_age_5, wp_xz)
		+ ripple_wave(ripple_pos_6, ripple_strength_6, ripple_age_6, wp_xz)
		+ ripple_wave(ripple_pos_7, ripple_strength_7, ripple_age_7, wp_xz)
		+ ripple_wave(ripple_pos_8, ripple_strength_8, ripple_age_8, wp_xz)
		+ ripple_wave(ripple_pos_9, ripple_strength_9, ripple_age_9, wp_xz)
		+ ripple_wave(ripple_pos_10, ripple_strength_10, ripple_age_10, wp_xz)
		+ ripple_wave(ripple_pos_11, ripple_strength_11, ripple_age_11, wp_xz)
		+ ripple_wave(ripple_pos_12, ripple_strength_12, ripple_age_12, wp_xz);

	ripple += vec3(interaction * 0.55, 0.0, interaction * 0.55);
	NORMAL = normalize(NORMAL + ripple);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.5);
	// Kıyı bilgisi: ekran derinliği ile su yüzeyi arasındaki fark.
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float water_depth = max(-view.z + VERTEX.z, 0.0);
	float shore = 1.0 - smoothstep(0.0, 0.9, water_depth);
	ALBEDO = mix(deep_color, shallow_color, clamp(fres + shore * 0.55, 0.0, 1.0));
	float sparkle = smoothstep(0.985, 1.0, r2 * r3);
	// Kıyıda köpük parıltısı, açıkta güneş parıltısı.
	EMISSION = vec3(1.0, 0.96, 0.88) * sparkle * 0.6
		+ vec3(0.90, 0.93, 0.90) * shore * 0.35;
	// Kıyıda daha şeffaf, derinde daha koyu.
	ALPHA = clamp(base_alpha * mix(0.62, 1.0, smoothstep(0.0, 1.4, water_depth)) * (0.85 + 0.15 * fres), 0.0, 0.95);
	ROUGHNESS = 0.10;
	SPECULAR = 0.6;
	METALLIC = 0.0;
}

"""
	return sh

## Suya giren oyuncu ve hayvanlardan dalgalanma üretir.
## world_gen.gd'nin _process'inden her karede çağrılmalı.
func _update_water_ripples(delta: float, player_pos: Vector3, animal_positions: Array[Vector3]) -> void:
	if water_material == null:
		return

	# Mevcut dalgalanmaları yaşlandır; ömrü dolanları kaldır.
	for i in range(_water_ripples.size() - 1, -1, -1):
		var old: Dictionary = _water_ripples[i]
		old["age"] = float(old["age"]) + delta
		if float(old["age"]) >= 1.2:
			_water_ripples.remove_at(i)

	# Su içindeki kaynakları topla (oyuncu öncelikli).
	var sources: Array[Dictionary] = []
	if player_pos.y < -0.30 and _is_in_water(player_pos.x, player_pos.z):
		sources.append({"position": Vector2(player_pos.x, player_pos.z), "strength": 1.2})
	for pos in animal_positions:
		if pos.y < -0.30 and _is_in_water(pos.x, pos.z):
			sources.append({"position": Vector2(pos.x, pos.z), "strength": 0.8})

	# Yağmur damlaları suya çarparak dalga tetikler.
	var rain_sources = _get_rain_water_sources()
	for s in rain_sources:
		sources.append(s)

	# Suya giren fizik nesneleri dalga kümeleri tetikler.
	var object_sources = _get_object_water_sources()
	for s in object_sources:
		sources.append(s)

	# Her kare yeni dalga üretmek yerine suya girişte ve sonra belirli
	# aralıklarla üret: dalgaların yayılma şansı olsun.
	var has_source := not sources.is_empty()
	_water_ripple_timer -= delta
	if has_source and (not _water_had_source or _water_ripple_timer <= 0.0):
		for s in sources:
			if _water_ripples.size() >= RIPPLE_MAX:
				break
			_water_ripples.append({
				"position": s["position"],
				"strength": s["strength"],
				"age": float(s.get("age", 0.0)),
			})
		_water_ripple_timer = 0.45
	_water_had_source = has_source

	# Shader parametrelerini güncelle (yukarıda en fazla RIPPLE_MAX dalga tutulur).
	for i in range(RIPPLE_MAX):
		var idx := i + 1
		if i < _water_ripples.size():
			var r: Dictionary = _water_ripples[i]
			water_material.set_shader_parameter("ripple_pos_%d" % idx, r["position"])
			water_material.set_shader_parameter("ripple_strength_%d" % idx, r["strength"])
			water_material.set_shader_parameter("ripple_age_%d" % idx, r["age"])
		else:
			water_material.set_shader_parameter("ripple_strength_%d" % idx, 0.0)

func _random_pos(rng: RandomNumberGenerator) -> Vector3:
	for _i in 25:
		var x = rng.randf_range(-58.0, 58.0)
		var z = rng.randf_range(-58.0, 58.0)
		if Vector2(x, z).length() < 5.0:
			continue
		if Vector2(x, z + 14.0).length() < 8.5:
			continue
		if _is_on_road(x, z) or _is_in_water(x, z):
			continue
		# Tarla, Gül nine kulübesi ve mağara girişi nesnelerin içine kalmasın.
		if _is_in_farm_area(x, z, 1.5):
			continue
		if gen.gul_pos != Vector3.ZERO and Vector2(x - gen.gul_pos.x, z - gen.gul_pos.z).length() < 5.5:
			continue
		if Vector2(x - gen.cave_front_pos.x, z - gen.cave_front_pos.z).length() < 3.5:
			continue
		# Şelale kaynağı bölgesi: yatak ve düşey kaya yüzü
		var falls_rx = 24.0 + sin(z * 0.07) * 5.0
		if z < -53.5 and absf(x - falls_rx) < 7.5:
			continue
		# Yemek potası çevresi ağaçsız kalsın
		if Vector2(x - 3.4, z + 8.2).length() < 5.0:
			continue
		return Vector3(x, _get_height(x, z), z)
	# Son çare: kısıtları gevşet — yine de merkez bölge ve su kontrolü korunur
	for _i in 25:
		var x = rng.randf_range(-58.0, 58.0)
		var z = rng.randf_range(-58.0, 58.0)
		if Vector2(x, z).length() < 5.0 or _is_in_water(x, z):
			continue
		if _is_in_farm_area(x, z, 1.5):
			continue
		if gen.gul_pos != Vector3.ZERO and Vector2(x - gen.gul_pos.x, z - gen.gul_pos.z).length() < 5.5:
			continue
		return Vector3(x, _get_height(x, z), z)
	return Vector3(12.0, _get_height(12.0, 12.0), 12.0)

## Ateşlerin yeniden doğacağı konum: tarla, çiftlik ve evin içi ile su
## bölgeleri hariç tutulur; aksi halde rastgele noktalar tehlikeli olabilir.
func _random_fire_pos(rng: RandomNumberGenerator) -> Vector3:
	for _i in 40:
		var x = rng.randf_range(-56.0, 56.0)
		var z = rng.randf_range(-56.0, 58.0)
		if _is_in_water(x, z) or _is_on_road(x, z):
			continue
		# Merkez bölge (oyuncu doğuşu + ana ev içi)
		if Vector2(x, z).length() < 6.0 or Vector2(x, z + 14.0).length() < 10.0:
			continue
		# Çiftlik çiti ve ekin alanları
		if _is_in_farm_area(x, z, 2.0) or _is_in_crop_field(x, z, 1.5):
			continue
		# Gül nine kulübesi (karşı köşe ev)
		if gen.gul_pos != Vector3.ZERO and Vector2(x - gen.gul_pos.x, z - gen.gul_pos.z).length() < 5.5:
			continue
		# Şelale kaynağı su yatağı
		var falls_rx = 24.0 + sin(z * 0.07) * 5.0
		if z < -53.5 and absf(x - falls_rx) < 7.5:
			continue
		return Vector3(x, _get_height(x, z) + 0.6, z)
	# Güvenli nokta bulunamazsa yine de kısıtlı denemeye düş
	return _random_pos(rng) + Vector3(0.0, 0.6, 0.0)

## Yağmur damgaları suyuna çarpılarak dalga tetikler.
## world_gen.gd'den gen.rain_enabled ve gen.rain_particles erişilir.
func _get_rain_water_sources() -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	# Yağmur etkinse ve water_material varsa
	if not gen.rain_enabled or water_material == null:
		return sources
	# Yağmur damgaları pozisyonunu kontrol et (gen.rain_particles konumundan)
	if gen.rain_particles:
		var rain_pos = gen.rain_particles.global_position
		var water_y := -0.35
		# Damga yukseklik kontrolü: particlenin y'su su seviyesinin yakınındaysa
		if abs(rain_pos.y - water_y) < 0.5:
			# Aynı konumdan çok yakın dalgaları önle
			var rain_xz := Vector2(rain_pos.x, rain_pos.z)
			if not _has_nearby_ripple(rain_xz):
				# Yağmur dalgasını başlat (strength 0.8, age 0)
				sources.append({"position": rain_xz, "strength": 0.8})
	# Eski impact pozisyonlarını temizle (yaşanmış ripple'lar)
	_rain_impact_positions.clear()
	return sources

func _has_nearby_ripple(pos: Vector2, radius: float = 1.0) -> bool:
	for r in _water_ripples:
		var ripple_pos: Vector2 = r["position"]
		if ripple_pos.distance_to(pos) < radius:
			return true
	return false

## Nesne suya çarptığında merkez + çevresinde küçük dalgalar üretir.
func _append_object_ripple_burst(sources: Array[Dictionary], center: Vector2, strength: float, ring_count: int = 4) -> void:
	sources.append({"position": center, "strength": strength, "age": 0.0})
	if ring_count <= 0:
		return
	var phase := fposmod(center.x * 0.37 + center.y * 0.73, TAU)
	for i in range(ring_count):
		var angle := phase + TAU * float(i) / float(ring_count)
		var radius := 0.38 if i % 2 == 0 else 0.56
		var p := center + Vector2(cos(angle), sin(angle)) * radius
		if not _is_in_water(p.x, p.y):
			continue
		var ring_strength := strength * (0.7 if i % 2 == 0 else 0.5)
		sources.append({"position": p, "strength": ring_strength, "age": 0.08 * float(i + 1)})

## Mermi/nesne suya değer değmez çağrılır; 0.45 sn'lik toplama aralığını
## beklemeden anında tek dalga üretir.
func _spawn_water_ripple(world_pos: Vector3, strength: float = 1.4) -> void:
	if water_material == null:
		return
	var center := Vector2(world_pos.x, world_pos.z)
	if not _is_in_water(center.x, center.y) or _has_nearby_ripple(center, 0.8):
		return
	_water_ripples.push_front({"position": center, "strength": strength, "age": 0.0})
	while _water_ripples.size() > RIPPLE_MAX:
		_water_ripples.pop_back()

## Su yüzeyine yaklaşan fizik nesneleri, NPC'leri ve dronu için dalga kümeleri toplar.
func _get_object_water_sources() -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	if water_material == null:
		return sources
	for node in GroupCache.nodes_in_group(gen.get_tree(), "water_ripple_objects", 0.3):
		if not (node is Node3D):
			continue
		var body := node as Node3D
		var pos := body.global_position
		var is_rigid := body is RigidBody3D
		var is_floater: bool = node.is_in_group("water_floaters")
		# Yalnızca su yüzeyine yakın çarpmalar ripple üretsin; derindeki nesneler sonsuza dek dalga yaratmasın.
		var near_surface := false
		if is_rigid:
			var max_y := 0.8 if is_floater else -0.05
			near_surface = pos.y >= -1.35 and pos.y <= max_y
		else:
			near_surface = absf(pos.y - WATER_LEVEL) <= 0.9
		if not near_surface:
			continue
		var center := Vector2(pos.x, pos.z)
		if not _is_in_water(center.x, center.y) or _has_nearby_ripple(center, 1.15):
			continue
		var speed := 0.0
		if body is RigidBody3D:
			speed = (body as RigidBody3D).linear_velocity.length()
		elif body is CharacterBody3D:
			speed = (body as CharacterBody3D).velocity.length()
		elif body.has_method("current_velocity"):
			var cv = body.call("current_velocity")
			if cv is Vector3:
				speed = cv.length()
		# Yüzmeyen ve artık hareket etmeyen nesneler (suya batıp dipte duran
		# taş/ok/et ya da hareketsiz duran NPC) sürekli dalga üretmesin;
		# yalnızca çarpma/hareket anında. Yüzen nesneler hafif dalga üretmeye devam eder.
		var min_move_speed := 0.1 if not is_rigid else 0.3
		if not is_floater and speed < min_move_speed:
			continue
		var max_strength := 2.0 if is_rigid else 1.6
		var min_strength := 0.9 if is_rigid else 0.8
		var strength := clampf(0.85 + speed * 0.055, min_strength, max_strength)
		_append_object_ripple_burst(sources, center, strength, 4 if is_rigid else 1)

	# Eski sahne düzeninde WaterBoxVariant adlarıyla duran kutular için uyumluluk.
	for i in range(4):
		var node_name := "WaterBoxVariant%d" % i
		var crate_node = gen.get_node_or_null(node_name) as StaticBody3D
		if crate_node == null:
			continue
		crate_node.add_to_group("crates")
		var crate_pos: Vector3 = crate_node.global_position
		if crate_pos.y < -1.35 or crate_pos.y > -0.05:
			continue
		var crate_center := Vector2(crate_pos.x, crate_pos.z)
		if _is_in_water(crate_center.x, crate_center.y) and not _has_nearby_ripple(crate_center, 1.15):
			_append_object_ripple_burst(sources, crate_center, 1.0)
	return sources

func _spawn_trees(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 202

	var grove_centers: Array[Vector3] = []
	for g in 7:
		grove_centers.append(_random_pos(rng))

	# Düşük poli GLB ağaçlar (poly.pizza / Quaternius CC0)
	var tree_files := ["Tree1.glb", "Tree2.glb", "Tree3.glb", "Tree4.glb", "Tree5.glb"]

	var tree_script = load("res://scripts/tree_wood.gd")
	for i in count:
		var pos: Vector3
		if rng.randf() < 0.72 and not grove_centers.is_empty():
			var grove = grove_centers[rng.randi() % grove_centers.size()]
			var a = rng.randf_range(0.0, TAU)
			var r = rng.randf_range(0.8, 7.0)
			var gx = grove.x + cos(a) * r
			var gz = grove.z + sin(a) * r
			pos = Vector3(gx, _get_height(gx, gz), gz)
			if _is_on_road(gx, gz) or _is_in_water(gx, gz) or Vector2(gx - 3.4, gz + 8.2).length() < 5.0:
				pos = _random_pos(rng)
		else:
			pos = _random_pos(rng)
		pos.y = _ground_y_low(pos.x, pos.z, 0.5)
		gen.tree_positions.append(pos)
		# GLB görseli ağaç gövdesinin çocuğu: yangın gövdeyi queue_free
		# ettiğinde model de birlikte yok olur.
		gen.tree_visuals.append([])
		var leaf_radius = rng.randf_range(1.1, 1.5) # RNG sırasını koru

		var tree = StaticBody3D.new()
		tree.set_script(tree_script)
		tree.position = pos
		var tree_yaw = rng.randf_range(0.0, TAU)
		tree.rotation.y = tree_yaw

		var col = CollisionShape3D.new()
		var cshape = CylinderShape3D.new()
		cshape.radius = 0.5
		cshape.height = 2.2
		col.shape = cshape
		col.position.y = 1.1
		tree.add_child(col)
		gen.add_child(tree)
		gen.tree_nodes.append(tree)

		var vis := NatureModels.instantiate(tree_files[i % tree_files.size()])
		if vis:
			# ~4.1-4.6 m boyunda ağaç (eski prosedürel ağaçla aynı ölçek)
			NatureModels.fit_height(vis, 2.9 + leaf_radius * 1.1)
			vis.position.y = NatureModels.ground_lift(vis)
			NatureModels.set_fade(vis, 95.0)
			tree.add_child(vis)

func _rock_variants(radius: float, radial_segments: int, rings: int, noise_strength: float, count: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for v in count:
		var tmp = Node3D.new()
		var mi = MeshInstance3D.new()
		mi.mesh = Models._rock_mesh(rng, radius, radial_segments, rings, noise_strength)
		mi.material_override = Models._rock_material()
		mi.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0, TAU), rng.randf_range(-0.25, 0.25))
		tmp.add_child(mi)
		out.append([mi.mesh, mi.transform])
		tmp.free()
	return out

func _spawn_rocks(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 303

	var variants = _rock_variants(0.6, 13, 8, 0.34, 4, rng)
	var buckets: Array = [[], [], [], []]
	# Her kaya: [düğüm, varyant, MultiMesh içindeki indeks]; toplanabilir olması için.
	var rock_entries: Array = []

	for i in count:
		var pos = _random_pos(rng)
		pos.y = _ground_y_low(pos.x, pos.z, 0.5)
		var s = rng.randf_range(0.4, 1.1)
		var yaw = rng.randf_range(0.0, TAU)
		var tilt = Vector3(rng.randf_range(-0.18, 0.18), 0.0, rng.randf_range(-0.18, 0.18))
		var v = rng.randi() % variants.size()

		# Model hiyerarşisi: rock(pos,rotY) > model(yoff,tilt,scale) > mesh(rot)
		var local = Transform3D(
			Basis.from_euler(tilt).scaled(Vector3(s * 1.2, s * 0.7, s)),
			Vector3(0.0, s * 0.02 - 0.05, 0.0))
		var vx: Transform3D = variants[v][1]
		var world = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), pos) * local * vx
		buckets[v].append(world)

		var rock = StaticBody3D.new()
		rock.set_script(load("res://scripts/rock_pickup.gd"))
		rock.position = pos

		var col = CollisionShape3D.new()
		var cshape = SphereShape3D.new()
		cshape.radius = 0.5 * s
		col.shape = cshape
		col.position.y = s * 0.1
		rock.add_child(col)

		gen.add_child(rock)
		rock_entries.append([rock, v, buckets[v].size() - 1])

	for v in variants.size():
		var arr: Array = buckets[v]
		if arr.is_empty():
			continue
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = variants[v][0]
		mm.instance_count = arr.size()
		for j in arr.size():
			mm.set_instance_transform(j, arr[j])
			# use_colors açıkken varsayılan renk siyahtır; beyaz atanmazsa taşlar koyu görünür.
			mm.set_instance_color(j, Color.WHITE)
		var mmi = MultiMeshInstance3D.new()
		mmi.name = "RockVariant%d" % v
		mmi.multimesh = mm
		mmi.visibility_range_end = 130.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gen.add_child(mmi)
		for entry in rock_entries:
			if entry[1] == v:
				entry[0].setup(mm, entry[2])

func _spawn_water_stones(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 505
	# Küçük taşlar: 3 kaya + 3 düşük poligon taş varyantı
	var rock_vars = _rock_variants(0.22, 9, 6, 0.3, 3, rng)
	var stone_vars = _rock_variants(0.09, 5, 3, 0.22, 3, rng)
	var variants: Array = rock_vars + stone_vars
	# Her varyantın baz yarıçapı (instance ölçeği = s / baz)
	var base_radii = [0.22, 0.22, 0.22, 0.09, 0.09, 0.09]
	var buckets: Array = [[], [], [], [], [], []]

	var placed = 0
	var attempts = 0
	while placed < count and attempts < count * 40:
		attempts += 1
		var x = rng.randf_range(-58.0, 58.0)
		var z = rng.randf_range(-58.0, 58.0)
		if _is_in_water(x, z) or _is_on_road(x, z):
			continue
		var lake_dist = Vector2(x + 28.0, z + 24.0).length()
		var river_x = 24.0 + sin(z * 0.07) * 5.0
		var river_dist = absf(x - river_x)
		var near_lake = lake_dist >= 6.5 and lake_dist < 9.5
		var near_river = river_dist >= 2.0 and river_dist < 4.8
		if not near_lake and not near_river:
			continue
		if Vector2(x, z).length() < 5.0 or Vector2(x, z + 14.0).length() < 8.5:
			continue
		var pos = Vector3(x, _ground_y_low(x, z, 0.25), z)
		var stone = StaticBody3D.new()
		stone.position = pos
		var s = rng.randf_range(0.12, 0.32)
		var yaw = rng.randf_range(0.0, TAU)
		var tilt = Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
		# %35 kaya, %65 düşük poligon taş (eski davranış)
		var v = rng.randi() % rock_vars.size() if rng.randf() < 0.35 else rock_vars.size() + rng.randi() % stone_vars.size()
		var sc: float = s / float(base_radii[v])
		var local = Transform3D(
			Basis.from_euler(tilt).scaled(Vector3.ONE * sc),
			Vector3(0.0, s * 0.3, 0.0))
		var vx: Transform3D = variants[v][1]
		var world = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), pos) * local * vx
		buckets[v].append(world)

		var col = CollisionShape3D.new()
		var cshape = SphereShape3D.new()
		cshape.radius = s * 0.9
		col.shape = cshape
		col.position.y = s * 0.35
		stone.add_child(col)

		gen.add_child(stone)
		placed += 1

	for v in variants.size():
		var arr: Array = buckets[v]
		if arr.is_empty():
			continue
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = variants[v][0]
		mm.instance_count = arr.size()
		for j in arr.size():
			mm.set_instance_transform(j, arr[j])
		var mmi = MultiMeshInstance3D.new()
		mmi.name = "WaterStoneVariant%d" % v
		mmi.multimesh = mm
		mmi.visibility_range_end = 110.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gen.add_child(mmi)

func _ensure_second_floor_colliders() -> void:
	var body = StaticBody3D.new()
	body.name = "SecondFloorSafetyCollider"
	var parts = [
		[Vector3(-1.0, 3.5, -14.0), Vector3(6.0, 0.2, 8.0)],
		[Vector3(3.0, 3.5, -11.0), Vector3(2.0, 0.2, 2.0)],
		[Vector3(3.0, 3.5, -17.4), Vector3(2.0, 0.2, 1.2)],
	]
	for p in parts:
		var col = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = p[1]
		col.shape = box
		col.position = p[0]
		body.add_child(col)
	gen.add_child(body)

func _build_charging_pod() -> void:
	var pod = StaticBody3D.new()
	pod.name = "ChargingPod"
	# Evin önünde, kapının solu: z=-10 cephe duvarının dışında, x=-1.7
	pod.position = Vector3(-1.7, _get_height(-1.7, -8.6) + 0.06, -8.6)

	var mi = MeshInstance3D.new()
	var cmesh = CylinderMesh.new()
	cmesh.top_radius = 0.7
	cmesh.bottom_radius = 0.75
	cmesh.height = 0.12
	var pmat = StandardMaterial3D.new()
	pmat.albedo_color = Color(0.1, 0.85, 0.45)
	pmat.emission_enabled = true
	pmat.emission = Color(0.1, 0.85, 0.45)
	pmat.emission_energy_multiplier = 1.5
	cmesh.material = pmat
	mi.mesh = cmesh
	pod.add_child(mi)

	var col = CollisionShape3D.new()
	var cshape = CylinderShape3D.new()
	cshape.radius = 0.75
	cshape.height = 0.12
	col.shape = cshape
	pod.add_child(col)

	gen.add_child(pod)

func _build_city() -> void:
	var city = Node3D.new()
	city.name = "City"
	gen.add_child(city)
	var center = Vector3(38.0, _get_height(38.0, -42.0), -42.0)
	var road_mat = StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.18, 0.17, 0.16)
	road_mat.roughness = 1.0
	var road = MeshInstance3D.new()
	var road_mesh = BoxMesh.new(); road_mesh.size = Vector3(34.0, 0.04, 3.4); road_mesh.material = road_mat
	road.mesh = road_mesh; road.position = center + Vector3(0.0, 0.03, 0.0); city.add_child(road)
	var cross = MeshInstance3D.new()
	var cross_mesh = BoxMesh.new(); cross_mesh.size = Vector3(3.4, 0.045, 30.0); cross_mesh.material = road_mat
	cross.mesh = cross_mesh; cross.position = center + Vector3(0.0, 0.035, 0.0); city.add_child(cross)
	# Yükseltilmiş kaldırımlar: kavşak boyunca kesintisiz yaya alanı.
	var curb_mat = StandardMaterial3D.new(); curb_mat.albedo_color = Color(0.38, 0.4, 0.42); curb_mat.roughness = 0.92
	for x in [-17.0, 17.0]:
		var curb = MeshInstance3D.new(); var cm = BoxMesh.new(); cm.size = Vector3(0.7, 0.16, 30.0); cm.material = curb_mat
		curb.mesh = cm; curb.position = center + Vector3(x, 0.11, 0.0); city.add_child(curb)
	for z in [-15.0, 15.0]:
		var curb = MeshInstance3D.new(); var cm = BoxMesh.new(); cm.size = Vector3(34.0, 0.16, 0.7); cm.material = curb_mat
		curb.mesh = cm; curb.position = center + Vector3(0.0, 0.11, z); city.add_child(curb)
	# Kesikli yol çizgileri ve dört yaya geçidi.
	var line_mat = StandardMaterial3D.new(); line_mat.albedo_color = Color(0.92, 0.82, 0.42); line_mat.roughness = 0.7
	for x in range(-14, 15, 4):
		var mark = MeshInstance3D.new(); var mm = BoxMesh.new(); mm.size = Vector3(1.7, 0.012, 0.08); mm.material = line_mat
		mark.mesh = mm; mark.position = center + Vector3(float(x), 0.065, 0.0); city.add_child(mark)
	for side in [-1.0, 1.0]:
		for i in range(6):
			var stripe = MeshInstance3D.new(); var sm = BoxMesh.new(); sm.size = Vector3(0.38, 0.018, 3.0); sm.material = StandardMaterial3D.new(); sm.material.albedo_color = Color(0.9, 0.9, 0.82)
			stripe.mesh = sm; stripe.position = center + Vector3(side * (2.2 + float(i) * 0.55), 0.075, 0.0); city.add_child(stripe)
	# Sokak aydınlatması ve sinyal direkleri; görünürlük gece de korunur.
	var lamp_mat = StandardMaterial3D.new(); lamp_mat.albedo_color = Color(0.08, 0.09, 0.1); lamp_mat.metallic = 0.7
	for p in [Vector3(-10,0,-8), Vector3(10,0,-8), Vector3(-10,0,8), Vector3(10,0,8)]:
		var pole = MeshInstance3D.new(); var pm = CylinderMesh.new(); pm.top_radius = 0.06; pm.bottom_radius = 0.1; pm.height = 3.4; pm.material = lamp_mat
		pole.mesh = pm; pole.position = center + p + Vector3(0, 1.7, 0); city.add_child(pole)
		var glow = OmniLight3D.new(); glow.light_color = Color(1.0, 0.72, 0.38); glow.light_energy = 1.1; glow.omni_range = 7.0; glow.position = center + p + Vector3(0, 3.35, 0); city.add_child(glow)
	for corner in [Vector3(-2.2,0,-2.2), Vector3(2.2,0,-2.2), Vector3(-2.2,0,2.2), Vector3(2.2,0,2.2)]:
		var signal_pole = MeshInstance3D.new(); var signal_mesh = BoxMesh.new(); signal_mesh.size = Vector3(0.16, 2.4, 0.16); signal_mesh.material = lamp_mat
		signal_pole.mesh = signal_mesh; signal_pole.position = center + corner + Vector3(0, 1.2, 0); city.add_child(signal_pole)
		var red = OmniLight3D.new(); red.light_color = Color(1.0, 0.08, 0.04); red.light_energy = 0.7; red.omni_range = 3.0; red.position = center + corner + Vector3(0, 2.35, 0); city.add_child(red)

	var house_mat = MD.plaster_material(Color(0.55, 0.38, 0.25), 0.9)
	var roof_mat = MD.roof_material(Color(0.28, 0.12, 0.1), 0.9)
	for i in 6:
		var side = -1.0 if i % 2 == 0 else 1.0
		var row = float(i) / 2.0 - 1.0
		var p = center + Vector3(row * 5.0, 0.0, side * 4.0)
		var body = MeshInstance3D.new()
		var bm = BoxMesh.new(); bm.size = Vector3(3.0, 2.0, 2.5); bm.material = house_mat
		body.mesh = bm; body.position = p + Vector3(0.0, 1.0, 0.0); city.add_child(body)
		var roof = MeshInstance3D.new()
		var rm = PrismMesh.new(); rm.size = Vector3(3.4, 0.8, 2.9); rm.material = roof_mat
		roof.mesh = rm; roof.position = p + Vector3(0.0, 2.35, 0.0); city.add_child(roof)
	# Genişletilmiş şehir dokusu: ana caddenin iki yanında orta katlı apartmanlar.
	var tower_mat = MD.plaster_material(Color(0.32, 0.42, 0.48), 0.75)
	for i in range(8):
		var side = -1.0 if i % 2 == 0 else 1.0
		var p = center + Vector3(-14.0 + float(i / 2) * 9.0, 0.0, side * 11.0)
		var b = MeshInstance3D.new(); var bm2 = BoxMesh.new(); bm2.size = Vector3(5.4, 5.0 + float(i % 3) * 1.5, 4.2); bm2.material = tower_mat
		b.mesh = bm2; b.position = p + Vector3(0, bm2.size.y * 0.5, 0); city.add_child(b)
		var roof2 = MeshInstance3D.new(); var rm2 = BoxMesh.new(); rm2.size = Vector3(5.7, 0.25, 4.5); rm2.material = roof_mat
		roof2.mesh = rm2; roof2.position = p + Vector3(0, bm2.size.y + 0.12, 0); city.add_child(roof2)
	# Tacirin şehir dükkânı; önündeki kapı eve dönüş noktasıdır.
	var shop = StaticBody3D.new()
	shop.name = "MerchantShop"
	shop.set_script(load("res://scripts/city_shop.gd"))
	shop.position = center + Vector3(0.0, 0.0, 7.0)
	var shop_body = MeshInstance3D.new()
	var shop_mesh = BoxMesh.new(); shop_mesh.size = Vector3(3.6, 2.2, 2.8); shop_mesh.material = house_mat
	shop_body.mesh = shop_mesh; shop_body.position.y = 1.1; shop.add_child(shop_body)
	var shop_col = CollisionShape3D.new()
	var shop_shape = BoxShape3D.new(); shop_shape.size = Vector3(3.6, 2.2, 2.8); shop_col.shape = shop_shape; shop_col.position.y = 1.1; shop.add_child(shop_col)
	var sign_label = Label3D.new(); sign_label.text = gen._tr("city.shop"); sign_label.position = Vector3(0.0, 2.5, -1.45); sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sign_label.font_size = 28; sign_label.modulate = Color(1.0, 0.85, 0.45); shop.add_child(sign_label)
	city.add_child(shop)
	var plaza = MeshInstance3D.new()
	var plaza_mesh = CylinderMesh.new(); plaza_mesh.top_radius = 2.0; plaza_mesh.bottom_radius = 2.0; plaza_mesh.height = 0.08; plaza_mesh.material = road_mat
	plaza.mesh = plaza_mesh; plaza.position = center + Vector3(0.0, 0.08, 0.0); city.add_child(plaza)

	# Basit şehir sakinleri, kediler ve köpekler.
	var rng = RandomNumberGenerator.new(); rng.seed = 12345
	for i in 5:
		var person = Node3D.new(); person.name = "CityPerson%d" % i
		var p = center + Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		person.position = Vector3(p.x, _get_height(p.x, p.z), p.z)
		var mat = StandardMaterial3D.new(); mat.albedo_color = [Color(0.2,0.35,0.65), Color(0.65,0.25,0.25), Color(0.3,0.55,0.3)][i % 3]
		var body_mesh = CapsuleMesh.new(); body_mesh.radius = 0.16; body_mesh.height = 0.7; body_mesh.material = mat
		var body_mi = MeshInstance3D.new(); body_mi.mesh = body_mesh; body_mi.position.y = 0.45; person.add_child(body_mi)
		var head_mesh = SphereMesh.new(); head_mesh.radius = 0.14; head_mesh.height = 0.28; head_mesh.material = StandardMaterial3D.new()
		var head_mi = MeshInstance3D.new(); head_mi.mesh = head_mesh; head_mi.position.y = 0.95; person.add_child(head_mi); city.add_child(person)
	for i in 4:
		var animal = Node3D.new(); animal.name = "CityCat%d" % i if i < 2 else "CityDog%d" % i
		var p = center + Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		animal.position = Vector3(p.x, _get_height(p.x, p.z) + 0.12, p.z)
		var am = StandardMaterial3D.new(); am.albedo_color = Color(0.5, 0.3, 0.18) if i < 2 else Color(0.25, 0.18, 0.12)
		var mesh = SphereMesh.new(); mesh.radius = 0.22 if i < 2 else 0.3; mesh.height = 0.28 if i < 2 else 0.4; mesh.material = am
		var mi = MeshInstance3D.new(); mi.mesh = mesh; animal.add_child(mi); city.add_child(animal)
	var label = Label3D.new(); label.text = gen._tr("city.name"); label.position = center + Vector3(0.0, 3.5, 0.0); label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.font_size = 32; label.modulate = Color(1.0, 0.85, 0.45); city.add_child(label)

func _build_farm() -> void:
	# Ana haritada küçük çiftlik: çitler + koyunlar + yem/su/süt görev objeleri
	# Eve daha yakın konum (ev ~0,-14 civarı)
	var base = Vector3(12.0, 0.0, 4.0)
	var offsets: Array[Vector3] = [Vector3.ZERO, Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2), Vector3(3, 0, 3), Vector3(-3, 0, 2), Vector3(4, 0, -2)]
	for off in offsets:
		var c: Vector3 = base + off
		if not _is_in_water(c.x, c.z):
			base = c
			break
	base.y = _get_height(base.x, base.z)
	var farm = Node3D.new()
	farm.name = "Farm"
	farm.position = base
	gen.add_child(farm)

	var wood_mat = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.52, 0.36, 0.2)
	wood_mat.roughness = 0.95
	var wood_dark = StandardMaterial3D.new()
	wood_dark.albedo_color = Color(0.35, 0.23, 0.13)
	wood_dark.roughness = 0.95

	var size_x = 8.0
	var size_z = 6.0
	gen.farm_center = base
	gen.farm_size = Vector2(size_x, size_z)
	var post_h = 1.1
	# Çit direkleri ve yatay tahtalar
	for i in range(9):
		var t = float(i) / 8.0
		var x = -size_x * 0.5 + t * size_x
		for zside in [-size_z * 0.5, size_z * 0.5]:
			_add_fence_post(farm, Vector3(x, post_h * 0.5, zside), wood_mat, post_h)
	for i in range(7):
		var t = float(i) / 6.0
		var z = -size_z * 0.5 + t * size_z
		for xside in [-size_x * 0.5, size_x * 0.5]:
			# kapı boşluğu (ön tarafta)
			if xside == size_x * 0.5 and absf(z) < 0.8:
				continue
			_add_fence_post(farm, Vector3(xside, post_h * 0.5, z), wood_mat, post_h)
	# Yatay çitler
	for zside in [-size_z * 0.5, size_z * 0.5]:
		_add_fence_rail(farm, Vector3(0.0, 0.45, zside), Vector3(size_x, 0.1, 0.12), wood_dark)
		_add_fence_rail(farm, Vector3(0.0, 0.85, zside), Vector3(size_x, 0.1, 0.12), wood_dark)
	for xside in [-size_x * 0.5, size_x * 0.5]:
		# ön tarafta kapı boşluğu bırak
		if xside == size_x * 0.5:
			_add_fence_rail(farm, Vector3(xside, 0.45, -2.0), Vector3(0.12, 0.1, 2.0), wood_dark)
			_add_fence_rail(farm, Vector3(xside, 0.85, -2.0), Vector3(0.12, 0.1, 2.0), wood_dark)
			_add_fence_rail(farm, Vector3(xside, 0.45, 2.0), Vector3(0.12, 0.1, 2.0), wood_dark)
			_add_fence_rail(farm, Vector3(xside, 0.85, 2.0), Vector3(0.12, 0.1, 2.0), wood_dark)
		else:
			_add_fence_rail(farm, Vector3(xside, 0.45, 0.0), Vector3(0.12, 0.1, size_z), wood_dark)
			_add_fence_rail(farm, Vector3(xside, 0.85, 0.0), Vector3(0.12, 0.1, size_z), wood_dark)

	# Açılır-kapanır çiftlik kapısı (ön boşlukta menteşeli)
	var gate = StaticBody3D.new()
	gate.name = "FarmGate"
	gate.position = Vector3(size_x * 0.5, 0.0, -0.95)
	gate.set_script(load("res://scripts/farm_gate.gd"))
	farm.add_child(gate)


	# Koyunlar
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var animal_script = load("res://scripts/animal.gd")
	for i in 3:
		var sheep = animal_script.new()
		sheep.animal_type = "sheep"
		sheep.name = "Sheep_%d" % i
		sheep.add_to_group("farm_sheep")
		sheep.position = base + Vector3(-1.5 + float(i) * 1.5, 0.2, -1.0 + float(i % 2) * 1.2)
		sheep.position.y = _get_height(sheep.position.x, sheep.position.z) + 0.1
		var sheep_points: Array[Vector3] = [
			base + Vector3(-2, 0, -1.5),
			base + Vector3(2, 0, -1.2),
			base + Vector3(-1.5, 0, 1.5),
			base + Vector3(2, 0, 1.5),
		]
		sheep.wander_points = sheep_points
		sheep.wander_bias = 0.75
		gen.add_child(sheep)

	# Görev objeleri: yem, su, süt
	_spawn_farm_task(base + Vector3(-3.2, 0.0, -2.5), "feed")
	_spawn_farm_task(base + Vector3(0.0, 0.0, -2.7), "water")
	_spawn_farm_task(base + Vector3(3.2, 0.0, -2.5), "milk")

	# Ekim alanları: patates ve mısır (suya denk gelmesin)
	var field_a = _build_crop_field(_find_dry_spot(base + Vector3(-7.0, 0.0, -1.0), 6.0), "potato")
	var field_b = _build_crop_field(_find_dry_spot(base + Vector3(-7.0, 0.0, 3.5), 6.0), "corn")

	# Çiftlik köpeği: çiftlik ve tarlalar arasında devriye gezer, tavşanları
	# uzak tutar, oyuncuya sadık; taş ve ok ile öldürülemez.
	var dog = animal_script.new()
	dog.animal_type = "dog"
	dog.is_guard_dog = true
	dog.name = "FarmDog"
	dog.night_active = true
	# Çitin dışında, doğu kenarında doğar; oyuncu uzaktayken de burada bekler.
	var dog_spawn := _find_dry_spot(base + Vector3(6.4, 0.0, 2.2), 1.0)
	dog.position = Vector3(dog_spawn.x, 0.0, dog_spawn.z)
	dog.position.y = _get_height(dog.position.x, dog.position.z) + 0.1
	dog.guard_home_position = base
	dog.guard_home_radius = 11.5
	dog.guard_wait_position = dog.position
	# Deviriye noktaları: çiftlik çiti ve tarla sınırlarının DIŞINDA kalır.
	var dog_points: Array[Vector3] = []
	for px in [-3.0, -1.0, 1.0, 3.0]:
		dog_points.append(base + Vector3(px, 0.0, -4.8))
		dog_points.append(base + Vector3(px, 0.0, 4.8))
	for pz in [-2.0, 0.0, 2.0]:
		dog_points.append(base + Vector3(-5.8, 0.0, pz))
		dog_points.append(base + Vector3(5.8, 0.0, pz))
	for fc in [field_a, field_b]:
		for i in 8:
			var ang = TAU * float(i) / 8.0
			dog_points.append(Vector3(fc.x + cos(ang) * 4.0, 0.0, fc.z + sin(ang) * 4.0))
	dog.wander_points = dog_points
	dog.wander_bias = 0.85
	gen.add_child(dog)

func _is_in_farm_area(x: float, z: float, margin: float = 0.3) -> bool:
	if gen.farm_size == Vector2.ZERO:
		return false
	return absf(x - gen.farm_center.x) <= (gen.farm_size.x * 0.5 + margin) and absf(z - gen.farm_center.z) <= (gen.farm_size.y * 0.5 + margin)

func _is_in_crop_field(x: float, z: float, margin: float = 0.6) -> bool:
	for c in gen.crop_field_centers:
		if absf(x - c.x) <= 2.5 + margin and absf(z - c.z) <= 1.75 + margin:
			return true
	return false

## Tarla alanı (çit içi çiftlik + ekim tarlaları): burada doğal ot/çiçek/çalı olmaz.
func _is_in_weed_free_zone(x: float, z: float) -> bool:
	return _is_in_farm_area(x, z, 1.0) or _is_in_crop_field(x, z, 1.0)

## Oyuncu evi alanı: merkezi (0, -14), kare 9x9 (x: -4.5..4.5, z: -18.5..-9.5).
## Hayvanların (özellikle gece avcısı kurt) evin içine girmesi engellenir.
func _is_in_house(x: float, z: float, margin: float = 0.3) -> bool:
	return absf(x - 0.0) <= (4.5 + margin) and absf(z - (-14.0)) <= (4.5 + margin)

func _find_dry_spot(start: Vector3, radius: float) -> Vector3:
	var p = start
	if not _is_in_water(p.x, p.z):
		return p
	var offsets: Array[Vector3] = [Vector3(radius,0,0), Vector3(-radius,0,0), Vector3(0,0,radius), Vector3(0,0,-radius), Vector3(radius,0,radius), Vector3(-radius,0,radius), Vector3(radius,0,-radius), Vector3(-radius,0,-radius)]
	for off in offsets:
		var c: Vector3 = start + off
		if not _is_in_water(c.x, c.z):
			return c
	return start

func _add_fence_post(parent: Node3D, pos: Vector3, mat: Material, h: float) -> void:
	var post = MeshInstance3D.new()
	var m = BoxMesh.new()
	m.size = Vector3(0.18, h, 0.18)
	m.material = mat
	post.mesh = m
	post.position = pos
	parent.add_child(post)
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	var sh = BoxShape3D.new(); sh.size = Vector3(0.18, h, 0.18)
	col.shape = sh
	body.add_child(col)
	body.position = pos
	parent.add_child(body)

func _add_fence_rail(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var rail = MeshInstance3D.new()
	var m = BoxMesh.new()
	m.size = size
	m.material = mat
	rail.mesh = m
	rail.position = pos
	parent.add_child(rail)
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	var sh = BoxShape3D.new(); sh.size = size
	col.shape = sh
	body.add_child(col)
	body.position = pos
	parent.add_child(body)

func _spawn_farm_task(pos: Vector3, task_id: String) -> void:
	var node = StaticBody3D.new()
	node.set_script(load("res://scripts/farm_task.gd"))
	node.task_id = task_id
	node.position = Vector3(pos.x, _get_height(pos.x, pos.z), pos.z)
	node.name = "FarmTask_%s" % task_id
	gen.add_child(node)

	var bucket_mat = StandardMaterial3D.new()
	bucket_mat.albedo_color = Color(0.7, 0.78, 0.85, 0.28)
	bucket_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bucket_mat.roughness = 0.25

	var base = MeshInstance3D.new()
	var bm = CylinderMesh.new()
	bm.top_radius = 0.34
	bm.bottom_radius = 0.28
	bm.height = 0.42
	bm.material = bucket_mat
	base.mesh = bm
	base.position.y = 0.21
	node.add_child(base)

	# İç doluluk göstergesi
	var fill = MeshInstance3D.new()
	fill.name = "Fill"
	var fm = CylinderMesh.new()
	fm.top_radius = 0.27
	fm.bottom_radius = 0.23
	fm.height = 0.28
	var fill_mat = StandardMaterial3D.new()
	if task_id == "water":
		fill_mat.albedo_color = Color(0.2, 0.55, 1.0, 0.95)
		fill_mat.emission_enabled = true
		fill_mat.emission = Color(0.15, 0.45, 0.9)
	elif task_id == "milk":
		fill_mat.albedo_color = Color(0.98, 0.98, 0.95, 0.98)
		fill_mat.emission_enabled = true
		fill_mat.emission = Color(0.8, 0.8, 0.75)
	else:
		fill_mat.albedo_color = Color(0.95, 0.82, 0.15, 0.98)
		fill_mat.emission_enabled = true
		fill_mat.emission = Color(0.75, 0.6, 0.1)
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.roughness = 0.4
	fm.material = fill_mat
	fill.mesh = fm
	fill.position.y = 0.22
	node.add_child(fill)

	var col = CollisionShape3D.new()
	var sh = CylinderShape3D.new(); sh.radius = 0.4; sh.height = 0.5
	col.shape = sh
	col.position.y = 0.25
	node.add_child(col)

	var label = Label3D.new()
	label.name = "Label"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 0.9, 0.0)
	label.font_size = 26
	label.modulate = Color(1.0, 0.95, 0.8)
	label.text = gen._tr("farm.feed") if task_id == "feed" else (gen._tr("farm.water") if task_id == "water" else gen._tr("farm.milk"))
	node.add_child(label)

func _build_crop_field(center: Vector3, crop_type: String) -> Vector3:
	var safe_center = _find_dry_spot(center, 3.0)
	gen.crop_field_centers.append(Vector3(safe_center.x, 0.0, safe_center.z))
	var field = Node3D.new()
	field.name = "CropField_%s" % crop_type
	field.position = Vector3(safe_center.x, _get_height(safe_center.x, safe_center.z), safe_center.z)
	gen.add_child(field)

	var soil_mat = StandardMaterial3D.new()
	soil_mat.albedo_color = Color(0.32, 0.22, 0.14)
	soil_mat.roughness = 1.0
	var border_mat = StandardMaterial3D.new()
	border_mat.albedo_color = Color(0.45, 0.32, 0.2)
	border_mat.roughness = 0.95

	# Toprak zemin
	var soil = MeshInstance3D.new()
	var sm = BoxMesh.new()
	sm.size = Vector3(4.6, 0.12, 3.0)
	sm.material = soil_mat
	soil.mesh = sm
	soil.position = Vector3(0.0, 0.06, 0.0)
	field.add_child(soil)

	# Kenar tahtaları
	for sx in [-2.35, 2.35]:
		var side = MeshInstance3D.new()
		var bm = BoxMesh.new(); bm.size = Vector3(0.12, 0.16, 3.1); bm.material = border_mat
		side.mesh = bm; side.position = Vector3(sx, 0.1, 0.0); field.add_child(side)
	for sz in [-1.55, 1.55]:
		var side = MeshInstance3D.new()
		var bm = BoxMesh.new(); bm.size = Vector3(4.8, 0.16, 0.12); bm.material = border_mat
		side.mesh = bm; side.position = Vector3(0.0, 0.1, sz); field.add_child(side)

	var label = Label3D.new()
	label.text = gen._tr("farm.potato_field") if crop_type == "potato" else gen._tr("farm.corn_field")
	label.position = Vector3(0.0, 0.9, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 24
	label.modulate = Color(0.9, 1.0, 0.75)
	field.add_child(label)

	for row in 2:
		for col in 3:
			var local = Vector3(-1.4 + float(col) * 1.4, 0.0, -0.55 + float(row) * 1.1)
			var plot = StaticBody3D.new()
			plot.set_script(load("res://scripts/farm_plot.gd"))
			plot.crop_type = crop_type
			plot.name = "Plot_%s_%d_%d" % [crop_type, row, col]
			plot.position = Vector3(safe_center.x + local.x, _get_height(safe_center.x + local.x, safe_center.z + local.z) - 0.04, safe_center.z + local.z)
			gen.add_child(plot)

			# toprak höyüğü görünümü
			var mound = MeshInstance3D.new()
			var mm = BoxMesh.new(); mm.size = Vector3(0.9, 0.12, 0.55); mm.material = soil_mat
			mound.mesh = mm; mound.position = Vector3(0.0, 0.04, 0.0); plot.add_child(mound)

			var col_shape = CollisionShape3D.new()
			var sh = BoxShape3D.new(); sh.size = Vector3(0.9, 0.12, 0.7)
			col_shape.shape = sh
			col_shape.position = Vector3(0.0, 0.04, 0.0)
			plot.add_child(col_shape)
	return safe_center

func _build_gul_hut() -> void:
	# Ters köşe: Şirin Dayı mağarasının (-52,-48) tam karşısı
	var base = Vector3(48.0, 0.0, 44.0)
	for off in [Vector3.ZERO, Vector3(6, 0, 0), Vector3(-6, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -6), Vector3(8, 0, 8), Vector3(-8, 0, -8)]:
		var c: Vector3 = base + off
		if not _is_in_water(c.x, c.z):
			base = c
			break
	var y = _get_height(base.x, base.z)
	var pos = Vector3(base.x, y, base.z)
	gen.gul_pos = pos
	# Kapı -X yönünde (harita merkezine bakar)
	gen.gul_front_pos = pos + Vector3(-2.4, 0.0, 0.0)

	var hut = Node3D.new()
	hut.name = "GulHut"
	hut.position = pos
	gen.add_child(hut)
	var gul_wardrobe: StaticBody3D = load("res://scripts/chest.gd").new()
	gul_wardrobe.name = "GulWardrobe"
	# Dolap kulübenin içinde, kapının sağ tarafında.
	gul_wardrobe.position = pos + Vector3(0.8, 0.0, 1.05)
	gen.add_child(gul_wardrobe)

	var wood_mat = MD.wood_material(Color(0.42, 0.3, 0.18), 0.9)
	var wood_dark = MD.wood_material(Color(0.3, 0.2, 0.12), 0.95)
	var roof_mat = MD.roof_material(Color(0.55, 0.25, 0.15), 0.85)
	var stone_mat = ShaderMaterial.new()
	stone_mat.shader = load("res://shaders/rock_improved.gdshader")

	# Zemin
	var floor_mi = MeshInstance3D.new()
	var fm = BoxMesh.new()
	fm.size = Vector3(3.6, 0.2, 3.6)
	fm.material = wood_dark
	floor_mi.mesh = fm
	floor_mi.position.y = 0.1
	hut.add_child(floor_mi)
	var floor_col = StaticBody3D.new()
	var fcol = CollisionShape3D.new()
	var fcs = BoxShape3D.new()
	fcs.size = Vector3(3.6, 0.2, 3.6)
	fcol.shape = fcs
	fcol.position.y = 0.1
	floor_col.add_child(fcol)
	hut.add_child(floor_col)

	# Duvarlar: arka (+X) tam, yanlar tam, ön (-X) kapı açıklıklı
	var back = MeshInstance3D.new()
	var bm = BoxMesh.new(); bm.size = Vector3(0.25, 2.0, 3.4); bm.material = wood_mat
	back.mesh = bm; back.position = Vector3(1.7, 1.0, 0); hut.add_child(back)
	for sz in [-1.7, 1.7]:
		var side = MeshInstance3D.new()
		var sm = BoxMesh.new(); sm.size = Vector3(3.4, 2.0, 0.25); sm.material = wood_mat
		side.mesh = sm; side.position = Vector3(0, 1.0, sz); hut.add_child(side)
	# Ön duvar: kapı (genişlik 0.9) dışında iki parça
	for seg_z in [-1.35, 1.35]:
		var front = MeshInstance3D.new()
		var frm = BoxMesh.new(); frm.size = Vector3(0.25, 2.0, 1.15); frm.material = wood_mat
		front.mesh = frm; front.position = Vector3(-1.7, 1.0, seg_z); hut.add_child(front)

	# Duvar çarpışmaları: NPC'ler ve hayvanlar kulübe içine giremez,
	# duvarın çevresinden dolaşır (kapı açıklığı -X tarafında kalır).
	var wall_parts = [
		[Vector3(1.7, 1.0, 0.0), Vector3(0.25, 2.0, 3.4)],   # arka
		[Vector3(0.0, 1.0, -1.7), Vector3(3.4, 2.0, 0.25)],  # sol yan
		[Vector3(0.0, 1.0, 1.7), Vector3(3.4, 2.0, 0.25)],   # sağ yan
		[Vector3(-1.7, 1.0, -1.35), Vector3(0.25, 2.0, 1.15)], # ön sol
		[Vector3(-1.7, 1.0, 1.35), Vector3(0.25, 2.0, 1.15)],  # ön sağ
	]
	for wp in wall_parts:
		var wcol = StaticBody3D.new()
		var wcs = CollisionShape3D.new()
		var wbox = BoxShape3D.new()
		wbox.size = wp[1]
		wcs.shape = wbox
		wcs.position = wp[0]
		wcol.add_child(wcs)
		hut.add_child(wcol)
	# Çatı (prizma)
	var roof = MeshInstance3D.new()
	var rm = PrismMesh.new()
	rm.size = Vector3(4.0, 1.5, 4.0)
	rm.material = roof_mat
	roof.mesh = rm
	roof.position.y = 2.7
	hut.add_child(roof)

	# Taş temel (kulübe dışına, duvarların içinde taş kalmasın)
	for i in 8:
		var rock = MeshInstance3D.new()
		var rmesh = SphereMesh.new()
		rmesh.radius = randf_range(0.25, 0.4)
		rmesh.height = rmesh.radius * 1.5
		rmesh.material = stone_mat
		rock.mesh = rmesh
		var a = TAU * float(i) / 8.0 + 0.3
		var rr = 2.75 + randf_range(-0.15, 0.15)
		rock.position = Vector3(cos(a) * rr, 0.08, sin(a) * rr)
		hut.add_child(rock)

	# İç ışık
	var lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 7.0
	lamp.position = Vector3(0.4, 1.6, 0)
	hut.add_child(lamp)
	gen.register_gated_light(lamp, 18.0)
	# Pencere, kapı çerçevesi, baca ve saksı detayları
	var frame_mat = MD.wood_material(Color(0.28, 0.18, 0.1), 0.95)
	for wz in [-0.9, 0.9]:
		var frame = MeshInstance3D.new()
		var frm_m = BoxMesh.new(); frm_m.size = Vector3(0.08, 0.75, 0.75); frm_m.material = frame_mat
		frame.mesh = frm_m; frame.position = Vector3(1.72, 1.15, wz); hut.add_child(frame)
		var glass = MeshInstance3D.new()
		var gm = BoxMesh.new(); gm.size = Vector3(0.03, 0.58, 0.58)
		var gmat = MD.glass_material(Color(0.7, 0.85, 0.95, 0.35))
		gm.material = gmat
		glass.mesh = gm; glass.position = Vector3(1.7, 1.15, wz); hut.add_child(glass)
	var door_frame_l = MeshInstance3D.new()
	var dfl_m = BoxMesh.new(); dfl_m.size = Vector3(0.12, 2.05, 0.12); dfl_m.material = frame_mat
	door_frame_l.mesh = dfl_m; door_frame_l.position = Vector3(-1.7, 1.02, -0.52); hut.add_child(door_frame_l)
	var door_frame_r = MeshInstance3D.new()
	door_frame_r.mesh = dfl_m.duplicate(); door_frame_r.position = Vector3(-1.7, 1.02, 0.52); hut.add_child(door_frame_r)
	var door_top = MeshInstance3D.new()
	var dt_m = BoxMesh.new(); dt_m.size = Vector3(0.12, 0.12, 1.16); dt_m.material = frame_mat
	door_top.mesh = dt_m; door_top.position = Vector3(-1.7, 2.0, 0.0); hut.add_child(door_top)
	var chimney = MeshInstance3D.new()
	var ch_m = BoxMesh.new(); ch_m.size = Vector3(0.45, 1.2, 0.45); ch_m.material = stone_mat
	chimney.mesh = ch_m; chimney.position = Vector3(1.0, 2.8, -1.0); hut.add_child(chimney)
	var chimney_cap = MeshInstance3D.new()
	var cc_m = BoxMesh.new(); cc_m.size = Vector3(0.65, 0.12, 0.65); cc_m.material = frame_mat
	chimney_cap.mesh = cc_m; chimney_cap.position = Vector3(1.0, 3.42, -1.0); hut.add_child(chimney_cap)
	var pot = MeshInstance3D.new()
	var pot_m = CylinderMesh.new(); pot_m.top_radius = 0.18; pot_m.bottom_radius = 0.12; pot_m.height = 0.22
	var pot_mat = MD.stone_material(Color(0.55, 0.28, 0.18), 0.9)
	pot_m.material = pot_mat
	pot.mesh = pot_m; pot.position = Vector3(-2.1, 0.2, 0.9); hut.add_child(pot)
	var flower = MeshInstance3D.new()
	var flower_m = SphereMesh.new(); flower_m.radius = 0.12; flower_m.height = 0.24
	var flower_mat = MD.fabric_material(Color(0.9, 0.35, 0.45), 0.8)
	flower_m.material = flower_mat
	flower.mesh = flower_m; flower.position = Vector3(-2.1, 0.42, 0.9); hut.add_child(flower)
	# Kulübe çatısı detayları: saçak, sırt ve çıtalar
	var eave = MeshInstance3D.new()
	var eave_m = BoxMesh.new(); eave_m.size = Vector3(4.2, 0.14, 4.2); eave_m.material = wood_dark
	eave.mesh = eave_m; eave.position = Vector3(0.0, 2.0, 0.0); hut.add_child(eave)
	for rz in [-0.75, 0.75]:
		var beam = MeshInstance3D.new()
		var beam_m = BoxMesh.new(); beam_m.size = Vector3(3.8, 0.16, 0.16); beam_m.material = wood_dark
		beam.mesh = beam_m; beam.position = Vector3(0.0, 1.55, rz); hut.add_child(beam)
	# Kapı önü basamak
	var step = MeshInstance3D.new()
	var step_m = BoxMesh.new(); step_m.size = Vector3(0.7, 0.12, 1.2); step_m.material = stone_mat
	step.mesh = step_m; step.position = Vector3(-1.95, 0.06, 0.0); hut.add_child(step)

	# Gül Ana NPC (kapıya yakın, -X'e bakar)
	var npc = StaticBody3D.new()
	npc.name = "GulAna"
	npc.set_script(load("res://scripts/gul_npc.gd"))
	npc.position = pos + Vector3(0.6, 0.0, 0.4)
	npc.rotation.y = -PI / 2.0
	gen.add_child(npc)
	gen.gul_npc = npc

	# Geçit açılınca yanan ışık (portalın içinde; _build_gul_portal konumlandırır)
	gen.gul_gate_light = OmniLight3D.new()
	gen.gul_gate_light.name = "GulGateLight"
	gen.gul_gate_light.light_color = Color(0.62, 0.35, 1.0)
	gen.gul_gate_light.light_energy = 0.0
	gen.gul_gate_light.omni_range = 6.0
	gen.gul_gate_light.position = pos + Vector3(-3.0, 1.3, -3.5)
	gen.add_child(gen.gul_gate_light)
	gen.register_gated_light(gen.gul_gate_light, 30.0)

	# Mor portal: elma görevi bitince belirir, kartal arenasına ışınlar
	_build_gul_portal()

func _decorate_hut_task_notes(hut: Node3D) -> void:
	# Kapının iki yanındaki tahtalara asılmış, her açılışta hafifçe farklı
	# konumlanan görev notları.
	var notes = [
		gen._tr("quest.fire"),
		gen._tr("quest.meat"),
		gen._tr("quest.wood"),
		gen._tr("quest.fruit"),
		gen._tr("quest.cooked"),
		gen._tr("quest.eagle")
	]
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var paper_colors = [Color("#fff0b8"), Color("#f7e3a0"), Color("#ffe9c6"), Color("#e8f0c2")]
	for i in 6:
		var side = -1.0 if i % 2 == 0 else 1.0
		var note = Node3D.new()
		note.name = "TaskNote%d" % i
		note.position = Vector3(-1.86, rng.randf_range(0.72, 1.55), side * rng.randf_range(0.78, 1.38))
		note.rotation = Vector3(0.0, -PI / 2.0, rng.randf_range(-0.10, 0.10))
		hut.add_child(note)

		var paper = MeshInstance3D.new()
		var paper_mesh = BoxMesh.new()
		paper_mesh.size = Vector3(0.025, rng.randf_range(0.36, 0.48), rng.randf_range(0.46, 0.62))
		var paper_mat = StandardMaterial3D.new()
		paper_mat.albedo_color = paper_colors[rng.randi_range(0, paper_colors.size() - 1)]
		paper_mat.roughness = 0.95
		paper_mesh.material = paper_mat
		paper.mesh = paper_mesh
		note.add_child(paper)

		var label = Label3D.new()
		label.text = gen._tr("world.note_prefix") + notes[i]
		label.position = Vector3(-0.018, 0.0, 0.0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 22
		label.modulate = Color("#4a3028")
		label.outline_size = 3
		label.outline_modulate = Color(1.0, 0.9, 0.7, 0.8)
		label.scale = Vector3(0.72, 0.72, 0.72)
		note.add_child(label)

func _decorate_home_task_notes(building: Node3D) -> void:
	if building == null:
		return
	var notes = [gen._tr("quest.fire"), gen._tr("quest.meat"), gen._tr("quest.wood"), gen._tr("quest.fruit"), gen._tr("quest.cooked")]
	var paper_colors = [Color("#fff0b8"), Color("#f7e3a0"), Color("#ffe9c6"), Color("#e8f0c2")]
	var rng = RandomNumberGenerator.new()
	rng.seed = 2905
	# Ana evin ön duvarında, kapının iki yanında asılı notlar.
	for i in 6:
		var side = -1.0 if i % 2 == 0 else 1.0
		var note = Node3D.new()
		note.name = "HomeTaskNote%d" % i
		note.position = Vector3(side * rng.randf_range(0.95, 2.35), rng.randf_range(0.85, 1.8), 4.12)
		note.rotation.z = rng.randf_range(-0.1, 0.1)
		building.add_child(note)
		var paper = MeshInstance3D.new()
		var paper_mesh = BoxMesh.new()
		paper_mesh.size = Vector3(rng.randf_range(0.42, 0.58), rng.randf_range(0.36, 0.48), 0.025)
		var paper_mat = StandardMaterial3D.new()
		paper_mat.albedo_color = paper_colors[rng.randi_range(0, paper_colors.size() - 1)]
		paper_mat.roughness = 0.95
		paper_mesh.material = paper_mat
		paper.mesh = paper_mesh
		note.add_child(paper)
		var label = Label3D.new()
		label.text = gen._tr("world.note_prefix") + notes[i % notes.size()]
		label.position = Vector3(0.0, 0.0, -0.018)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 22
		label.modulate = Color("#4a3028")
		label.outline_size = 3
		label.outline_modulate = Color(1.0, 0.9, 0.7, 0.8)
		label.scale = Vector3(0.72, 0.72, 0.72)
		note.add_child(label)

func _build_gul_portal() -> void:
	# Şirin Dayı mağara girişi tarzında, kulübenin arkasındaki dağ yamacına
	# yakın taş kemer. Kulübenin önü -X yönünde olduğundan arka taraf +X'tir.
	var px = gen.gul_pos.x + 5.0
	var pz = gen.gul_pos.z
	var py = _get_height(px, pz)
	var portal = Node3D.new()
	portal.name = "GulPortal"
	portal.position = Vector3(px, py, pz)
	portal.rotation.y = PI / 2.0 # Giriş yüzü dağ yamacından kulübeye bakar.
	# Kayıt yükleme sırası portalın oluşturulmasından önce tamamlanmış olabilir.
	# Bu yüzden görünürlük burada da doğrudan mevcut görev durumundan ayarlanır.
	portal.visible = gen.eagle_unlocked
	gen.add_child(portal)
	gen.gul_portal = portal

	var rock_mat = ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock_improved.gdshader")
	var dark_mat = StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.03, 0.03, 0.05)
	dark_mat.roughness = 1.0

	# Koyu açıklık (külübe tarafı, +Z)
	var hole = MeshInstance3D.new()
	var hm = BoxMesh.new()
	hm.size = Vector3(1.9, 2.1, 0.4)
	hm.material = dark_mat
	hole.mesh = hm
	hole.position = Vector3(0.0, 1.05, 0.35)
	portal.add_child(hole)

	# Mor enerji perdesi
	var curtain_mat = StandardMaterial3D.new()
	curtain_mat.albedo_color = Color(0.55, 0.3, 0.95, 0.5)
	curtain_mat.emission_enabled = true
	curtain_mat.emission = Color(0.55, 0.3, 0.95)
	curtain_mat.emission_energy_multiplier = 2.2
	curtain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var curtain = MeshInstance3D.new()
	var cm = BoxMesh.new()
	cm.size = Vector3(1.7, 1.9, 0.08)
	cm.material = curtain_mat
	curtain.mesh = cm
	curtain.position = Vector3(0.0, 1.05, 0.5)
	portal.add_child(curtain)

	# Üst saçak
	var top = MeshInstance3D.new()
	var tm = BoxMesh.new()
	tm.size = Vector3(2.8, 0.7, 1.5)
	tm.material = rock_mat
	top.mesh = tm
	top.position = Vector3(0.0, 2.25, -0.1)
	top.rotation.z = deg_to_rad(-3.0)
	portal.add_child(top)

	# Yan kayalar
	for sx in [-1.15, 1.15]:
		var side = MeshInstance3D.new()
		var sm = BoxMesh.new()
		sm.size = Vector3(0.7, 2.3, 1.1)
		sm.material = rock_mat
		side.mesh = sm
		side.position = Vector3(sx, 1.1, -0.15)
		side.rotation.z = deg_to_rad(6.0 * signf(sx))
		portal.add_child(side)

	# Açılış tarafındaki mor ışık
	if gen.gul_gate_light:
		gen.gul_gate_light.position = portal.position + Vector3(0.0, 1.6, 0.2)

	var area = Area3D.new()
	area.name = "GulPortalArea"
	area.monitoring = gen.eagle_unlocked
	area.position = Vector3(0.0, 1.1, -0.9)
	portal.add_child(area)
	var acol = CollisionShape3D.new()
	var ash = SphereShape3D.new()
	ash.radius = 1.7
	acol.shape = ash
	area.add_child(acol)
	area.body_entered.connect(Callable(gen, "_on_hut_passage_entered"))
	gen.gul_portal_area = area

func _build_south_mine_entrance() -> void:
	var pos = Vector3(0.0, _get_height(0.0, 56.0), 56.0)
	var rock_mat = StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.28, 0.26, 0.25)
	rock_mat.roughness = 0.92
	var portal_mat = StandardMaterial3D.new()
	portal_mat.albedo_color = Color(0.12, 0.1, 0.08)
	portal_mat.emission_enabled = true
	portal_mat.emission = Color(0.85, 0.65, 0.15)
	portal_mat.emission_energy_multiplier = 0.35

	var arch = Node3D.new()
	arch.name = "SouthMineArch"
	arch.position = pos
	gen.add_child(arch)
	for off in [Vector3(-1.3, 1.3, 0.0), Vector3(1.3, 1.3, 0.0), Vector3(0.0, 2.5, 0.0)]:
		var pillar = MeshInstance3D.new()
		var pm = BoxMesh.new()
		pm.size = Vector3(3.4, 0.8, 1.2) if off.y > 2.0 else Vector3(0.9, 2.6, 1.2)
		pm.material = rock_mat
		pillar.mesh = pm
		pillar.position = off
		arch.add_child(pillar)
	# Kemerin iki yanına meşale: mağara girişi uzaktan aydınlık görünür.
	for side in [-1.0, 1.0]:
		var torch := Torch.new()
		torch.position = Vector3(1.05 * side, 2.65, 0.62)
		torch.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
		arch.add_child(torch)
		torch.setup(1.8, 9.0)

	var door = StaticBody3D.new()
	door.name = "SouthMineEntrance"
	door.position = pos + Vector3(0.0, 0.0, 0.0)
	var col = CollisionShape3D.new()
	var sh = BoxShape3D.new(); sh.size = Vector3(1.8, 2.2, 0.8)
	col.shape = sh; col.position.y = 1.1
	door.add_child(col)
	var mi = MeshInstance3D.new()
	var dm = BoxMesh.new(); dm.size = Vector3(1.7, 2.1, 0.4); dm.material = portal_mat
	mi.mesh = dm; mi.position.y = 1.05
	door.add_child(mi)
	door.set_script(load("res://scripts/mine_entrance.gd"))
	gen.add_child(door)

func _spawn_apple_pickups() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 777
	if gen.tree_positions.is_empty():
		return
	# Gül Ana evi yakınındaki ağaçlara elma yerleştir (gorev icin erisilebilir olsun)
	var near_trees: Array[Vector3] = []
	for tp in gen.tree_positions:
		if tp.distance_to(gen.gul_pos) <= 20.0:
			near_trees.append(tp)
	if near_trees.is_empty():
		near_trees = gen.tree_positions.duplicate()
	# Elmaları yakın ağaçların yapraklarına dağıt: 8 elma
	for i in 8:
		var tp: Vector3 = near_trees[rng.randi() % near_trees.size()]
		var a = rng.randf_range(0.0, TAU)
		var r = rng.randf_range(0.4, 1.2)
		var p = Vector3(
			tp.x + cos(a) * r,
			tp.y + rng.randf_range(2.2, 3.1),
			tp.z + sin(a) * r)
		var apple = StaticBody3D.new()
		apple.name = "Apple"
		apple.add_to_group("burnable")
		apple.set_script(load("res://scripts/apple.gd"))
		apple.position = p
		gen.add_child(apple)

func _build_kitchen_ladder() -> void:
	# Mutfak yanında, evin dış duvarına dayalı dik merdiven
	var ladder = Area3D.new()
	ladder.name = "KitchenLadder"
	ladder.add_to_group("ladder")
	ladder.position = Vector3(-3.3, 0.0, -18.45)

	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(0.7, 7.4, 0.6)
	col.shape = shape
	col.position = Vector3(0.0, 3.7, 0.0)
	ladder.add_child(col)
	gen.add_child(ladder)

	var metal = StandardMaterial3D.new()
	metal.albedo_color = Color(0.45, 0.45, 0.50)
	metal.metallic = 0.4
	metal.roughness = 0.5
	var wood = StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.28, 0.16)
	wood.roughness = 0.9

	for xoff in [-0.18, 0.18]:
		var rail = MeshInstance3D.new()
		var rm = BoxMesh.new()
		rm.size = Vector3(0.06, 7.2, 0.06)
		rail.mesh = rm
		rail.material_override = metal
		rail.position = Vector3(xoff, 3.6, 0.0)
		ladder.add_child(rail)

	for i in range(14):
		var step = MeshInstance3D.new()
		var sm = BoxMesh.new()
		sm.size = Vector3(0.42, 0.04, 0.08)
		step.mesh = sm
		step.material_override = wood
		step.position = Vector3(0.0, 0.35 + float(i) * 0.48, 0.0)
		ladder.add_child(step)

func _spawn_stars(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 909
	var star_mat = StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 1.0, 0.95, 1.0)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 1.0, 0.9)
	star_mat.emission_energy_multiplier = 5.0
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh = SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.material = star_mat
	for i in count:
		var s = MeshInstance3D.new()
		s.mesh = mesh
		var angle = rng.randf_range(0.0, TAU)
		var dist = rng.randf_range(20.0, 65.0)
		var height = rng.randf_range(25.0, 55.0)
		s.position = Vector3(cos(angle) * dist, height, sin(angle) * dist)
		var sc = rng.randf_range(0.4, 1.2)
		s.scale = Vector3.ONE * sc
		s.visible = false
		gen.add_child(s)
		gen.stars.append(s)

func _spawn_clouds(count: int) -> void:
	MapLookScript.spawn_clouds(gen, count, gen.clouds)

func _sample_water_edge_points(rng: RandomNumberGenerator, count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var attempts = 0
	while points.size() < count and attempts < count * 30:
		attempts += 1
		var x = rng.randf_range(-58.0, 58.0)
		var z = rng.randf_range(-58.0, 58.0)
		if _is_in_water(x, z) or _is_on_road(x, z):
			continue
		var lake_dist = Vector2(x + 28.0, z + 24.0).length()
		var river_x = 24.0 + sin(z * 0.07) * 5.0
		var river_dist = absf(x - river_x)
		var near_lake = lake_dist >= 6.5 and lake_dist < 10.5
		var near_river = river_dist >= 2.0 and river_dist < 5.5
		if near_lake or near_river:
			points.append(Vector3(x, _get_height(x, z), z))
	return points

func _spawn_animals() -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var animal_script = load("res://scripts/animal.gd")
	var water_points = _sample_water_edge_points(rng, 24)
	# Normal tavşan popülasyonu; aşırı kalabalık olmasın.
	for i in 10:
		var rabbit = animal_script.new()
		rabbit.animal_type = "rabbit"
		# Gece çoğu tavşan saklanır; yalnızca birkaçı sakin dolaşmaya devam eder.
		rabbit.night_active = i < 3
		if i < 5 and not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			var rp = wp + Vector3(rng.randf_range(-1.5, 1.5), 0.2, rng.randf_range(-1.5, 1.5))
			# Kenar noktası suya çok yakınsa tavşan suya doğmasın
			if _is_in_water(rp.x, rp.z):
				rp = wp + Vector3(0.0, 0.2, 0.0)
			rabbit.position = rp
			rabbit.position.y = _get_height(rabbit.position.x, rabbit.position.z) + 0.2
		elif i < 9:
			# Şirin Dayı görevi için mağara çevresinde garanti av alanı.
			var cave_x = -52.0 + rng.randf_range(-8.0, 8.0)
			var cave_z = -48.0 + rng.randf_range(-8.0, 8.0)
			if _is_in_water(cave_x, cave_z):
				cave_x += 5.0
			rabbit.position = Vector3(cave_x, _get_height(cave_x, cave_z) + 0.2, cave_z)
		else:
			var near_pos = _random_rabbit_pos(rng)
			rabbit.position = near_pos + Vector3(0.0, 0.2, 0.0)
		rabbit.wander_points = water_points
		rabbit.wander_bias = 0.45
		gen.add_child(rabbit)

	# Ana haritadaki evin çevresinde dolaşan iki kedi (kapı önü ve yan bahçe).
	var house_cat_points: Array[Vector3] = []
	for hp in [Vector2(-6.5, -12.5), Vector2(-6.0, -8.5), Vector2(-2.5, -7.8), Vector2(2.5, -7.8), Vector2(6.0, -8.5), Vector2(6.5, -12.5), Vector2(6.0, -17.5), Vector2(0.0, -20.0), Vector2(-6.0, -17.5)]:
		if _is_in_house(hp.x, hp.y, 0.5) or _is_in_water(hp.x, hp.y) or _is_on_road(hp.x, hp.y):
			continue
		house_cat_points.append(Vector3(hp.x, _get_height(hp.x, hp.y), hp.y))
	var house_cat_starts: Array[Vector3] = [Vector3(-5.8, 0.0, -11.0), Vector3(5.6, 0.0, -14.5)]
	for i in 2:
		var cat = animal_script.new()
		cat.animal_type = "cat"
		cat.name = "HouseCat%d" % (i + 1)
		cat.night_active = true
		var cat_start: Vector3 = house_cat_starts[i]
		if _is_in_house(cat_start.x, cat_start.z, 0.5) or _is_in_water(cat_start.x, cat_start.z):
			cat_start = house_cat_points[i % house_cat_points.size()] if not house_cat_points.is_empty() else Vector3(-6.5, 0.0, -12.5)
		cat.position = Vector3(cat_start.x, _get_height(cat_start.x, cat_start.z) + 0.1, cat_start.z)
		cat.wander_points = house_cat_points
		cat.wander_bias = 0.8
		gen.add_child(cat)

	for i in 12:
		var bird = animal_script.new()
		bird.animal_type = "bird"
		bird.night_active = i < 2
		if not gen.tree_positions.is_empty() and i < 8:
			var tree_pos: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
			var orbit_r = rng.randf_range(1.8, 3.5)
			var flight_y = tree_pos.y + rng.randf_range(3.5, 5.5)
			bird.orbit_center = Vector3(tree_pos.x, flight_y, tree_pos.z)
			bird.orbit_radius = orbit_r
			bird.orbit_speed = rng.randf_range(0.7, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
			bird.orbit_angle = rng.randf_range(0.0, TAU)
			bird.position = bird.orbit_center + Vector3(cos(bird.orbit_angle), 0.0, sin(bird.orbit_angle)) * orbit_r
		else:
			var cx = _random_pos(rng)
			var flight_y = _get_height(cx.x, cx.z) + rng.randf_range(4.0, 7.0)
			bird.orbit_center = Vector3(cx.x, flight_y, cx.z)
			bird.orbit_radius = rng.randf_range(1.5, 3.0)
			bird.orbit_speed = rng.randf_range(0.6, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)
			bird.orbit_angle = rng.randf_range(0.0, TAU)
			bird.position = bird.orbit_center + Vector3(cos(bird.orbit_angle), 0.0, sin(bird.orbit_angle)) * bird.orbit_radius
		gen.add_child(bird)

	# Yengeçler: su kenarında, su içinde olabilir
	for i in 6:
		var crab = animal_script.new()
		crab.animal_type = "crab"
		crab.night_active = false
		if not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			crab.position = wp + Vector3(rng.randf_range(-2.0, 2.0), 0.0, rng.randf_range(-2.0, 2.0))
			# Su yatağına düşen yengeç ilk fizik karesinde boğulmasın.
			crab.position.y = maxf(_get_height(crab.position.x, crab.position.z) + 0.1, -0.30)
		else:
			crab.position = _random_pos(rng) + Vector3(0.0, 0.1, 0.0)
		gen.add_child(crab)

	# Sincaplar: ağaç dipllerinde
	for i in 8:
		var squirrel = animal_script.new()
		squirrel.animal_type = "squirrel"
		squirrel.night_active = false
		if not gen.tree_positions.is_empty():
			var tree_pos: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
			squirrel.position = tree_pos + Vector3(rng.randf_range(-2.0, 2.0), 0.2, rng.randf_range(-2.0, 2.0))
			squirrel.position.y = _get_height(squirrel.position.x, squirrel.position.z) + 0.2
		else:
			squirrel.position = _random_pos(rng) + Vector3(0.0, 0.2, 0.0)
		gen.add_child(squirrel)

	# Yılanlar: kaya dipllerinde
	for i in 6:
		var snake = animal_script.new()
		snake.animal_type = "snake"
		snake.night_active = false
		snake.position = _random_pos(rng) + Vector3(0.0, 0.15, 0.0)
		gen.add_child(snake)

	# Kirpiler: ağaç diplerinde ve çalılıklarda yavaş dolaşır
	for i in 6:
		var hedgehog = animal_script.new()
		hedgehog.animal_type = "hedgehog"
		hedgehog.night_active = false
		if not gen.tree_positions.is_empty() and rng.randf() < 0.7:
			var tree_pos: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
			hedgehog.position = tree_pos + Vector3(rng.randf_range(-2.5, 2.5), 0.1, rng.randf_range(-2.5, 2.5))
			hedgehog.position.y = _get_height(hedgehog.position.x, hedgehog.position.z) + 0.1
		else:
			hedgehog.position = _random_pos(rng) + Vector3(0.0, 0.1, 0.0)
		gen.add_child(hedgehog)

	# Ördekler: göl/nehir suyu üzerinde yüzer (karada gezmez)
	for i in 6:
		var duck = animal_script.new()
		duck.animal_type = "duck"
		duck.night_active = false
		var placed = false
		for attempt in 60:
			var wx = rng.randf_range(-58.0, 58.0)
			var wz = rng.randf_range(-58.0, 58.0)
			if _is_in_water(wx, wz):
				# Su yüzeyi gövdenin alt kısmını örtsün; ayaklar suyun içinde kalır.
				duck.position = Vector3(wx, -0.54, wz)
				placed = true
				break
		if not placed:
			duck.position = Vector3(-28.0, -0.54, -24.0) # göl merkezi
		gen.add_child(duck)

	# Martılar: su kenarında uçan kuşlar
	for i in 8:
		var seagull = animal_script.new()
		seagull.animal_type = "seagull"
		seagull.night_active = false
		if not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			var flight_y = wp.y + rng.randf_range(4.0, 8.0)
			seagull.orbit_center = Vector3(wp.x, flight_y, wp.z)
			seagull.orbit_radius = rng.randf_range(6.0, 12.0)
			seagull.orbit_speed = rng.randf_range(0.8, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0)
			seagull.orbit_angle = rng.randf_range(0.0, TAU)
			seagull.position = seagull.orbit_center + Vector3(cos(seagull.orbit_angle), 0.0, sin(seagull.orbit_angle)) * seagull.orbit_radius
		else:
			seagull.position = _random_pos(rng) + Vector3(0.0, rng.randf_range(5.0, 9.0), 0.0)
		gen.add_child(seagull)

	# Dış dünya örümcekleri: maden türlerinin bir karışımı (normal/hızlı/iri)
	var spider_script = load("res://scripts/mine_spider.gd")
	var world_spider_variants := ["normal", "normal", "fast", "normal", "brute", "fast"]
	for i in world_spider_variants.size():
		var sp := CharacterBody3D.new()
		sp.name = "WorldSpider_%d" % i
		sp.set_script(spider_script)
		sp.variant = world_spider_variants[i]
		sp.position = _random_pos(rng)
		gen.add_child(sp)

	# Gece avcıları: kurtlar ve yaban köpekleri. Gündüz pasif dolaşır,
	# gece oyuncuyu kovalayıp ısırır.
	for i in 3:
		var wolf = animal_script.new()
		wolf.animal_type = "wolf"
		wolf.night_active = true
		wolf.position = _predator_pos(rng)
		gen.add_child(wolf)
	for i in 2:
		var wild_dog = animal_script.new()
		wild_dog.animal_type = "wild_dog"
		wild_dog.night_active = true
		wild_dog.position = _predator_pos(rng)
		gen.add_child(wild_dog)

func _predator_pos(rng: RandomNumberGenerator) -> Vector3:
	# Orman kenarlarını tercih eder; su, tarla ve oyuncu doğuş bölgesi hariç.
	for attempt in 20:
		var base: Vector3
		if not gen.tree_positions.is_empty() and rng.randf() < 0.65:
			var tp: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
			base = tp + Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0))
		else:
			base = _random_pos(rng)
		if _is_in_water(base.x, base.z):
			continue
		if _is_in_farm_area(base.x, base.z, 3.0):
			continue
		if Vector2(base.x, base.z).length() < 12.0:
			continue
		return Vector3(base.x, _get_height(base.x, base.z) + 0.1, base.z)
	return _random_pos(rng) + Vector3(0.0, 0.1, 0.0)

func _random_rabbit_pos(rng: RandomNumberGenerator) -> Vector3:
	# Oyuncu çevresinde görünür bir popülasyon tut; su, yol ve evin içi hariç.
	for _i in 30:
		var x = rng.randf_range(-24.0, 24.0)
		var z = rng.randf_range(-24.0, 24.0)
		if Vector2(x, z).length() < 5.0 or Vector2(x, z + 14.0).length() < 8.5:
			continue
		if _is_on_road(x, z) or _is_in_water(x, z):
			continue
		return Vector3(x, _get_height(x, z), z)
	return _random_pos(rng)

const BASE_PREY_RESPAWN_COUNTS := {
	"rabbit": 4,
	"squirrel": 3,
	"hedgehog": 3,
	"bird": 4,
}

## Avcılar en alt basamaktaki yabani av türlerinden birini tamamen bitirirse
## (sahnede 0 adet kalırsa), o türden rastgele konumlarda yeniden üretir.
func _ensure_prey_population() -> void:
	var tree := gen.get_tree()
	if tree == null:
		return
	var counts := {}
	for prey_type in BASE_PREY_RESPAWN_COUNTS.keys():
		counts[prey_type] = 0
	for node in GroupCache.nodes_in_group(tree, "animals", 0.2):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if "animal_type" in node:
			var t: String = str(node.animal_type)
			if counts.has(t):
				counts[t] = int(counts[t]) + 1
	var missing: Array[String] = []
	for prey_type in BASE_PREY_RESPAWN_COUNTS.keys():
		if int(counts[prey_type]) == 0:
			missing.append(prey_type)
	if missing.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var animal_script = load("res://scripts/animal.gd")
	var water_points: Array[Vector3] = []
	if "rabbit" in missing:
		water_points = _sample_water_edge_points(rng, 16)
	for prey_type in missing:
		var spawn_count: int = int(BASE_PREY_RESPAWN_COUNTS[prey_type])
		for i in spawn_count:
			var a = animal_script.new()
			a.animal_type = prey_type
			if prey_type == "rabbit":
				a.night_active = i == 0
				a.position = _random_rabbit_pos(rng) + Vector3(0.0, 0.2, 0.0)
				a.wander_points = water_points
				a.wander_bias = 0.45
			elif prey_type == "squirrel":
				a.night_active = false
				if not gen.tree_positions.is_empty():
					var tree_pos: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
					a.position = tree_pos + Vector3(rng.randf_range(-2.0, 2.0), 0.2, rng.randf_range(-2.0, 2.0))
					a.position.y = _get_height(a.position.x, a.position.z) + 0.2
				else:
					a.position = _random_pos(rng) + Vector3(0.0, 0.2, 0.0)
			elif prey_type == "hedgehog":
				a.night_active = false
				if not gen.tree_positions.is_empty() and rng.randf() < 0.7:
					var tree_pos: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
					a.position = tree_pos + Vector3(rng.randf_range(-2.5, 2.5), 0.1, rng.randf_range(-2.5, 2.5))
					a.position.y = _get_height(a.position.x, a.position.z) + 0.1
				else:
					a.position = _random_pos(rng) + Vector3(0.0, 0.1, 0.0)
			elif prey_type == "bird":
				a.night_active = i == 0
				var cx = _random_pos(rng)
				var flight_y = _get_height(cx.x, cx.z) + rng.randf_range(4.0, 7.0)
				a.orbit_center = Vector3(cx.x, flight_y, cx.z)
				a.orbit_radius = rng.randf_range(1.5, 3.0)
				a.orbit_speed = rng.randf_range(0.6, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)
				a.orbit_angle = rng.randf_range(0.0, TAU)
				a.position = a.orbit_center + Vector3(cos(a.orbit_angle), 0.0, sin(a.orbit_angle)) * a.orbit_radius
			gen.add_child(a)

func _spawn_grass(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 404
	var grass_centers: Array[Vector3] = []
	for g in 20:
		grass_centers.append(_random_pos(rng))

	# Düşük poli GLB ot demeti (poly.pizza / Quaternius CC0), MultiMesh ile çizilir
	var gmesh := NatureModels.mesh_of("Grass.glb")
	if gmesh == null:
		return
	# Ot, 16 m'lik parçalara (chunk) bölünür: Godot her parçayı ayrı olarak
	# mesafe, frustum ve occlusion ile eler.
	const CHUNK := 16.0
	var chunks := {}
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 4:
		attempts += 1
		var pos: Vector3
		if rng.randf() < 0.82 and not grass_centers.is_empty():
			var center = grass_centers[rng.randi() % grass_centers.size()]
			var a = rng.randf_range(0.0, TAU)
			var r = rng.randf_range(0.0, 4.0)
			var gx = center.x + cos(a) * r
			var gz = center.z + sin(a) * r
			pos = Vector3(gx, _get_height(gx, gz), gz)
		else:
			pos = _random_pos(rng)
		# Yol izleri, yollar ve su üstüne çim koyma
		if _is_on_road(pos.x, pos.z) or _is_in_water(pos.x, pos.z) or _is_shore(pos.x, pos.z):
			continue
		pos.y = _ground_y_low(pos.x, pos.z, 0.25)
		var s := rng.randf_range(0.24, 0.46)
		# Tarla içinde ot bitmesin (ekim alanı / çit içi çiftlik)
		if _is_in_weed_free_zone(pos.x, pos.z):
			continue
		var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.0, TAU), rng.randf_range(-0.15, 0.15))).scaled(Vector3(s, s, s)), pos + Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25)))
		# Öbek başına hafif ton/parlaklık farkı: tek tip yeşil yerine canlı çayır.
		var shade := rng.randf_range(0.82, 1.14)
		var tint := Color(shade * rng.randf_range(0.94, 1.06), shade, shade * rng.randf_range(0.80, 1.0), 1.0)
		var key := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append({"t": t, "col": tint})
		placed += 1

	for key in chunks:
		var list: Array = chunks[key]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = gmesh
		# use_colors yalnızca instance_count 0 iken ayarlanabilir.
		mm.use_colors = true
		mm.instance_count = list.size()
		for idx in list.size():
			var item: Dictionary = list[idx]
			mm.set_instance_transform(idx, item["t"])
			mm.set_instance_color(idx, item["col"])
		var mmi = MultiMeshInstance3D.new()
		mmi.name = "Grass_%d_%d" % [key.x, key.y]
		mmi.multimesh = mm
		# Yoğunluk arttığı için görüş mesafesi kısaldı: toplam çizilen
		# örnek sayısı aynı kalırken ayak altındaki çayır sıklaşır.
		mmi.visibility_range_end = 48.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gen.terrain3d.add_child(mmi)

func _spawn_flowers(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 606

	var palette := [
		Color(0.95, 0.75, 0.2),
		Color(0.9, 0.35, 0.45),
		Color(0.75, 0.55, 0.9),
		Color(0.95, 0.95, 0.9),
		Color(0.95, 0.45, 0.55),
	]

	# Çiçekleri tek tek saçmak yerine kümeler halinde yay (çayır tarlası görünümü)
	var centers: Array[Vector3] = []
	for i in 14:
		centers.append(_random_pos(rng))

	var spots: Array[Vector3] = []
	var scales: Array[float] = []
	var yaws: Array[float] = []
	var tilts: Array[float] = []
	var color_idx: Array[int] = []
	var leaf_side: Array[float] = []
	var petal_phase: Array[float] = []
	var hidden: Array[bool] = []
	for i in count:
		var c: Vector3 = centers[rng.randi() % centers.size()]
		var cl = rng.randf_range(1.2, 4.5)
		var pos = c
		var found = false
		for _t in 16:
			var a = rng.randf_range(0.0, TAU)
			var r = rng.randf_range(0.4, cl)
			var cand = c + Vector3(cos(a) * r, 0.0, sin(a) * r)
			# Su kontrolü: _is_in_water dar kapsamlı; arazi -0.35 altındaysa (sığ su dahil) çiçek olmaz.
			# Nehir yatağı (kaynak/şelale dahil, su üstü olsa bile) da elenir — çiçek yalnızca kıyıda.
			var cand_rx = 24.0 + sin(cand.z * 0.07) * 5.0
			# Ev içi ve bina içinde çiçek olmasın (duvar/merdiven içinde kalmasın)
			var in_house = absf(cand.x) <= 4.5 and cand.z >= -18.5 and cand.z <= -9.5
			if _is_in_water(cand.x, cand.z) or _is_on_road(cand.x, cand.z) or _get_height(cand.x, cand.z) < -0.3 or absf(cand.x - cand_rx) < 3.4 or in_house or _is_in_weed_free_zone(cand.x, cand.z):
				continue
			pos = Vector3(cand.x, _get_height(cand.x, cand.z), cand.z)
			found = true
			break
		# Güvenlik: geçerli kara noktası bulunamadıysa çiçeği gizle (su/ yol / nehir yatağı üstünde kalmasın)
		var pos_rx = 24.0 + sin(pos.z * 0.07) * 5.0
		var in_house = absf(pos.x) <= 4.5 and pos.z >= -18.5 and pos.z <= -9.5
		if not found and (_is_in_water(pos.x, pos.z) or _is_on_road(pos.x, pos.z) or _get_height(pos.x, pos.z) < -0.3 or absf(pos.x - pos_rx) < 3.4 or in_house or _is_in_weed_free_zone(pos.x, pos.z)):
			hidden.append(true)
		else:
			hidden.append(false)
		spots.append(pos)
		scales.append(rng.randf_range(0.75, 1.15))
		yaws.append(rng.randf_range(0.0, TAU))
		tilts.append(rng.randf_range(-0.18, 0.18))
		color_idx.append(rng.randi() % palette.size())
		leaf_side.append(1.0 if rng.randf() < 0.5 else -1.0)
		petal_phase.append(rng.randf_range(0.0, TAU))

	# Eğimde çiçek havada kalmasın: nokta yüksekliğini en alçak örneğe çek
	for i in count:
		var p: Vector3 = spots[i]
		p.y = _ground_y_low(p.x, p.z, 0.2)
		spots[i] = p

	# Düşük poli GLB çiçekler: her varyant için bir MultiMesh (az draw call)
	var flower_files := ["FlowerSingle1.glb", "FlowerSingle2.glb", "FlowerGroup1.glb", "FlowerGroup2.glb"]
	var flower_meshes: Array = []
	for f in flower_files:
		flower_meshes.append(NatureModels.mesh_of(f))
	var variant_of: Array[int] = []
	var vcounts := [0, 0, 0, 0]
	for i in count:
		if hidden[i]:
			variant_of.append(-1)
			continue
		var v := rng.randi() % flower_files.size()
		variant_of.append(v)
		vcounts[v] += 1
	var fmm: Array = []
	for v in flower_files.size():
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.mesh = flower_meshes[v]
		fm.instance_count = vcounts[v]
		fmm.append(fm)
	var vidx := [0, 0, 0, 0]
	for i in count:
		var v: int = variant_of[i]
		if v < 0 or flower_meshes[v] == null:
			continue
		var pos: Vector3 = spots[i]
		var sc: float = scales[i]
		# Tekil çiçek ~0.45 m, grup modelleri demet olduğu için daha alçak ama yine de görünür
		var is_group := v >= 2
		var target_h := 0.40 * sc * (0.70 if is_group else 1.0)
		# mesh yerel AABB'sinden ölçek: mesh_of ölçeği içermez, doğrudan hesapla
		var fmesh: Mesh = flower_meshes[v]
		var ma: AABB = fmesh.get_aabb()
		var ms: float = target_h / maxf(ma.size.y, 0.001)
		var basis := Basis.from_euler(Vector3(0.0, yaws[i], tilts[i] * 0.4)).scaled(Vector3(ms, ms, ms))
		# Modelin tabanını yere oturt: min_y * ms kadar yukarı kaldır
		var lift: float = -ma.position.y * ms
		var t := Transform3D(basis, pos + Vector3(0.0, lift, 0.0))
		fmm[v].set_instance_transform(vidx[v], t)
		vidx[v] += 1
	for v in flower_files.size():
		if vcounts[v] == 0 or flower_meshes[v] == null:
			continue
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Flowers%d" % v
		mmi.multimesh = fmm[v]
		mmi.visibility_range_end = 82.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gen.terrain3d.add_child(mmi)

func _spawn_seaweed(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 707

	# Su yosunu örnekleme havuzu: yalnızca göl ve nehir yatağının içi.
	var spots: Array[Vector3] = []
	var attempts = 0
	while spots.size() < count and attempts < count * 12:
		attempts += 1
		var use_pond = rng.randf() < 0.45
		var candidate = Vector3.ZERO
		if use_pond:
			var a = rng.randf_range(0.0, TAU)
			var r = rng.randf_range(0.3, 5.6)
			candidate = Vector3(-28.0 + cos(a) * r, 0.0, -24.0 + sin(a) * r)
		else:
			var z = rng.randf_range(-55.0, 55.0)
			var rx = 24.0 + sin(z * 0.07) * 5.0
			candidate = Vector3(rx + rng.randf_range(-1.3, 1.3), 0.0, z)
		if _is_in_water(candidate.x, candidate.z):
			spots.append(candidate)
	while spots.size() < count:
		# Teorik olarak yalnızca yukarıdaki göl/nehir örneklerinden gelir.
		spots.append(Vector3(-28.0, -0.5, -24.0))

	# Uzun ince yosun sapları (kelp)
	var kelp_mesh = CylinderMesh.new()
	kelp_mesh.top_radius = 0.012
	kelp_mesh.bottom_radius = 0.045
	kelp_mesh.height = 1.0
	kelp_mesh.radial_segments = 5
	var kelp_mat: Material
	var kelp_shader = ShaderMaterial.new()
	kelp_shader.shader = load("res://shaders/wind_vegetation_improved.gdshader")
	kelp_shader.set_shader_parameter("base_color", Color(0.10, 0.30, 0.14))
	kelp_shader.set_shader_parameter("wind_strength", 0.16)
	kelp_shader.set_shader_parameter("wind_speed", 0.8)
	kelp_mat = kelp_shader
	kelp_mesh.material = kelp_mat

	var kelp_mm = MultiMesh.new()
	kelp_mm.transform_format = MultiMesh.TRANSFORM_3D
	kelp_mm.mesh = kelp_mesh
	kelp_mm.instance_count = count

	# Yassı yosun öbekleri (göl/nehir tabanındaki koyu yeşil katman)
	var moss_mesh = SphereMesh.new()
	moss_mesh.radius = 0.16
	moss_mesh.height = 0.07
	moss_mesh.radial_segments = 7
	moss_mesh.rings = 3
	var moss_mat: Material
	var moss_shader = ShaderMaterial.new()
	moss_shader.shader = load("res://shaders/wind_vegetation_improved.gdshader")
	moss_shader.set_shader_parameter("base_color", Color(0.12, 0.28, 0.14))
	moss_shader.set_shader_parameter("wind_strength", 0.035)
	moss_mat = moss_shader
	moss_mesh.material = moss_mat

	var moss_mm = MultiMesh.new()
	moss_mm.transform_format = MultiMesh.TRANSFORM_3D
	moss_mm.mesh = moss_mesh
	moss_mm.instance_count = count

	for i in count:
		var p: Vector3 = spots[i]
		# Kelp: tabandan su yüzeyinin hemen altına uzanır (tepe ~-0.55, dip ~-1.4)
		var kh = rng.randf_range(0.8, 1.35)
		var ky = -0.55 - kh * 0.5 - rng.randf_range(0.0, 0.1)
		var kt = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))).scaled(Vector3(rng.randf_range(0.8, 1.6), kh, rng.randf_range(0.8, 1.6))), Vector3(p.x, ky, p.z))
		kelp_mm.set_instance_transform(i, kt)
		# Yosun öbeği: zemine yapışık koyu yastık
		var ms = rng.randf_range(0.7, 1.9)
		var mt = Transform3D(Basis().scaled(Vector3(ms, 1.0, ms * rng.randf_range(0.7, 1.3))), Vector3(p.x + rng.randf_range(-0.3, 0.3), -0.52, p.z + rng.randf_range(-0.3, 0.3)))
		moss_mm.set_instance_transform(i, mt)

	var kelp = MultiMeshInstance3D.new()
	kelp.name = "Seaweed"
	kelp.multimesh = kelp_mm
	kelp.visibility_range_end = 90.0
	gen.terrain3d.add_child(kelp)
	var moss = MultiMeshInstance3D.new()
	moss.name = "MossPatches"
	moss.multimesh = moss_mm
	moss.visibility_range_end = 90.0
	gen.terrain3d.add_child(moss)

func _spawn_bugs(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var bug_script = load("res://scripts/bug.gd")
	for i in count:
		var bug = Node3D.new()
		bug.set_script(bug_script)
		bug.bug_kind = "bee" if i % 4 == 0 else "butterfly"
		var pos = _random_pos(rng)
		bug.anchor = pos
		bug.position = pos + Vector3(0.0, rng.randf_range(0.9, 1.8), 0.0)
		gen.add_child(bug)

## Su kenarı rastgele nokta: göl kıyısı veya nehir yatağı bandı.
func _random_water_edge_pos(rng: RandomNumberGenerator) -> Vector3:
	for _i in 30:
		var x := 0.0
		var z := 0.0
		if rng.randf() < 0.5:
			# Göl kenarı: merkez (-28,-24), yarıçap 6.6-9.0 bandı
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(6.6, 9.0)
			x = -28.0 + cos(a) * r
			z = -24.0 + sin(a) * r
		else:
			# Nehir kıyısı: yatak merkezinden 2.1-3.0 birim yana
			z = rng.randf_range(-54.0, 54.0)
			var rx := 24.0 + sin(z * 0.07) * 5.0
			x = rx + (2.1 + rng.randf_range(0.0, 0.9)) * (1.0 if rng.randf() < 0.5 else -1.0)
		if _is_in_water(x, z) or _is_on_road(x, z):
			continue
		return Vector3(x, _ground_y_low(x, z, 0.3), z)
	var fb := _random_pos(rng)
	fb.y = _ground_y_low(fb.x, fb.z, 0.3)
	return fb

func _spawn_bushes(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 808
	var bush_files := ["Bush.glb", "BushFlowers.glb"]
	for i in count:
		var pos: Vector3
		# Bir kısmı ağaç diplerine yaslanır, gerisi çayırda dağınık
		if rng.randf() < 0.45 and not gen.tree_positions.is_empty():
			var tp: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.9, 2.6)
			pos = Vector3(tp.x + cos(a) * r, 0.0, tp.z + sin(a) * r)
			pos.y = _get_height(pos.x, pos.z)
			if _is_on_road(pos.x, pos.z) or _is_in_water(pos.x, pos.z):
				pos = _random_pos(rng)
		else:
			pos = _random_pos(rng)
		pos.y = _ground_y_low(pos.x, pos.z, 0.4)
		if _is_in_weed_free_zone(pos.x, pos.z):
			continue
		var vis := NatureModels.instantiate(bush_files[rng.randi() % bush_files.size()])
		if vis == null:
			continue
		# ~0.8-1.3 m boyunda çalı
		var target_h := rng.randf_range(0.85, 1.15)
		NatureModels.fit_height(vis, target_h)
		vis.position = pos + Vector3(0.0, NatureModels.ground_lift(vis), 0.0)
		vis.rotation.y = rng.randf_range(0.0, TAU)
		NatureModels.set_fade(vis, 70.0)
		gen.terrain3d.add_child(vis)

func _spawn_pines(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 909
	var pine_files := ["Pine1.glb", "Pine2.glb", "Pine3.glb", "Pine4.glb", "Pine5.glb"]
	for i in count:
		var pos := _random_pos(rng)
		pos.y = _ground_y_low(pos.x, pos.z, 0.5)
		gen.tree_positions.append(pos)
		gen.tree_visuals.append([])
		var s := rng.randf_range(1.0, 1.7)
		var yaw := rng.randf_range(0.0, TAU)
		var tree := StaticBody3D.new()
		tree.position = pos
		tree.rotation.y = yaw
		var col := CollisionShape3D.new()
		var cshape := CylinderShape3D.new()
		cshape.radius = 0.24 * s
		cshape.height = 1.8 * s
		col.shape = cshape
		col.position.y = 0.9 * s
		tree.add_child(col)
		gen.add_child(tree)
		gen.tree_nodes.append(tree)
		var vis := NatureModels.instantiate(pine_files[i % pine_files.size()])
		if vis:
			NatureModels.fit_height(vis, 3.1 + (s - 1.0) * 2.4)
			vis.position.y = NatureModels.ground_lift(vis)
			NatureModels.set_fade(vis, 100.0)
			tree.add_child(vis)

func _spawn_reeds(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 111
	# Sazlık: uzun ot modeli (GLB), su kenarında demetler halinde
	var rmesh := NatureModels.mesh_of("Grass.glb")
	if rmesh == null:
		return
	var ra := rmesh.get_aabb()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rmesh
	mm.instance_count = count * 3
	var idx := 0
	for i in count:
		var pos := _random_water_edge_pos(rng)
		var clump_h := rng.randf_range(0.85, 1.35)
		for b in 3:
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.0, 0.32)
			var bp := pos + Vector3(cos(a) * r, 0.0, sin(a) * r)
			bp.y = _ground_y_low(bp.x, bp.z, 0.15)
			var h := clump_h * rng.randf_range(0.8, 1.15)
			var ms := h / maxf(ra.size.y, 0.001)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.1, 0.1))).scaled(Vector3(ms, ms, ms))
			var lift := -ra.position.y * ms
			mm.set_instance_transform(idx, Transform3D(basis, bp + Vector3(0.0, lift, 0.0)))
			idx += 1
	for j in range(idx, count * 3):
		mm.set_instance_transform(j, Transform3D(Basis(), Vector3(0.0, -50.0, 0.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ReedBlades"
	mmi.multimesh = mm
	mmi.visibility_range_end = 60.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	gen.terrain3d.add_child(mmi)

func _spawn_lily_pads(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 222
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.1, 0.32, 0.14)
	pad_mat.roughness = 0.85
	var bloom_mat := StandardMaterial3D.new()
	bloom_mat.albedo_color = Color(0.98, 0.85, 0.9)
	bloom_mat.emission_enabled = true
	bloom_mat.emission = Color(0.9, 0.6, 0.7)
	bloom_mat.emission_energy_multiplier = 0.4
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 0.3
	pad_mesh.bottom_radius = 0.3
	pad_mesh.height = 0.02
	pad_mesh.radial_segments = 12
	pad_mesh.material = pad_mat
	var bloom_mesh := SphereMesh.new()
	bloom_mesh.radius = 0.07
	bloom_mesh.height = 0.09
	bloom_mesh.radial_segments = 8
	bloom_mesh.rings = 4
	bloom_mesh.material = bloom_mat
	var pad_mm := MultiMesh.new()
	pad_mm.transform_format = MultiMesh.TRANSFORM_3D
	pad_mm.mesh = pad_mesh
	pad_mm.instance_count = count
	var bloom_mm := MultiMesh.new()
	bloom_mm.transform_format = MultiMesh.TRANSFORM_3D
	bloom_mm.mesh = bloom_mesh
	bloom_mm.instance_count = count
	for i in count:
		var pos := Vector3.ZERO
		for _t in 25:
			if rng.randf() < 0.55:
				# Göl içi
				var a := rng.randf_range(0.0, TAU)
				var r := rng.randf_range(0.5, 5.4)
				pos = Vector3(-28.0 + cos(a) * r, -0.33, -24.0 + sin(a) * r)
			else:
				# Nehir içi
				var z := rng.randf_range(-50.0, 50.0)
				var rx := 24.0 + sin(z * 0.07) * 5.0 + rng.randf_range(-1.2, 1.2)
				pos = Vector3(rx, -0.33, z)
			if _is_in_water(pos.x, pos.z):
				break
		var ok := _is_in_water(pos.x, pos.z)
		var s := rng.randf_range(0.6, 1.5) * (1.0 if ok else 0.0)
		var yaw := rng.randf_range(0.0, TAU)
		pos.y = -0.345
		pad_mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, 1.0, s * rng.randf_range(0.8, 1.0))), pos))
		if ok and rng.randf() < 0.35:
			bloom_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), pos + Vector3(0.05 * s, 0.06, 0.0)))
		else:
			bloom_mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0.0, -50.0, 0.0)))
	for pair in [["LilyPads", pad_mm], ["LilyBlooms", bloom_mm]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]
		mmi.multimesh = pair[1]
		mmi.visibility_range_end = 70.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gen.terrain3d.add_child(mmi)

func _spawn_ferns(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 909

	# Düşük poli GLB eğreltiotu (poly.pizza / Quaternius CC0), MultiMesh ile
	var fmesh := NatureModels.mesh_of("Fern.glb")
	if fmesh == null:
		return
	var fa := fmesh.get_aabb()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = fmesh
	mm.instance_count = count
	var idx := 0
	for i in count:
		var pos := _random_pos(rng)
		var valid := false
		for _t in 20:
			pos = _random_pos(rng)
			# Orman bitkisi: su, yol, tarla, ev ve Gül kulübesi dışında kalsın
			if _is_in_water(pos.x, pos.z) or _is_on_road(pos.x, pos.z) 					or _get_height(pos.x, pos.z) < -0.3 or _is_in_farm_area(pos.x, pos.z, 1.0):
				continue
			if gen.gul_pos != Vector3.ZERO and Vector2(pos.x - gen.gul_pos.x, pos.z - gen.gul_pos.z).length() < 4.0:
				continue
			valid = true
			break
		if not valid:
			continue
		pos.y = _ground_y_low(pos.x, pos.z, 0.15)
		var target_h := rng.randf_range(0.45, 0.85)
		var ms := target_h / maxf(fa.size.y, 0.001)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))).scaled(Vector3(ms, ms, ms))
		var lift := -fa.position.y * ms
		mm.set_instance_transform(idx, Transform3D(basis, pos + Vector3(0.0, lift, 0.0)))
		idx += 1
	# Kullanılmayan instance'ları gizle
	for j in range(idx, count):
		mm.set_instance_transform(j, Transform3D(Basis(), Vector3(0.0, -50.0, 0.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Ferns"
	mmi.multimesh = mm
	mmi.visibility_range_end = 75.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	gen.terrain3d.add_child(mmi)

func _spawn_duckweed(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 313
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.45, 0.15)
	mat.roughness = 0.9
	var mesh := SphereMesh.new()
	mesh.radius = 0.07
	mesh.height = 0.025
	mesh.radial_segments = 7
	mesh.rings = 3
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var idx := 0
	var attempts := 0
	while idx < count and attempts < count * 15:
		attempts += 1
		var pos := Vector3.ZERO
		if rng.randf() < 0.55:
			# Göl içi
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.5, 5.4)
			pos = Vector3(-28.0 + cos(a) * r, -0.33, -24.0 + sin(a) * r)
		else:
			# Nehir içi
			var z := rng.randf_range(-50.0, 50.0)
			var rx := 24.0 + sin(z * 0.07) * 5.0 + rng.randf_range(-1.2, 1.2)
			pos = Vector3(rx, -0.33, z)
		if not _is_in_water(pos.x, pos.z):
			continue
		var s := rng.randf_range(0.6, 1.8)
		mm.set_instance_transform(idx, Transform3D(Basis().scaled(Vector3(s, 1.0, s * rng.randf_range(0.7, 1.0))), pos + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))))
		idx += 1
	while idx < count:
		mm.set_instance_transform(idx, Transform3D(Basis(), Vector3(0.0, -50.0, 0.0)))
		idx += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Duckweed"
	mmi.multimesh = mm
	mmi.visibility_range_end = 55.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	gen.terrain3d.add_child(mmi)

func _spawn_wetland_flowers(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 414
	var flower_files := ["FlowerSingle1.glb", "FlowerSingle2.glb"]
	for i in count:
		var pos := _random_water_edge_pos(rng)
		# Kıyı çizgisinden biraz içeride kalması için ikinci deneme
		for _t in 8:
			var cand := pos + Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8))
			if _is_in_water(cand.x, cand.z) or _is_on_road(cand.x, cand.z) or _get_height(cand.x, cand.z) < -0.2:
				continue
			pos = Vector3(cand.x, _ground_y_low(cand.x, cand.z, 0.15), cand.z)
			break
		var vis := NatureModels.instantiate(flower_files[rng.randi() % flower_files.size()])
		if vis == null:
			continue
		# Su kenarı çiçekleri: görünürlük için daha yüksek
		NatureModels.fit_height(vis, rng.randf_range(0.28, 0.42))
		vis.position = pos + Vector3(0.0, NatureModels.ground_lift(vis), 0.0)
		vis.rotation.y = rng.randf_range(0.0, TAU)
		NatureModels.set_fade(vis, 60.0)
		gen.terrain3d.add_child(vis)

func _spawn_mushrooms(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 333
	var mushroom_files := ["Mushroom.glb", "Mushroom2.glb"]
	for i in count:
		# Ağaç diplerine yakın küçük gruplar
		var base := _random_pos(rng)
		if not gen.tree_positions.is_empty() and rng.randf() < 0.7:
			var tp: Vector3 = gen.tree_positions[rng.randi() % gen.tree_positions.size()]
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.5, 2.2)
			base = Vector3(tp.x + cos(a) * r, 0.0, tp.z + sin(a) * r)
			base.y = _get_height(base.x, base.z)
		var cluster := 1 + rng.randi() % 2
		for _c in cluster:
			var pos := base + Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
			pos.y = _ground_y_low(pos.x, pos.z, 0.25)
			if _is_on_road(pos.x, pos.z) or _is_in_water(pos.x, pos.z):
				continue
			var m_body := StaticBody3D.new()
			m_body.set_script(load("res://scripts/mushroom_pickup.gd"))
			m_body.position = pos
			# Katman 2: oyuncu gövdesi çarpışmaz, etkileşim ray'i görür.
			m_body.collision_layer = MUSHROOM_LAYER
			m_body.collision_mask = 0
			var m_col := CollisionShape3D.new()
			var m_cs := SphereShape3D.new()
			m_cs.radius = 0.35
			m_col.shape = m_cs
			m_body.add_child(m_col)
			# Düşük poli GLB mantar modeli
			var vis := NatureModels.instantiate(mushroom_files[rng.randi() % mushroom_files.size()])
			if vis:
				NatureModels.fit_height(vis, rng.randf_range(0.16, 0.32))
				vis.position.y = NatureModels.ground_lift(vis)
				vis.rotation.y = rng.randf_range(0.0, TAU)
				NatureModels.set_fade(vis, 45.0)
				m_body.add_child(vis)
			gen.add_child(m_body)

func _spawn_logs(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 444
	var bark_mat := ShaderMaterial.new()
	bark_mat.shader = load("res://shaders/bark_improved.gdshader")
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.2
	log_mesh.bottom_radius = 0.24
	log_mesh.height = 2.4
	log_mesh.radial_segments = 9
	log_mesh.material = bark_mat
	var stump_mesh := CylinderMesh.new()
	stump_mesh.top_radius = 0.3
	stump_mesh.bottom_radius = 0.36
	stump_mesh.height = 0.55
	stump_mesh.radial_segments = 9
	stump_mesh.material = bark_mat
	var log_mm := MultiMesh.new()
	log_mm.transform_format = MultiMesh.TRANSFORM_3D
	log_mm.mesh = log_mesh
	log_mm.instance_count = count
	var stump_mm := MultiMesh.new()
	stump_mm.transform_format = MultiMesh.TRANSFORM_3D
	stump_mm.mesh = stump_mesh
	stump_mm.instance_count = count
	for i in count:
		var pos := _random_pos(rng)
		pos.y = _ground_y_low(pos.x, pos.z, 0.6)
		var yaw := rng.randf_range(0.0, TAU)
		# Devrik kütük: silindir y-exeninde, hafif gömülü
		var basis := Basis.from_euler(Vector3(PI * 0.5, yaw, rng.randf_range(-0.08, 0.08)))
		log_mm.set_instance_transform(i, Transform3D(basis, pos + Vector3(0.0, 0.14, 0.0)))
		# Bazılarının yanında kısa bir koçan/sap
		if rng.randf() < 0.5:
			var sp := pos + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
			sp.y = _ground_y_low(sp.x, sp.z, 0.3)
			stump_mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), sp + Vector3(0.0, 0.2, 0.0)))
		else:
			stump_mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0.0, -50.0, 0.0)))
	for pair in [["FallenLogs", log_mm], ["Stumps", stump_mm]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]
		mmi.multimesh = pair[1]
		mmi.visibility_range_end = 80.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gen.terrain3d.add_child(mmi)

func _spawn_fireflies(count: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 555
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.28)
	mat.emission_energy_multiplier = 2.5
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var pos := _random_pos(rng)
		pos.y += rng.randf_range(0.5, 1.8)
		mm.set_instance_transform(i, Transform3D(Basis(), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Fireflies"
	mmi.multimesh = mm
	mmi.visibility_range_end = 42.0
	mmi.visible = false
	gen.add_child(mmi)
	gen.fireflies = mmi
