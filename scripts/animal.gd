extends CharacterBody3D

const Models := preload("res://scripts/models.gd")
const AnimalModels := preload("res://scripts/animal_models.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const CityWalkerAvoidance := preload("res://scripts/city_walker_avoidance.gd")
const AnimalRelations := preload("res://scripts/animal_relations.gd")
const CombatMarkTexture := preload("res://assets/ui_icons/lightning_bolt.svg")

## Yeşil çimen üzerinde uzanıp dinlenebilen kara hayvanları.
const REST_ANIMALS := ["rabbit", "squirrel", "snake", "cat", "dog", "hedgehog", "sheep", "wolf", "wild_dog"]

# Predator/prey relations are shared through AnimalRelations.

@export var animal_type: String = "rabbit" # "rabbit", "bird", "crab", "squirrel", "snake" (kertengele), "duck", "cat", "dog", "seagull", "hedgehog", "sheep", "wolf", "wild_dog"

var is_meat: bool = false
var move_dir: Vector3 = Vector3.FORWARD
var change_timer: float = 0.0
var rng := RandomNumberGenerator.new()
var visual_root: Node3D
var model: Node3D
var body_pivot: Node3D
var head_pivot: Node3D
var tail_pivot: Node3D
var ear_pivots: Array[Node3D] = []
var ear_base_z: Array[float] = []
var leg_pivots: Array[Node3D] = []
var wing_pivots: Array[Node3D] = []
var anim_time: float = 0.0
var hop_phase: float = 0.0
var flap_phase: float = 0.0
var _use_glb: bool = false
var _glb_want: String = ""
var _glb_base_y: float = 0.0
var _water_sink: float = 0.0
const DUCK_WATER_DRAFT := 0.12
var twitch_timer: float = 0.0
var twitch_amount: float = 0.0
var wander_points: Array[Vector3] = []
var wander_bias: float = 0.0
## Şehir kedi/köpekleri: yayalarla aynı kaldırım rotasında yürür (boşsa serbest dolaşır).
var sidewalk_route: Array[Vector3] = []
var sidewalk_index: int = 0
## Kaçış sırasında kaldırımla arasındaki izin verilen ek açıklık (m).
## Süre dolunca yavaşça sıfırlanır; rota kısıtı konumu ışınlamaz.
var _route_slack: float = 0.0
const SIDEWALK_MARGIN := 1.0
const FLEE_ROUTE_SLACK := 6.0
var city_personality := "curious"
var city_goal := "explore"
var _city_pause_timer := 0.0
## Sevilme beklemesi: bu süre boyunca yakındaki insanlara bakıp durur.
var _petting_timer := 0.0
## Seven yaya: süre boyunca onun yanında yürür.
var _companion: Node3D = null
var _companion_timer := 0.0
const COMPANION_STOP_DIST := 1.6
const PETTING_PLAYER_DIST := 3.0
const PETTING_HUMAN_DIST := 1.5
const CITY_PET_PLAYER_STOP_DIST := 3.0
var orbit_center: Vector3 = Vector3.ZERO
var orbit_radius: float = 0.0
var orbit_speed: float = 0.0
var orbit_angle: float = 0.0
var push_velocity: Vector3 = Vector3.ZERO
var _planar_vel: Vector3 = Vector3.ZERO
var flee_timer: float = 0.0
const VEHICLE_FLEE_DIST := 9.0
var _vehicle_scan_t: float = 0.0
var _cam_check_timer: float = 0.0
var _far_from_cam: bool = false
var _city_update_timer: float = 0.0
var _lod_update_timer: float = 0.0
var night_active: bool = true
var _crop_target: Node3D = null
var _crop_seek_timer: float = 0.0
## Koyunun çiftlikte yöneldiği yem/su kabı
var _farm_target: Node3D = null
var _farm_consuming: bool = false
var _farm_seek_timer: float = 0.0
var _activity_hidden: bool = false
var _saved_layer: int = 1
var _saved_mask: int = 1
var _hit_flash_mat: StandardMaterial3D = null
var _hit_flash_time: float = 0.0
var _is_water_animal: bool = false
var is_guard_dog: bool = false
var follow_mode: bool = true # E ile açılıp kapanır: köpek oyuncuyu takip eder
## R ile çağrıldığında true olur; köpek çiftlik sınırına bağlı kalmadan
## oyuncunun yanına gelir ve onu takip eder (E ile kapatılınca sıfırlanır).
var _called_by_player: bool = false
var owner_node: Node3D = null
var player_trust: float = 0.0
var hunger: float = 80.0
var _player_near: bool = false
var _player_check_timer: float = 0.0
var _cached_player: Node3D = null
var _rabbit_scare_timer: float = 0.0
var _bark_audio: AudioStreamPlayer3D = null
var _bark_cooldown: float = 0.0
var _bark_anim_timer: float = 0.0
var _playful_bark_timer: float = 0.0
# Tür sesi (kedi miyavı, koyun melemesi, ördek vakı...). Bekçi köpekleri _bark_audio kullanır.
const VOICE_INTERVALS := {
	"dog": Vector2(7.0, 14.0), "wild_dog": Vector2(14.0, 26.0), "cat": Vector2(10.0, 20.0),
	"sheep": Vector2(12.0, 22.0), "duck": Vector2(6.0, 12.0), "seagull": Vector2(5.0, 10.0),
	# Kurt uluması otomatik ortam sesi olarak kapalı; yalnızca saldırı sesleri
	# oyuncuya duyulur ve haritada rastgele gereksiz ses oluşmaz.
	"bird": Vector2(8.0, 15.0), "squirrel": Vector2(10.0, 18.0),
}
var _voice_audio: AudioStreamPlayer3D = null
var _attack_audio: AudioStreamPlayer3D = null
var _seagull_dive_timer: float = 0.0
var _seagull_dive_cd: float = 8.0
## Martı avı (yengeç/ördek): hedefe dalış halinde mi, dalış sonrası yükselme süresi.
var _seagull_hunting: bool = false
var _seagull_climb_timer: float = 0.0
const ATTACK_SOUND_RANGE := 5.0
var _voice_timer: float = 0.0
var _obstacle_timer: float = 0.0
var _body_pivot_base_y: float = 0.0
var _chase_target: Node3D = null
var _chase_scan_timer: float = 0.0
var _threat_target: Node3D = null
var _threat_scan_timer: float = 0.0
var _threat_bite_cd: float = 0.0
var _chase_cooldown: float = 0.0
# Kovalama takibi: hedefe yetişilemiyorsa bir süre sonra vazgeçmek için.
var _chase_time: float = 0.0
var _chase_best_dist: float = 9999.0
var _chase_stall_time: float = 0.0
const CHASE_MAX_TIME := 6.0
const CHASE_STALL_TIME := 2.0
const CHASE_GIVEUP_COOLDOWN := 5.0
var _arrow_collect_timer: float = 0.0
var guard_home_position: Vector3 = Vector3.ZERO
var guard_home_radius: float = 11.5
## Köpeğin oyuncu uzaktayken/çit içine girmeden beklediği nokta (çit dışı).
var guard_wait_position: Vector3 = Vector3.ZERO
# Çimen üzerinde dinlenme durumu
var _resting: bool = false
var _rest_timer: float = 0.0
var _rest_cooldown: float = 0.0
var _rest_check_timer: float = 0.0
var _rest_pose: float = 0.0
var _social_scan_timer: float = 0.0
# Gece avcıları (kurt / yaban köpeği): gündüz normal hayvan gibi davranır,
# gece oyuncuyu kovalayıp ısırır. Tek atışta ölmez, canları vardır.
var predator_hp: int = 0
var _predator_dmg: float = 0.0
var _bite_cd: float = 0.0
# Gece sürü avlanması: oyuncu menzil dışındayken en yakın avı (tavşan/sincap)
# hedef alır; oyuncuya yakın dövüşte yanlamasına kayar (strafe).
var _pack_prey: Node3D = null
var _pack_scan_timer: float = 0.0
var _strafe_dir: float = 1.0
var _strafe_timer: float = 0.0
# Çatışma göstergesi: saldıran/av kovalayan hayvanın üstünde şimşek simgesi.
var _combat_mark: Sprite3D = null
var _combat_flash_timer: float = 0.0
var _predator_has_target: bool = false

func _is_within_guard_home(pos: Vector3, extra: float = 0.0) -> bool:
	if not is_guard_dog or guard_home_position == Vector3.ZERO:
		return true
	var planar := pos - guard_home_position
	planar.y = 0.0
	return planar.length() <= guard_home_radius + extra

## Bekçi köpeğinin çit dışındaki bekleme noktası (tanımlı değilse çiftlik merkezi).
func _guard_wait_point() -> Vector3:
	if guard_wait_position != Vector3.ZERO:
		return guard_wait_position
	return guard_home_position

func set_night_hidden(hidden: bool) -> void:
	if is_meat or _activity_hidden == hidden:
		return
	_activity_hidden = hidden
	if hidden:
		_saved_layer = collision_layer
		_saved_mask = collision_mask
		velocity = Vector3.ZERO
		push_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		visible = false
		process_mode = PROCESS_MODE_DISABLED
	else:
		collision_layer = _saved_layer
		collision_mask = _saved_mask
		# Köpekler her zaman gövde katmanı kapalı kalsın (bkz. _ready).
		if animal_type in ["dog", "wild_dog"]:
			_saved_layer = 0
			collision_layer = 0
		visible = true
		process_mode = PROCESS_MODE_INHERIT

func _ready() -> void:
	add_to_group("animals")
	# Bekçi köpeği (özellikle takipteyken) oyuncuyu fiziksel olarak engellemesin:
	# gövde katmanı kapalı, çarpışma maskesi sıfır. Raycast tabanlı etkileşim
	# katmandan bağımsız çalıştığı için seçim/savunma etkilenmez.
	if animal_type in ["dog", "wild_dog"]:
		collision_layer = 0
		_saved_layer = 0
	if animal_type == "wolf":
		predator_hp = 5
		_predator_dmg = 10.0
	elif animal_type == "wild_dog":
		predator_hp = 4
		_predator_dmg = 7.0
	# Hayvanlar ağaç/taş gibi dekor çarpışmalarına takılmaz; arazi yüksekliği
	# ve su kontrolleri hareketi yönetir. Oyuncu yine hayvana çarpabilir.
	collision_mask = 0
	rng.randomize()
	_pick_direction()
	_build_visual()

func _build_visual() -> void:
	visual_root = Node3D.new()
	visual_root.name = "Visual"
	add_child(visual_root)

	var col := CollisionShape3D.new()
	var cshape := SphereShape3D.new()
	cshape.radius = 0.35
	col.shape = cshape
	col.position.y = 0.3
	add_child(col)

	# Tavşan, yengeç, sincap, kirpi ve koyunda prosedürel modeller kullanılır. Bu GLB'ler
	# tutarsız pivot/ölçek ve yanlış orantı içerdiği için prosedürel modeller tercih edilir.
	if animal_type in ["rabbit", "crab", "squirrel", "hedgehog", "sheep"]:
		model = Models.build_rabbit(rng) if animal_type == "rabbit" else Models.build_crab(rng) if animal_type == "crab" else Models.build_squirrel(rng) if animal_type == "squirrel" else Models.build_hedgehog(rng) if animal_type == "hedgehog" else Models.build_sheep(rng)
		visual_root.add_child(model)
		_use_glb = false
		# Prosedürel model, diğer türlerle orantılı kalsın diye tablo yüksekliğine ölçeklenir.
		AnimalModels.fit_height(model, float(AnimalModels.MODELS[animal_type]["h"]))
	else:
		model = AnimalModels.spawn(animal_type, visual_root)
		_use_glb = model != null
		if _use_glb:
			_glb_base_y = model.position.y
		if model == null:
			if animal_type == "bird":
				model = Models.build_bird(rng)
			elif animal_type == "crab":
				model = Models.build_crab(rng)
			elif animal_type == "squirrel":
				model = Models.build_squirrel(rng)
			elif animal_type == "snake":
				model = Models.build_snake(rng)
			elif animal_type == "duck":
				model = Models.build_bird(rng)
			elif animal_type == "cat":
				model = Models.build_cat(rng)
			elif animal_type == "dog":
				model = Models.build_dog(rng)
			elif animal_type == "seagull":
				model = Models.build_seagull(rng)
			elif animal_type == "hedgehog":
				model = Models.build_hedgehog(rng)
			elif animal_type == "sheep":
				model = Models.build_sheep(rng)
			elif animal_type == "wolf":
				model = Models.build_wolf(rng)
			elif animal_type == "wild_dog":
				model = Models.build_wild_dog(rng)
			else:
				model = Models.build_bird(rng)
			visual_root.add_child(model)

	# Uçuş modellerinin lokal ileri eksenini hareket yönüne hizala.
	var model_yaw: float = float(AnimalModels.MODELS.get(animal_type, {}).get("yaw", 0.0))
	if model_yaw != 0.0:
		model.rotation.y = model_yaw
	# GLB hayvan materyallerindeki aşırı parlaklığı azalt; göz/parlak detaylar
	# kendi materyallerini korur, gövde ve tüyler mat görünür.
	for mi in visual_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		if mesh_instance.material_override is StandardMaterial3D:
			var override_mat := mesh_instance.material_override as StandardMaterial3D
			override_mat.roughness = maxf(override_mat.roughness, 0.82)
			override_mat.metallic = 0.0
		for surface in mesh_instance.get_surface_override_material_count():
			var surface_mat := mesh_instance.get_surface_override_material(surface)
			if surface_mat is StandardMaterial3D:
				var mat := surface_mat as StandardMaterial3D
				mat.roughness = maxf(mat.roughness, 0.82)
				mat.metallic = 0.0

	# Hayvan carpisma kuresi: modelin gercek genisligine oranli olmali.
	# FPS oyuncusu (1.8 m) yaninda tavsanan bir tavsani buyuk bir kutu
	# gibi carpismak yerine, modelin kabugu kadar buyuklukte bir kure
	# kullanilir (GLB ve yedek prosedural modeller icin ayni).
	var aabb := _model_aabb(visual_root)
	var radius := clampf(maxf(aabb.size.x, aabb.size.z) * 0.5, 0.12, 0.40)
	cshape.radius = radius
	col.position = aabb.position + aabb.size * 0.5

	_combat_mark = Sprite3D.new()
	_combat_mark.name = "CombatMark"
	_combat_mark.texture = CombatMarkTexture
	_combat_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_combat_mark.pixel_size = 0.02
	_combat_mark.modulate = Color(1.0, 0.88, 0.15)
	_combat_mark.position = Vector3(0.0, aabb.position.y + aabb.size.y + 0.3, 0.0)
	_combat_mark.visible = false
	add_child(_combat_mark)

	if animal_type in ["crab", "duck"]:
		_is_water_animal = true

	if is_guard_dog:
		_bark_audio = AudioStreamPlayer3D.new()
		_bark_audio.stream = SFX.make_dog_bark()
		_bark_audio.bus = SFX.BUS_SFX
		_bark_audio.max_distance = 28.0
		_bark_audio.volume_db = -2.0
		_bark_audio.unit_size = 6.0
		add_child(_bark_audio)
	elif VOICE_INTERVALS.has(animal_type):
		_voice_audio = AudioStreamPlayer3D.new()
		_voice_audio.stream = SFX.make_animal_call(animal_type)
		_voice_audio.bus = SFX.BUS_SFX
		_voice_audio.max_distance = 24.0
		_voice_audio.volume_db = -6.0
		_voice_audio.unit_size = 5.0
		add_child(_voice_audio)
		_voice_timer = rng.randf_range(VOICE_INTERVALS[animal_type].x, VOICE_INTERVALS[animal_type].y)

	if not _use_glb:
		body_pivot = model.get_node_or_null("Body") as Node3D
		if body_pivot:
			_body_pivot_base_y = body_pivot.position.y
		head_pivot = model.get_node_or_null("Body/Head") as Node3D
		tail_pivot = model.get_node_or_null("Body/Tail") as Node3D

		if animal_type == "rabbit":
			for ear_name in ["EarL", "EarR"]:
				var ear := model.get_node_or_null("Body/Head/" + ear_name) as Node3D
				if ear:
					ear_pivots.append(ear)
					ear_base_z.append(ear.rotation.z)
			for leg_name in ["LegFL", "LegFR", "LegBL", "LegBR"]:
				var leg := model.get_node_or_null("Body/" + leg_name) as Node3D
				if leg:
					leg_pivots.append(leg)
		elif animal_type in ["crab", "squirrel", "snake", "cat", "dog", "hedgehog", "sheep", "wolf", "wild_dog"]:
			for leg_name in ["LegFL", "LegFR", "LegBL", "LegBR"]:
				var leg := model.get_node_or_null("Body/" + leg_name) as Node3D
				if leg:
					leg_pivots.append(leg)
		else:
			for wing_name in ["WingL", "WingR"]:
				var wing := model.get_node_or_null("Body/" + wing_name) as Node3D
				if wing:
					wing_pivots.append(wing)

	# Uzak hayvanların mesh'leri çizilmesin (sis içinde zaten barely görünürler)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 90.0
		(mi as MeshInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func flee_from(danger_pos: Vector3) -> void:
	# Gece avcıları oyuncudan ve diğer tehlikelerden kaçmaz; avlanmaya devam eder.
	if is_meat or flee_timer > 0.5 or is_guard_dog or _is_night_predator():
		return
	# Dinlenirken tehlike görülünce önce ayağa kalkar.
	_wake_from_rest()
	var away := global_position - danger_pos
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
	move_dir = away.normalized()
	# Tehlike yakınsa daha uzun kaçar: 10 m ve üzeri ~2 sn, yakın ~4.5 sn.
	var closeness := clampf(1.0 - global_position.distance_to(danger_pos) / 10.0, 0.0, 1.0)
	flee_timer = lerpf(2.0, 4.5, closeness) * rng.randf_range(0.9, 1.1)
	change_timer = flee_timer
	# Kaldırım rotalı şehir hayvanları kaçarken kaldırımdan ayrılabilir;
	# sonra kendiliğinden rotaya geri döner.
	_route_slack = maxf(_route_slack, FLEE_ROUTE_SLACK)
	if orbit_radius > 0.0:
		orbit_radius = 0.0
	_chase_target = null
	_seagull_hunting = false
	_update_combat_mark(false)

func hit_by_drone(drone_pos: Vector3, drone_vel: Vector3) -> void:
	if flee_timer > 0.3 or is_meat or is_guard_dog:
		return
	flee_from(drone_pos)
	var away := global_position - drone_pos
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
	away = away.normalized()
	var shove := clampf(drone_vel.length() * 0.7, 3.0, 9.0)
	push_velocity = away * shove + Vector3(0.0, 1.5, 0.0)

func _alert_nearby(danger_pos: Vector3, radius: float = 12.0) -> void:
	for node in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
		if node == self or not is_instance_valid(node):
			continue
		if node.has_method("flee_from") and node.global_position.distance_to(danger_pos) <= radius:
			node.flee_from(danger_pos)

func feed(amount: float = 35.0, trust_gain: float = 15.0) -> void:
	hunger = clampf(hunger + amount, 0.0, 100.0)
	adjust_player_trust(trust_gain)
	if is_inside_tree():
		var p := get_tree().get_first_node_in_group("player")
		if p != null and p.has_method("_show_toast"):
			var en := LanguageManager.lang == "en"
			p.call("_show_toast", "The animal looks happy and trusts you more." if en else "Hayvan mutlu oldu ve sana daha çok güveniyor.")

func adjust_player_trust(amount: float) -> void:
	player_trust = clampf(player_trust + amount, -100.0, 100.0)

func trusts_player() -> bool:
	return player_trust >= 30.0

func set_owner_node(node: Node3D) -> void:
	owner_node = node
	follow_mode = (node != null)

func get_nearest_pedestrian(radius: float = 8.0) -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_d2 := radius * radius
	for ped in get_tree().get_nodes_in_group("city_pedestrians"):
		if ped is Node3D and is_instance_valid(ped):
			var d2 := global_position.distance_squared_to((ped as Node3D).global_position)
			if d2 < best_d2:
				best_d2 = d2
				best = ped as Node3D
	return best

func _local_in_water(x: float, z: float) -> bool:
	var w := get_parent()
	# Köprü güvertesi/rampaları "su" sayılan nehir kesitini örter;
	# orası yürünebilir alan olduğundan su kontrolünden muaf tutulur.
	if w and w.has_method("_is_on_bridge") and bool(w.call("_is_on_bridge", x, z)):
		return false
	if w and w.has_method("_is_in_water"):
		return bool(w.call("_is_in_water", x, z))
	# Yedek: world_gen ile aynı matematik
	if Vector2(x + 28.0, z + 24.0).length() < 6.5:
		return true
	var river_x := 24.0 + sin(z * 0.07) * 5.0
	return absf(x - river_x) < 2.0

func _find_crop_target() -> Node3D:
	var best: Node3D = null
	var best_d := 12.0
	for n in GroupCache.nodes_in_group(get_tree(), "farm_plots", 0.2):
		if n == null or not is_instance_valid(n):
			continue
		if not n.has_method("can_be_eaten_by_animal") or not n.can_be_eaten_by_animal():
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best

## Koyunun gideceği çiftlik kabı (yem veya su). Dolu olanlar arasından,
## diğer koyunların kalabalık yapmadığı en yakın kabı seçer.
## Su ve yem seviyeleri %50 üzerinde ise bu görevi atlar.
func _find_farm_task_target() -> Node3D:
	var best: Node3D = null
	var best_score := 1e9
	for n in GroupCache.nodes_in_group(get_tree(), "farm_tasks", 0.3):
		if n == null or not is_instance_valid(n) or not (n is Node3D):
			continue
		var tid := str(n.get("task_id"))
		if tid != "feed" and tid != "water":
			continue
		var fill := float(n.get("fill_level"))
		# Su ve yem seviyeleri %50 üzerinde ise seçilmesin
		if fill >= 0.5:
			continue
		var d := global_position.distance_to((n as Node3D).global_position)
		if d > 18.0:
			continue
		var claims := 0
		for other in get_tree().get_nodes_in_group("farm_sheep"):
			if other == self or not is_instance_valid(other):
				continue
			if other.get("_farm_target") == n:
				claims += 1
		var score := d + float(claims) * 3.5
		if score < best_score:
			best_score = score
			best = n as Node3D
	return best

## Koyun çiftlikteki yem/su kabına yürür; yanına ulaşınca kabı yavaşça tüketir.
## Su ve yem seviyeleri %50 üzerine çıktığında görevi bırakır.
func _update_sheep_farm_feeding(delta: float) -> void:
	if _farm_target != null:
		var valid: bool = is_instance_valid(_farm_target) and (_farm_target is Node3D)
		if valid:
			var tid := str(_farm_target.get("task_id"))
			var fill := float(_farm_target.get("fill_level"))
			# %50 üzerindeyse mevcut görevi bırak
			valid = (tid == "feed" or tid == "water") and fill >= 0.5 and fill > 0.01
		if not valid:
			_farm_target = null
			_farm_consuming = false
			_farm_seek_timer = rng.randf_range(1.5, 3.0)
	if _farm_target == null:
		_farm_consuming = false
		_farm_seek_timer = maxf(_farm_seek_timer - delta, 0.0)
		if _farm_seek_timer > 0.0:
			return
		_farm_seek_timer = 1.0
		_farm_target = _find_farm_task_target()
		if _farm_target == null:
			return
	var to_target := _farm_target.global_position - global_position
	to_target.y = 0.0
	var d := to_target.length()
	if d <= 1.25:
		# Kabın yanında dur, yüzü kaba dönük kalsın ve içeriği tüket.
		_farm_consuming = true
		move_dir = (to_target / d) if d > 0.01 else Vector3.ZERO
		var cur := float(_farm_target.get("fill_level"))
		var take := minf(cur, delta * 0.01)
		_farm_target.set("fill_level", maxf(0.0, cur - take))
		hunger = minf(100.0, hunger + delta * 2.0)
		if cur - take <= 0.001:
			_farm_target = null
			_farm_consuming = false
			_farm_seek_timer = rng.randf_range(2.0, 4.5)
	else:
		_farm_consuming = false
		move_dir = to_target / d
		change_timer = maxf(change_timer, 0.5)

## Köprü rotası: oyuncu nehrin karşı yakasındaysa köpek önce kendi
## yakasındaki köprü ağzına, sonra karşı ağza, en son oyuncuya gider.
## Gerekmiyorsa Vector3.ZERO döner (doğrudan oyuncuya git).
func _bridge_waypoint(target_pos: Vector3) -> Vector3:
	var w := get_parent()
	if w == null or not w.has_method("_is_on_bridge"):
		return Vector3.ZERO
	var dog_side := global_position.x - (24.0 + sin(global_position.z * 0.07) * 5.0)
	var tgt_side := target_pos.x - (24.0 + sin(target_pos.z * 0.07) * 5.0)
	if dog_side * tgt_side >= 0.0:
		return Vector3.ZERO
	var rx := 24.0 + sin(-17.0 * 0.07) * 5.0
	var dog_east := dog_side > 0.0
	# Köprü koridorunda (güverte veya yaklaşan ağız hattı): karşı ağza ilerle.
	if w._is_on_bridge(global_position.x, global_position.z) \
			or (absf(global_position.z + 17.0) < 3.5 and absf(global_position.x - rx) < 7.5):
		return Vector3(rx + (-7.0 if dog_east else 7.0), 0.0, -17.0)
	# Henüz köprü hattında değil: kendi yakasındaki ağıza git.
	return Vector3(rx + (7.0 if dog_east else -7.0), 0.0, -17.0)

## Yürüyüş zemini yüksekliği: köprü üstünde tabliye/rampa, değilse arazi.
func _ground_height(x: float, z: float) -> float:
	var w := get_parent()
	if w and w.has_method("_walk_height"):
		return float(w.call("_walk_height", x, z))
	if w and w.has_method("_get_height"):
		return float(w.call("_get_height", x, z))
	return global_position.y

func _is_blocked_area(x: float, z: float) -> bool:
	if _local_in_water(x, z):
		return true
	var w := get_parent()
	if w and w.has_method("_is_in_house") and bool(w.call("_is_in_house", x, z, 0.3)):
		# Oyuncu evi içi hayvanlar için kapalı; kurtsal gece avcısı da evin içine giremez.
		return true
	if w and w.has_method("_is_in_farm_area") and bool(w.call("_is_in_farm_area", x, z, 0.4)):
		# Koyunlar çiftlik içinde serbest; bekçi köpeği çit dışında kalır (oyuncu
		# tarafından R ile çağrılmadıkça), diğer hayvanlar (kurt vb.) çite giremez.
		if animal_type != "sheep" and not (is_guard_dog and _called_by_player):
			return true
	if is_guard_dog and w and w.has_method("_is_in_crop_field") and bool(w.call("_is_in_crop_field", x, z)):
		return true
	if not sidewalk_route.is_empty() and w and w.has_method("_is_on_road") and bool(w.call("_is_on_road", x, z)) and not _is_near_sidewalk_route(x, z):
		# Kaldırım rotalı hayvanlar yola çıkmaz; yalnız rota üzerinde kesişim geçişine izin verilir.
		return true
	return false

## Mevcut kaldırım kenarına olan yön; hat üzerindeyken Vector3.ZERO döner.
func _direction_to_sidewalk() -> Vector3:
	var n := sidewalk_route.size()
	if n < 2:
		return Vector3.ZERO
	var prev := sidewalk_route[posmod(sidewalk_index - 1, n)]
	var corner := sidewalk_route[sidewalk_index]
	var seg := Vector2(corner.x - prev.x, corner.z - prev.z)
	if seg.length_squared() < 0.0001:
		return Vector3.ZERO
	var pos := Vector2(global_position.x, global_position.z)
	var t := clampf((pos - Vector2(prev.x, prev.z)).dot(seg) / seg.length_squared(), 0.0, 1.0)
	var closest := Vector3(prev.x + seg.x * t, 0.0, prev.z + seg.y * t)
	var to := closest - global_position
	to.y = 0.0
	return to.normalized() if to.length() > SIDEWALK_MARGIN else Vector3.ZERO

## Rota çizgisine 1.5 m'den yakın mı (kaldırım kesişimi = yaya geçidi).
func _is_near_sidewalk_route(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	var n := sidewalk_route.size()
	for i in n:
		var a2 := Vector2(sidewalk_route[i].x, sidewalk_route[i].z)
		var ab := Vector2(sidewalk_route[(i + 1) % n].x, sidewalk_route[(i + 1) % n].z) - a2
		var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if (p - (a2 + ab * t)).length() < 1.5:
			return true
	return false

## Yeşil çimen kontrolü: su, yol, tarla ve dağ eteğinin dışındaki arazi.
func _is_on_grass(x: float, z: float) -> bool:
	var w := get_parent()
	if w == null:
		return false
	if maxf(absf(x), absf(z)) > 52.0:
		return false
	if w.has_method("_is_in_water") and bool(w.call("_is_in_water", x, z)):
		return false
	if w.has_method("_is_on_road") and bool(w.call("_is_on_road", x, z)):
		return false
	if w.has_method("_is_in_crop_field") and bool(w.call("_is_in_crop_field", x, z)):
		return false
	return not _is_blocked_area(x, z)

func _is_near_tree(radius: float = 4.5) -> bool:
	var w := get_parent()
	if w == null:
		return false
	var trees = w.get("tree_positions")
	if not (trees is Array):
		return false
	for tree_pos in trees:
		if tree_pos is Vector3 and global_position.distance_to(tree_pos) <= radius:
			return true
	return false

func _flee_distance() -> float:
	var flee_dist := 5.0
	if animal_type in ["rabbit", "squirrel", "hedgehog"]:
		flee_dist = 6.0
	elif animal_type in ["bird", "seagull"]:
		flee_dist = 8.0
	elif animal_type in ["sheep", "cat", "dog"]:
		flee_dist = 4.0
	elif animal_type == "wild_dog":
		flee_dist = 5.5
	elif animal_type == "wolf":
		flee_dist = 6.5
	# Beslenip güvenen hayvan oyuncuya daha az mesafede yaklaşılmasına izin verir.
	if trusts_player():
		flee_dist *= 0.55
	return flee_dist

func _can_rest() -> bool:
	if is_meat or is_guard_dog or _resting or _activity_hidden:
		return false
	if animal_type not in REST_ANIMALS:
		return false
	# Kaçarken, ekin peşindeyken ya da yem/su kabına giderken uzanmaz.
	if flee_timer > 0.0:
		return false
	if _crop_target != null and is_instance_valid(_crop_target):
		return false
	if _farm_target != null and is_instance_valid(_farm_target):
		return false
	# Oyuncu zaten çok yakındaysa uzanmaya çalışmasın.
	var p := _player_node()
	if p and global_position.distance_to(p.global_position) < _flee_distance() + 1.0:
		return false
	if not _is_on_grass(global_position.x, global_position.z):
		return false
	# Küçük hayvanlar açıkta değil, çimen ve ağaç örtüsünün yakınında dinlenir.
	if animal_type in ["rabbit", "squirrel", "snake", "hedgehog"]:
		var w := get_parent()
		if w and w.get("tree_positions") is Array and not _is_near_tree():
			return false
	return true

func _begin_rest() -> void:
	_resting = true
	_rest_timer = rng.randf_range(6.0, 15.0)
	move_dir = Vector3.ZERO
	_planar_vel = Vector3.ZERO
	change_timer = 1.0

func _wake_from_rest() -> void:
	if not _resting:
		return
	_resting = false
	_rest_timer = 0.0
	_rest_cooldown = rng.randf_range(10.0, 22.0)
	change_timer = 0.0

func _update_rest(delta: float) -> void:
	# Bir tehlike (oyuncu, köpek, taş, ok...) kaçış başlattıysa dinlenme biter.
	if _resting and flee_timer > 0.0:
		_wake_from_rest()
		return
	if _resting:
		_rest_timer -= delta
		if _rest_timer <= 0.0:
			_wake_from_rest()
		return
	_rest_cooldown = maxf(_rest_cooldown - delta, 0.0)
	_rest_check_timer = maxf(_rest_check_timer - delta, 0.0)
	if _rest_cooldown > 0.0 or _rest_check_timer > 0.0:
		return
	_rest_check_timer = 0.5
	# Çimen üzerindeyken ortalama 12 saniyede bir uzanma şansı.
	if not _can_rest() or rng.randf() > 0.08:
		return
	_begin_rest()

func _avoid_water() -> void:
	# Ördekler suda yüzer; karaya çıktılarsa tekrar suya döner
	if animal_type == "duck":
		if _local_in_water(global_position.x, global_position.z):
			return
		for i in 12:
			var a := TAU * float(i) / 12.0
			var d := Vector3(cos(a), 0.0, sin(a))
			var check := global_position + d * 2.0
			if _local_in_water(check.x, check.z):
				move_dir = d
				change_timer = 0.5
				return
		return
	# Yengeç su içinde yaşayabilir, diğer hayvanlar suya çıkmamalı
	if _is_water_animal:
		return

	if animal_type in ["rabbit", "squirrel", "snake", "bird", "duck", "cat", "dog", "hedgehog", "sheep", "wolf", "wild_dog"]:
		# Şu anki konum yasak alandaysa hemen uzağa yönel
		if _is_blocked_area(global_position.x, global_position.z):
			var safe := _find_safe_direction(2.0)
			if safe != Vector3.ZERO:
				move_dir = safe
			else:
				move_dir = -move_dir.normalized()
			change_timer = 0.3
			return
		# İleride yasak alan varsa güvenli yön seç (kaçarken de geçerli)
		var look_ahead := 2.2 if flee_timer > 0.0 else 1.5
		var ahead := global_position + move_dir * look_ahead
		if animal_type in ["rabbit", "snake", "hedgehog"] and not _is_on_grass(ahead.x, ahead.z):
			var green_safe := _find_green_direction(look_ahead)
			if green_safe != Vector3.ZERO:
				move_dir = green_safe
			change_timer = 0.4
			return
		if _is_blocked_area(ahead.x, ahead.z):
			var safe := _find_safe_direction(look_ahead)
			if safe != Vector3.ZERO:
				move_dir = safe
			else:
				move_dir = -move_dir.normalized()
			change_timer = 0.4 if flee_timer > 0.0 else rng.randf_range(1.0, 2.0)

func _find_green_direction(distance: float) -> Vector3:
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var check := global_position + direction * distance
		if _is_on_grass(check.x, check.z):
			return direction
	return Vector3.ZERO

func _is_live_threat(n: Object) -> bool:
	if n == null or not is_instance_valid(n) or not (n is Node3D):
		return false
	if (n as Node3D).is_queued_for_deletion():
		return false
	if n.get("is_meat") == true or n.get("_dead") == true:
		return false
	var hp_v: Variant = n.get("hp")
	if hp_v != null and float(hp_v) <= 0.0:
		return false
	if str(n.get("animal_type")) in ["wolf", "wild_dog"]:
		var php: Variant = n.get("predator_hp")
		if php != null and int(php) <= 0:
			return false
	return true

## Avci turunun av turune saldirip saldirmadigi (ortak iliski tablosu).
func _is_predator_of(predator_type: String, prey_type: String) -> bool:
	return AnimalRelations.is_predator_of(predator_type, prey_type)

## Oyuncuya 12 m içinde yaklaşan kurt, yaban köpeği, örümcek veya gece
## yaratığı gibi tehditleri bulur. Çağrılmış köpek çiftlik sınırına bakmaz.
func _find_player_threat() -> Node3D:
	var p := _player_node()
	if p == null:
		return null
	var best: Node3D = null
	var best_d := 12.0
	var seen := {}
	for group_name in ["animals", "mine_spiders", "enemies"]:
		for n in GroupCache.nodes_in_group(get_tree(), group_name, 0.2):
			if n == self or not _is_live_threat(n):
				continue
			# Boss ayı arenada oyuncuya kalsın; köpek küçük tehditlerle savaşır.
			if (n as Node).is_in_group("boss_bear"):
				continue
			if group_name == "animals" and not (str(n.get("animal_type")) in ["wolf", "wild_dog"]):
				continue
			var nid := (n as Node).get_instance_id()
			if seen.has(nid):
				continue
			seen[nid] = true
			var pos: Vector3 = (n as Node3D).global_position
			var d := pos.distance_to(p.global_position)
			if d >= best_d:
				continue
			if not _called_by_player and not _is_within_guard_home(pos, 12.0):
				continue
			best_d = d
			best = n as Node3D
	return best

## Bu avci icin iliski tablosuna gore en yakin avi bulur.
func _find_prey_target(radius: float = 20.0, skip_fleeing: bool = false) -> Node3D:
	var best: Node3D = null
	var best_d := radius * radius
	var my_type := str(get("animal_type"))
	for n in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
		if n == self or not is_instance_valid(n) or not (n is Node3D):
			continue
		if n.get("is_meat") or n.get("_dead") == true:
			continue
		if skip_fleeing:
			var ft: Variant = n.get("flee_timer")
			if ft != null and float(ft) > 2.0:
				continue
		var other_type := str(n.get("animal_type"))
		if not _is_predator_of(my_type, other_type):
			continue
		var d2 := global_position.distance_squared_to((n as Node3D).global_position)
		if d2 < best_d:
			best_d = d2
			best = n as Node3D
	return best

## Avci avini yakaladiginda gercek saldiri yapar (kucuk av et olur).
func _attack_prey(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var target_type := str(target.get("animal_type"))
	if AnimalRelations.is_chase_only(animal_type, target_type):
		if target.has_method("flee_from"):
			target.flee_from(global_position)
		return
	_play_attack_sound()
	_combat_flash_timer = 1.5
	if target.has_method("predator_attack"):
		target.predator_attack(global_position)
	elif target.has_method("flee_from"):
		target.flee_from(global_position)

## Köpek ısırığı: kesici hasar; eski API'li hayvanlarda kurtları yaralar.
func _bite_threat(target: Node3D) -> void:
	if not _is_live_threat(target):
		return
	_play_attack_sound()
	_combat_flash_timer = 1.5
	var hit_pos := target.global_position + Vector3(0.0, 0.8, 0.0)
	if target.has_method("take_typed_damage") or target.has_method("hit_by_melee") \
			or target.has_method("hit_by_projectile") or target.has_method("hit_by_stone"):
		Combat.deliver(target, 1.0, Combat.DamageType.SLASH, hit_pos, self, false, 1.0)
	elif target.has_method("flee_from"):
		target.flee_from(global_position)

## Hayvan saldırı sesini yalnızca kendi 5-10 metresi içinde çalar.
func _play_attack_sound() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_3d()
	if cam == null:
		return
	if global_position.distance_squared_to(cam.global_position) > ATTACK_SOUND_RANGE * ATTACK_SOUND_RANGE:
		return
	if _attack_audio == null:
		_attack_audio = AudioStreamPlayer3D.new()
		_attack_audio.stream = SFX.make_flesh_hit()
		_attack_audio.bus = SFX.BUS_SFX
		_attack_audio.unit_size = 4.0
		_attack_audio.max_distance = ATTACK_SOUND_RANGE
		_attack_audio.volume_db = -3.0
		add_child(_attack_audio)
	_attack_audio.pitch_scale = rng.randf_range(0.88, 1.12)
	_attack_audio.play()

## Kovalama hedefini ayarlar; yeni kovalama başlarken süre/ilerleme takibini sıfırlar.
func _set_chase_target(target: Node3D) -> void:
	var old := _chase_target if _chase_target != null and is_instance_valid(_chase_target) else null
	if target != null and old == null:
		_chase_time = 0.0
	if target != _chase_target:
		_chase_best_dist = 9999.0
		_chase_stall_time = 0.0
	_chase_target = target

## Kovalama ilerlemesini işler; hedefe yaklaşılamıyorsa veya süre dolduysa true döner.
func _track_chase_progress(delta: float, dist: float) -> bool:
	_chase_time += delta
	if dist < _chase_best_dist - 0.4:
		_chase_best_dist = dist
		_chase_stall_time = 0.0
	else:
		_chase_stall_time += delta
	if _chase_time >= CHASE_MAX_TIME or _chase_stall_time >= CHASE_STALL_TIME:
		return true
	return false

func _find_chase_target() -> Node3D:
	if _chase_cooldown > 0.0:
		return null
	var best: Node3D = null
	var best_d := 26.0
	var w := get_parent()
	for n in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
		if n == self or not is_instance_valid(n):
			continue
		var t: String = str(n.get("animal_type"))
		if n.get("is_meat") or not (t in ["rabbit", "wolf", "wild_dog"] or AnimalRelations.is_chase_only(animal_type, t)):
			continue
		var d := global_position.distance_to(n.global_position)
		if d >= best_d:
			continue
		if not _is_within_guard_home(n.global_position, 1.5):
			continue
		# Kurt ve yaban köpekleri öncelikli; tavşanlar çiftlik yakınında öncelikli.
		if t == "rabbit":
			var near_farm := false
			if w and w.has_method("_is_in_farm_area") and bool(w.call("_is_in_farm_area", n.global_position.x, n.global_position.z, 6.0)):
				near_farm = true
			if not near_farm and w and w.has_method("_is_in_crop_field") and bool(w.call("_is_in_crop_field", n.global_position.x, n.global_position.z, 6.0)):
				near_farm = true
			if not near_farm and d > 14.0:
				continue
		best_d = d
		best = n
	return best

func _update_social_ai(delta: float) -> void:
	_social_scan_timer -= delta
	if _social_scan_timer > 0.0:
		return
	_social_scan_timer = 0.6
	if is_meat or flee_timer > 0.0 or is_guard_dog or _is_night_predator():
		return
	# Bu hayvanın türü, yakındaki bir avcının av listesinde yer alıyorsa kaçar.
	var nearest_threat: Node3D = null
	var nearest_distance := 11.0
	for group_name in ["animals", "mine_spiders"]:
		for n in GroupCache.nodes_in_group(get_tree(), group_name, 0.2):
			if n == self or not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_meat") or n.get("_dead") == true:
				continue
			var other_type := str(n.get("animal_type")) if group_name == "animals" else "spider"
			if not AnimalRelations.should_chase(other_type, animal_type):
				continue
			var distance := global_position.distance_to((n as Node3D).global_position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_threat = n as Node3D
	if nearest_threat:
		flee_from(nearest_threat.global_position)

func _tick_voice(delta: float) -> void:
	if _voice_audio == null:
		return
	_voice_timer -= delta
	if _voice_timer > 0.0:
		return
	var iv: Vector2 = VOICE_INTERVALS[animal_type]
	_voice_timer = rng.randf_range(iv.x, iv.y)
	if _voice_audio.playing:
		return
	_voice_audio.pitch_scale = rng.randf_range(0.92, 1.08)
	_voice_audio.play()

func _bark(bark_type: String = "alert") -> void:
	# Farklı hav türleri için farklı cooldown: uyarı daha sık, tehdit daha az sık
	var cd: float
	if bark_type == "alert":
		cd = rng.randf_range(2.2, 3.5)
	elif bark_type == "warning":
		cd = rng.randf_range(3.5, 5.5)
	elif bark_type == "playful":
		cd = rng.randf_range(4.0, 6.0)
	else:
		cd = rng.randf_range(2.2, 3.5)
	_bark_cooldown = cd
	_bark_anim_timer = 0.45

	# Hav türüne göre farklı ses çalar, pitch varyasyonu ile
	var bark_builder: Callable
	if bark_type == "warning":
		bark_builder = SFX.make_dog_bark_warning
	elif bark_type == "playful":
		bark_builder = SFX.make_dog_bark_playful
	else:
		bark_builder = SFX.make_dog_bark_alert
	if _bark_audio and not _bark_audio.playing:
		_bark_audio.stream = bark_builder.call() as AudioStream
		# Her havda hafif pitch varyasyonu (sesin doğallığını artırır)
		_bark_audio.pitch_scale = rng.randf_range(0.92, 1.08)
		_bark_audio.play()

	# Görsel geri bildirim: kafa hedef yönüne dönüş, kuşak titreşimi
	if is_guard_dog:
		var p := _player_node()
		if p and head_pivot:
			var to_p := p.global_position - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.01:
				head_pivot.look_at(global_position + to_p, Vector3.UP)
		for ear in ear_pivots:
			if ear:
				ear.rotation_degrees.z = rng.randf_range(-15.0, 15.0)

	# Yakındaki tavşanları korkut
	for n in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
		if n == self or not is_instance_valid(n):
			continue
		if n.get("animal_type") == "rabbit" and not n.get("is_meat") and global_position.distance_to(n.global_position) < 15.0:
			n.flee_from(global_position)

func _avoid_obstacles() -> void:
	var w := get_parent()
	if w == null or not w.has_method("_npc_steer_dir"):
		return
	var dir := Vector3(move_dir.x, 0.0, move_dir.z)
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	var steered: Vector3 = w._npc_steer_dir(global_position, dir, get_rid(), 0.4)
	if steered.is_equal_approx(dir):
		return
	# Döndürme yönü gerçekten açık mı (geri-dönüş yedeği dahil)
	var origin := global_position + Vector3(0.0, 0.4, 0.0)
	if w._npc_ray_clear(origin, steered, get_rid()):
		move_dir = steered
		change_timer = maxf(change_timer, 0.8)

func _find_safe_direction(look_ahead: float) -> Vector3:
	# Birkaç deneme ile suya/çiftliğe girmeyen yön bul
	for i in 10:
		var angle := rng.randf_range(0.0, TAU)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var check := global_position + dir * look_ahead
		if not _is_blocked_area(check.x, check.z):
			return dir
	return Vector3.ZERO

func _pick_direction() -> void:
	if _resting:
		change_timer = 1.0
		return
	if _seagull_hunting and _chase_target != null and is_instance_valid(_chase_target):
		change_timer = 0.3
		return
	if is_guard_dog and _chase_target and is_instance_valid(_chase_target):
		change_timer = 0.4
		return
	if is_guard_dog and follow_mode:
		change_timer = 0.4
		return
	if is_guard_dog and _player_near:
		change_timer = 0.4
		return
	if flee_timer > 0.0:
		change_timer = rng.randf_range(0.8, 1.6)
		return
	if orbit_radius > 0.0:
		orbit_angle = rng.randf_range(0.0, TAU)
		change_timer = rng.randf_range(3.0, 6.0)
		return
	if not wander_points.is_empty() and rng.randf() < wander_bias:
		var target: Vector3 = wander_points[rng.randi() % wander_points.size()]
		var to_target := target - global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.25:
			move_dir = to_target.normalized()
			change_timer = rng.randf_range(2.5, 5.5)
			return
	var angle := rng.randf_range(0.0, TAU)
	move_dir = Vector3(cos(angle), 0.0, sin(angle))
	change_timer = rng.randf_range(2.0, 4.5)

## Kaldırım rotası: mevcut rota kenarı boyunca, 1.5 m ilerideki noktaya yürür; köşeye varınca sonraki kenara geçer.
func _steer_along_sidewalk() -> void:
	var n := sidewalk_route.size()
	var pos := Vector3(global_position.x, 0.0, global_position.z)
	for _i in 2:
		var prev := sidewalk_route[(sidewalk_index - 1 + n) % n]
		prev.y = 0.0
		var corner := sidewalk_route[sidewalk_index]
		corner.y = 0.0
		var seg := corner - prev
		var seg_len := seg.length()
		if seg_len < 0.01:
			sidewalk_index = (sidewalk_index + 1) % n
			continue
		var dir := seg / seg_len
		var t := clampf((pos - prev).dot(dir), 0.0, seg_len)
		if seg_len - t < 0.6:
			sidewalk_index = (sidewalk_index + 1) % n
			continue
		move_dir = (prev + dir * minf(t + 1.5, seg_len) - pos).normalized()
		return

func apply_city_goal(action: String) -> void:
	if is_meat:
		return
	if is_in_group("city_flyers"):
		if action == "reverse":
			orbit_speed = -orbit_speed
			city_goal = action
		elif action == "circle":
			city_goal = action
		return
	if sidewalk_route.size() < 2:
		return
	match action:
		"explore":
			city_goal = action
			_city_pause_timer = 0.0
		"pause":
			city_goal = action
			_city_pause_timer = 2.0
		"reverse":
			city_goal = action
			var previous := posmod(sidewalk_index - 1, sidewalk_route.size())
			sidewalk_route.reverse()
			sidewalk_index = sidewalk_route.size() - 1 - previous

func _is_night() -> bool:
	var world := get_parent()
	if world and world.get("time_of_day") != null:
		return sin((float(world.get("time_of_day")) - 0.25) * TAU) < -0.02
	return false

## "player" grubu araması kare başına pahalı; referans önbelleğe alınır.
func _player_node() -> Node3D:
	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node3D
	return _cached_player

func _is_night_predator() -> bool:
	return (animal_type == "wolf" or animal_type == "wild_dog") and predator_hp > 0 and _is_night()

## Çatışma/av takibi sırasında hayvanın üstündeki şimşek simgesini gösterir/gizler.
func _update_combat_mark(active: bool) -> void:
	if _combat_mark == null or not is_instance_valid(_combat_mark):
		return
	if _combat_mark.visible != active:
		_combat_mark.visible = active

## Gece avcısı yapay zekası: oyuncuyu menzil içinde kovalayıp ısırır; oyuncu
## uzaktaysa sürü halinde en yakın avı (tavşan/sincap) hedef alır. Yakın
## dövüşte oyuncuya karşı yanal kayarak (strafe) pozisyon arar.
func _find_pack_prey() -> Node3D:
	return _find_prey_target(22.0, true)

func _predator_ai(delta: float) -> void:
	_predator_has_target = false
	_bite_cd = maxf(0.0, _bite_cd - delta)
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = rng.randf_range(2.0, 4.2)
		_strafe_dir = -_strafe_dir if rng.randf() < 0.65 else _strafe_dir
	var p := _player_node()
	var target: Node3D = null
	var to_t := Vector3.ZERO
	var dist := 0.0
	var is_prey := false
	if p != null:
		to_t = p.global_position - global_position
		to_t.y = 0.0
		dist = to_t.length()
		if dist < 26.0:
			target = p
	if target == null:
		# Oyuncu menzil dışı: sürü avlanması — en yakın küçük avı kovalıyor.
		_pack_scan_timer -= delta
		if _pack_scan_timer <= 0.0 or not is_instance_valid(_pack_prey):
			_pack_scan_timer = 0.7
			_pack_prey = _find_pack_prey()
		if is_instance_valid(_pack_prey):
			var to_prey := _pack_prey.global_position - global_position
			to_prey.y = 0.0
			var pd := to_prey.length()
			if pd < 24.0:
				target = _pack_prey
				to_t = to_prey
				dist = pd
				is_prey = true
			else:
				_pack_prey = null
		else:
			_pack_prey = null
	if target == null:
		return
	_predator_has_target = true
	if dist > 1.7:
		var wp := _bridge_waypoint(target.global_position)
		if wp != Vector3.ZERO:
			var to_wp := wp - global_position
			to_wp.y = 0.0
			if to_wp.length_squared() > 0.04:
				move_dir = to_wp.normalized()
				change_timer = 0.35
				return
	if dist <= 1.7:
		move_dir = Vector3.ZERO if dist <= 1.2 else to_t / dist
		if _bite_cd <= 0.0:
			_bite_cd = 1.3
			_combat_flash_timer = 1.5
			_play_attack_sound()
			if is_prey and target.has_method("predator_attack"):
				# Avı yakaladı: öldür, et bırak (eti avcının yanına düşür).
				target.predator_attack(global_position)
				_pack_prey = null
			elif is_prey and target.has_method("flee_from"):
				target.flee_from(global_position)
				_pack_prey = null
			elif not is_prey and p.has_method("take_damage"):
				p.take_damage(_predator_dmg, global_position)
	elif not is_prey and dist < 7.0:
		# Yakın dövüş: oyuncuya doğru baskı + yumuşak yanal kayma (titreme önlenir).
		var side := Vector3(-to_t.z, 0.0, to_t.x).normalized() * _strafe_dir
		var desired := (side * 0.65 + (to_t / dist) * 0.35).normalized()
		move_dir = move_dir.lerp(desired, clampf(delta * 4.5, 0.0, 1.0)).normalized() if move_dir.length_squared() > 0.001 else desired
		change_timer = 0.35
	elif dist < (24.0 if is_prey else 26.0):
		var desired := to_t / dist
		move_dir = move_dir.lerp(desired, clampf(delta * 5.0, 0.0, 1.0)).normalized() if move_dir.length_squared() > 0.001 else desired
		change_timer = 0.35

## Martı avı: yengeç ve ördeklere doğrudan dalış yapar. Hedefi 26 m içinde arar,
## yatayda hedefe yönelir; dikey dalış aşağıdaki kuş hareket bloğunda uygulanır.
func _update_seagull_hunting(delta: float) -> void:
	_seagull_climb_timer = maxf(_seagull_climb_timer - delta, 0.0)
	_chase_scan_timer -= delta
	if _chase_target != null and (not is_instance_valid(_chase_target) or _chase_target.get("is_meat")):
		_set_chase_target(null)
	if _chase_target == null:
		_seagull_hunting = false
		if _chase_scan_timer > 0.0:
			return
		_chase_scan_timer = 0.6
		_set_chase_target(_find_prey_target(26.0))
		if _chase_target == null:
			return
	_seagull_hunting = true
	var to_p := _chase_target.global_position - global_position
	var pd := to_p.length()
	if pd < 1.9:
		# Avın üstüne geldi: dalışı tamamla.
		_attack_prey(_chase_target)
		_seagull_hunting = false
		_seagull_climb_timer = 2.0
		_set_chase_target(null)
		_chase_scan_timer = 1.5
		return
	if pd > 36.0:
		_set_chase_target(null)
		_seagull_hunting = false
		return
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	if flat.length_squared() > 0.0001:
		move_dir = flat.normalized()
		change_timer = maxf(change_timer, 0.3)

func _physics_process(delta: float) -> void:
	if is_meat:
		var w := get_parent()
		var gy := -9999.0
		if w and w.has_method("_get_height"):
			gy = float(w.call("_get_height", global_position.x, global_position.z))
		var meat_on_ground := global_position.y <= gy + 0.03
		if not meat_on_ground:
			velocity.y -= 9.8 * delta
			move_and_slide()
			if gy > -9990.0 and global_position.y <= gy:
				global_position.y = gy
				velocity = Vector3.ZERO
		return
	# Uzak hayvanlari seyrek simule et (performans LOD).
	var _lod_camera := get_viewport().get_camera_3d()
	var _lod_dist_sq := global_position.distance_squared_to(_lod_camera.global_position) if _lod_camera != null else 0.0
	if _lod_dist_sq > 6400.0:
		_lod_update_timer += delta
		if _lod_update_timer < 0.20:
			return
		delta = _lod_update_timer
		_lod_update_timer = 0.0
	elif _lod_dist_sq > 2025.0:
		_lod_update_timer += delta
		if _lod_update_timer < 0.10:
			return
		delta = _lod_update_timer
		_lod_update_timer = 0.0
	else:
		_lod_update_timer = 0.0
	if is_in_group("city_animals"):
		_city_update_timer -= delta
		if _city_update_timer > 0.0:
			return
		var city_camera := _lod_camera
		var city_far := city_camera != null and _lod_dist_sq > 1444.0
		_city_update_timer = 0.12 if not city_far else 0.3

	# Suyun 30 cm'den fazla içine giren hayvan boğulur (su düzlemi y=-0.35 → ölüm eşiği y=-0.65)
	if not _is_water_animal and global_position.y < -0.65:
		hit_by_projectile(Vector3.ZERO, false)
		return

	if flee_timer > 0.0:
		flee_timer = maxf(flee_timer - delta, 0.0)
	# Yaklaşan araçtan kaçar; flee_from kendi muafiyetlerini (av hayvanı, çoban köpeği, gece avcısı) uygular.
	_vehicle_scan_t -= delta
	if _vehicle_scan_t <= 0.0:
		_vehicle_scan_t = 0.2
		for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.2):
			if not is_instance_valid(v):
				continue
			var veh := v as Node3D
			if veh != null and global_position.distance_to(veh.global_position) < VEHICLE_FLEE_DIST:
				flee_from(veh.global_position)
				break
	_bark_cooldown = maxf(_bark_cooldown - delta, 0.0)
	_playful_bark_timer = maxf(_playful_bark_timer - delta, 0.0)
	_tick_voice(delta)

	# Çimen üzerinde uzanma / uyanma
	_update_rest(delta)
	_update_social_ai(delta)

	# Köpekler yakınlardaki saplanmış okları toplayıp oyuncuya getirir
	if animal_type == "dog" and not is_meat:
		_arrow_collect_timer -= delta
		if _arrow_collect_timer <= 0.0:
			_arrow_collect_timer = 0.5
			_collect_nearby_arrows()

	# Gece avcısı: aşağıdaki kurt/tavşan kovalamaca dalı ile hareket
	# bölümü aynı değeri kullanır (salt-okunur kontrol, yan etkisi yok).
	var night_predator := _is_night_predator()

	# Çiftlik köpeği: oyuncu yaklaşınca durup yüzünü döner, tavşanları korkutur
	if is_guard_dog:
		_player_check_timer -= delta
		if _player_check_timer <= 0.0:
			_player_check_timer = 0.15
			var p := _player_node()
			_player_near = p != null and global_position.distance_to(p.global_position) < 4.0
			if _player_near:
				var to_p := p.global_position - global_position
				to_p.y = 0.0
				if to_p.length_squared() > 0.04:
					move_dir = to_p.normalized()
			# Takip modu: oyuncuyu 2.2 m mesafede takip eder, yaklaşınca durur
			if follow_mode and p:
				var to_f := p.global_position - global_position
				to_f.y = 0.0
				var fd := to_f.length()
				if _called_by_player:
					# R ile çağrıldıysa çiftlik sınırına takılmadan oyuncuyu takip eder.
					# Oyuncu nehrin karşı yakasındaysa köprü üzerinden rota izler.
					var goal := p.global_position
					var wp := _bridge_waypoint(goal)
					if wp != Vector3.ZERO:
						goal = wp
					var to_g := goal - global_position
					to_g.y = 0.0
					var gd := to_g.length()
					move_dir = (to_g / gd) if gd > 1.6 else Vector3.ZERO
				elif not _is_within_guard_home(p.global_position, 1.0) or _is_blocked_area(p.global_position.x, p.global_position.z):
					# Oyuncu çiftlikten çok uzaktaysa ya da çit içindeyse köpek çit
					# dışındaki bekleme noktasına dönüp bekler.
					var to_home := _guard_wait_point() - global_position
					to_home.y = 0.0
					move_dir = (to_home.normalized()) if to_home.length_squared() > 0.25 else Vector3.ZERO
				elif not _is_within_guard_home(global_position, 0.0):
					var to_home := _guard_wait_point() - global_position
					to_home.y = 0.0
					move_dir = (to_home.normalized()) if to_home.length_squared() > 0.25 else Vector3.ZERO
				else:
					move_dir = (to_f / fd) if fd > 2.2 else Vector3.ZERO
				# Oyuncu çok yakınsa (2.0 m içinde) sevinçli hav atar
				if follow_mode and fd < 2.0 and _playful_bark_timer <= 0.0 and _bark_cooldown <= 0.0:
					_bark("playful")
					_playful_bark_timer = rng.randf_range(6.0, 10.0)
			# Deviriye modunda tavşin kovalar: ciftlik/tarla cevresindeki en
			# yakin tavsani hedef alir; yaklasinca havlayip kacar.
			_chase_cooldown = maxf(_chase_cooldown - delta, 0.0)
			var to_home_far := guard_home_position - global_position
			to_home_far.y = 0.0
			# Uzaklık veya nehrin karşı yakası: ikisi de "eve koş" demektir.
			var far_from_home := guard_home_position != Vector3.ZERO \
				and (to_home_far.length() > guard_home_radius + 4.0 \
					or _bridge_waypoint(guard_home_position) != Vector3.ZERO)
			if not follow_mode and far_from_home:
				# Işınlanma yok: nehir karşısındaysa köprüden geçerek eve koş.
				_chase_target = null
				var goal := _guard_wait_point()
				var wp := _bridge_waypoint(goal)
				if wp != Vector3.ZERO:
					goal = wp
				var to_g := goal - global_position
				to_g.y = 0.0
				if to_g.length_squared() > 0.04:
					move_dir = to_g.normalized()
			elif not follow_mode:
				_chase_scan_timer -= delta
				if _chase_scan_timer <= 0.0:
					_chase_scan_timer = 0.5
					_set_chase_target(_find_chase_target())
				if _chase_target and is_instance_valid(_chase_target):
					var to_r := _chase_target.global_position - global_position
					to_r.y = 0.0
					var rd := to_r.length()
					if rd < 1.4:
						_bark("warning")
						_chase_target.flee_from(global_position)
						_set_chase_target(null)
						_chase_cooldown = 2.5
					elif rd < 30.0:
						# Hızına yetişemediği hedefi sonsuza dek kovalamaz; bir süre sonra bırakır.
						if _track_chase_progress(delta, rd):
							_set_chase_target(null)
							_chase_cooldown = CHASE_GIVEUP_COOLDOWN
						else:
							move_dir = to_r / rd
					else:
						_set_chase_target(null)
				else:
					_set_chase_target(null)
		elif not is_guard_dog and not night_predator and flee_timer <= 0.0 and AnimalRelations.has_prey(animal_type):
			if animal_type == "seagull":
				_update_seagull_hunting(delta)
			else:
				# İlişki tablosuna göre av kovala (köpek/kurt > tavşan, kedi > kuş vb.).
				_chase_cooldown = maxf(_chase_cooldown - delta, 0.0)
				_chase_scan_timer -= delta
				if _chase_scan_timer <= 0.0 and _chase_cooldown <= 0.0:
					_chase_scan_timer = 0.8
					_set_chase_target(_find_prey_target(18.0))
				if _chase_target and is_instance_valid(_chase_target) and not _chase_target.get("is_meat"):
					var to_p := _chase_target.global_position - global_position
					to_p.y = 0.0
					var pd := to_p.length()
					if pd < 1.5:
						_attack_prey(_chase_target)
						_set_chase_target(null)
						_chase_cooldown = 3.0
					elif pd < 22.0:
						# Hızına yetişemediği avı sonsuza dek kovalamaz; bir süre sonra vazgeçer.
						if _track_chase_progress(delta, pd):
							_set_chase_target(null)
							_chase_cooldown = CHASE_GIVEUP_COOLDOWN
						else:
							move_dir = to_p / pd
					else:
						_set_chase_target(null)
				else:
					_set_chase_target(null)

		_threat_scan_timer -= delta
		if _threat_scan_timer <= 0.0:
			_threat_scan_timer = 0.4
			_threat_target = _find_player_threat()
		if _threat_target and not _is_live_threat(_threat_target):
			_threat_target = null
		if _threat_target:
			var to_t := _threat_target.global_position - global_position
			to_t.y = 0.0
			var td := to_t.length()
			if td < 1.6:
				move_dir = Vector3.ZERO
				if _threat_bite_cd <= 0.0:
					_threat_bite_cd = 1.2
					_bark("warning")
					_bite_threat(_threat_target)
			else:
				move_dir = to_t / td
		_threat_bite_cd = maxf(_threat_bite_cd - delta, 0.0)
		_rabbit_scare_timer -= delta
		if _rabbit_scare_timer <= 0.0:
			_rabbit_scare_timer = 0.6
			var nearest_rabbit_d := 999.0
			for n in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
				if n == self or not is_instance_valid(n):
					continue
				if n.get("animal_type") != "rabbit" or n.get("is_meat"):
					continue
				var d := global_position.distance_to(n.global_position)
				if d < 7.0:
					n.flee_from(global_position)
				nearest_rabbit_d = minf(nearest_rabbit_d, d)
			# Tavşin 15 m içinde görünürse veya oyuncu çok yakınsa havlar;
			# havlama sesi 15 m çapında tavşinleri kaçırır.
			if _bark_cooldown <= 0.0 and (nearest_rabbit_d < 15.0 or _player_near):
				_bark("alert")

	# Gece avcıları (kurt/yaban köpeği): oyuncuyu kovalayıp ısırır.
	if night_predator:
		_predator_ai(delta)

	# Çatışma göstergesi: hedefi kovalayan/saldıran hayvanın üstünde şimşek.
	_combat_flash_timer = maxf(0.0, _combat_flash_timer - delta)
	var in_combat := _combat_flash_timer > 0.0
	if not in_combat and flee_timer <= 0.0:
		in_combat = (_chase_target != null and is_instance_valid(_chase_target)) \
			or (_threat_target != null and is_instance_valid(_threat_target)) \
			or (night_predator and _predator_has_target)
	_update_combat_mark(in_combat)

	change_timer -= delta
	if change_timer <= 0.0:
		_pick_direction()
	if _companion_timer > 0.0 and _companion != null and is_instance_valid(_companion) and not _resting and flee_timer <= 0.0:
		_companion_timer = maxf(_companion_timer - delta, 0.0)
		var to_companion := _companion.global_position - global_position
		to_companion.y = 0.0
		move_dir = to_companion.normalized() if to_companion.length() > COMPANION_STOP_DIST else Vector3.ZERO
	elif not sidewalk_route.is_empty() and flee_timer <= 0.0 and not _resting:

		_city_pause_timer = maxf(_city_pause_timer - delta, 0.0)
		if _petting_timer > 0.0:
			_petting_timer = maxf(_petting_timer - delta, 0.0)
		elif _is_petable() and _nearby_human_for_petting():
			_petting_timer = 2.5
		var city_pet_near_player := false
		if _is_petable():
			var player := _player_node()
			city_pet_near_player = player != null and global_position.distance_to(player.global_position) <= CITY_PET_PLAYER_STOP_DIST
		if _city_pause_timer > 0.0 or _petting_timer > 0.0 or city_pet_near_player:
			move_dir = Vector3.ZERO
		else:
			if city_goal == "pause":
				city_goal = "explore"
			move_dir = CityWalkerAvoidance.steer(self, move_dir, 1.5)
			# Kaldırımın dışına kaçan hayvan, rotaya geri döner.
			var to_route := _direction_to_sidewalk()
			if to_route != Vector3.ZERO:
				move_dir = (move_dir * 0.35 + to_route * 0.65).normalized()

	# Dinlenirken yer değiştirmez; yön değiştirmemesi için hareketi sıfırla.
	if _resting:
		move_dir = Vector3.ZERO

	# Oyuncuya çok yakınsa hayvan kaçar (görsel gerçellik ve zorluk); sevilen hayvan kaçmaz.
	if not is_meat and not is_guard_dog and not night_predator and flee_timer <= 0.0 and _petting_timer <= 0.0:
		var p := _player_node()
		if p:
			var dist_to_player := global_position.distance_to(p.global_position)
			var flee_dist := _flee_distance()
			if dist_to_player < flee_dist:
				flee_from(p.global_position)

	# Tavşanlar yakındaki ekinlere yaklaşır ve yer
	if animal_type == "rabbit" and not is_meat and flee_timer <= 0.0 and not _resting:
		_crop_seek_timer -= delta
		if _crop_seek_timer <= 0.0:
			_crop_seek_timer = 1.0
			_crop_target = _find_crop_target()
		if _crop_target and is_instance_valid(_crop_target) and _crop_target.has_method("can_be_eaten_by_animal") and _crop_target.can_be_eaten_by_animal():
			var to_crop: Vector3 = _crop_target.global_position - global_position
			to_crop.y = 0.0
			var crop_d := to_crop.length()
			if crop_d < 0.8:
				_crop_target.consume_by_animal()
				_crop_target = null
				_crop_seek_timer = 2.0
			elif crop_d < 12.0:
				move_dir = to_crop.normalized()
		else:
			_crop_target = null

	# Koyunlar çiftlikte dolu yem/su kabı varsa gelip yer/içer
	if animal_type == "sheep" and not is_meat:
		if flee_timer <= 0.0 and not _resting:
			_update_sheep_farm_feeding(delta)
		else:
			_farm_consuming = false

	# Model hareket yönüne baksın (dinlenirken dönmesin)
	if not _resting:
		var target_yaw := atan2(move_dir.x, move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 5.0, 0.0, 1.0))

	var fleeing := flee_timer > 0.0

	var ground_y := global_position.y
	var on_ground := is_on_floor()
	if animal_type not in ["bird", "seagull"]:
		ground_y = _ground_height(global_position.x, global_position.z)
		if _is_water_animal and _local_in_water(global_position.x, global_position.z):
			ground_y = maxf(ground_y, -0.35)
		on_ground = global_position.y <= ground_y + 0.08

	if animal_type == "rabbit":
		if not on_ground:
			velocity.y -= 9.8 * delta
		elif not _resting and rng.randf() < delta * (2.4 if _planar_vel.length() > 0.4 else 0.5):
			velocity.y = 4.2 if fleeing else 3.2
		var speed := 5.4 if fleeing else 2.8
		var accel := 6.0 if fleeing else 3.2
		_planar_vel = _planar_vel.lerp(Vector3(move_dir.x * speed, 0.0, move_dir.z * speed), clampf(delta * accel, 0.0, 1.0))
	elif animal_type in ["squirrel", "snake", "duck", "cat", "dog", "hedgehog", "sheep", "wolf", "wild_dog"]:
		# Yavaş, zemin tabanlı hareket
		if not on_ground:
			velocity.y -= 9.8 * delta
		# Gece yavaşlığı: koyunlar gece daha yavaş hareket eder.
		var is_night := _is_night()
		var night_speed_multiplier := 0.5 if (is_night and animal_type == "sheep") else 1.0
		var speed := (3.4 if fleeing else 1.9) * night_speed_multiplier
		if animal_type == "duck":
			speed = 3.8 if fleeing else 2.0
		elif animal_type == "cat":
			speed = 5.0 if fleeing else 3.0
		elif animal_type == "dog":
			var called_far := false
			if is_guard_dog and _called_by_player:
				var p := _player_node()
				called_far = p != null and global_position.distance_to(p.global_position) > 6.0
			if (_chase_target and is_instance_valid(_chase_target)) or (_threat_target and is_instance_valid(_threat_target)) or called_far:
				speed = 6.6
			else:
				var returning_home := is_guard_dog and not _is_within_guard_home(global_position, 0.0)
				var home_run := returning_home and guard_home_position != Vector3.ZERO \
					and (Vector2(global_position.x - guard_home_position.x, global_position.z - guard_home_position.z).length() > guard_home_radius + 4.0 \
						or _bridge_waypoint(guard_home_position) != Vector3.ZERO)
				speed = 5.4 if fleeing else ((6.2 if home_run else 4.0) if returning_home else (0.0 if (_player_near and not follow_mode) else 3.2))
		elif animal_type == "wolf":
			speed = 6.6 if night_predator else (5.6 if (_chase_target and is_instance_valid(_chase_target)) else (5.2 if fleeing else 2.8))
		elif animal_type == "wild_dog":
			speed = 6.0 if night_predator else (5.2 if (_chase_target and is_instance_valid(_chase_target)) else (4.8 if fleeing else 2.6))
		elif animal_type == "hedgehog":
			speed = 2.2 if fleeing else 1.1
		elif animal_type == "sheep":
			speed = 2.5 if fleeing else (1.2 if is_night else 1.8)
			if _farm_consuming:
				speed = 0.0
		var accel := 5.5 if fleeing else 3.5
		_planar_vel = _planar_vel.lerp(Vector3(move_dir.x * speed, 0.0, move_dir.z * speed), clampf(delta * accel, 0.0, 1.0))
	elif animal_type == "crab":
		# Yengeç: yan yana hareket, su içinde olabilir
		if not on_ground:
			velocity.y -= 9.8 * delta
		var speed := 3.5 if fleeing else 1.8
		var accel := 5.0 if fleeing else 2.5
		_planar_vel = _planar_vel.lerp(Vector3(move_dir.x * speed, 0.0, move_dir.z * speed), clampf(delta * accel, 0.0, 1.0))
	else:
		# Kuş: uçuş / orbit
		var seagull_diving: bool = animal_type == "seagull" and not fleeing and _seagull_hunting \
			and _chase_target != null and is_instance_valid(_chase_target) and not _chase_target.get("is_meat")
		if seagull_diving:
			# Martı: yengeç/ördeğe doğrudan dalar; su yüzeyinin altına girmez.
			var prey_pos: Vector3 = _chase_target.global_position
			var aim_y: float = maxf(prey_pos.y + 0.55, -0.22)
			velocity.y = clampf((aim_y - global_position.y) * 3.4, -7.0, 4.0)
			if global_position.y + velocity.y * delta < -0.32:
				velocity.y = maxf(velocity.y, 0.0)
			if body_pivot:
				body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.7, clampf(delta * 8.0, 0.0, 1.0))
		elif animal_type == "seagull" and not fleeing and _seagull_climb_timer > 0.0:
			# Dalış sonrası tekrar yukarı süzülüp orbit yüksekliğine döner.
			velocity.y = 4.2
			if body_pivot:
				body_pivot.rotation.x = lerpf(body_pivot.rotation.x, -0.35, clampf(delta * 6.0, 0.0, 1.0))
		elif orbit_radius > 0.0 and not fleeing:
			orbit_angle += orbit_speed * delta
			var desired := orbit_center + Vector3(cos(orbit_angle), 0.0, sin(orbit_angle)) * orbit_radius
			var to_desired := desired - global_position
			to_desired.y = 0.0
			if to_desired.length_squared() > 0.04:
				move_dir = to_desired.normalized()
			else:
				move_dir = Vector3(-sin(orbit_angle), 0.0, cos(orbit_angle)).normalized()
			if is_in_group("city_flyers"):
				move_dir = CityWalkerAvoidance.steer(self, move_dir, 2.4, "city_flyers")
			var target_y := orbit_center.y + sin(Time.get_ticks_msec() * 0.003 + orbit_angle) * 0.35
			if animal_type == "seagull":
				if _seagull_dive_timer > 0.0:
					_seagull_dive_timer = maxf(0.0, _seagull_dive_timer - delta)
					if _seagull_dive_timer > 0.8:
						velocity.y = -4.2
						if body_pivot:
							body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.55, clampf(delta * 8.0, 0.0, 1.0))
					else:
						velocity.y = 3.8
						if body_pivot:
							body_pivot.rotation.x = lerpf(body_pivot.rotation.x, -0.35, clampf(delta * 6.0, 0.0, 1.0))
				else:
					_seagull_dive_cd -= delta
					if _seagull_dive_cd <= 0.0:
						_seagull_dive_timer = 1.6
						_seagull_dive_cd = rng.randf_range(8.0, 16.0)
					velocity.y = clampf((target_y - global_position.y) * 2.0, -1.5, 1.5)
					if body_pivot:
						body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.0, clampf(delta * 5.0, 0.0, 1.0))
			else:
				velocity.y = clampf((target_y - global_position.y) * 2.0, -1.5, 1.5)
		else:
			velocity.y = sin(Time.get_ticks_msec() * 0.004) * 0.6
		var speed := 7.0 if fleeing else (6.6 if seagull_diving else 4.0)
		var accel := 4.5 if fleeing else (5.0 if seagull_diving else 2.5)
		_planar_vel = _planar_vel.lerp(Vector3(move_dir.x * speed, 0.0, move_dir.z * speed), clampf(delta * accel, 0.0, 1.0))

	# Dinlenirken tamamen dur (kaçış başlarsa üstteki hızlar geçerli olur).
	if _resting:
		_planar_vel = _planar_vel.lerp(Vector3.ZERO, clampf(delta * 4.0, 0.0, 1.0))
		if on_ground and velocity.y > 0.0:
			velocity.y = 0.0

	# Ev/külebe duvarları, kayalar ve ağaç gövdeleri: fizikten bağımsız
	# yön düzeltmesi (collision_mask=0 olduğu için ışın kullanılır).
	if not is_meat and animal_type not in ["bird", "seagull"]:
		_obstacle_timer -= delta
		if _obstacle_timer <= 0.0:
			_obstacle_timer = 0.3
			_avoid_obstacles()

	# Su kaçınma (yengeç hariç)
	_avoid_water()

	# Son savunma: kovalama/saldırı dahil hiçbir hayvan ev ya da çiftlik çitine adım atmasın.
	var step_ahead := global_position + Vector3(_planar_vel.x, 0.0, _planar_vel.z) * delta * 2.0
	if not _is_blocked_area(global_position.x, global_position.z) and _is_blocked_area(step_ahead.x, step_ahead.z):
		_planar_vel = Vector3.ZERO

	if sidewalk_route.size() >= 2 and delta > 0.0:
		var route_n := sidewalk_route.size()
		var previous: Vector3 = sidewalk_route[posmod(sidewalk_index - 1, route_n)]
		var corner_pt: Vector3 = sidewalk_route[sidewalk_index]
		_route_slack = maxf(0.0, _route_slack - delta * 0.9)
		# Kaçış payı varken kaldırımdan ayrılabilir; pay bitince mevcut
		# uzaklığın altına kırpma yapılmaz, yoksa tek karede ışınlanır.
		var margin := SIDEWALK_MARGIN + _route_slack
		var pos2 := Vector2(global_position.x, global_position.z)
		var seg2 := Vector2(corner_pt.x - previous.x, corner_pt.z - previous.z)
		if seg2.length_squared() > 0.0001:
			var tt := clampf((pos2 - Vector2(previous.x, previous.z)).dot(seg2) / seg2.length_squared(), 0.0, 1.0)
			var off := (pos2 - (Vector2(previous.x, previous.z) + seg2 * tt)).length()
			margin = maxf(margin, off)
		var next_pos := global_position + _planar_vel * delta
		var constrained := CityWalkerAvoidance.constrain_to_segment(next_pos, previous, corner_pt, margin)
		_planar_vel = (constrained - global_position) / delta
		_planar_vel.y = 0.0

	velocity.x = _planar_vel.x
	velocity.z = _planar_vel.z

	velocity += push_velocity
	push_velocity = push_velocity.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
	# Takip modundaki bekçi köpeği oyuncuyu fiziksel olarak tıkantmasın:
	# oyuncuya yakınsa gövde katmanını geçici kapatarak içinden yürür.
	if is_guard_dog and follow_mode:
		var pn := _player_node()
		if pn != null and global_position.distance_to(pn.global_position) < 1.8:
			collision_layer = 0
		else:
			collision_layer = _saved_layer
	move_and_slide()

	# Koyunlar çiftlik alanından, koruyucu köpek (çağrılmadıysa) çiftlik çevresinden taşmasın.
	# Köpek evden çok uzaktaysa sınır ışınlaması yerine AI eve koşar (köprü dahil).
	var dog_returning_far := is_guard_dog and not _called_by_player and guard_home_position != Vector3.ZERO \
		and (Vector2(global_position.x - guard_home_position.x, global_position.z - guard_home_position.z).length() > guard_home_radius + 4.0 \
			or _bridge_waypoint(guard_home_position) != Vector3.ZERO)
	if not dog_returning_far and (animal_type == "sheep" or (is_guard_dog and not _called_by_player)) and not wander_points.is_empty():
		var min_x := wander_points[0].x
		var max_x := wander_points[0].x
		var min_z := wander_points[0].z
		var max_z := wander_points[0].z
		for p in wander_points:
			min_x = minf(min_x, p.x); max_x = maxf(max_x, p.x)
			min_z = minf(min_z, p.z); max_z = maxf(max_z, p.z)
		var margin := 0.8
		# Yem/su kabına giden koyunun hedefine ulaşabilmesi için sınırı genişlet.
		if _farm_target != null and is_instance_valid(_farm_target):
			var tp: Vector3 = _farm_target.global_position
			min_x = minf(min_x, tp.x - 0.4)
			max_x = maxf(max_x, tp.x + 0.4)
			min_z = minf(min_z, tp.z - 0.4)
			max_z = maxf(max_z, tp.z + 0.4)
		if global_position.x < min_x - margin:
			global_position.x = min_x - margin
			move_dir.x = absf(move_dir.x)
		elif global_position.x > max_x + margin:
			global_position.x = max_x + margin
			move_dir.x = -absf(move_dir.x)
		if global_position.z < min_z - margin:
			global_position.z = min_z - margin
			move_dir.z = absf(move_dir.z)
		elif global_position.z > max_z + margin:
			global_position.z = max_z + margin
			move_dir.z = -absf(move_dir.z)

		if is_guard_dog and guard_home_position != Vector3.ZERO:
			var from_home := global_position - guard_home_position
			from_home.y = 0.0
			if from_home.length() > guard_home_radius:
				global_position.x = guard_home_position.x + from_home.normalized().x * guard_home_radius
				global_position.z = guard_home_position.z + from_home.normalized().z * guard_home_radius
				move_dir = (guard_home_position - global_position).normalized()

	# collision_mask=0 olduğu için move_and_slide zemin temasını algılamaz.
	# Uçmayan hayvanları arazi yüksekliğine sabitle.
	if not is_meat and animal_type not in ["bird", "seagull"]:
		var gy := _ground_height(global_position.x, global_position.z)
		if _is_water_animal and _local_in_water(global_position.x, global_position.z):
			gy = maxf(gy, -0.35)
		if global_position.y <= gy + 0.02:
			global_position.y = gy
			if velocity.y < 0.0:
				velocity.y = 0.0

