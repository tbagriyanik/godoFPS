@tool
extends Node3D
class_name WorldGen

const UIIcons := preload("res://scripts/ui_icons.gd")
const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const WorldBuilderScript := preload("res://scripts/world/world_builder.gd")
const QuestSystemScript := preload("res://scripts/world/quest_system.gd")
const StoryManager := preload("res://scripts/story_manager.gd")
const ExplorationManagerScript := preload("res://scripts/exploration_manager.gd")
const ArenaManagerScript := preload("res://scripts/world/arena_manager.gd")
const DayNightCycleScript := preload("res://scripts/world/day_night_cycle.gd")
const SkySystemScript := preload("res://scripts/world/sky_system.gd")
const NpcManagerScript := preload("res://scripts/world/npc_manager.gd")
const MinimapScript := preload("res://scripts/minimap.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const BaseBuildingScript := preload("res://scripts/base_building.gd")

const MUSHROOM_CURE_PRICE := 5

class CompassDial:
	extends Control
	var heading_deg: float = 0.0
	var north_letter: String = "K"
	func _init() -> void:
		custom_minimum_size = Vector2(200, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var center := Vector2(w * 0.5, h * 0.58)
		var r := minf(w, h) * 0.42
		draw_circle(center, r, Color(0.09, 0.12, 0.18, 0.9))
		draw_arc(center, r, 0.0, TAU, 48, Color(0.75, 0.85, 1.0, 0.6), 1.5)
		var font := get_theme_default_font()
		var a := deg_to_rad(0.0 - heading_deg)
		var p := center + Vector2(sin(a), -cos(a)) * (r * 0.66)
		draw_string(font, p + Vector2(-4.0, 5.0), north_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.85, 0.3))
		var tip := center + Vector2(0.0, -r * 0.58)
		var left := center + Vector2(-5.0, r * 0.12)
		var right := center + Vector2(5.0, r * 0.12)
		draw_colored_polygon([Vector2(left.x, left.y + 2.0), tip + Vector2(1.5, 2.0), Vector2(right.x, right.y + 2.0)], Color(0, 0, 0, 0.35))
		draw_colored_polygon([left, tip, right], Color(1.0, 0.25, 0.3))
		draw_circle(center, 3.0, Color(1.0, 1.0, 1.0, 0.95))

@export var terrain_size: float = 140.0
@export var subdivisions: int = 48
@export var hill_height: float = 0.6

var noise := FastNoiseLite.new()
var total_fires: int = 0
var remaining_fires: int = 0
var fire_label: Label
var mission_label: Label
var managed_fires: Array[Node] = []
var world_seed: int = 42
var fire_rng := RandomNumberGenerator.new()
var day_count: int = 1
var time_of_day: float = 0.3
var day_duration: float = 28800.0
# Üst üste uyuma sınırı: bir gün içinde en fazla 3 kez. Takvim günü
# değişince (doğal geçiş veya uykuyla gün atlama) sıfırlanır.
const MAX_CONSECUTIVE_SLEEPS := 3
var _sleep_streak: int = 0
var day_label: RichTextLabel
var clock_label: RichTextLabel
var compass_label: Label
var compass_dial: CompassDial
var drone_arrow: Label
var portal_arrow: Label
var quest_label: Label
var quest_done_label: Label
var score_label: Label
var notice_box: VBoxContainer
@warning_ignore("unused_private_class_variable")
var _quest_done_tween: Tween = null
const TUTORIAL_KEYS := ["tutorial.move", "tutorial.shoot", "tutorial.bag"]
@warning_ignore("unused_private_class_variable")
var _tut_idx: int = -1
# Hikâye hattı: giriş sinematiği (bir kez), lore notları, Şirin Dayı diyaloğu.
const INTRO_KEYS := ["story.intro1", "story.intro2", "story.intro3"]
@warning_ignore("unused_private_class_variable")
var _story_idx: int = -1
var story_intro_done := false
var lore_notes := {}
@warning_ignore("unused_private_class_variable")
var _sirin_chat_idx := 0

var score: int = 0
var player_level: int = 1
var claimed_level_rewards: Array = []
var current_quest: Dictionary = {}
var quest_progress: int = 0
var last_quest_idx: int = -1
var spider_quest_day: int = -1
var spider_quest_done_day: int = -1
var rabbit_quest_day: int = -1
var rabbit_quest_done_day: int = -1
var quest_rng := RandomNumberGenerator.new()
# Başarım ve milestone bildirimleri
@warning_ignore("unused_private_class_variable")
var _achievements := {}
const ACHIEVEMENT_KINDS := ["fire", "meat", "wood", "fruit", "cooked", "sheep_feed", "water", "milk", "harvest", "rabbit_kill"]
const DAY_MILESTONES := [7, 30, 100]
const SCORE_MILESTONES := [500, 1000, 2500, 5000]
@warning_ignore("unused_private_class_variable")
var _score_milestone_idx := 0
const QUEST_POOL := [
	{"id": "fire", "name_key": "quest.fire", "event": "fire", "target": 3, "reward": 60},
	{"id": "meat", "name_key": "quest.meat", "event": "meat", "target": 4, "reward": 40},
	{"id": "wood", "name_key": "quest.wood", "event": "wood", "target": 5, "reward": 35},
	{"id": "fruit", "name_key": "quest.fruit", "event": "fruit", "target": 5, "reward": 35},
	{"id": "cooked", "name_key": "quest.cooked", "event": "cooked", "target": 2, "reward": 50},
	{"id": "sheep_feed", "name_key": "quest.sheep_feed", "event": "sheep_feed", "target": 2, "reward": 45},
	{"id": "water", "name_key": "quest.water", "event": "water", "target": 2, "reward": 35},
	{"id": "milk", "name_key": "quest.milk", "event": "milk", "target": 2, "reward": 40},
	{"id": "rabbits", "name_key": "quest.rabbits", "event": "rabbit_kill", "target": 4, "reward": 100},
]
# Seren'in isteği: boss sonrası zincir görev (3 aşama, "next" ile bağlanır)
const CHAIN_QUESTS := {
	"seren_fruit": {"id": "seren_fruit", "name_key": "quest.seren_fruit", "event": "fruit", "target": 3, "reward": 60, "next": "seren_cook"},
	"seren_cook": {"id": "seren_cook", "name_key": "quest.seren_cook", "event": "cooked", "target": 2, "reward": 80, "next": "seren_wood"},
	"seren_wood": {"id": "seren_wood", "name_key": "quest.seren_wood", "event": "wood", "target": 5, "reward": 100, "next": ""},
	# Demirci Boran'ın sipariş zinciri: diyalogdan kabul edilir (boran.dialogue)
	"boran_meat": {"id": "boran_meat", "name_key": "quest.boran_meat", "event": "meat", "target": 3, "reward": 70, "next": "boran_fruit"},
	"boran_fruit": {"id": "boran_fruit", "name_key": "quest.boran_fruit", "event": "fruit", "target": 4, "reward": 90, "next": "boran_cooked"},
	"boran_cooked": {"id": "boran_cooked", "name_key": "quest.boran_cooked", "event": "cooked", "target": 2, "reward": 130, "next": ""},
}
var seren_chain_done := false
# Boran zincir görevi durumu (boran.dialogue'daki dallar için)
var boran_quest_given := false
var boran_stage := 0
var boran_chain_done := false
# Gül Ana'ya yapılan altın bağışları ve derin sohbet sayısı (diyalog dalları için)
var gul_favor := 0
@warning_ignore("unused_private_class_variable")
var _lore_cache_spawned := false
# Tamamlanan görevler kaydı: {"name_key": str, "day": int}
var completed_quests: Array[Dictionary] = []
# Gün sonunda tamamlanamayan günlük görevlerin kaydı: {"name_key","day"}
var failed_quests: Array[Dictionary] = []
var moon: DirectionalLight3D
var birds_audio: AudioStreamPlayer
var cricket_audio: AudioStreamPlayer = null
var music_player: AudioStreamPlayer = null
var _music_mode: String = "day" # "day" | "night" | "boss"
var _music_crossfade_t: float = 0.0
var fireflies: MultiMeshInstance3D = null
var bird_chirp_audio: AudioStreamPlayer3D = null
var clouds: Array[Node3D] = []
var stars: Array[MeshInstance3D] = []
var terrain3d: Node3D = null
@warning_ignore("unused_private_class_variable")
var _reward_lights: Array[OmniLight3D] = []
var _gated_lights: Array = [] # [{"light": OmniLight3D, "range_sq": float}]
var _light_update_t: float = 0.0
var _animal_pos_timer: float = 0.0
var _prey_respawn_timer: float = 5.0
var _animal_positions: Array[Vector3] = []
var _cached_player: Node = null
const REWARD_LIGHT_RANGE := 14.0

## Işığı yalnızca oyuncu `radius` metre yakınındayken görünür kılar.
func register_gated_light(light: OmniLight3D, radius: float) -> void:
	if light == null:
		return
	_gated_lights.append({"light": light, "range_sq": radius * radius})
var tree_positions: Array[Vector3] = []
var tree_nodes: Array = []
# tree_positions ile aynı sırada: her ağaç için [çoklu_mesh_adı, örnek_index] çiftleri
var tree_visuals: Array = []
@warning_ignore("unused_private_class_variable")
var _env: Environment = null
@warning_ignore("unused_private_class_variable")
var _drone: Node3D = null
@warning_ignore("unused_private_class_variable")
var _compass_timer: float = 0.0
var rain_particles: GPUParticles3D = null
var rain_splash_particles: GPUParticles3D = null
var rain_audio: AudioStreamPlayer = null
var dust_particles: GPUParticles3D = null
var rain_enabled: bool = false
var rain_timer: float = 0.0
var rain_chance: float = 0.0
var bird_chirp_timer: float = 12.0
var _was_night: bool = false
## Gece yaratığı doğuş denetimi (saniye) ve üst sınır.
var _night_spawn_t: float = 0.0
const NIGHT_CREATURE_MAX := 3
const NIGHT_SPAWN_MIN := 14.0
const NIGHT_SPAWN_MAX := 24.0
var cave_npc: Node3D = null
var cave_npc_area: Area3D = null
var cave_npc_day_pos := Vector3.ZERO
var cave_npc_home_pos := Vector3.ZERO
var spider_kills := 0
var spider_quest_given := false
var spider_quest_done := false
var spider_count := 0
var rabbit_kills := 0
var rabbit_quest_given := false
var rabbit_quest_done := false
var rabbit_count := 0
var boss_unlocked := false
var boss_defeated := false
var cave_passage_area: Area3D = null
var cave_gate_light: OmniLight3D = null
var cave_front_pos := Vector3.ZERO
var boss_bear: CharacterBody3D = null
var return_portal_visual: Node3D = null
var return_portal_pos := Vector3.ZERO
var gul_npc: Node3D = null
@warning_ignore("unused_private_class_variable")
var _gul_chat_idx := 0
var gul_quest_given := false
var gul_story_seen := false
var eagle_unlocked := false
var eagle_defeated := false
var story_stage: int = 0
var ending_choice: String = ""
var secret_ending_unlocked: bool = false
var discovery_claims: Dictionary = {}
var exploration_keys: int = 0
var exploration_manager: ExplorationManager = null
var gul_front_pos := Vector3.ZERO
var eagle_boss: CharacterBody3D = null
var eagle_return_portal_visual: Node3D = null
var eagle_return_portal_pos := Vector3.ZERO
var gul_pos := Vector3.ZERO
var farm_center := Vector3.ZERO
var farm_size := Vector2.ZERO
var crop_field_centers: Array[Vector3] = []
var gul_gate_light: OmniLight3D = null
var gul_portal: Node3D = null
var gul_portal_area: Area3D = null
var girl_npc: CharacterBody3D = null
var boran_npc: Node3D = null
var house_level := 0
const HOUSE_UPGRADE_PRICES := [150, 350, 700]
const ARENA_POS := Vector3(800.0, -200.0, 800.0)
const EAGLE_ARENA_POS := Vector3(-800.0, -200.0, -800.0)

func is_position_in_arena(pos: Vector3) -> bool:
	for ap in [ARENA_POS, EAGLE_ARENA_POS]:
		var flat := Vector2(pos.x - ap.x, pos.z - ap.z)
		if flat.length() < 60.0:
			return true
	return false

## Harita dışına düşen oyuncunun dönebileceği güvenli noktalar.
func rescue_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var add := func(x: float, z: float) -> void:
		pts.append(Vector3(x, _get_height(x, z) + 1.0, z))
	add.call(0.0, 0.0)       # başlangıç noktası
	add.call(0.0, -9.0)      # ev önü / şarj pedi
	add.call(38.0, -42.0)    # şehir bölgesi
	if farm_center != Vector3.ZERO:
		add.call(farm_center.x, farm_center.z)
	if gul_front_pos != Vector3.ZERO:
		add.call(gul_front_pos.x, gul_front_pos.z)
	if cave_front_pos != Vector3.ZERO:
		add.call(cave_front_pos.x, cave_front_pos.z)
	add.call(0.0, 55.0)      # maden girişi önü
	# Boss arenaları kendi giriş noktalarını içerir
	pts.append(ARENA_POS + Vector3(0.0, 1.2, 8.0))
	pts.append(EAGLE_ARENA_POS + Vector3(0.0, 1.2, 10.0))
	if return_portal_pos != Vector3.ZERO:
		pts.append(return_portal_pos + Vector3(0.0, 1.0, 0.0))
	if eagle_return_portal_pos != Vector3.ZERO:
		pts.append(eagle_return_portal_pos + Vector3(0.0, 1.0, 0.0))
	# Kayıtlı checkpoint de bir kurtarma noktasıdır
	var menu := get_node_or_null("Menu")
	if menu and menu.has_method("checkpoint_position"):
		var cp: Variant = menu.checkpoint_position()
		if cp is Vector3:
			pts.append(Vector3(cp.x, _get_height(cp.x, cp.z) + 1.0, cp.z))
	return pts

## Düşme konumuna yatay olarak en yakın kurtarma noktasını döndürür.
func nearest_rescue_point(from_pos: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for p in rescue_points():
		var d := Vector2(p.x - from_pos.x, p.z - from_pos.z).length_squared()
		if d < best_d:
			best_d = d
			best = p
	return best

func _update_boss_zone_ui(in_arena: bool) -> void:
	return arena_manager.update_boss_zone_ui(in_arena)

func refresh_hud_visibility() -> void:
	return arena_manager.refresh_hud_visibility()

func _cam_in_boss_zone(cam: Camera3D) -> bool:
	return arena_manager.cam_in_boss_zone(cam)
@onready var sun: DirectionalLight3D = get_node_or_null("DirectionalLight3D")
@onready var world_env: WorldEnvironment = get_node_or_null("WorldEnvironment")

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _quest_name(q: Dictionary) -> String:
	return _tr(str(q.get("name_key", q.get("name", ""))))

func _compass_letter(hd: float) -> String:
	var letters := [_tr("compass.n"), _tr("compass.e"), _tr("compass.s"), _tr("compass.w")]
	return letters[int(fposmod(hd, 360.0) / 90.0) % 4]

func _refresh_ui_texts() -> void:
	if Engine.is_editor_hint():
		return
	if fire_label:
		fire_label.text = _tr("hud.fire") % [remaining_fires, total_fires]
	if day_label:
		UIIcons.set_rich_text(day_label, _tr("hud.day") % day_count, 13)
	if clock_label:
		var total_mins := int(time_of_day * 24.0 * 60.0)
		UIIcons.set_rich_text(clock_label, _tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60], 18)
	if drone_arrow:
		var drone := get_node_or_null("Drone") as Node3D
		var cam := get_viewport().get_camera_3d()
		if drone and cam and not drone.is_controlled:
			var dist := int(round(cam.global_position.distance_to(drone.global_position)))
			drone_arrow.text = _tr("hud.drone") % dist
	if mission_label:
		if remaining_fires == 0 and total_fires > 0:
			mission_label.text = _tr("hud.mission_done")
		else:
			mission_label.text = _tr("hud.mission")
	if quest_label and not current_quest.is_empty():
		quest_label.text = _tr("hud.quest") % [_quest_name(current_quest), quest_progress, current_quest.target, current_quest.reward]
	if score_label:
		score_label.text = _tr("hud.score") % score
	if compass_label:
		compass_label.visible = false
		compass_label.text = ""
	if compass_dial:
		compass_dial.north_letter = _tr("compass.n")
		compass_dial.queue_redraw()
	if girl_npc:
		for c in girl_npc.get_children():
			if c is Label3D:
				c.text = _tr("girl.name")

var world_builder: WorldBuilder
var quest_system: QuestSystem
var arena_manager: ArenaManager
var day_night: DayNightCycle
var sky_system: SkySystem
var npc_manager: NpcManager
var base_building: BaseBuilding = null

func _ready() -> void:
	StoryManager.ensure_state(self)
	exploration_manager = ExplorationManagerScript.new(self)
	world_builder = WorldBuilderScript.new(self)
	quest_system = QuestSystemScript.new(self)
	arena_manager = ArenaManagerScript.new(self)
	day_night = DayNightCycleScript.new(self)
	sky_system = SkySystemScript.new()
	npc_manager = NpcManagerScript.new(self)
	if Engine.is_editor_hint():
		# Editörde yalnızca arazi/ su önizlemesi kurulur; oyun sistemleri
		# (UI, NPC, tutorial, oyuncu etkileşimi) editörde çalışmaz.
		if get_node_or_null("Terrain") != null:
			return
		noise.seed = world_seed
		noise.frequency = 0.025
		_build_terrain()
		terrain3d = get_node_or_null("Terrain") as Node3D
		_build_water()
		return
	noise.seed = world_seed
	noise.frequency = 0.025
	_set_load_progress(0.04)
	_build_terrain()
	terrain3d = get_node_or_null("Terrain") as Node3D
	_build_water()
	_build_bridge()
	_build_waterfall()
	_set_load_progress(0.18)
	await get_tree().process_frame
	_spawn_trees(64)
	_spawn_rocks(20)
	_spawn_water_stones(34)
	# Çiftlik ve ekim tarlaları ot/çiçek yerleşiminden önce kurulmalı (ot tarlaya girmesin)
	_build_farm()
	_set_load_progress(0.3)
	await get_tree().process_frame
	# Çim MultiMesh chunk'lara bölündüğü için yoğunluğu artırırken uzak
	# örnekleri visibility range ile eliyoruz; yakın zemin daha dolu görünür.
	_spawn_grass(9000)
	_spawn_flowers(240)
	_spawn_seaweed(120)
	_spawn_bushes(150)
	_spawn_pines(30)
	_spawn_ferns(110)
	_set_load_progress(0.42)
	await get_tree().process_frame
	_spawn_reeds(220)
	_spawn_lily_pads(70)
	_spawn_duckweed(220)
	_spawn_wetland_flowers(70)
	_spawn_mushrooms(70)
	_spawn_logs(18)
	_spawn_fireflies(80)
	_spawn_animals()
	exploration_manager.spawn_discoveries()
	_set_load_progress(0.56)
	await get_tree().process_frame
	_spawn_bugs(10)
	_spawn_clouds(10)
	_spawn_stars(30)
	_set_load_progress(0.64)
	await get_tree().process_frame
	_build_charging_pod()
	_ensure_second_floor_colliders()
	_build_kitchen_ladder()
	_build_cave_npc()
	_build_boss_arena()
	_build_gul_hut()
	_spawn_girl()
	_spawn_girl_ui()
	_spawn_apple_pickups()
	_spawn_lore_notes()
	_build_south_mine_entrance()
	await get_tree().process_frame
	_build_eagle_arena()
	await get_tree().process_frame
	_setup_fires()
	_setup_targets()
	_set_load_progress(0.76)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.70, 0.88)
	moon.light_energy = 0.0
	# Tek gölge kaynağı güneş: ay gölge üretmez, çift gölge olmaz.
	moon.shadow_enabled = false
	add_child(moon)
	birds_audio = _setup_loop_player("birds", SFX.make_birds_loop, SFX.BUS_AMBIENT, -16.0)
	music_player = _setup_loop_player("music_day", SFX.make_music_day_loop, SFX.BUS_MUSIC, -16.0)
	_build_cooking_pot()
	_build_basketball()
	_build_house_furniture()
	_set_load_progress(0.86)
	await get_tree().process_frame
	_spawn_inventory()
	_spawn_storage()
	_spawn_trade_ui()
	_spawn_npc_dialog()
	_spawn_merchant()
	_spawn_boran()
	_spawn_map_ui()
	_spawn_minimap()
	base_building = BaseBuildingScript.new(self, get_node_or_null("Player"))
	set_meta("BaseBuilding", base_building)
	var build_ui: CanvasLayer = load("res://scripts/base/build_ui.gd").new()
	build_ui.name = "BuildUI"
	build_ui.set_building(base_building)
	add_child(build_ui)
	set_meta("BuildUI", build_ui)
	var craft_ui: CanvasLayer = load("res://scripts/base/crafting_ui.gd").new()
	craft_ui.name = "CraftingUI"
	add_child(craft_ui)
	await get_tree().process_frame
	quest_rng.randomize()
	var session := get_node_or_null("/root/GameSession")
	var returning_from_city: bool = session != null and session.get("has_world_state") == true
	if not returning_from_city:
		_start_quest()
	await get_tree().process_frame
	_setup_environment()
	GameSettings.ensure_loaded()
	GQ.apply(GameSettings.quality, self)
	sky_system.setup(_env, sun, moon)
	_setup_rain()
	_setup_dust()
	_setup_bird_audio()
	_apply_wall_textures()
	_set_load_progress(0.94)
	await get_tree().process_frame
	if returning_from_city and session.has_method("restore_world"):
		session.restore_world(self)
	if returning_from_city and session.has_method("restore_player"):
		session.restore_player(get_node_or_null("Player"))
	# Şehirde geçen gün dönüşleri: şehir günü zaten artırdı; _on_new_day yalnızca
	# görev/gün mantığını tetikler. Kayıt anahtarı tek seferlik okunur.
	if returning_from_city:
		var city_wraps := int(session.world_state.get("city_day_wraps", 0))
		session.world_state.erase("city_day_wraps")
		for i in city_wraps:
			_on_new_day()
		if day_label:
			UIIcons.set_rich_text(day_label, _tr("hud.day") % day_count, 13)
		# Sandıklar ve ev yapıları bu noktada hazır; durumu diske yazıp oturumu temizle.
		var menu_node := get_node_or_null("Menu")
		if menu_node and menu_node.has_method("_save_all"):
			menu_node._save_all()
		session.clear_state()
	# Yağmur durumu kayıttan geldiyse üreteçler de buna uyar.
	day_night.sync_rain_emitters()
	# Tarlalar/üs/sandık/kapı/lamba/dron gibi düğüm bağımlı kayıtları,
	# dünya kurulumu bittikten sonra uygula (ilk açılışta düğümler geç oluşur).
	var menu := get_node_or_null("Menu")
	if not returning_from_city and menu and menu.has_method("apply_saved_world_state"):
		menu.apply_saved_world_state()
	elif menu and menu.has_method("apply_saved_farm_plots"):
		# Şehir/maden dönüşünde session restore çalıştı; tarlaları yine de tazele.
		menu.apply_saved_farm_plots()
	_was_night = sin((time_of_day - 0.25) * TAU) < -0.02
	_apply_day_night_activity(_was_night)
	_refresh_ui_texts()
	_start_tutorial()
	var gs_end := get_node_or_null("/root/GameSession")
	if gs_end:
		gs_end.set("world_load_progress", 1.0)
		gs_end.set("world_ready", true)
		if gs_end.has_method("hide_loading"):
			gs_end.call_deferred("hide_loading")
		if gs_end.has_method("preload_game_scenes"):
			gs_end.call_deferred("preload_game_scenes")