## Kısa beyaz isabet parlaması (yalnızca görsel kaplama).
func _flash_hit() -> void:
	if model == null:
		return
	if _hit_flash_mat == null:
		_hit_flash_mat = StandardMaterial3D.new()
		_hit_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hit_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
		_hit_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hit_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_hit_flash_time = 0.12
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _hit_flash_mat

func _process(delta: float) -> void:
	if model == null:
		return
	if _hit_flash_time > 0.0:
		_hit_flash_time = maxf(0.0, _hit_flash_time - delta)
		if _hit_flash_time <= 0.0:
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_overlay = null
	_cam_check_timer -= delta
	if _cam_check_timer <= 0.0:
		_cam_check_timer = 0.25
		var cam := get_viewport().get_camera_3d()
		_far_from_cam = cam != null and global_position.distance_squared_to(cam.global_position) > 6400.0
	if _far_from_cam:
		return
	anim_time += delta
	_rest_pose = move_toward(_rest_pose, 1.0 if _resting else 0.0, delta * 2.2)
	if _use_glb:
		_animate_glb(delta)
	elif animal_type == "rabbit":
		_animate_rabbit(delta)
	elif animal_type in ["crab", "squirrel", "snake", "duck", "cat", "dog", "hedgehog", "sheep", "wolf", "wild_dog"]:
		_animate_land_animal(delta)
	else:
		_animate_bird(delta)