## Loading ekranındaki çubuğu gerçek kurulum adımlarıyla besler.
func _set_load_progress(v: float) -> void:
	var gs := get_node_or_null("/root/GameSession")
	if gs != null:
		gs.set("world_load_progress", clampf(v, 0.0, 1.0))

var _pending_loops: Array[Dictionary] = []

## Ambiyans/müzik loop player'ı kurar. Stream GameSession'daki async warm
## ile üretiliyorsa hazır olana dek _pending_loops'ta bekletir; _process
## her frame kontrol edip stream'i atar. Warm hiç başlamadıysa ~10 sn sonra
## senkron üretime düşer (sessizlik olmaz).
func _setup_loop_player(key: String, builder: Callable, bus: StringName, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = volume_db
	var s := SFX.warmed_stream(key)
	if s != null:
		p.stream = s
		p.autoplay = true
	else:
		_pending_loops.append({"player": p, "key": key, "builder": builder, "wait": 0})
	add_child(p)
	return p

func _player_node() -> Node:
	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_node_or_null("Player")
	return _cached_player

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if exploration_manager:
		exploration_manager.tick(delta)
	if not _pending_loops.is_empty():
		for i in range(_pending_loops.size() - 1, -1, -1):
			var e: Dictionary = _pending_loops[i]
			e["wait"] = int(e["wait"]) + 1
			var s: AudioStream = SFX.warmed_stream(str(e["key"]))
			if s == null and int(e["wait"]) > 600:
				s = e["builder"].call()
			if s != null:
				var p: AudioStreamPlayer = e["player"]
				p.stream = s
				p.play()
				_pending_loops.remove_at(i)
	if return_portal_visual:
		return_portal_visual.rotate_y(delta * 1.4)
	time_of_day += delta / day_duration
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day_count += 1
		# Takvim günü değişti: uyuma sayacını sıfırla.
		_sleep_streak = 0
		if day_label:
			UIIcons.set_rich_text(day_label, _tr("hud.day") % day_count, 13)
		_on_new_day()
		if day_count in DAY_MILESTONES:
			_show_notice(_tr("notice.day_milestone") % day_count)
	var spoil_p := _player_node()
	if spoil_p and spoil_p.has_method("tick_meat_spoil"):
		spoil_p.tick_meat_spoil((float(day_count) - 1.0) * 24.0 + time_of_day * 24.0)
	# Arena ödül ışıkları: yalnızca oyuncu yakındayken aktif (Forward+ ışık maliyeti)
	_light_update_t -= delta
	if _light_update_t <= 0.0:
		_light_update_t = 0.25
		_update_reward_lights(spoil_p)
	var sun_height := sin((time_of_day - 0.25) * TAU)
	var night_now := sun_height < -0.02
	if night_now != _was_night:
		_was_night = night_now
		_apply_day_night_activity(night_now)
	# Üs kurma modu işleme (fareyle yerleştirme, ghost)
	if base_building and base_building.build_mode:
		var cam := get_viewport().get_camera_3d()
		if cam:
			base_building._process_build(delta, cam)
	# Gece saldırısı sistemi
	if base_building:
		base_building._tick_night_attack(delta, night_now)
		base_building.check_safe_zone_warning()
	# Dinamik müzik modu: gündüz/gece/boss
	var cam: Camera3D = get_viewport().get_camera_3d()
	var in_boss := cam != null and arena_manager.cam_in_boss_zone(cam)
	var new_mode: String = "boss" if in_boss else ("night" if night_now else "day")
	if new_mode != _music_mode:
		_music_mode = new_mode
		_music_crossfade_t = 0.0
		call_deferred("_switch_music_mode")
	if cave_npc:
		var npc_target := cave_npc_home_pos if night_now else cave_npc_day_pos
		if cave_npc.has_method("step_toward"):
			# Sabit yürüme hızı: hızlı lerp/ışınlanma yerine görünür yürüyüş.
			cave_npc.call("step_toward", npc_target, delta)
		else:
			cave_npc.position = cave_npc.position.lerp(npc_target, clampf(delta * 2.5, 0.0, 1.0))
		var at_home := cave_npc.position.distance_to(cave_npc_home_pos) < 0.12
		cave_npc.visible = not (night_now and at_home)
	# Gün/gece görselleri (güneş/ay, ortam, bulut, yıldız, saat, kuş sesleri)
	day_night.tick(delta)
	sky_system.tick(time_of_day)
	var in_drone: bool = spoil_p != null and "in_drone" in spoil_p and bool(spoil_p.in_drone)
	if cam:
		day_night.update_weather_fx(delta, cam)
	quest_system.update_direction_hud(delta, cam, in_drone)

	_update_music(delta)

	# Boss arenalarında sade UI: can/eşya/görev göstergeleri gizlenir,
	# sadece crosshair, etkileşim, uyarı ve bildirimler kalır
	if cam:
		arena_manager.update_boss_zone_ui(arena_manager.cam_in_boss_zone(cam))

	# Su dalgalanmaları: oyuncu ve hayvanlar suya girdiğinde.
	# Hayvan konumları her karede yeniden toplanmaz; dalgalar zaten
	# 0.45 sn'lik aralıklarla üretildiği için 0.2 sn'lik önbellek yeterli.
	_animal_pos_timer -= delta
	if _animal_pos_timer <= 0.0:
		_animal_pos_timer = 0.2
		_animal_positions.clear()
		for node in GroupCache.nodes_in_group(get_tree(), "animals", 0.2):
			if node is Node3D:
				_animal_positions.append((node as Node3D).global_position)
	var p := _player_node()
	var player_pos: Vector3 = Vector3(0, 10, 0)
	if p is Node3D:
		player_pos = (p as Node3D).global_position
	world_builder._update_water_ripples(delta, player_pos, _animal_positions)

	# En alt av türlerinden biri tamamen tükenirse (0 adet kalırsa) rastgele yeniden doğur.
	_prey_respawn_timer -= delta
	if _prey_respawn_timer <= 0.0:
		_prey_respawn_timer = 5.0
		world_builder._ensure_prey_population()

func _spawn_inventory() -> void:
	var inv: CanvasLayer = load("res://scripts/inventory.gd").new()
	inv.name = "InventoryUI"
	add_child(inv)

func _spawn_storage() -> void:
	var ui: CanvasLayer = load("res://scripts/storage.gd").new()
	ui.name = "StorageUI"
	add_child(ui)

func _spawn_trade_ui() -> void:
	var ui: CanvasLayer = load("res://scripts/trade_ui.gd").new()
	ui.name = "TradeUI"
	add_child(ui)

func _spawn_map_ui() -> void:
	var ui: CanvasLayer = load("res://scripts/map_overlay.gd").new()
	ui.name = "MapUI"
	add_child(ui)

func can_sleep() -> bool:
	return _sleep_streak < MAX_CONSECUTIVE_SLEEPS

func _spawn_minimap() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MinimapLayer"
	layer.layer = 50  # HUD'ın üstünde ama menülerden altında
	add_child(layer)
	var mm: Control = MinimapScript.new()
	mm.name = "Minimap"
	layer.add_child(mm)

func sleep_night() -> void:
	if not can_sleep():
		_show_notice(_tr("notice.sleep_limit"))
		return
	_sleep_streak += 1
	var sleep_hours := randf_range(4.0, 8.0)
	time_of_day += sleep_hours / 24.0
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day_count += 1
		_on_new_day()
		# Takvim günü değişti: uyuma sayacını sıfırla.
		_sleep_streak = 0
	# Uyku sırasında geçen süre kadar tarlaları büyüt
	var grow_seconds := (sleep_hours / 24.0) * day_duration
	for n in get_tree().get_nodes_in_group("farm_plots"):
		if n != null and is_instance_valid(n) and n.has_method("advance_growth"):
			n.advance_growth(grow_seconds)
	if day_label:
		UIIcons.set_rich_text(day_label, _tr("hud.day") % day_count, 13)
	if clock_label:
		var total_mins := int(time_of_day * 24.0 * 60.0)
		UIIcons.set_rich_text(clock_label, _tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60], 18)
	_show_notice(_tr("notice.sleep") % day_count)