## GLB modeli olan hayvanlar: rig animasyonları veya prosedürel garnish.
func _animate_glb(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var rest := _rest_pose
	var move_amount := clampf(planar_speed / 2.0, 0.0, 1.0) * (1.0 - rest)
	hop_phase += delta * (2.0 + move_amount * 6.0)

	var garnish := AnimalModels.garnish_of(animal_type)
	if garnish != "":
		_animate_glb_garnish(garnish, move_amount, rest, delta)
		return

	var want := "idle"
	if rest > 0.6:
		want = "rest"
	elif move_amount > 0.55:
		want = "run"
	elif move_amount > 0.06:
		want = "walk"
	_glb_want = want
	# sync(): animasyon değişimini + speed_scale'i gerçek hıza göre ayarlar.
	AnimalModels.sync(model, want, animal_type, planar_speed)

	# Uçan güvercin: süzülüşü iniş/çıkış açısıyla zenginleştir
	if animal_type == "bird":
		var tx := -clampf(velocity.y * 0.12, -0.35, 0.35)
		var tz := sin(anim_time * 0.9) * 0.07 * move_amount
		model.rotation.x = lerpf(model.rotation.x, tx, clampf(delta * 4.0, 0.0, 1.0))
		model.rotation.z = lerpf(model.rotation.z, tz, clampf(delta * 4.0, 0.0, 1.0))

## Animasyonsuz GLB'lere hafif prosedürel hareket katar (zıplama, süzülme vb.)
func _animate_glb_garnish(kind: String, move_amount: float, rest: float, _delta: float) -> void:
	var hop := sin(hop_phase * 2.0)
	match kind:
		"hop": # tavşan: zıplayarak ilerler, dinlenirken yere yaklaşır
			model.position.y = _glb_base_y + absf(hop) * 0.07 * move_amount - 0.02 * rest + sin(anim_time * 1.7) * 0.006 * rest
			model.rotation.x = lerpf(model.rotation.x, -0.10 * move_amount * absf(hop) + 0.05 * rest, clampf(_delta * 8.0, 0.0, 1.0))
			model.rotation.z = lerpf(model.rotation.z, hop * 0.06 * move_amount, clampf(_delta * 8.0, 0.0, 1.0))
		"scurry": # sincap: hızlı küçük seğirme
			model.position.y = _glb_base_y + absf(sin(hop_phase * 3.0)) * 0.025 * move_amount
			model.rotation.z = lerpf(model.rotation.z, sin(hop_phase * 3.0) * 0.09 * move_amount, clampf(_delta * 10.0, 0.0, 1.0))
		"bob": # ördek: su üzerinde hafif dalgalanma; suya girince ayaklar su altında kalır
			var submerged := _is_water_animal and _local_in_water(global_position.x, global_position.z)
			_water_sink = lerpf(_water_sink, DUCK_WATER_DRAFT if submerged else 0.0, clampf(_delta * 4.0, 0.0, 1.0))
			model.position.y = _glb_base_y - _water_sink + sin(anim_time * 2.4) * 0.025 + absf(hop) * 0.015 * move_amount
			model.rotation.x = lerpf(model.rotation.x, sin(anim_time * 1.8) * 0.05, clampf(_delta * 6.0, 0.0, 1.0))
		"soar": # martı: süzülürken yumuşak yatış ve dalga
			model.position.y = _glb_base_y + sin(anim_time * 1.3) * 0.07 * move_amount
			model.rotation.z = lerpf(model.rotation.z, sin(anim_time * 0.7) * 0.15 * move_amount, clampf(_delta * 5.0, 0.0, 1.0))
			model.rotation.x = lerpf(model.rotation.x, -clampf(velocity.y * 0.1, -0.3, 0.3), clampf(_delta * 4.0, 0.0, 1.0))
			# Modelin kendi ileri eksenini koru; yön düzeltmesi fizik döngüsünde yapılır.
			var model_yaw: float = float(AnimalModels.MODELS.get(animal_type, {}).get("yaw", 0.0))
			model.rotation.y = lerp_angle(model.rotation.y, model_yaw, clampf(_delta * 6.0, 0.0, 1.0))

func _animate_rabbit(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var rest := _rest_pose
	var move_amount := clampf(planar_speed / 2.2, 0.0, 1.0) * (1.0 - rest)
	var airborne := not is_on_floor() and rest < 0.5

	hop_phase += delta * (1.6 + move_amount * 5.0) * (1.0 - rest * 0.85)
	var hop := sin(hop_phase * 2.0)

	if body_pivot:
		# Dinlenirken gövde çimene yaklaşır ve yavaşça nefes alır.
		body_pivot.position.y = -0.03 - 0.035 * rest + hop * 0.022 * move_amount + sin(anim_time * 1.7) * 0.005 * rest
		var target_pitch := 0.0
		if airborne:
			target_pitch = -0.28 if velocity.y > 0.0 else 0.18
		else:
			target_pitch = -0.08 * move_amount * absf(hop) + 0.06 * rest
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, target_pitch, clampf(delta * 8.0, 0.0, 1.0))
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, hop * 0.05 * move_amount, clampf(delta * 8.0, 0.0, 1.0))

	# Kulaklar: ara sıra seğirme, havada/dinlenirken geriye yatma
	twitch_timer -= delta
	if twitch_timer <= 0.0:
		twitch_timer = rng.randf_range(1.6, 4.5)
		twitch_amount = rng.randf_range(0.0, 0.22) * (1.0 - rest)
	for i in ear_pivots.size():
		var ear := ear_pivots[i]
		var base_z: float = ear_base_z[i]
		var side := 1.0 if base_z >= 0.0 else -1.0
		ear.rotation.z = base_z + side * twitch_amount * sin(anim_time * 18.0)
		var target_x := (-0.55 if airborne else 0.0) - 0.32 * rest
		ear.rotation.x = lerpf(ear.rotation.x, target_x, clampf(delta * 6.0, 0.0, 1.0))

	# Bacaklar zıplama ritmiyle; dinlenirken gövdenin altına katlanır
	for i in leg_pivots.size():
		var leg := leg_pivots[i]
		var offset := 0.0 if i < 2 else PI
		var hop_rot := sin(hop_phase * 2.0 + offset) * 0.45 * move_amount
		leg.rotation.x = lerpf(hop_rot, 1.2, rest)

	if head_pivot:
		head_pivot.rotation.y = sin(anim_time * 0.8) * 0.14 * (1.0 - move_amount * 0.5)
		head_pivot.rotation.x = -0.05 * move_amount + hop * 0.03 + 0.08 * rest

	if tail_pivot:
		tail_pivot.rotation.y = sin(anim_time * (5.5 - 3.5 * rest)) * 0.25