@warning_ignore("unused_private_class_variable")
var _fade_rect: ColorRect = null
@warning_ignore("unused_private_class_variable")
var _fade_busy := false

func _travel_to_city() -> void:
	var player := get_node_or_null("Player")
	var session := get_node_or_null("/root/GameSession")
	var menu := get_node_or_null("Menu")
	# Tacir yolculuk ücreti: gidişte para varsa 10 altın alınır.
	if player and "money" in player and int(player.money) > 0:
		var fee: int = mini(10, int(player.money))
		player.money = int(player.money) - fee
		if player.has_method("_show_toast"):
			player._show_toast(_tr("city.travel_cost") % fee)
		if player.has_method("refresh_hud"):
			player.refresh_hud()
	if menu and menu.has_method("save_before_scene_change"):
		menu.save_before_scene_change()
	elif menu and menu.has_method("_save_all"):
		menu._save_all()
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	# Şehre gidiş 1 saat sürer; dönüş de 1 saat (gidiş-dönüş toplam 2 saat).
	advance_clock_hours(1.0)
	if session and session.has_method("save_world"):
		session.save_world(self)
	if session and session.has_method("transition_to_scene"):
		session.transition_to_scene("res://city.tscn", "⏳ Şehre gidiliyor (-10 altın)...")
	else:
		get_tree().change_scene_to_file("res://city.tscn")

## Oyun saatini ilerletir (yolculuk vb.); gün değişirse _on_new_day çalışır.
func advance_clock_hours(hours: float) -> void:
	time_of_day += hours / 24.0
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day_count += 1
		_sleep_streak = 0
		_on_new_day()

func _return_home_from_city() -> void:
	get_tree().change_scene_to_file("res://main.tscn")


# --- Modullere tasinan fonksiyonlar icin delege (dis API korunur) ---
func _add_fence_post(parent: Node3D, pos: Vector3, mat: Material, h: float) -> void:
	return world_builder._add_fence_post(parent, pos, mat, h)
func _add_fence_rail(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	return world_builder._add_fence_rail(parent, pos, size, mat)
func _apply_day_night_activity(night: bool) -> void:
	return day_night._apply_day_night_activity(night)

## Gece yaratıkları: yalnızca karanlıkta ve yüzeyde doğar, gün doğunca dağılır.
## Sayı üst sınırı ve doğuş aralığı oyuncunun çevresini korkutucu ama adil tutar.
func _tick_night_creatures(night_now: bool, player: Node) -> void:
	# Gece ruhları devre dışı.
	return
func _apply_house_level() -> void:
	return world_builder._apply_house_level()
func _apply_level_from_score(show_notice: bool = true) -> void:
	return quest_system._apply_level_from_score(show_notice)
func _apply_quality_to_env(env: Environment) -> void:
	return day_night._apply_quality_to_env(env)
func _apply_wall_textures() -> void:
	return world_builder._apply_wall_textures()
func _bag_capacity_for_level(level: int) -> int:
	return quest_system._bag_capacity_for_level(level)
func _build_basketball() -> void:
	return world_builder._build_basketball()
func _build_boss_arena() -> void:
	return arena_manager._build_boss_arena()
func _build_bridge() -> void:
	return world_builder._build_bridge()
func _build_cave_npc() -> void:
	return npc_manager._build_cave_npc()
func _build_charging_pod() -> void:
	return world_builder._build_charging_pod()
func _build_city() -> void:
	return world_builder._build_city()
func _build_cooking_pot() -> void:
	return world_builder._build_cooking_pot()
func _build_crop_field(center: Vector3, crop_type: String) -> Vector3:
	return world_builder._build_crop_field(center, crop_type)
func _build_eagle_arena() -> void:
	return arena_manager._build_eagle_arena()
func _build_eagle_return_portal() -> void:
	return arena_manager._build_eagle_return_portal()
func _build_farm() -> void:
	return world_builder._build_farm()
func _build_gul_hut() -> void:
	return world_builder._build_gul_hut()
func _build_gul_portal() -> void:
	return world_builder._build_gul_portal()
func _build_house_furniture() -> void:
	return world_builder._build_house_furniture()
func _build_kitchen_ladder() -> void:
	return world_builder._build_kitchen_ladder()
func _build_return_portal() -> void:
	return arena_manager._build_return_portal()
func _build_south_mine_entrance() -> void:
	return world_builder._build_south_mine_entrance()
func _build_terrain() -> void:
	return world_builder._build_terrain()
func _build_water() -> void:
	return world_builder._build_water()

## Gece mi? (güneş -0.02 eşiği altında)
func is_night() -> bool:
	return sin((time_of_day - 0.25) * TAU) < -0.02
func _build_waterfall() -> void:
	return world_builder._build_waterfall()
func _collect_fires(node: Node, out: Array[Node]) -> void:
	return quest_system._collect_fires(node, out)
func _create_ground_texture() -> ImageTexture:
	return world_builder._create_ground_texture()
func _decorate_home_task_notes(building: Node3D) -> void:
	return world_builder._decorate_home_task_notes(building)
func _decorate_house_lamps() -> void:
	return world_builder._decorate_house_lamps()
func _decorate_hut_task_notes(hut: Node3D) -> void:
	return world_builder._decorate_hut_task_notes(hut)
func _ensure_second_floor_colliders() -> void:
	return world_builder._ensure_second_floor_colliders()
func _find_dry_spot(start: Vector3, radius: float) -> Vector3:
	return world_builder._find_dry_spot(start, radius)
func _get_fade_rect() -> ColorRect:
	return arena_manager._get_fade_rect()
func _get_height(x: float, z: float) -> float:
	return world_builder._get_height(x, z)
func _give_npc_rabbit_quest() -> void:
	return quest_system._give_npc_rabbit_quest()
func _gul_chat_line() -> String:
	return npc_manager._gul_chat_line()
func _gul_interact(player: Node) -> void:
	return npc_manager._gul_interact(player)
func heal_mushroom_poison() -> void:
	var p := get_node_or_null("Player")
	if p == null:
		p = get_tree().get_first_node_in_group("player")
	if p != null:
		if p.has_method("clear_mushroom_poison"):
			p.clear_mushroom_poison()
		if p.has_method("_apply_heal"):
			p._apply_heal(40.0)

func buy_mushroom_cure() -> bool:
	var p := get_node_or_null("Player")
	if p == null:
		p = get_tree().get_first_node_in_group("player")
	if p == null or not ("mushroom_poisoned" in p) or not ("money" in p):
		return false
	if not p.get("mushroom_poisoned"):
		return false
	var money := int(p.get("money"))
	if money < MUSHROOM_CURE_PRICE:
		return false
	p.set("money", money - MUSHROOM_CURE_PRICE)
	heal_mushroom_poison()
	SFX.play_2d(SFX.make_coin_sound())
	if p.has_method("refresh_hud"):
		p.refresh_hud()
	return true

func _gul_quest_result(player: Node) -> Variant:
	return npc_manager._gul_quest_result(player)

func sell_venom_to_gul() -> void:
	return npc_manager._gul_sell_venom()

func donate_to_gul() -> void:
	return npc_manager._gul_donate()

func unlock_gul_gate() -> void:
	# WorldGen and Player are siblings in main.tscn; looking up "Player"
	# relative to WorldGen therefore returns null when the dialogue cue runs.
	# Use the stable player group so the dialogue can complete the hand-in.
	var player := get_tree().get_first_node_in_group("player")
	npc_manager._gul_quest_result(player)
func _is_in_crop_field(x: float, z: float, margin: float = 0.6) -> bool:
	return world_builder._is_in_crop_field(x, z, margin)
func _is_in_farm_area(x: float, z: float, margin: float = 0.3) -> bool:
	return world_builder._is_in_farm_area(x, z, margin)

func _is_in_house(x: float, z: float, margin: float = 0.3) -> bool:
	return world_builder._is_in_house(x, z, margin)
func _is_in_lake(x: float, z: float) -> bool:
	return world_builder._is_in_lake(x, z)
func _is_in_water(x: float, z: float) -> bool:
	return world_builder._is_in_water(x, z)
func _is_on_bridge(x: float, z: float) -> bool:
	return world_builder._is_on_bridge(x, z)
func _bridge_height_at(x: float, z: float) -> float:
	return world_builder._bridge_height_at(x, z)
func _walk_height(x: float, z: float) -> float:
	return world_builder._walk_height(x, z)
func _random_trail_point(rng: RandomNumberGenerator) -> Vector3:
	return world_builder._random_trail_point(rng)
func _is_shore(x: float, z: float) -> bool:
	return world_builder._is_shore(x, z)
func _is_trail(x: float, z: float) -> bool:
	return world_builder._is_trail(x, z)
func _is_dirt_ground(x: float, z: float) -> bool:
	return world_builder._is_dirt_ground(x, z)
func _spawn_water_ripple(pos: Vector3, strength: float = 1.0) -> void:
	world_builder._spawn_water_ripple(pos, strength)
func _is_on_road(x: float, z: float) -> bool:
	return world_builder._is_on_road(x, z)
func _level_for_score(sv: int) -> int:
	return quest_system._level_for_score(sv)
func _level_reward_def(level: int) -> Dictionary:
	return quest_system._level_reward_def(level)
func _level_reward_summary(level: int) -> String:
	return quest_system._level_reward_summary(level)
func _lore_note_read(id: String) -> void:
	return quest_system._lore_note_read(id)
func _make_tile_texture() -> Texture2D:
	return world_builder._make_tile_texture()
func _notice_color(text: String) -> Color:
	return quest_system._notice_color(text)
func _npc_ray_clear(origin: Vector3, dir: Vector3, exclude: RID) -> bool:
	return npc_manager._npc_ray_clear(origin, dir, exclude)
func _npc_send_to_arena(player: Node) -> void:
	return arena_manager._npc_send_to_arena(player)
func _npc_send_to_arena_fallback(player: Node) -> void:
	return arena_manager._npc_send_to_arena_fallback(player)
func _npc_steer_dir(from_pos: Vector3, dir: Vector3, exclude: RID, ray_h: float = 0.9, body_radius: float = 0.0, can_open_doors: bool = false) -> Vector3:
	return npc_manager._npc_steer_dir(from_pos, dir, exclude, ray_h, body_radius, can_open_doors)
func _npc_point_blocked(pos: Vector3, radius: float, exclude: RID) -> bool:
	return npc_manager._npc_point_blocked(pos, radius, exclude)
func _on_basketball_score_zone(body: Node) -> void:
	return world_builder._on_basketball_score_zone(body)
func _on_boss_defeated() -> void:
	return arena_manager._on_boss_defeated()
func _on_cave_passage_entered(body: Node) -> void:
	return npc_manager._on_cave_passage_entered(body)
func _on_eagle_defeated() -> void:
	return arena_manager._on_eagle_defeated()

func show_ending_choices() -> void:
	# Bayrak eski oturumlarda güncellenmemiş olabilir; boss'ların gerçek
	# durumundan türet.
	if boss_defeated and eagle_defeated:
		secret_ending_unlocked = true
	if ending_choice != "" or not secret_ending_unlocked:
		return
	var layer := CanvasLayer.new()
	layer.name = "EndingChoices"
	# Diyalog balonu layer 100'de tam ekran Control ile tıklamaları yutuyor;
	# final paneli balonun üstünde olmalı. Diyalogdan da tetiklenebildiği için
	# process_mode ALWAYS ile ağacı duraklatmış olsa bile çalışır.
	layer.layer = 110
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 24)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Adanın kaderini seç" if LanguageManager.lang == "tr" else "Choose the island's fate"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for option in [
		["good", "Adayı iyileştir" if LanguageManager.lang == "tr" else "Heal the island"],
		["bad", "Gücü kendine al" if LanguageManager.lang == "tr" else "Take the power"],
		["secret", "Kadim sırrı açığa çıkar" if LanguageManager.lang == "tr" else "Reveal the ancient secret"],
	]:
		var button := Button.new()
		button.text = str(option[1])
		button.pressed.connect(func() -> void:
			if StoryManager.choose_ending(self, str(option[0])):
				_play_ending_sequence(layer, str(option[0]))
		)
		box.add_child(button)
	add_child(layer)
	layer.add_child(panel)