func _animate_bird(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var move_amount := clampf(planar_speed / 4.0, 0.0, 1.0)

	flap_phase += delta * (5.0 + move_amount * 4.0)
	var flap := sin(flap_phase)
	var lift := 0.2 + flap * 0.75

	if body_pivot:
		body_pivot.position.y = sin(anim_time * 1.6) * 0.02
		body_pivot.rotation.z = flap * 0.05
		body_pivot.rotation.x = -0.05 * move_amount

	for i in wing_pivots.size():
		var wing := wing_pivots[i]
		var side := 1.0 if i == 0 else -1.0
		wing.rotation.z = lift * side
		wing.rotation.x = -0.1 - absf(flap) * 0.08

	if head_pivot:
		head_pivot.rotation.x = -0.08 + flap * 0.04
		head_pivot.rotation.y = sin(anim_time * 0.7) * 0.10

	if tail_pivot:
		tail_pivot.rotation.y = sin(anim_time * 3.0) * 0.15
		tail_pivot.rotation.x = 0.3 + sin(anim_time * 2.2) * 0.08

func _animate_land_animal(_delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var rest := _rest_pose
	var move_amount := clampf(planar_speed / 2.0, 0.0, 1.0) * (1.0 - rest)

	if body_pivot:
		body_pivot.rotation.x = sin(anim_time * 6.0) * 0.03 * move_amount + 0.02 * rest
		body_pivot.rotation.z = sin(anim_time * 8.0) * 0.02 * move_amount
		if is_guard_dog:
			body_pivot.position.y = (absf(sin(anim_time * 7.0)) * 0.03) if _player_near else _body_pivot_base_y
		else:
			# Çimende uzanırken gövde yere iner, nefes ritmiyle hafifçe kabarır.
			var drop := clampf(maxf(_body_pivot_base_y, 0.06) * 0.5, 0.02, 0.11)
			body_pivot.position.y = _body_pivot_base_y - drop * rest + sin(anim_time * 1.5) * 0.006 * rest

	if head_pivot:
		head_pivot.rotation.y = sin(anim_time * 2.0) * 0.1 * (1.0 - move_amount * 0.5)
		if is_guard_dog and _bark_anim_timer > 0.0:
			head_pivot.rotation.x = 0.38 # havlarken başı öne eğilir
		else:
			head_pivot.rotation.x = -0.03 * move_amount + 0.12 * rest

	if tail_pivot:
		var friendly_dog := animal_type == "dog" and (_player_near or _petting_timer > 0.0 or _companion_timer > 0.0)
		var friendly_cat := animal_type == "cat" and (_petting_timer > 0.0 or _companion_timer > 0.0)
		if (is_guard_dog or friendly_dog) and (_player_near or _petting_timer > 0.0 or _bark_anim_timer > 0.0):
			tail_pivot.rotation.y = sin(anim_time * (18.0 if _bark_anim_timer > 0.0 else 14.0)) * 0.65
		elif friendly_cat:
			# Kedi sevilirken kuyruğunu daha yavaş ve yukarıda sallar.
			tail_pivot.rotation.y = sin(anim_time * 6.0) * 0.28
			tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, 0.55, _delta * 5.0)
		else:
			tail_pivot.rotation.y = sin(anim_time * (4.0 - 2.5 * rest)) * 0.15 * (1.0 - 0.5 * rest)
			tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, 0.0, _delta * 4.0)

	for i in leg_pivots.size():
		var leg := leg_pivots[i]
		var offset := 0.0 if i < 2 else PI
		var walk_rot := sin(anim_time * 10.0 + offset) * 0.3 * move_amount
		# Uzanırken bacaklar gövdenin altına katlanır.
		leg.rotation.x = lerpf(walk_rot, 1.1, rest)