## Final seçimi sonrası tam ekran kapanış sekansı: karartma + ending'e özel
## başlık ve hikâye metni. "Devam Et" ile kapanır.
func _play_ending_sequence(layer: CanvasLayer, ending: String) -> void:
	for c in layer.get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.03, 0.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.custom_minimum_size = Vector2(720, 0)
	center.add_child(box)
	var title := Label.new()
	title.text = _tr("ending.%s.title" % ending).to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	box.add_child(title)
	var story := Label.new()
	story.text = _tr("ending.%s.text" % ending)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_size_override("font_size", 20)
	box.add_child(story)
	var cont := Button.new()
	cont.text = _tr("ending.continue")
	cont.custom_minimum_size = Vector2(320, 48)
	cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont.pressed.connect(func() -> void:
		_show_notice(_tr("notice.story_final"), true)
		layer.queue_free()
	)
	box.add_child(cont)
	# Yumuşak fade-in
	var tw := bg.create_tween()
	tw.tween_property(bg, "color:a", 0.92, 1.2)
func _on_fire_extinguished() -> void:
	return quest_system._on_fire_extinguished()
func _on_fire_respawn_timeout() -> void:
	return quest_system._on_fire_respawn_timeout()
func _on_hut_passage_entered(body: Node) -> void:
	return npc_manager._on_hut_passage_entered(body)
func _on_new_day() -> void:
	return quest_system._on_new_day()
func _random_pos(rng: RandomNumberGenerator) -> Vector3:
	return world_builder._random_pos(rng)
func _random_rabbit_pos(rng: RandomNumberGenerator) -> Vector3:
	return world_builder._random_rabbit_pos(rng)
func _random_fire_pos(rng: RandomNumberGenerator) -> Vector3:
	return world_builder._random_fire_pos(rng)
func _refresh_gul_portal() -> void:
	return npc_manager._refresh_gul_portal()
func _rock_variants(radius: float, radial_segments: int, rings: int, noise_strength: float, count: int, rng: RandomNumberGenerator) -> Array:
	return world_builder._rock_variants(radius, radial_segments, rings, noise_strength, count, rng)
func _sample_water_edge_points(rng: RandomNumberGenerator, count: int) -> Array[Vector3]:
	return world_builder._sample_water_edge_points(rng, count)
func _save_arena_checkpoint(spawn_pos: Vector3) -> void:
	var menu = get_node_or_null("Menu")
	if menu == null:
		return
	if menu.has_method("save_checkpoint"):
		menu.save_checkpoint(spawn_pos)
	# Tarla ve diğer oyuncu durumunun mağara/arena giriş çıkışında
	# silinmemesi için ana kayıt dosyasına da yaz.
	if menu.has_method("_save_all"):
		menu._save_all()