func hit_by_stone(vel: Vector3 = Vector3.ZERO) -> void:
	if is_meat:
		return
	# Taşla vurulunca da hayvan etkilenir
	var impact := vel.length()
	if impact < 3.0:
		return
	# Combat eski API'de isabet konumunu "last_hit_pos" meta'sıyla taşır;
	# yoksa kendi konumu kullanılır (eski çağrı yolları için güvenli varsayılan).
	var threat: Vector3 = get_meta("last_hit_pos", global_position)
	hit_by_projectile(threat, true)

func _drop_venom() -> void:
	var w := get_parent()
	if w == null:
		return
	var drop := RigidBody3D.new()
	drop.set_script(load("res://scripts/dropped_item.gd"))
	drop.call("setup", "venom_count", 1, LanguageManager.t("item.venom"), "res://assets/venom.svg", Color(0.45, 0.9, 0.25))
	w.add_child(drop)
	drop.global_position = global_position + Vector3(0.0, 0.35, 0.0)

func predator_attack(attacker_pos: Vector3) -> void:
	# Düşman avının saldırısı: önce kaçmaya çalışır, sonra isabet alır.
	if is_meat:
		return
	if is_guard_dog:
		return
	if _is_night_predator():
		return
	flee_from(attacker_pos)
	_flash_hit()
	hit_by_projectile(attacker_pos, false)

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO, count_kill: bool = true) -> void:
	if is_meat:
		return
	# Gece avcıları tek atışta ölmez: her isabet bir can götürür.
	if predator_hp > 0:
		predator_hp -= 1
		_flash_hit()
		if predator_hp > 0:
			return
	# Kedi, köpek ve koyun dost hayvan: ölmez, et vermez.
	if animal_type in ["cat", "dog", "sheep"]:
		# Çiftlik köpeği bizim: taş/ok ile ölmez, hasar almaz, kaçmaz.
		if is_guard_dog:
			return
		_flash_hit()
		flee_from(hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 0, -1))
		_alert_nearby(global_position, 6.0)
		return
	_alert_nearby(global_position)
	var w := get_parent()
	if count_kill and w and w.has_method("report_event") and animal_type == "rabbit":
		w.report_event("rabbit_kill")
	is_meat = true

	if animal_type == "snake" and rng.randf() < 0.5:
		_drop_venom()
		queue_free()
		return

	var meat := RigidBody3D.new()
	meat.set_script(load("res://scripts/meat.gd"))
	meat.mass = 0.5

	var meat_mat := StandardMaterial3D.new()
	meat_mat.albedo_color = Color(0.75, 0.18, 0.18)
	meat_mat.albedo_texture = load("res://assets/meat_texture.svg")
	meat_mat.roughness = 0.82
	var mmesh := SphereMesh.new()
	mmesh.radius = 0.22
	mmesh.height = 0.18
	mmesh.material = meat_mat
	var mi := MeshInstance3D.new()
	mi.mesh = mmesh
	meat.add_child(mi)

	var col := CollisionShape3D.new()
	var cshape := SphereShape3D.new()
	cshape.radius = 0.22
	col.shape = cshape
	meat.add_child(col)

	get_parent().add_child(meat)
	# Okla vurulunca et okla aynı yerde düşsün
	var spawn_pos := global_position + Vector3(0.0, 0.35, 0.0)
	if hit_pos != Vector3.ZERO:
		spawn_pos = hit_pos
	# Etin yere gömülüp "yer altına kaçması"nı önle: zemin üstüne güvenli yükseklik
	var gy := -9999.0
	if w and w.has_method("_get_height"):
		gy = float(w.call("_get_height", spawn_pos.x, spawn_pos.z))
	if gy > -9990.0:
		spawn_pos.y = maxf(spawn_pos.y, gy + 0.35)
	else:
		spawn_pos.y = maxf(spawn_pos.y, global_position.y + 0.35)
	meat.global_position = spawn_pos
	meat.add_to_group("pickup_meat")
	for child in get_children():
		if child is RigidBody3D and child.is_in_group("stuck_arrow"):
			child.call_deferred("drop_from_body", w)
	queue_free()