func _score_milestone_index_for(sv: int) -> int:
	return quest_system._score_milestone_index_for(sv)
func _seren_quest_result() -> String:
	return quest_system._seren_quest_result()
func _setup_bird_audio() -> void:
	return day_night._setup_bird_audio()
func _setup_dust() -> void:
	return day_night._setup_dust()
func _setup_environment() -> void:
	return day_night._setup_environment()
func _setup_fires() -> void:
	return quest_system._setup_fires()
func _setup_rain() -> void:
	return day_night._setup_rain()
func _setup_targets() -> void:
	return world_builder._setup_targets()
func _show_notice(text: String, big: bool = false) -> void:
	return quest_system._show_notice(text, big)
func _show_quest_done(text: String) -> void:
	return quest_system._show_quest_done(text)
func _sirin_arena_result(player: Node) -> Variant:
	return arena_manager._sirin_arena_result(player)
func _sirin_chat_line() -> String:
	return arena_manager._sirin_chat_line()
func _sirin_greet_line() -> String:
	return arena_manager._sirin_greet_line()
func _spawn_animals() -> void:
	return world_builder._spawn_animals()
func _spawn_apple_pickups() -> void:
	return world_builder._spawn_apple_pickups()
func _spawn_arena_rewards(count: int, center: Vector3 = ARENA_POS) -> void:
	return arena_manager._spawn_arena_rewards(count, center)
func _spawn_bugs(count: int) -> void:
	return world_builder._spawn_bugs(count)
func _spawn_bushes(count: int) -> void:
	return world_builder._spawn_bushes(count)
func _spawn_pines(count: int) -> void:
	return world_builder._spawn_pines(count)
func _spawn_reeds(count: int) -> void:
	return world_builder._spawn_reeds(count)
func _spawn_lily_pads(count: int) -> void:
	return world_builder._spawn_lily_pads(count)
func _spawn_mushrooms(count: int) -> void:
	return world_builder._spawn_mushrooms(count)
func _spawn_logs(count: int) -> void:
	return world_builder._spawn_logs(count)
func _spawn_fireflies(count: int) -> void:
	return world_builder._spawn_fireflies(count)
func _spawn_clouds(count: int) -> void:
	return world_builder._spawn_clouds(count)
func _spawn_farm_task(pos: Vector3, task_id: String) -> void:
	return world_builder._spawn_farm_task(pos, task_id)
func _spawn_flowers(count: int) -> void:
	return world_builder._spawn_flowers(count)
func _spawn_girl() -> void:
	return npc_manager._spawn_girl()
func _spawn_girl_ui() -> void:
	return npc_manager._spawn_girl_ui()
func _spawn_grass(count: int) -> void:
	return world_builder._spawn_grass(count)
func _spawn_ferns(count: int) -> void:
	return world_builder._spawn_ferns(count)
func _spawn_wetland_flowers(count: int) -> void:
	return world_builder._spawn_wetland_flowers(count)
func _spawn_duckweed(count: int) -> void:
	return world_builder._spawn_duckweed(count)
func _spawn_lore_notes() -> void:
	return quest_system._spawn_lore_notes()
func _spawn_merchant() -> void:
	return npc_manager._spawn_merchant()
func _spawn_boran() -> void:
	return npc_manager._spawn_boran()
func _spawn_npc_dialog() -> void:
	return npc_manager._spawn_npc_dialog()
func _spawn_reward_pickup(kind: String, amount: int, pos: Vector3, color: Color) -> void:
	return arena_manager._spawn_reward_pickup(kind, amount, pos, color)
func _spawn_rocks(count: int) -> void:
	return world_builder._spawn_rocks(count)
func _spawn_seaweed(count: int) -> void:
	return world_builder._spawn_seaweed(count)
func _spawn_stars(count: int) -> void:
	return world_builder._spawn_stars(count)
func _spawn_trees(count: int) -> void:
	return world_builder._spawn_trees(count)
func _spawn_water_stones(count: int) -> void:
	return world_builder._spawn_water_stones(count)
func _start_chain_quest(id: String) -> void:
	return quest_system._start_chain_quest(id)
func _start_quest() -> void:
	return quest_system._start_quest()
func _start_story_intro() -> void:
	return quest_system._start_story_intro()
func _start_tutorial() -> void:
	return quest_system._start_tutorial()
func _story_step(lbl: Label) -> void:
	return quest_system._story_step(lbl)
func _stream_shader() -> Shader:
	return world_builder._stream_shader()
func _sync_player_stats() -> void:
	return quest_system._sync_player_stats()
func _sync_bag_capacity_for_level() -> void:
	return quest_system._sync_bag_capacity_for_level()
func _sync_level_player_stats(grant_rewards: bool) -> void:
	return quest_system._sync_level_player_stats(grant_rewards)
func _teleport_player(to: Vector3) -> void:
	return arena_manager._teleport_player(to)
func _tutorial_step(lbl: Label) -> void:
	return quest_system._tutorial_step(lbl)
func _update_fire_label() -> void:
	return quest_system._update_fire_label()
func _update_quest_label() -> void:
	return quest_system._update_quest_label()
func _update_rain(delta: float, cam: Camera3D) -> void:
	return day_night._update_rain(delta, cam)
func _update_reward_lights(player: Node) -> void:
	return arena_manager._update_reward_lights(player)
func _update_score_label() -> void:
	return quest_system._update_score_label()
func _water_shader() -> Shader:
	return world_builder._water_shader()
func _waterfall_shader() -> Shader:
	return world_builder._waterfall_shader()
func report_event(kind: String) -> void:
	return quest_system.report_event(kind)

func _log_failed_quest(name_key: String, day: int) -> void:
	failed_quests.append({"name_key": name_key, "day": day})

func _get_failed_quests() -> Array[Dictionary]:
	return failed_quests

func _log_completed_quest(name_key: String, day: int) -> void:
	# Aynı görev aynı günde iki kez kaydedilmesin
	for q in completed_quests:
		if q.get("name_key") == name_key and q.get("day") == day:
			return
	completed_quests.append({"name_key": name_key, "day": day})

func _get_completed_quests() -> Array[Dictionary]:
	return completed_quests.duplicate()

func _switch_music_mode() -> void:
	var stream: AudioStream = SFX.make_music_day_loop()
	if _music_mode == "night":
		stream = SFX.make_music_night_loop()
	elif _music_mode == "boss":
		stream = SFX.make_music_boss_loop()
	if music_player:
		music_player.stream = stream
		music_player.play()

func _update_music(delta: float) -> void:
	if music_player == null:
		return
	if _music_crossfade_t < 1.0:
		_music_crossfade_t = minf(1.0, _music_crossfade_t + delta * 1.5)
		var vol: float = lerpf(-24.0, -16.0, _music_crossfade_t)
		music_player.volume_db = vol

func _unhandled_input(event: InputEvent) -> void:
	if InputBindings.event_is("screenshot", event):
		_take_screenshot()

func _take_screenshot() -> void:
	var tex := get_viewport().get_texture()
	if tex == null or not tex.has_method("get_image"):
		return
	var img := tex.get_image()
	if img == null:
		return
	var dir := "user://screenshots"
	if DirAccess.dir_exists_absolute(dir) == false:
		DirAccess.make_dir_absolute(dir)
	var ts := Time.get_datetime_string_from_system()
	ts = ts.replace(" ", "_").replace(":", "-").replace(".", "-")
	var path := dir + "/screenshot_" + ts + ".png"
	img.save_png(path)
	var p := _player_node()
	if p == null:
		p = get_tree().get_first_node_in_group("player")
	if p and p.has_method("_show_toast"):
		p._show_toast(_tr("screenshot.saved") % ProjectSettings.globalize_path(path))