func interact_hint() -> String:
	if _is_petable():
		return "Sev" if LanguageManager.lang == "tr" else "Pet"
	if is_guard_dog and not is_meat:
		return LanguageManager.t("hint.dog_stay" if follow_mode else "hint.dog_follow")
	if not is_meat:
		return ""
	return LanguageManager.t("hint.meat")

## Sokaktaki kedi/köpek: yakında bir insan varsa durup sevilmeyi bekler.
func _is_petable() -> bool:
	return sidewalk_route.size() > 0 and (animal_type == "cat" or animal_type == "dog") \
		and not is_meat and not is_guard_dog and not _is_night_predator()

func receive_petting(duration: float) -> void:
	if not _is_petable():
		return
	_petting_timer = maxf(_petting_timer, duration)
	# Sevildiğinde kedi miyavlar, köpek kısa ve neşeli bir hav çıkarır.
	if animal_type == "dog":
		_bark("playful")
	elif animal_type == "cat" and _voice_audio != null and not _voice_audio.playing:
		_voice_audio.pitch_scale = rng.randf_range(1.0, 1.12)
		_voice_audio.play()
		_voice_timer = rng.randf_range(8.0, 14.0)

## Seven yaya bu hayvanın yanına gelir; hayvan süre boyunca ona eşlik eder.
func set_companion(human: Node3D, duration: float) -> void:
	if not _is_petable():
		return
	_companion = human
	_companion_timer = duration

func _nearby_human_for_petting() -> bool:
	var p := _player_node()
	if p and global_position.distance_to(p.global_position) < PETTING_PLAYER_DIST:
		return true
	for ped in get_tree().get_nodes_in_group("city_pedestrians"):
		if ped is Node3D and ped.visible and global_position.distance_to(ped.global_position) < PETTING_HUMAN_DIST:
			return true
	return false

func interact() -> void:
	if not is_guard_dog or is_meat:
		return
	follow_mode = not follow_mode
	_called_by_player = false
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(LanguageManager.t("notice.dog_follow_on" if follow_mode else "notice.dog_follow_off"))

## R tuşu: köpek devriyeden/kovalamadan çıkıp oyuncuya döner ve çiftlik
## sınırına bağlı kalmadan takip eder. Uzaktaysa ışınlanmaz; koşarak gelir.
func call_to_player() -> void:
	if not is_guard_dog or is_meat:
		return
	follow_mode = true
	_called_by_player = true
	_threat_target = null
	_chase_target = null
	flee_timer = 0.0
	_resting = false
	_player_check_timer = 0.0
	change_timer = 0.0
	_bark("playful")
	var world := get_parent()
	if world and world.has_method("_show_notice"):
		world._show_notice(LanguageManager.t("notice.dog_called"))

func interact_with_player(player: CharacterBody3D) -> void:
	if _is_petable():
		receive_petting(4.0)
		return
	if not is_meat:
		# Canli koruyucu kopek: E ile takip/devriye degistirir
		if is_guard_dog:
			interact()
		return
	if player.has_method("collect_meat") and not player.collect_meat(1):
		return
	queue_free()

## Köpekler yakınlardaki saplanmış okları toplayıp oyuncuya getirir.
func _collect_nearby_arrows() -> void:
	var w := get_parent()
	if w == null:
		return
	var p := w.get_node_or_null("Player")
	if p == null or not p.has_method("_has_bag_room"):
		return
	if global_position.distance_to(p.global_position) > 12.0:
		return
	for a in GroupCache.nodes_in_group(get_tree(), "stuck_arrow", 0.2):
		if not is_instance_valid(a) or not (a is Node3D):
			continue
		var arrow := a as Node3D
		if global_position.distance_to(arrow.global_position) > 3.0:
			continue
		var is_bolt: bool = arrow.has_meta("is_bolt")
		var item_key := "bolt_count" if is_bolt else "arrow_count"
		if not p._has_bag_room(item_key, 1):
			continue
		var collected := false
		if is_bolt:
			collected = bool(p.collect_bolt_reward(1))
		else:
			collected = bool(p.collect_arrow_reward(1))
		if not collected:
			continue
		arrow.queue_free()
		if is_guard_dog and w.has_method("_show_notice"):
			w._show_notice(LanguageManager.t("notice.dog_collected_arrow"))
		# Ok topladığında sevinçli hav
		if is_guard_dog:
			_bark("playful")
		# Aynı anda tek ok topla; bir sonraki kontrol 0.5 sn sonra.
		return

## Verilen modelin agacindaki tum mesh'lerin kapsayici kutusunu, modelin
## kendi olcegiyle beraber, kok dugum uzayinda dondurur.
static func _model_aabb(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var a := m.mesh.get_aabb()
		var xf := _model_global_xform(m, model)
		var corners := [
			a.position, a.position + Vector3(a.size.x, 0, 0),
			a.position + Vector3(0, a.size.y, 0), a.position + Vector3(0, 0, a.size.z),
			a.position + Vector3(a.size.x, a.size.y, 0), a.position + Vector3(a.size.x, 0, a.size.z),
			a.position + Vector3(0, a.size.y, a.size.z), a.end,
		]
		for c in corners:
			var p: Vector3 = xf * c
			if first:
				out = AABB(p, Vector3.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out

## dugumden stop_at'e (haric) dogru dogru modelsel donusumu carpim olarak dondurur.
static func _model_global_xform(node: Node3D, stop_at: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != stop_at and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
