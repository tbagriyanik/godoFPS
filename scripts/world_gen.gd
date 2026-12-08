@tool
extends Node3D

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")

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
@export var subdivisions: int = 72
@export var hill_height: float = 0.6

var noise := FastNoiseLite.new()
var total_fires: int = 0
var remaining_fires: int = 0
var fire_label: Label
var mission_label: Label
var managed_fires: Array[Node] = []
var fire_rng := RandomNumberGenerator.new()
var day_count: int = 1
var time_of_day: float = 0.3
var day_duration: float = 28800.0
var day_label: Label
var clock_label: Label
var compass_label: Label
var compass_dial: CompassDial
var drone_arrow: Label
var portal_arrow: Label
var quest_label: Label
var quest_done_label: Label
var score_label: Label
var notice_box: VBoxContainer
var _quest_done_tween: Tween = null
const TUTORIAL_KEYS := ["tutorial.move", "tutorial.shoot", "tutorial.interact", "tutorial.bag"]
var _tut_idx: int = -1

var score: int = 0
var player_level: int = 1
var claimed_level_rewards: Array = []
var current_quest: Dictionary = {}
var quest_progress: int = 0
var last_quest_idx: int = -1
var npc_quest_day: int = -1
var npc_quest_done_day: int = -1
var quest_rng := RandomNumberGenerator.new()
# Başarım ve milestone bildirimleri
var _achievements := {}
const ACHIEVEMENT_KINDS := ["fire", "meat", "wood", "fruit", "cooked", "sheep_feed", "water", "milk", "harvest", "rabbit_kill"]
const DAY_MILESTONES := [7, 30, 100]
const SCORE_MILESTONES := [500, 1000, 2500, 5000]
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
]
var moon: DirectionalLight3D
var birds_audio: AudioStreamPlayer
var bird_chirp_audio: AudioStreamPlayer3D = null
var clouds: Array[Node3D] = []
var stars: Array[MeshInstance3D] = []
var tree_positions: Array[Vector3] = []
var _env: Environment = null
var _drone: Node3D = null
var _compass_timer: float = 0.0
var _clock_minute: int = -1
var rain_particles: GPUParticles3D = null
var rain_splash_particles: GPUParticles3D = null
var rain_audio: AudioStreamPlayer = null
var dust_particles: GPUParticles3D = null
var rain_enabled: bool = false
var rain_timer: float = 0.0
var rain_chance: float = 0.0
var bird_chirp_timer: float = 12.0
var _was_night: bool = false
var cave_npc: Node3D = null
var cave_npc_area: Area3D = null
var cave_npc_day_pos := Vector3.ZERO
var cave_npc_home_pos := Vector3.ZERO
var rabbit_kills := 0
var boss_unlocked := false
var boss_defeated := false
var cave_passage_area: Area3D = null
var cave_gate_light: OmniLight3D = null
var cave_front_pos := Vector3.ZERO
var boss_bear: CharacterBody3D = null
var return_portal_visual: Node3D = null
var return_portal_pos := Vector3.ZERO
var gul_npc: Node3D = null
var _gul_chat_idx := 0
var gul_quest_given := false
var eagle_unlocked := false
var eagle_defeated := false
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

const BOSS_UI_HIDE := [
	"HealthIcon", "HealthBar", "ArmorBar", "BagIcon", "BagBar", "StaminaBar",
	"QuestLabel", "ScoreLabel", "CompassDial", "CompassLabel", "FireLabel", "WatchPanel",
	"BagLabel", "BatteryBar", "WaterBar", "MissionLabel", "GrabLabel",
	"Hotbar", "PortalArrow", "DroneArrow",
]
const DRONE_UI_SHOW := ["BatteryBar", "WaterBar", "MissionLabel"]
const DRONE_UI_HIDE := [
	"HealthIcon", "HealthBar", "ArmorBar", "BagIcon", "BagBar", "StaminaBar",
	"Hotbar", "QuestLabel", "ScoreLabel", "WatchPanel", "CompassDial", "CompassLabel",
]
const HUD_OWNER_CONTROLLED := ["GrabLabel", "PortalArrow", "DroneArrow", "BagLabel"]
var _boss_ui_state := Vector2i(-1, -1) # x: boss bölgesi, y: dron modu

func _update_boss_zone_ui(in_arena: bool) -> void:
	var p := get_node_or_null("Player")
	var in_drone: bool = p != null and "in_drone" in p and p.in_drone
	var state := Vector2i(1 if in_arena else 0, 1 if in_drone else 0)
	if state == _boss_ui_state:
		return
	_boss_ui_state = state
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	var vis := {}
	if in_arena:
		for nm in BOSS_UI_HIDE:
			vis[nm] = false
	else:
		for nm in DRONE_UI_SHOW:
			vis[nm] = in_drone
		for nm in DRONE_UI_HIDE:
			vis[nm] = not in_drone
		for nm in BOSS_UI_HIDE:
			if not vis.has(nm) and not (nm in HUD_OWNER_CONTROLLED):
				vis[nm] = true
	for nm in vis.keys():
		var n := hud.get_node_or_null(str(nm))
		if n is CanvasItem:
			(n as CanvasItem).visible = bool(vis[nm])

func refresh_hud_visibility() -> void:
	_boss_ui_state = Vector2i(-1, -1)
	var cam := get_viewport().get_camera_3d()
	_update_boss_zone_ui(cam != null and _cam_in_boss_zone(cam))

func _cam_in_boss_zone(cam: Camera3D) -> bool:
	for ap in [ARENA_POS, EAGLE_ARENA_POS]:
		var flat := Vector2(cam.global_position.x - ap.x, cam.global_position.z - ap.z)
		if flat.length() < 55.0:
			return true
	return false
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
	if fire_label:
		fire_label.text = _tr("hud.fire") % [remaining_fires, total_fires]
	if day_label:
		day_label.text = _tr("hud.day") % day_count
	if clock_label:
		var total_mins := int(time_of_day * 24.0 * 60.0)
		clock_label.text = _tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60]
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

func _ready() -> void:
	if Engine.is_editor_hint() and get_node_or_null("Terrain") != null:
		return
	noise.seed = 42
	noise.frequency = 0.025
	_build_terrain()
	_build_water()
	_build_bridge()
	_build_waterfall()
	_spawn_trees(65)
	_spawn_rocks(28)
	_spawn_water_stones(36)
	_spawn_grass(520)
	_spawn_flowers(320)
	_spawn_seaweed(180)
	_spawn_animals()
	_spawn_bugs(16)
	_spawn_clouds(14)
	_spawn_stars(50)
	_build_charging_pod()
	_ensure_second_floor_colliders()
	_build_kitchen_ladder()
	_build_cave_npc()
	_build_boss_arena()
	_build_gul_hut()
	_build_farm()
	_spawn_girl()
	_spawn_girl_ui()
	_spawn_apple_pickups()
	_build_south_mine_entrance()
	var gs_load := get_node_or_null("/root/GameSession")
	if gs_load and gs_load.has_method("hide_loading"):
		gs_load.call_deferred("hide_loading")
	_build_eagle_arena()
	_setup_fires()
	_setup_targets()
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 0.9)
	moon.light_energy = 0.0
	add_child(moon)
	birds_audio = AudioStreamPlayer.new()
	birds_audio.stream = SFX.make_birds_loop()
	birds_audio.volume_db = -16.0
	birds_audio.autoplay = true
	add_child(birds_audio)
	var music := AudioStreamPlayer.new()
	music.stream = SFX.make_music_loop()
	music.volume_db = -16.0
	music.autoplay = true
	add_child(music)
	_build_cooking_pot()
	_build_basketball()
	_build_house_furniture()
	_spawn_inventory()
	_spawn_storage()
	_spawn_trade_ui()
	_spawn_npc_dialog()
	_spawn_merchant()
	_spawn_map_ui()
	quest_rng.randomize()
	var session := get_node_or_null("/root/GameSession")
	var returning_from_city: bool = session != null and session.get("has_world_state") == true
	if not returning_from_city:
		_start_quest()
	_setup_environment()
	_setup_rain()
	_setup_dust()
	_setup_bird_audio()
	_apply_wall_textures()
	if returning_from_city and session.has_method("restore_world"):
		session.restore_world(self)
	if returning_from_city and session.has_method("restore_player"):
		session.restore_player(get_node_or_null("Player"))
	_was_night = sin((time_of_day - 0.25) * TAU) < -0.02
	_apply_day_night_activity(_was_night)
	_refresh_ui_texts()
	_start_tutorial()

func _setup_environment() -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	_env = env
	# Hafif sis: uzak manzarayı yumuşatır ama görüşü kapatmaz.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 160.0
	env.fog_depth_end = 500.0
	env.fog_light_color = Color(0.7, 0.78, 0.85)
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
		sky_mat.sky_top_color = Color(0.08, 0.28, 0.72)
		sky_mat.sky_horizon_color = Color(0.48, 0.72, 0.95)
		sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.12)
		sky_mat.ground_horizon_color = Color(0.42, 0.52, 0.62)
		sky_mat.sun_angle_max = 3.0
		sky_mat.sun_curve = 0.08
	# Güneş flaresi / bloom (parlak kaynaklarda ışık öresi) - gündüzde çok aşırı olmasın
	env.glow_enabled = true
	env.glow_bloom = 0.6
	env.glow_intensity = 0.15
	env.glow_strength = 0.8
	# SSAO (Godot 4)
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	# Grafik kalitesi ön ayarı (Düşük/Orta) bu efektleri kapatabilir.
	_apply_quality_to_env(env)

## Aktif grafik ön ayarına göre ortam efektlerini ayarlar.
func _apply_quality_to_env(env: Environment) -> void:
	GameSettings.ensure_loaded()
	var p: Dictionary = GQ.preset(GameSettings.quality)
	if p.is_empty():
		return
	env.fog_enabled = bool(p["fog"])
	env.glow_enabled = bool(p["glow"])
	env.ssao_enabled = bool(p["ssao"])
	env.ssr_enabled = bool(p["ssr"])

func _setup_bird_audio() -> void:
	bird_chirp_audio = AudioStreamPlayer3D.new()
	bird_chirp_audio.name = "BirdChirpAudio"
	bird_chirp_audio.stream = SFX.make_bird_chirp()
	bird_chirp_audio.max_distance = 15.0
	bird_chirp_audio.volume_db = -8.0
	bird_chirp_audio.autoplay = false
	add_child(bird_chirp_audio)

	# Rüzgar ambient sesi
	var wind_audio = AudioStreamPlayer.new()
	wind_audio.name = "WindAmbient"
	wind_audio.stream = SFX.make_wind_ambient()
	wind_audio.volume_db = -18.0
	wind_audio.autoplay = true
	add_child(wind_audio)

func _setup_rain() -> void:
	rain_timer = randf_range(30.0, 90.0)
	rain_audio = AudioStreamPlayer.new()
	rain_audio.name = "RainAmbient"
	rain_audio.stream = SFX.make_rain_ambient()
	rain_audio.volume_db = -24.0
	rain_audio.autoplay = false
	add_child(rain_audio)

	rain_particles = GPUParticles3D.new()
	rain_particles.name = "Rain"
	rain_particles.amount = 1500
	rain_particles.lifetime = 1.1
	rain_particles.emitting = false
	rain_particles.local_coords = false
	rain_particles.visibility_aabb = AABB(Vector3(-35.0, -45.0, -35.0), Vector3(70.0, 50.0, 70.0))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, -1.0, 0.12)
	pm.spread = 8.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3.ZERO
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28.0, 0.5, 28.0)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.02, 0.55, 0.02)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.55, 0.65, 0.85, 0.55)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = smat
	rain_particles.draw_pass_1 = streak
	rain_particles.process_material = pm
	add_child(rain_particles)

	rain_splash_particles = GPUParticles3D.new()
	rain_splash_particles.name = "RainSplash"
	rain_splash_particles.amount = 250
	rain_splash_particles.lifetime = 0.45
	rain_splash_particles.emitting = false
	rain_splash_particles.local_coords = false
	rain_splash_particles.visibility_aabb = AABB(Vector3(-35.0, -5.0, -35.0), Vector3(70.0, 10.0, 70.0))
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 35.0
	spm.initial_velocity_min = 1.5
	spm.initial_velocity_max = 3.5
	spm.gravity = Vector3(0.0, -9.8, 0.0)
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(28.0, 0.2, 28.0)
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.6, 0.7, 0.9, 0.6)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dmat
	rain_splash_particles.draw_pass_1 = drop
	rain_splash_particles.process_material = spm
	add_child(rain_splash_particles)

func _setup_dust() -> void:
	dust_particles = GPUParticles3D.new()
	dust_particles.name = "AirDust"
	dust_particles.amount = 90
	dust_particles.lifetime = 7.0
	dust_particles.emitting = true
	dust_particles.local_coords = false
	dust_particles.visibility_aabb = AABB(Vector3(-12.0, -6.0, -12.0), Vector3(24.0, 12.0, 24.0))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.2
	pm.gravity = Vector3(0.0, -0.02, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.0, 3.0, 8.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var mote := SphereMesh.new()
	mote.radius = 0.018
	mote.height = 0.036
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.92, 0.82, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.material = mat
	dust_particles.draw_pass_1 = mote
	dust_particles.process_material = pm
	add_child(dust_particles)

func _update_rain(delta: float, cam: Camera3D) -> void:
	rain_timer -= delta
	if rain_timer <= 0.0:
		rain_timer = randf_range(40.0, 110.0)
		rain_chance = randf()
		rain_enabled = rain_chance < 0.3
		rain_particles.emitting = rain_enabled
		if rain_audio:
			if rain_enabled and not rain_audio.playing:
				rain_audio.play()
			elif not rain_enabled and rain_audio.playing:
				rain_audio.stop()
		if rain_splash_particles:
			rain_splash_particles.emitting = rain_enabled
	# Yağmur üreteçleri kamerayı takip eder
	rain_particles.global_position = cam.global_position + Vector3(0.0, 14.0, 0.0)
	if rain_splash_particles:
		var p := cam.global_position
		rain_splash_particles.global_position = Vector3(p.x, _get_height(p.x, p.z) + 0.15, p.z)

	# Yağmur varken yangınlar söner
	if rain_enabled:
		for n in get_tree().get_nodes_in_group("fires"):
			if n and n.has_method("extinguish") and not bool(n.get("is_extinguished")):
				n.extinguish(delta * 0.35)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if return_portal_visual:
		return_portal_visual.rotate_y(delta * 1.4)
	time_of_day += delta / day_duration
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day_count += 1
		if day_label:
			day_label.text = _tr("hud.day") % day_count
		_on_new_day()
		if day_count in DAY_MILESTONES:
			_show_notice(_tr("notice.day_milestone") % day_count)
	var spoil_p := get_node_or_null("Player")
	if spoil_p and spoil_p.has_method("tick_meat_spoil"):
		spoil_p.tick_meat_spoil((float(day_count) - 1.0) * 24.0 + time_of_day * 24.0)
	var sun_height := sin((time_of_day - 0.25) * TAU)
	var night_now := sun_height < -0.02
	if night_now != _was_night:
		_was_night = night_now
		_apply_day_night_activity(night_now)
	if cave_npc:
		var npc_target := cave_npc_home_pos if night_now else cave_npc_day_pos
		cave_npc.position = cave_npc.position.lerp(npc_target, clampf(delta * 2.5, 0.0, 1.0))
		var at_home := cave_npc.position.distance_to(cave_npc_home_pos) < 0.12
		cave_npc.visible = not (night_now and at_home)
	# Yumuşak gün/gece geçişi: ufuk bandında smoothstep ile yumuşatılır.
	var day_f := smoothstep(-0.18, 0.22, sun_height)
	var night_f := 1.0 - day_f
	if sun:
		sun.rotation.x = -(time_of_day - 0.25) * TAU
		sun.light_energy = lerpf(0.0, 1.0, smoothstep(-0.05, 0.35, sun_height))
	if moon:
		moon.rotation.x = -(time_of_day - 0.75) * TAU
		moon.light_energy = lerpf(0.0, 0.55, smoothstep(-0.05, 0.35, -sun_height))
	if birds_audio:
		if sun_height > 0.0 and not birds_audio.playing:
			birds_audio.play()
		elif sun_height <= 0.0 and birds_audio.playing:
			birds_audio.stop()
	var t_sec := Time.get_ticks_msec() * 0.001
	for c in clouds:
		c.position.x += delta * 1.2
		c.position.y += sin(t_sec * 0.7 + c.position.z) * delta * 0.18
		var s := 1.0 + sin(t_sec * 0.5 + c.position.z) * 0.06
		c.scale = Vector3.ONE * s
		if c.position.x > 75.0:
			c.position.x = -75.0
	# Yıldızlar: gece görünür, hafif parıltı
	var star_on := night_f > 0.12
	for i in stars.size():
		var star := stars[i]
		star.visible = star_on
		if star_on:
			var twinkle := 0.6 + 0.4 * (0.5 + 0.5 * sin(t_sec * 2.4 + float(i) * 1.7))
			star.scale = Vector3.ONE * (0.35 + 0.55 * twinkle)
	if _env == null and world_env and world_env.environment:
		_env = world_env.environment
	var env := _env
	if env:
		var day_sky_energy := lerpf(0.18, 1.0, smoothstep(-0.20, 0.30, sun_height))
		env.background_energy_multiplier = day_sky_energy
		# Güneş flare şiddeti gündüz artar, geceye yumuşak iner.
		env.glow_intensity = lerpf(0.10, 0.25, day_f)
		# Ortam ışığı: gece mavi ay ışığı ile gündüz beyaz ışık arasında yumuşak geçiş.
		var night_ambient := Color(0.38, 0.48, 0.80)
		var day_ambient := Color(1.0, 1.0, 1.0)
		env.ambient_light_color = night_ambient.lerp(day_ambient, day_f)
		var night_energy := lerpf(0.10, 0.45, night_f)
		var day_energy := day_sky_energy
		env.ambient_light_energy = lerpf(night_energy, day_energy, day_f)
		# Sis rengi gündüz/geceye uyumlu, geçiş yumuşak.
		env.fog_light_color = Color(0.10, 0.13, 0.22).lerp(Color(0.70, 0.78, 0.85), day_f)
	if clock_label:
		var total_mins := int(time_of_day * 24.0 * 60.0)
		if total_mins != _clock_minute:
			_clock_minute = total_mins
			clock_label.text = _tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60]
	var cam := get_viewport().get_camera_3d()
	var in_drone: bool = spoil_p != null and "in_drone" in spoil_p and bool(spoil_p.in_drone)
	if rain_particles and cam:
		_update_rain(delta, cam)
	if dust_particles and cam:
		dust_particles.global_position = cam.global_position + Vector3(0.0, 1.5, 0.0)
	if compass_dial:
		_compass_timer -= delta
		if _compass_timer <= 0.0:
			_compass_timer = 0.1
			if cam:
				var hd := fposmod(-cam.global_rotation_degrees.y, 360.0)
				compass_dial.heading_deg = hd
				compass_dial.queue_redraw()
				if compass_label:
					compass_label.visible = false
					compass_label.text = ""
	if drone_arrow:
		if _drone == null or not is_instance_valid(_drone):
			_drone = get_node_or_null("Drone") as Node3D
		var drone := _drone
		# Boss arenalarinda dron isareti gosterilmez
		var in_boss_zone := cam != null and _cam_in_boss_zone(cam)
		if drone and cam and drone.get("is_controlled") != true and not in_boss_zone:
			drone_arrow.visible = true
			var target: Vector3 = drone.global_position + Vector3(0.0, 0.8, 0.0)
			var dist := int(round(cam.global_position.distance_to(drone.global_position)))
			var vp_size := get_viewport().get_visible_rect().size
			var screen_pos := cam.unproject_position(target)
			if cam.is_position_behind(target):
				screen_pos = vp_size - screen_pos
				screen_pos.y = vp_size.y - 40.0
			screen_pos.x = clampf(screen_pos.x, 40.0, vp_size.x - 120.0)
			screen_pos.y = clampf(screen_pos.y, 40.0, vp_size.y - 40.0)
			drone_arrow.position = screen_pos
			drone_arrow.text = _tr("hud.drone") % dist
		else:
			drone_arrow.visible = false
	if portal_arrow:
		var show_portal := false
		if return_portal_visual and cam and not in_drone:
			var flat := Vector2(cam.global_position.x - ARENA_POS.x, cam.global_position.z - ARENA_POS.z)
			if flat.length() < 48.0:
				show_portal = true
		if show_portal:
			portal_arrow.visible = true
			var ptarget := return_portal_pos if return_portal_pos != Vector3.ZERO else ARENA_POS + Vector3(0.0, 2.4, 20.0)
			var pdist := int(round(cam.global_position.distance_to(ptarget)))
			var pvp := get_viewport().get_visible_rect().size
			var pscreen := cam.unproject_position(ptarget)
			if cam.is_position_behind(ptarget):
				pscreen = pvp - pscreen
				pscreen.y = pvp.y - 40.0
			pscreen.x = clampf(pscreen.x, 40.0, pvp.x - 120.0)
			pscreen.y = clampf(pscreen.y, 40.0, pvp.y - 40.0)
			portal_arrow.position = pscreen
			portal_arrow.text = _tr("hud.portal") % pdist
		else:
			portal_arrow.visible = false

	# Boss arenalarında sade UI: can/eşya/görev göstergeleri gizlenir,
	# sadece crosshair, etkileşim, uyarı ve bildirimler kalır
	if cam:
		_update_boss_zone_ui(_cam_in_boss_zone(cam))

	# Kuş sesleri: kuşlara yakınken gündüzde aralıklı cıvıltı
	if bird_chirp_audio and sun_height > 0.1:
		bird_chirp_timer -= delta
		if bird_chirp_timer <= 0.0:
			var near_bird := false
			var near_bird_pos := cam.global_position
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for n in get_tree().get_nodes_in_group("animals"):
				if n is Node3D and n.get("animal_type") == "bird" and not n.get("is_meat"):
					if n.global_position.distance_to(cam.global_position) < 15.0:
						near_bird = true
						near_bird_pos = n.global_position
						break
			if near_bird and not bird_chirp_audio.playing:
				bird_chirp_audio.stream = SFX.make_bird_chirp()
				bird_chirp_audio.global_position = near_bird_pos
				bird_chirp_audio.play()
			bird_chirp_timer = rng.randf_range(20.0, 45.0)

func _apply_day_night_activity(night: bool) -> void:
	for n in get_tree().get_nodes_in_group("animals"):
		if not is_instance_valid(n):
			continue
		if n.has_method("set_night_hidden"):
			var is_night_active: bool = n.get("night_active") == true
			n.set_night_hidden(night and not is_night_active)
	if cave_npc_area:
		cave_npc_area.monitoring = not night

func _setup_fires() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var hud := get_node_or_null("HUD")
	if hud:
		# Dijital kol saati tarzı saat/tarih (sol üst)
		var watch_panel := PanelContainer.new()
		watch_panel.name = "WatchPanel"
		watch_panel.position = Vector2(16, 12)
		var watch_style := StyleBoxFlat.new()
		watch_style.bg_color = Color(0.05, 0.08, 0.07, 0.82)
		watch_style.border_color = Color(0.25, 0.7, 0.45, 0.9)
		watch_style.set_border_width_all(2)
		watch_style.corner_radius_top_left = 10
		watch_style.corner_radius_top_right = 10
		watch_style.corner_radius_bottom_left = 10
		watch_style.corner_radius_bottom_right = 10
		watch_style.content_margin_left = 10
		watch_style.content_margin_right = 10
		watch_style.content_margin_top = 6
		watch_style.content_margin_bottom = 6
		watch_panel.add_theme_stylebox_override("panel", watch_style)
		hud.add_child(watch_panel)

		var watch_vbox := VBoxContainer.new()
		watch_vbox.add_theme_constant_override("separation", 0)
		watch_panel.add_child(watch_vbox)

		clock_label = Label.new()
		clock_label.name = "ClockLabel"
		clock_label.text = _tr("hud.clock") % [7, 12]
		clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clock_label.add_theme_font_size_override("font_size", 22)
		clock_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
		watch_vbox.add_child(clock_label)

		day_label = Label.new()
		day_label.name = "DayLabel"
		day_label.text = _tr("hud.day") % 1
		day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		day_label.add_theme_font_size_override("font_size", 12)
		day_label.add_theme_color_override("font_color", Color(0.75, 0.95, 0.8))
		watch_vbox.add_child(day_label)

		fire_label = Label.new()
		fire_label.name = "FireLabel"
		fire_label.text = _tr("hud.fire") % [0, 0]
		fire_label.position = Vector2(16, 78)
		fire_label.add_theme_font_size_override("font_size", 16)
		hud.add_child(fire_label)

		var bag_label := Label.new()
		bag_label.name = "BagLabel"
		bag_label.text = _tr("hud.bag_short")
		bag_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		bag_label.offset_left = 230.0
		bag_label.offset_top = -36.0
		bag_label.offset_right = 830.0
		bag_label.offset_bottom = -8.0
		bag_label.add_theme_font_size_override("font_size", 16)
		bag_label.add_theme_color_override("font_color", Color(0.25, 0.9, 0.35))
		hud.add_child(bag_label)
		bag_label.visible = false

		compass_dial = CompassDial.new()
		compass_dial.name = "CompassDial"
		compass_dial.north_letter = _tr("compass.n")
		compass_dial.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		compass_dial.offset_left = 16.0
		compass_dial.offset_top = -72.0
		compass_dial.offset_right = 216.0
		compass_dial.offset_bottom = -16.0
		hud.add_child(compass_dial)

		compass_label = Label.new()
		compass_label.name = "CompassLabel"
		compass_label.visible = false
		compass_label.add_theme_font_size_override("font_size", 14)
		compass_label.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0, 0.9))
		compass_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		compass_label.offset_left = 16.0
		compass_label.offset_top = -98.0
		compass_label.offset_right = 216.0
		compass_label.offset_bottom = -78.0
		hud.add_child(compass_label)

		drone_arrow = Label.new()
		drone_arrow.name = "DroneArrow"
		drone_arrow.text = _tr("hud.drone") % 0
		drone_arrow.add_theme_font_size_override("font_size", 16)
		drone_arrow.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
		hud.add_child(drone_arrow)

		portal_arrow = Label.new()
		portal_arrow.name = "PortalArrow"
		portal_arrow.text = _tr("hud.portal") % 0
		portal_arrow.add_theme_font_size_override("font_size", 16)
		portal_arrow.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
		portal_arrow.visible = false
		hud.add_child(portal_arrow)

		mission_label = Label.new()
		mission_label.name = "MissionLabel"
		mission_label.visible = false
		mission_label.text = _tr("hud.mission")
		mission_label.add_theme_font_size_override("font_size", 16)
		mission_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
		hud.add_child(mission_label)

		quest_label = Label.new()
		quest_label.name = "QuestLabel"
		quest_label.position = Vector2(16, 124)
		quest_label.add_theme_font_size_override("font_size", 16)
		quest_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		hud.add_child(quest_label)

		quest_done_label = Label.new()
		quest_done_label.name = "QuestDoneLabel"
		quest_done_label.position = Vector2(16, 146)
		quest_done_label.visible = false
		quest_done_label.add_theme_font_size_override("font_size", 14)
		quest_done_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
		hud.add_child(quest_done_label)

		score_label = Label.new()
		score_label.name = "ScoreLabel"
		score_label.text = _tr("hud.score") % 0
		score_label.position = Vector2(16, 102)
		score_label.add_theme_font_size_override("font_size", 16)
		score_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
		hud.add_child(score_label)

		notice_box = VBoxContainer.new()
		notice_box.name = "NoticeBox"
		notice_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		notice_box.add_theme_constant_override("separation", 4)
		notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		notice_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 64)
		hud.add_child(notice_box)

	var fires: Array[Node] = []
	_collect_fires(self, fires)

	# Randomize existing fires and add 1 extra random fire
	for f in fires:
		f.position = _random_pos(rng) + Vector3(0.0, 0.6, 0.0)
		f.connect("extinguished", _on_fire_extinguished)

	if fires.size() > 0:
		var extra := fires[0].duplicate()
		extra.position = _random_pos(rng) + Vector3(0.0, 0.6, 0.0)
		add_child(extra)
		extra.connect("extinguished", _on_fire_extinguished)
		fires.append(extra)

	total_fires = fires.size()
	remaining_fires = total_fires
	managed_fires = fires
	fire_rng.randomize()
	_update_fire_label()

	var timer := Timer.new()
	timer.wait_time = 12.0
	timer.autostart = true
	timer.timeout.connect(_on_fire_respawn_timeout)
	add_child(timer)

func _collect_fires(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		if child.has_method("extinguish"):
			out.append(child)
		else:
			_collect_fires(child, out)

func _on_fire_respawn_timeout() -> void:
	for f in managed_fires:
		if not is_instance_valid(f):
			continue
		if f.is_extinguished:
			f.reset_fire(_random_pos(fire_rng) + Vector3(0.0, 0.6, 0.0))
			remaining_fires = mini(remaining_fires + 1, total_fires)
			_update_fire_label()
			break

func _on_fire_extinguished() -> void:
	remaining_fires = maxi(remaining_fires - 1, 0)
	score += 10
	_update_score_label()
	report_event("fire")
	_update_fire_label()

func _start_quest() -> void:
	var idx := quest_rng.randi() % QUEST_POOL.size()
	if QUEST_POOL.size() > 1:
		while idx == last_quest_idx:
			idx = quest_rng.randi() % QUEST_POOL.size()
	last_quest_idx = idx
	current_quest = QUEST_POOL[idx]
	quest_progress = 0
	_update_quest_label()

func _on_new_day() -> void:
	if not current_quest.is_empty() and quest_progress < int(current_quest.target):
		_show_notice(_tr("notice.quest_fail") % _quest_name(current_quest))
	_start_quest()

func report_event(kind: String) -> void:
	if ACHIEVEMENT_KINDS.has(kind) and not _achievements.has(kind):
		_achievements[kind] = true
		_show_notice("🏅 " + _tr("ach." + kind))
	if kind == "rabbit_kill":
		rabbit_kills += 1
		if rabbit_kills >= 3 and not boss_unlocked:
			boss_unlocked = true
			_show_notice(_tr("notice.cave_open"))
			if cave_gate_light:
				cave_gate_light.light_energy = 1.6
	if current_quest.is_empty() or current_quest.get("event", "") != kind:
		return
	quest_progress += 1
	if quest_progress >= int(current_quest.target):
		var reward := int(current_quest.reward)
		var quest_name := _quest_name(current_quest)
		var quest_id := str(current_quest.get("id", ""))
		score += reward
		_update_score_label()
		_show_notice(_tr("notice.quest_done") % [quest_name, reward])
		_show_quest_done(_tr("hud.quest_done") % [quest_name, reward])
		if quest_id == "npc_rabbit":
			npc_quest_done_day = day_count
		_start_quest()
	else:
		_update_quest_label()

func _update_quest_label() -> void:
	if quest_label and not current_quest.is_empty():
		quest_label.text = _tr("hud.quest") % [_quest_name(current_quest), quest_progress, current_quest.target, current_quest.reward]

func _level_for_score(sv: int) -> int:
	# Her 300 puan = +1 seviye (Lv1: 0, Lv2: 300, Lv3: 600, ...)
	return 1 + int(floor(float(maxi(sv, 0)) / 300.0))

func _bag_capacity_for_level(level: int) -> int:
	return 30 + (maxi(level, 1) - 1) * 10

func _level_reward_def(level: int) -> Dictionary:
	# İlk 10 level için planlı ödüller (kümülatif özellikler + tek seferlik para)
	match level:
		2:
			return {"stone_mult": 1.10, "speed_mult": 1.0, "money": 0, "title_tr": "Güçlü Taş I", "title_en": "Strong Stone I"}
		3:
			return {"stone_mult": 1.10, "speed_mult": 1.05, "money": 0, "title_tr": "Hızlı Adım I", "title_en": "Quick Step I"}
		4:
			return {"stone_mult": 1.25, "speed_mult": 1.05, "money": 50, "title_tr": "Taş Ustası + Para", "title_en": "Stone Master + Coins"}
		5:
			return {"stone_mult": 1.25, "speed_mult": 1.10, "money": 75, "title_tr": "Koşucu I + Para", "title_en": "Runner I + Coins"}
		6:
			return {"stone_mult": 1.40, "speed_mult": 1.10, "money": 0, "title_tr": "Güçlü Taş II", "title_en": "Strong Stone II"}
		7:
			return {"stone_mult": 1.40, "speed_mult": 1.15, "money": 100, "title_tr": "Hızlı Adım II + Para", "title_en": "Quick Step II + Coins"}
		8:
			return {"stone_mult": 1.60, "speed_mult": 1.15, "money": 0, "title_tr": "Güçlü Taş III", "title_en": "Strong Stone III"}
		9:
			return {"stone_mult": 1.60, "speed_mult": 1.20, "money": 150, "title_tr": "Koşucu II + Para", "title_en": "Runner II + Coins"}
		10:
			return {"stone_mult": 1.80, "speed_mult": 1.25, "money": 250, "title_tr": "Usta Hayatta Kalıcı", "title_en": "Master Survivor"}
		_:
			# 10+ sonrası da devam etsin (hafif ölçekleme)
			var extra := maxi(level - 10, 0)
			return {"stone_mult": 1.80 + extra * 0.05, "speed_mult": 1.25 + extra * 0.02, "money": 50 * extra, "title_tr": "Bonus Seviye", "title_en": "Bonus Level"}

func _level_reward_summary(level: int) -> String:
	var def := _level_reward_def(level)
	var parts: Array[String] = []
	parts.append("+10 kg çanta" if LanguageManager.lang == "tr" else "+10 kg bag")
	var sm := float(def.get("stone_mult", 1.0))
	var sp := float(def.get("speed_mult", 1.0))
	var money := int(def.get("money", 0))
	if sm > 1.0:
		parts.append(("Taş gücü x%.2f" % sm) if LanguageManager.lang == "tr" else ("Stone power x%.2f" % sm))
	if sp > 1.0:
		parts.append(("Hız x%.2f" % sp) if LanguageManager.lang == "tr" else ("Speed x%.2f" % sp))
	if money > 0:
		parts.append(("+%d altın" % money) if LanguageManager.lang == "tr" else ("+%d coins" % money))
	return ", ".join(parts)

func _apply_level_from_score(show_notice: bool = true) -> void:
	var new_level := _level_for_score(score)
	if new_level == player_level:
		_sync_bag_capacity_for_level()
		_sync_level_player_stats(false)
		return
	var old_level := player_level
	player_level = new_level
	_sync_bag_capacity_for_level()
	_sync_level_player_stats(show_notice)
	if show_notice and player_level > old_level:
		_show_notice(_tr("notice.level_up") % [player_level, _bag_capacity_for_level(player_level)])

func _sync_bag_capacity_for_level() -> void:
	var p := get_node_or_null("Player")
	if p == null:
		return
	var target_cap := _bag_capacity_for_level(player_level)
	if "bag_capacity" in p:
		p.bag_capacity = target_cap
		if p.has_method("_update_bag_ui"):
			p._update_bag_ui()

func _sync_level_player_stats(grant_rewards: bool) -> void:
	var p := get_node_or_null("Player")
	if p == null:
		return
	# Kümülatif statlar mevcut level'e göre ayarlanır
	var def := _level_reward_def(player_level) if player_level >= 2 else {"stone_mult": 1.0, "speed_mult": 1.0, "money": 0}
	if "stone_power_mult" in p:
		p.stone_power_mult = float(def.get("stone_mult", 1.0))
	if "move_speed_mult" in p:
		p.move_speed_mult = float(def.get("speed_mult", 1.0))
	# Para ödülleri tek seferlik
	if not grant_rewards:
		return
	for lvl in range(2, player_level + 1):
		if claimed_level_rewards.has(lvl):
			continue
		var d := _level_reward_def(lvl)
		var money := int(d.get("money", 0))
		if money > 0 and "money" in p:
			p.money = int(p.money) + money
		claimed_level_rewards.append(lvl)
		if money > 0:
			if p.has_method("_show_toast"):
				p._show_toast(_tr("world.level_reward") % [lvl, money])
	if p.has_method("refresh_hud"):
		p.refresh_hud()

func _update_score_label() -> void:
	_apply_level_from_score()
	if score_label:
		var lvl_txt := "Sv.%d" % player_level if LanguageManager.lang == "tr" else "Lv.%d" % player_level
		score_label.text = (_tr("hud.score") % score) + "  |  " + lvl_txt
	while _score_milestone_idx < SCORE_MILESTONES.size() and score >= int(SCORE_MILESTONES[_score_milestone_idx]):
		_show_notice(_tr("notice.score_milestone") % int(SCORE_MILESTONES[_score_milestone_idx]))
		_score_milestone_idx += 1

func _score_milestone_index_for(sv: int) -> int:
	var i := 0
	while i < SCORE_MILESTONES.size() and sv >= int(SCORE_MILESTONES[i]):
		i += 1
	return i

# Bildirim rengi: NPC pembe, sistem beyaz, uyarı kırmızı, başarı altın.
func _notice_color(text: String) -> Color:
	for e in ["⚠", "😠", "🔒"]:
		if text.contains(e):
			return Color(1.0, 0.45, 0.4)
	for e in ["👵", "🧓", "👧", "🧺"]:
		if text.contains(e):
			return Color(1.0, 0.72, 0.85)
	for e in ["🎉", "🏆", "✨", "💰"]:
		if text.contains(e):
			return Color(1.0, 0.85, 0.3)
	return Color(0.95, 0.95, 1.0)

# Son 3 bildirimi tutan kayan liste; en yeni üstte belirir, alttan kaybolur.
func _show_notice(text: String) -> void:
	if notice_box == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(760, 0)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", _notice_color(text))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("outline_size", 8)
	notice_box.add_child(lbl)
	notice_box.move_child(lbl, 0)
	while notice_box.get_child_count() > 3:
		var old := notice_box.get_child(notice_box.get_child_count() - 1)
		notice_box.remove_child(old)
		old.queue_free()
	var tw := lbl.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)

# Aktif görevin altında kısa süre görünen "son tamamlanan görev" satırı.
func _show_quest_done(text: String) -> void:
	if quest_done_label == null:
		return
	if _quest_done_tween and _quest_done_tween.is_valid():
		_quest_done_tween.kill()
	quest_done_label.text = text
	quest_done_label.visible = true
	quest_done_label.modulate.a = 1.0
	_quest_done_tween = create_tween()
	_quest_done_tween.tween_interval(6.0)
	_quest_done_tween.tween_property(quest_done_label, "modulate:a", 0.0, 1.0)
	_quest_done_tween.tween_callback(func() -> void:
		if is_instance_valid(quest_done_label):
			quest_done_label.visible = false
	)

# Oyun başında sırayla beliren kısa kontrol ipuçları (WASD → Sol Tık → E → Tab).
func _start_tutorial() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null or _tut_idx >= 0:
		return
	var lbl := Label.new()
	lbl.name = "TutorialLabel"
	lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl.offset_left = -340.0
	lbl.offset_right = 340.0
	lbl.offset_top = -180.0
	lbl.offset_bottom = -140.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 8)
	lbl.visible = false
	lbl.modulate.a = 0.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(lbl)
	_tut_idx = 0
	_tutorial_step(lbl)

func _tutorial_step(lbl: Label) -> void:
	if not is_instance_valid(lbl):
		return
	if _tut_idx >= TUTORIAL_KEYS.size():
		var tw := create_tween()
		tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
		tw.tween_callback(lbl.queue_free)
		return
	lbl.text = _tr(TUTORIAL_KEYS[_tut_idx])
	lbl.visible = true
	var tw := create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.4)
	tw.tween_interval(3.0)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		_tut_idx += 1
		_tutorial_step(lbl)
	)

func _make_tile_texture() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := Color(0.78, 0.42, 0.28, 1.0)
	var grout := Color(0.42, 0.24, 0.16, 1.0)
	img.fill(base)
	var rows := 8
	var cols := 4
	var tile_h := int(float(size) / float(rows))
	var tile_w := int(float(size) / float(cols))
	for y in size:
		for x in size:
			var row := int(float(y) / float(tile_h))
			var offset := 0
			if row % 2 == 1:
				offset = int(tile_w / 2.0)
			var local_x := (x + offset) % size
			var local_y := y % tile_h
			var local_col := local_x % tile_w
			var edge := 2
			var on_grout := local_y < edge or local_y >= tile_h - edge or local_col < edge or local_col >= tile_w - edge
			if on_grout:
				img.set_pixel(x, y, grout)
			else:
				# Hafif ton varyasyonu
				var n := fmod(sin(float(x * 17 + y * 31 + row * 13)) * 43758.5453, 1.0)
				var shade := 0.96 + 0.08 * n
				img.set_pixel(x, y, Color(base.r * shade, base.g * shade, base.b * shade, 1.0))
	return ImageTexture.create_from_image(img)

func _apply_wall_textures() -> void:
	var walls := get_node_or_null("../Building/Walls")
	if walls == null:
		return
	var tex := _make_tile_texture()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.9
	mat.uv1_triplanar = true
	mat.uv1_triplanar_sharpness = 1.0
	mat.uv1_scale = Vector3(1.2, 1.2, 1.2)
	# Tüm duvar meshlerine uygula
	for wall in walls.get_children():
		for child in wall.get_children():
			if child is MeshInstance3D:
				child.material_override = mat

func _build_cooking_pot() -> void:
	var pot := StaticBody3D.new()
	pot.name = "CookingPot"
	pot.set_script(load("res://scripts/cooking_pot.gd"))
	pot.position = Vector3(3.4, 0.0, -8.2)
	add_child(pot)

func _build_basketball() -> void:
	# Mini basketbol sahası: direk + pota tahtası + çember + top
	var court := Node3D.new()
	court.name = "Basketball"

	var pole_pos := Vector3(-10.0, 0.0, -2.0)
	pole_pos.y = _get_height(pole_pos.x, pole_pos.z)
	# Çembere dönük yön (saha ortasına/spawna doğru)
	var to_center := Vector3(-pole_pos.x, 0.0, -pole_pos.z).normalized()
	var rim_pos := pole_pos + to_center * 0.55 + Vector3(0.0, 2.85, 0.0)

	# Zemin çizgisi (basit çember)
	var line_mi := MeshInstance3D.new()
	var line_mesh := TorusMesh.new()
	line_mesh.inner_radius = 1.6
	line_mesh.outer_radius = 1.62
	line_mesh.rings = 48
	line_mesh.ring_segments = 6
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.5)
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mesh.material = line_mat
	line_mi.mesh = line_mesh
	line_mi.position = Vector3(pole_pos.x + to_center.x * 1.4, pole_pos.y + 0.02, pole_pos.z + to_center.z * 1.4)
	court.add_child(line_mi)

	# Direk
	var pole := StaticBody3D.new()
	pole.position = pole_pos
	var pole_mi := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.09
	pole_mesh.height = 3.3
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.35, 0.37, 0.42)
	pole_mat.metallic = 0.6
	pole_mat.roughness = 0.4
	pole_mesh.material = pole_mat
	pole_mi.mesh = pole_mesh
	pole_mi.position.y = 1.65
	pole.add_child(pole_mi)
	var pole_col := CollisionShape3D.new()
	var pole_cs := CylinderShape3D.new()
	pole_cs.radius = 0.1
	pole_cs.height = 3.3
	pole_col.shape = pole_cs
	pole_col.position.y = 1.65
	pole.add_child(pole_col)
	court.add_child(pole)

	# Pota tahtası (çemberin arkasında)
	var board_pos := rim_pos + to_center * -0.28 + Vector3(0.0, 0.35, 0.0)
	var board := StaticBody3D.new()
	board.transform = Transform3D(Basis.looking_at(to_center, Vector3.UP), board_pos)
	var board_size := Vector3(1.15, 0.75, 0.05)
	var board_mi := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = board_size
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.92, 0.92, 0.95)
	board_mesh.material = board_mat
	board_mi.mesh = board_mesh
	board.add_child(board_mi)
	var board_col := CollisionShape3D.new()
	var board_cs := BoxShape3D.new()
	board_cs.size = board_size
	board_col.shape = board_cs
	board.add_child(board_col)
	court.add_child(board)

	# Çember (rim)
	var rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.21
	rim_mesh.outer_radius = 0.28
	rim_mesh.rings = 24
	rim_mesh.ring_segments = 10
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.95, 0.45, 0.10)
	rim_mat.metallic = 0.4
	rim_mat.roughness = 0.5
	rim_mesh.material = rim_mat
	rim.mesh = rim_mesh
	rim.position = rim_pos
	court.add_child(rim)

	# Skor bölgesi: çemberin hemen altındaki silindir; top aşağı geçerse sayı
	var score_zone := Area3D.new()
	score_zone.collision_layer = 0
	score_zone.collision_mask = 1
	var sz_col := CollisionShape3D.new()
	var sz_cs := CylinderShape3D.new()
	sz_cs.radius = 0.42
	sz_cs.height = 0.55
	sz_col.shape = sz_cs
	score_zone.add_child(sz_col)
	score_zone.position = rim_pos + Vector3(0.0, -0.32, 0.0)
	court.add_child(score_zone)
	score_zone.body_entered.connect(_on_basketball_score_zone)

	add_child(court)

	# Top: sahanın ortasında, yere yakın
	var ball := RigidBody3D.new()
	ball.set_script(load("res://scripts/basketball.gd"))
	ball.position = rim_pos + to_center * 1.3
	ball.position.y = _get_height(ball.position.x, ball.position.z) + 0.25
	add_child(ball)

	# Pota zili sesi
	var bell := AudioStreamPlayer3D.new()
	bell.stream = SFX.make_ding()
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
	var court := get_node_or_null("Basketball")
	var bell: AudioStreamPlayer3D = null
	if court:
		bell = court.get_meta("bell") as AudioStreamPlayer3D
	if bell:
		bell.play()
	score += 2
	_update_score_label()
	_show_notice(_tr("notice.basket") % 2)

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

func _spawn_girl() -> void:
	# Seren: Gül Ana'nın külübesi içinde, Gül Ana'nın yanında durur
	var pos := gul_pos + Vector3(-0.7, 0.0, -0.7)
	pos.y = _get_height(pos.x, pos.z)
	var girl: CharacterBody3D = load("res://scripts/girl_npc.gd").new()
	girl.name = "GirlNPC"
	girl.position = pos
	add_child(girl)
	girl_npc = girl

func _spawn_girl_ui() -> void:
	var ui: CanvasLayer = load("res://scripts/girl_ui.gd").new()
	ui.name = "GirlUI"
	add_child(ui)

func _spawn_npc_dialog() -> void:
	var ui: CanvasLayer = load("res://scripts/npc_dialog.gd").new()
	ui.name = "NpcDialog"
	add_child(ui)

func _spawn_merchant() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pos := _random_pos(rng)
	var merchant: CharacterBody3D = load("res://scripts/merchant.gd").new()
	merchant.name = "Merchant"
	merchant.position = pos
	add_child(merchant)

func _spawn_map_ui() -> void:
	var ui: CanvasLayer = load("res://scripts/map_overlay.gd").new()
	ui.name = "MapUI"
	add_child(ui)

func _build_house_furniture() -> void:
	# Ev içi mobilyalar (Building (0,-14) merkezli, iç alan x:-4..4, z:-18..-10)
	var chest: StaticBody3D = load("res://scripts/chest.gd").new()
	chest.name = "Chest"
	chest.position = Vector3(-2.6, 0.0, -16.8)
	add_child(chest)

	var bed: StaticBody3D = load("res://scripts/bed.gd").new()
	bed.name = "Bed"
	bed.position = Vector3(-2.6, 3.6, -16.8)
	add_child(bed)

	# Uyku karartma katmanı
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "SleepFade"
	fade_layer.layer = 20
	var fade := ColorRect.new()
	fade.name = "SleepFadeRect"
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.visible = false
	fade_layer.add_child(fade)
	add_child(fade_layer)
	_apply_house_level()
	_decorate_house_lamps()

## Ev gelişim seviyesi: mobilya görselleri + oyuncu bonusları.
## house_level 0-3; her seviye çanta +5 verir, 2. hız, 3. taş hasarı bonusu.
func _apply_house_level() -> void:
	for n in get_tree().get_nodes_in_group("house_decor"):
		if is_instance_valid(n):
			n.queue_free()
	if house_level <= 0:
		return
	var holder := Node3D.new()
	holder.name = "HouseDecor"
	holder.add_to_group("house_decor")
	add_child(holder)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	wood.roughness = 0.85
	var wood_dark := StandardMaterial3D.new()
	wood_dark.albedo_color = Color(0.3, 0.2, 0.12)
	wood_dark.roughness = 0.9
	var fabric := StandardMaterial3D.new()
	fabric.albedo_color = Color(0.55, 0.2, 0.2)
	fabric.roughness = 1.0
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.2, 0.5, 0.25)
	leaf.roughness = 0.9

	var _box := func(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		m.mesh = bm
		m.position = pos
		holder.add_child(m)
		return m

	# Seviye 1: yemek masası + tabureler (sağ duvar yanı)
	if house_level >= 1:
		_box.call(Vector3(2.9, 0.78, -12.6), Vector3(1.6, 0.08, 0.9), wood)
		for lx in [-0.6, 0.6]:
			_box.call(Vector3(2.9 + lx, 0.36, -12.6), Vector3(0.08, 0.72, 0.08), wood_dark)
		_box.call(Vector3(2.2, 0.25, -12.6), Vector3(0.4, 0.5, 0.4), wood_dark)
		_box.call(Vector3(3.5, 0.25, -12.6), Vector3(0.4, 0.5, 0.4), wood_dark)
	# Seviye 2: kitaplık + halı
	if house_level >= 2:
		_box.call(Vector3(-3.6, 1.0, -11.9), Vector3(0.5, 2.0, 1.4), wood_dark)
		for i in 3:
			_box.call(Vector3(-3.6, 0.55 + i * 0.55, -11.9), Vector3(0.54, 0.06, 1.3), wood)
		_box.call(Vector3(0.0, 0.02, -14.0), Vector3(3.2, 0.04, 2.2), fabric)
	# Seviye 3: avize + saksı bitkisi + şömine önlüğü
	if house_level >= 3:
		_box.call(Vector3(0.0, 2.7, -14.0), Vector3(0.7, 0.1, 0.7), wood_dark)
		_box.call(Vector3(0.0, 2.45, -14.0), Vector3(0.12, 0.4, 0.12), leaf)
		_box.call(Vector3(3.8, 0.3, -16.5), Vector3(0.5, 0.6, 0.5), wood_dark)
		_box.call(Vector3(3.8, 0.75, -16.5), Vector3(0.3, 0.3, 0.3), leaf)

	var player := get_node_or_null("Player")
	if player:
		player.bag_capacity = 30 + house_level * 5
		player.move_speed_mult = 1.0 + house_level * 0.05
		player.stone_power_mult = 1.0 + (0.15 if house_level >= 3 else 0.0)
		if player.has_method("_update_bag_ui"):
			player._update_bag_ui()

func _decorate_house_lamps() -> void:
	var lamp_names := ["Building/Lights/RoomLight", "Building/Lights/AtticLight"]
	for path in lamp_names:
		var light := get_node_or_null(path) as Node3D
		if light == null:
			continue
		if light.get_node_or_null("LampBulb") != null:
			continue
		var bulb := MeshInstance3D.new()
		bulb.name = "LampBulb"
		var m := SphereMesh.new()
		m.radius = 0.12
		m.height = 0.24
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.95, 0.8)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.9, 0.6)
		mat.emission_energy_multiplier = 1.8
		m.material = mat
		bulb.mesh = m
		light.add_child(bulb)

func sleep_night() -> void:
	var sleep_hours := randf_range(4.0, 8.0)
	time_of_day += sleep_hours / 24.0
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day_count += 1
		_on_new_day()
	# Uyku sırasında geçen süre kadar tarlaları büyüt
	var grow_seconds := (sleep_hours / 24.0) * day_duration
	for n in get_tree().get_nodes_in_group("farm_plots"):
		if n != null and is_instance_valid(n) and n.has_method("advance_growth"):
			n.advance_growth(grow_seconds)
	if day_label:
		day_label.text = _tr("hud.day") % day_count
	if clock_label:
		var total_mins := int(time_of_day * 24.0 * 60.0)
		clock_label.text = _tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60]
	_show_notice(_tr("notice.sleep") % day_count)

func _update_fire_label() -> void:
	if fire_label:
		fire_label.text = _tr("hud.fire") % [remaining_fires, total_fires]
	if mission_label and remaining_fires == 0 and total_fires > 0:
		mission_label.text = _tr("hud.mission_done")

func _setup_targets() -> void:
	var targets_node := get_node_or_null("Targets")
	if targets_node == null:
		return
	var target_script := load("res://scripts/target.gd")
	for child in targets_node.get_children():
		if child is RigidBody3D:
			child.set_script(target_script)

func _is_in_water(x: float, z: float) -> bool:
	var lake_dist := Vector2(x + 28.0, z + 24.0).length()
	if lake_dist < 6.5:
		return true
	var river_x := 24.0 + sin(z * 0.07) * 5.0
	if absf(x - river_x) < 2.0:
		return true
	return false

func _is_in_lake(x: float, z: float) -> bool:
	var lake_dist := Vector2(x + 28.0, z + 24.0).length()
	return lake_dist < 6.5

func _get_height(x: float, z: float) -> float:
	# Keep area around player spawn (0,0) and building (0,-14) flat
	var dist_spawn := Vector2(x, z).length()
	var dist_house := Vector2(x, z + 14.0).length()
	var flat_factor := clampf((dist_spawn - 4.0) / 5.0, 0.0, 1.0)
	flat_factor = minf(flat_factor, clampf((dist_house - 7.0) / 5.0, 0.0, 1.0))
	var h := noise.get_noise_2d(x, z) * hill_height * flat_factor + 0.2
	var lake_dist := Vector2(x + 28.0, z + 24.0).length()
	var river_dist := absf(x - (24.0 + sin(z * 0.07) * 5.0))
	if lake_dist < 8.0:
		var t := clampf((8.0 - lake_dist) / 2.5, 0.0, 1.0)
		h = lerpf(h, -2.35, t)
	if river_dist < 3.0:
		var t := clampf((3.0 - river_dist) / 1.5, 0.0, 1.0)
		h = lerpf(h, -1.0, t)
	var edge_dist := maxf(absf(x), absf(z))
	if edge_dist > 55.0:
		var mt := clampf((edge_dist - 55.0) / 15.0, 0.0, 1.0)
		h += mt * mt * (14.0 + absf(noise.get_noise_2d(x * 1.5, z * 1.5)) * 10.0)
	# Su yatakları dışında arazi su düzleminin (-0.35) altına inmesin:
	# karada rastgele su birikintisi/glitch olmasın
	if lake_dist >= 8.0 and river_dist >= 3.0:
		h = maxf(h, -0.1)
	# Şelale kaynağı: nehrin kuzey ucu (z<-55) dağlarda dik bir kaynağa dönüşür
	if river_dist < 4.5 and z < -55.0:
		var ct := clampf((-55.0 - z) / 3.0, 0.0, 1.0)
		var cw := clampf((4.5 - river_dist) / 1.5, 0.0, 1.0)
		h = lerpf(h, -1.0 + ct * ct * 7.5, cw)
	return h

func _is_on_road(x: float, z: float) -> bool:
	# Main path from spawn (0, 2) to house door (0, -10) and branching
	if absf(x - sin(z * 0.15) * 1.2) < 1.3 and z > -11.0 and z < 16.0:
		return true
	if absf(z - cos(x * 0.12) * 1.5 - 2.0) < 1.2 and x > -18.0 and x < 18.0:
		return true
	return false

func _create_ground_texture() -> ImageTexture:
	var res := 256
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var tex_noise := FastNoiseLite.new()
	tex_noise.seed = 101
	tex_noise.frequency = 0.15

	for py in res:
		for px in res:
			var wx := (float(px) / res - 0.5) * terrain_size
			var wz := (float(py) / res - 0.5) * terrain_size
			var n := tex_noise.get_noise_2d(wx, wz) * 0.06
			var edge_dist := maxf(absf(wx), absf(wz))
			if edge_dist > 52.0:
				# Dağlık kenar: yeşil → kaya grisi → zirvede kar beyazı
				var rock_t := clampf((edge_dist - 56.0) / 8.0, 0.0, 1.0)
				var snow_t := clampf((edge_dist - 63.0) / 6.0, 0.0, 1.0)
				var gcol := Color(0.17 + n, 0.40 + n, 0.14 + n)
				var rcol := Color(0.36 + n * 0.5, 0.34 + n * 0.5, 0.31 + n * 0.5)
				var scol := Color(0.90 + n * 0.3, 0.93 + n * 0.3, 0.97 + n * 0.3)
				img.set_pixel(px, py, gcol.lerp(rcol, rock_t * 0.8).lerp(scol, snow_t * 0.9))
			elif _is_in_water(wx, wz):
				img.set_pixel(px, py, Color(0.52 + n, 0.45 + n, 0.32 + n))
			elif _is_on_road(wx, wz):
				img.set_pixel(px, py, Color(0.46 + n, 0.39 + n, 0.29 + n))
			else:
				img.set_pixel(px, py, Color(0.24 + n, 0.42 + n, 0.20 + n))

	return ImageTexture.create_from_image(img)

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step := terrain_size / float(subdivisions)
	var half := terrain_size * 0.5

	for gz in subdivisions:
		for gx in subdivisions:
			var x0 := -half + gx * step
			var x1 := x0 + step
			var z0 := -half + gz * step
			var z1 := z0 + step

			var p00 := Vector3(x0, _get_height(x0, z0), z0)
			var p10 := Vector3(x1, _get_height(x1, z0), z0)
			var p01 := Vector3(x0, _get_height(x0, z1), z1)
			var p11 := Vector3(x1, _get_height(x1, z1), z1)

			var u0 := float(gx) / subdivisions
			var u1 := float(gx + 1) / subdivisions
			var v0 := float(gz) / subdivisions
			var v1 := float(gz + 1) / subdivisions

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	st.generate_normals()
	var mesh := st.commit()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _create_ground_texture()
	mat.roughness = 0.95
	mesh.surface_set_material(0, mat)

	var body := StaticBody3D.new()
	body.name = "Terrain"
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)

	# Occluder for terrain
	var occluder := OccluderInstance3D.new()
	occluder.add_child(mi.duplicate())
	body.add_child(occluder)
	add_child(body)

func _build_water() -> void:
	var wmi := MeshInstance3D.new()
	wmi.name = "Water"
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(terrain_size, terrain_size)
	pmesh.subdivide_width = 96
	pmesh.subdivide_depth = 96
	var wmat := ShaderMaterial.new()
	wmat.shader = _water_shader()
	pmesh.material = wmat
	wmi.mesh = pmesh
	wmi.position.y = -0.35
	add_child(wmi)

	var water_stream := SFX.make_water_loop()
	for wpos in [Vector3(-28.0, 0.0, -24.0), Vector3(24.0, 0.0, -10.0)]:
		var wa := AudioStreamPlayer3D.new()
		wa.stream = water_stream
		wa.position = wpos
		wa.max_distance = 18.0
		wa.volume_db = -12.0
		wa.autoplay = true
		add_child(wa)

func _build_bridge() -> void:
	# Eve yakın nehir geçişi: z=-17'de nehir merkezi x≈19.4
	var z := -17.0
	var rx := 24.0 + sin(z * 0.07) * 5.0
	var deck_y := 0.55
	var deck_half_len := 3.5
	var ramp_len := 3.4
	var width := 2.4
	var body := StaticBody3D.new()
	body.name = "Bridge"
	add_child(body)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.3, 0.18)
	wood_mat.roughness = 0.9
	var dark_wood_mat := StandardMaterial3D.new()
	dark_wood_mat.albedo_color = Color(0.3, 0.2, 0.12)
	dark_wood_mat.roughness = 0.95

	# Ana kiriş
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(deck_half_len * 2.0, 0.18, 0.18)
	bm.material = dark_wood_mat
	beam.mesh = bm
	beam.position = Vector3(rx, deck_y - 0.16, z)
	body.add_child(beam)

	# Tahta döşeme (9 plank, yürüyüş yönüne dik)
	for i in 9:
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.72, 0.07, width)
		pm.material = wood_mat
		plank.mesh = pm
		plank.position = Vector3(rx - deck_half_len + 0.4 + i * 0.78, deck_y + 0.02, z)
		body.add_child(plank)

	# Korkuluklar + direkler
	for sz in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(deck_half_len * 2.0, 0.07, 0.07)
		rm.material = dark_wood_mat
		rail.mesh = rm
		rail.position = Vector3(rx, deck_y + 0.55, z + sz * (width * 0.5 - 0.06))
		body.add_child(rail)
		for sx in [-1, 1]:
			var rp := MeshInstance3D.new()
			var rpm := BoxMesh.new()
			rpm.size = Vector3(0.08, 0.6, 0.08)
			rpm.material = dark_wood_mat
			rp.mesh = rpm
			rp.position = Vector3(rx + sx * (deck_half_len - 0.15), deck_y + 0.28, z + sz * (width * 0.5 - 0.06))
			body.add_child(rp)

	# Suya inen ayaklar
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.22, 0.15, 0.1)
	post_mat.roughness = 1.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pom := CylinderMesh.new()
			pom.top_radius = 0.11
			pom.bottom_radius = 0.13
			pom.height = 2.4
			pom.material = post_mat
			post.mesh = pom
			post.position = Vector3(rx + sx * (deck_half_len - 0.3), deck_y - 1.0, z + sz * (width * 0.5 - 0.2))
			body.add_child(post)

	# Çarpışma: ana güverte
	var deck_col := CollisionShape3D.new()
	var dcs := BoxShape3D.new()
	dcs.size = Vector3(deck_half_len * 2.0, 0.2, width)
	deck_col.shape = dcs
	deck_col.position = Vector3(rx, deck_y, z)
	body.add_child(deck_col)

	# Çarpışma: iki eğimli rampa — uçlar arazi yüksekliğine oturtulup hafifçe gömülür
	for dir in [-1.0, 1.0]:
		var end_x: float = rx + float(dir) * (deck_half_len + ramp_len)
		var ground_y: float = _get_height(end_x, z)
		var outer_y := maxf(ground_y - 0.06, -0.2)
		var rise_i := deck_y - outer_y
		var angle_i := atan2(rise_i, ramp_len)
		var ramp_center_x: float = rx + float(dir) * (deck_half_len + ramp_len * 0.5)
		var ramp_col := CollisionShape3D.new()
		var rcs := BoxShape3D.new()
		rcs.size = Vector3(ramp_len + 0.3, 0.15, width)
		ramp_col.shape = rcs
		ramp_col.position = Vector3(ramp_center_x, (deck_y + outer_y) * 0.5, z)
		ramp_col.rotation.z = -float(dir) * angle_i
		body.add_child(ramp_col)
		# Rampa tahtaları (görsel)
		var steps := 4
		for i in steps:
			var t := float(i) / float(steps - 1)
			var px: float = rx + float(dir) * (deck_half_len + t * ramp_len)
			var py: float = lerpf(deck_y, outer_y, t) + 0.04
			var step_plank := MeshInstance3D.new()
			var spm := BoxMesh.new()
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
	var z_top := -58.7   # üst dudak (yüksek taraf, kuzey)
	var z_bot := -55.9   # alt uç (nehir suyu seviyesi)
	var z_mid := (z_top + z_bot) * 0.5
	var rx := 24.0 + sin(z_mid * 0.07) * 5.0
	var h_top := _get_height(rx, z_top)
	var h_bot := _get_height(rx, z_bot)
	var run := z_bot - z_top
	var drop := h_top - h_bot
	var theta := atan2(drop, run)              # yüzeyin yatayla açısı
	var face_len := sqrt(run * run + drop * drop) + 1.6  # uçlar kayaya/ suya gömünsün
	var center := Vector3(rx, (h_top + h_bot) * 0.5, z_mid)
	var normal := Vector3(0.0, cos(theta), sin(theta))  # güney (+z) ve hafif yukarı bakan yüzey normali
	center += normal * 0.3                     # yüzeyle çakışmayı önle

	var fall_mat := ShaderMaterial.new()
	fall_mat.shader = _waterfall_shader()
	var stream_mat := ShaderMaterial.new()
	stream_mat.shader = _stream_shader()

	# Ana perde: kaya yüzeyine paralel, akan shader'lı
	var fall := MeshInstance3D.new()
	fall.name = "Waterfall"
	var fm := PlaneMesh.new()
	fm.size = Vector2(4.4, face_len)
	fm.subdivide_width = 16
	fm.subdivide_depth = 36
	fm.material = fall_mat
	fall.mesh = fm
	fall.position = center
	fall.rotation.x = theta
	add_child(fall)

	# Önünde ikinci, daha dar ve parlak perde (derinlik hissi)
	var fall2 := MeshInstance3D.new()
	fall2.name = "WaterfallCore"
	var fm2 := PlaneMesh.new()
	fm2.size = Vector2(2.4, face_len * 0.94)
	fm2.subdivide_width = 10
	fm2.subdivide_depth = 28
	fm2.material = fall_mat
	fall2.mesh = fm2
	fall2.position = center + normal * 0.22
	fall2.rotation.x = theta
	add_child(fall2)

	# Düşüş ağzı: nehir yüzeyine yayılan hareketli su bandı (şelale->nehir birleşimi)
	var apron_z := z_bot + 0.4
	for i in 3:
		var az := apron_z + float(i) * 1.5
		var ax := 24.0 + sin(az * 0.07) * 5.0
		var seg := MeshInstance3D.new()
		seg.name = "FallsApron"
		var am := PlaneMesh.new()
		am.size = Vector2(2.8, 1.7)
		am.material = stream_mat
		seg.mesh = am
		seg.position = Vector3(ax, -0.335, az)
		add_child(seg)

	# Kaynak akıntısı: şelalenin üstündeki dağ yatağında akan ince su şeridi
	for i in 6:
		var zc := -59.2 - float(i) * 1.45
		var xc := 24.0 + sin(zc * 0.07) * 5.0
		var seg_len := 1.7
		var h_n := _get_height(xc, zc - seg_len * 0.5)
		var h_s := _get_height(xc, zc + seg_len * 0.5)
		var seg := MeshInstance3D.new()
		seg.name = "SourceStream"
		var sm := PlaneMesh.new()
		sm.size = Vector2(2.3, seg_len + 0.4)
		sm.material = stream_mat
		seg.mesh = sm
		seg.position = Vector3(xc, (h_n + h_s) * 0.5 + 0.07, zc)
		seg.rotation.x = atan2(h_n - h_s, seg_len)
		add_child(seg)

	# Çarpma noktası: yukarı sıçrayan su parçacıkları
	var splash := GPUParticles3D.new()
	splash.name = "FallsSplash"
	splash.amount = 70
	splash.lifetime = 0.85
	splash.position = Vector3(rx, -0.1, z_bot + 0.9)
	var pm := ParticleProcessMaterial.new()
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
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.05
	drop_mesh.height = 0.1
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 4
	splash.draw_pass_1 = drop_mesh
	add_child(splash)

	# Dibinde köpük tabakası
	var foam := MeshInstance3D.new()
	foam.name = "FallsFoam"
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = 3.6
	fmesh.bottom_radius = 4.1
	fmesh.height = 0.06
	fmesh.radial_segments = 20
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.55)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.roughness = 0.6
	fmesh.material = foam_mat
	foam.mesh = fmesh
	foam.position = Vector3(rx, -0.32, z_bot + 0.7)
	add_child(foam)

	# Dudak kenarlarında kayalar
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in 3:
		var side := -1.0 if i == 0 else 1.0
		var bx := rx + side * rng.randf_range(3.6, 4.6)
		var bz := z_top + rng.randf_range(-0.6, 0.6)
		var rock := StaticBody3D.new()
		rock.position = Vector3(bx, _get_height(bx, bz), bz)
		var rm := Models.build_rock(rng, rng.randf_range(0.5, 0.9))
		rm.position.y = 0.15
		rock.add_child(rm)
		add_child(rock)

	# Şelale sesi
	var fall_audio := AudioStreamPlayer3D.new()
	fall_audio.stream = SFX.make_water_loop()
	fall_audio.position = Vector3(rx, 1.5, z_mid)
	fall_audio.max_distance = 30.0
	fall_audio.volume_db = -6.0
	fall_audio.autoplay = true
	add_child(fall_audio)

	# Şelale dibinde (kıyıda, su üstünde) minik altın hazine sandığı
	var chest_x := rx + 2.6
	var chest_z := z_bot + 2.0
	var wchest := StaticBody3D.new()
	wchest.name = "WaterfallChest"
	wchest.set_script(load("res://scripts/waterfall_chest.gd"))
	wchest.position = Vector3(chest_x, maxf(_get_height(chest_x, chest_z), -0.15), chest_z)
	wchest.rotation_degrees.y = -35.0
	add_child(wchest)

static func _waterfall_shader() -> Shader:
	var sh := Shader.new()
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

static func _stream_shader() -> Shader:
	var sh := Shader.new()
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

static func _water_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.30, 0.68, 0.88);
uniform vec3 deep_color : source_color = vec3(0.05, 0.30, 0.55);
uniform float wave_height = 0.045;
uniform float wave_speed = 1.4;
uniform float base_alpha = 0.78;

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
	NORMAL = normalize(NORMAL + ripple);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	ALBEDO = mix(deep_color, shallow_color, fres);
	float sparkle = smoothstep(0.985, 1.0, r2 * r3);
	EMISSION = vec3(0.9, 0.95, 1.0) * sparkle * 0.6;
	ALPHA = base_alpha * (0.8 + 0.2 * fres);
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
	METALLIC = 0.0;
}
"""
	return sh

func _random_pos(rng: RandomNumberGenerator) -> Vector3:
	for _i in 25:
		var x := rng.randf_range(-58.0, 58.0)
		var z := rng.randf_range(-58.0, 58.0)
		if Vector2(x, z).length() < 5.0:
			continue
		if Vector2(x, z + 14.0).length() < 8.5:
			continue
		if _is_on_road(x, z) or _is_in_water(x, z):
			continue
		# Şelale kaynağı bölgesi: yatak ve düşey kaya yüzü
		var falls_rx := 24.0 + sin(z * 0.07) * 5.0
		if z < -53.5 and absf(x - falls_rx) < 7.5:
			continue
		# Yemek potası çevresi ağaçsız kalsın
		if Vector2(x - 3.4, z + 8.2).length() < 5.0:
			continue
		return Vector3(x, _get_height(x, z), z)
	# Son çare: kısıtları gevşet — yine de merkez bölge ve su kontrolü korunur
	for _i in 25:
		var x := rng.randf_range(-58.0, 58.0)
		var z := rng.randf_range(-58.0, 58.0)
		if Vector2(x, z).length() < 5.0 or _is_in_water(x, z):
			continue
		return Vector3(x, _get_height(x, z), z)
	return Vector3(12.0, _get_height(12.0, 12.0), 12.0)

func _spawn_trees(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202

	var trunk_mat := ShaderMaterial.new()
	trunk_mat.shader = load("res://shaders/bark.gdshader")
	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = load("res://shaders/foliage.gdshader")

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.2
	trunk_mesh.bottom_radius = 0.28
	trunk_mesh.height = 2.2
	trunk_mesh.material = trunk_mat

	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.0
	leaf_mesh.height = 1.8
	leaf_mesh.material = leaf_mat
	var grove_centers: Array[Vector3] = []
	for g in 7:
		grove_centers.append(_random_pos(rng))

	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = count

	var leaf_mm := MultiMesh.new()
	leaf_mm.transform_format = MultiMesh.TRANSFORM_3D
	leaf_mm.mesh = leaf_mesh
	leaf_mm.instance_count = count

	var tree_script := load("res://scripts/tree_wood.gd")
	for i in count:
		var pos: Vector3
		if rng.randf() < 0.72 and not grove_centers.is_empty():
			var grove := grove_centers[rng.randi() % grove_centers.size()]
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.8, 7.0)
			var gx := grove.x + cos(a) * r
			var gz := grove.z + sin(a) * r
			pos = Vector3(gx, _get_height(gx, gz), gz)
			if _is_on_road(gx, gz) or _is_in_water(gx, gz) or Vector2(gx - 3.4, gz + 8.2).length() < 5.0:
				pos = _random_pos(rng)
		else:
			pos = _random_pos(rng)
		tree_positions.append(pos)
		var leaf_radius := rng.randf_range(1.1, 1.5) # RNG sırasını koru

		var tree := StaticBody3D.new()
		tree.set_script(tree_script)
		tree.position = pos
		var tree_yaw := rng.randf_range(0.0, TAU)
		tree.rotation.y = tree_yaw

		var col := CollisionShape3D.new()
		var cshape := CylinderShape3D.new()
		cshape.radius = 0.28
		cshape.height = 2.2
		col.shape = cshape
		col.position.y = 1.1
		tree.add_child(col)
		add_child(tree)

		var trunk_t := Transform3D(Basis(Vector3.UP, tree_yaw), pos + Vector3(0.0, 1.1, 0.0))
		trunk_mm.set_instance_transform(i, trunk_t)

		var leaf_t := Transform3D(Basis(Vector3.UP, tree_yaw).scaled(Vector3.ONE * leaf_radius), pos + Vector3(0.0, 2.6, 0.0))
		leaf_mm.set_instance_transform(i, leaf_t)

	var trunks := MultiMeshInstance3D.new()
	trunks.name = "TreeTrunks"
	trunks.multimesh = trunk_mm
	trunks.visibility_range_end = 95.0
	add_child(trunks)

	var leaves := MultiMeshInstance3D.new()
	leaves.name = "TreeLeaves"
	leaves.multimesh = leaf_mm
	leaves.visibility_range_end = 95.0
	add_child(leaves)

func _spawn_rocks(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 303

	for i in count:
		var pos := _random_pos(rng)
		var rock := StaticBody3D.new()
		rock.position = pos
		rock.rotation.y = rng.randf_range(0.0, TAU)

		var s := rng.randf_range(0.4, 1.1)
		var rock_model := Models.build_rock(rng, 0.6)
		rock_model.scale = Vector3(s * 1.2, s * 0.7, s)
		# Kayayı zemine göm: merkezini alçalt, hafif eğ ki havada durmasın
		rock_model.position.y = s * 0.02
		rock_model.rotation.x = rng.randf_range(-0.18, 0.18)
		rock_model.rotation.z = rng.randf_range(-0.18, 0.18)
		rock.add_child(rock_model)

		var col := CollisionShape3D.new()
		var cshape := SphereShape3D.new()
		cshape.radius = 0.5 * s
		col.shape = cshape
		col.position.y = s * 0.1
		rock.add_child(col)

		add_child(rock)

func _spawn_water_stones(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 40:
		attempts += 1
		var x := rng.randf_range(-58.0, 58.0)
		var z := rng.randf_range(-58.0, 58.0)
		if _is_in_water(x, z) or _is_on_road(x, z):
			continue
		var lake_dist := Vector2(x + 28.0, z + 24.0).length()
		var river_x := 24.0 + sin(z * 0.07) * 5.0
		var river_dist := absf(x - river_x)
		var near_lake := lake_dist >= 6.5 and lake_dist < 9.5
		var near_river := river_dist >= 2.0 and river_dist < 4.8
		if not near_lake and not near_river:
			continue
		if Vector2(x, z).length() < 5.0 or Vector2(x, z + 14.0).length() < 8.5:
			continue
		var pos := Vector3(x, _get_height(x, z), z)
		var stone := StaticBody3D.new()
		stone.position = pos
		stone.rotation.y = rng.randf_range(0.0, TAU)
		var s := rng.randf_range(0.12, 0.32)
		var stone_model: Node3D
		if rng.randf() < 0.35:
			stone_model = Models.build_rock(rng, s)
		else:
			stone_model = Models.build_stone(rng, s)
		stone_model.rotation.x = rng.randf_range(-0.4, 0.4)
		stone_model.rotation.z = rng.randf_range(-0.4, 0.4)
		stone_model.position.y = s * 0.35
		stone.add_child(stone_model)

		var col := CollisionShape3D.new()
		var cshape := SphereShape3D.new()
		cshape.radius = s * 0.9
		col.shape = cshape
		col.position.y = s * 0.35
		stone.add_child(col)

		add_child(stone)
		placed += 1

func _ensure_second_floor_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "SecondFloorSafetyCollider"
	var parts := [
		[Vector3(-1.0, 3.5, -14.0), Vector3(6.0, 0.2, 8.0)],
		[Vector3(3.0, 3.5, -11.0), Vector3(2.0, 0.2, 2.0)],
		[Vector3(3.0, 3.5, -17.4), Vector3(2.0, 0.2, 1.2)],
	]
	for p in parts:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = p[1]
		col.shape = box
		col.position = p[0]
		body.add_child(col)
	add_child(body)

func _build_charging_pod() -> void:
	var pod := StaticBody3D.new()
	pod.name = "ChargingPod"
	# Evin önünde, kapının solu: z=-10 cephe duvarının dışında, x=-1.7
	pod.position = Vector3(-1.7, _get_height(-1.7, -8.6) + 0.06, -8.6)

	var mi := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.7
	cmesh.bottom_radius = 0.75
	cmesh.height = 0.12
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.1, 0.85, 0.45)
	pmat.emission_enabled = true
	pmat.emission = Color(0.1, 0.85, 0.45)
	pmat.emission_energy_multiplier = 1.5
	cmesh.material = pmat
	mi.mesh = cmesh
	pod.add_child(mi)

	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 0.75
	cshape.height = 0.12
	col.shape = cshape
	pod.add_child(col)

	add_child(pod)

func _give_npc_rabbit_quest() -> void:
	if cave_npc and cave_npc.has_method("is_npc_alerted") and cave_npc.is_npc_alerted():
		_show_notice(_tr("notice.npc_angry"))
		return
	if npc_quest_done_day == day_count or npc_quest_day == day_count:
		_show_notice(_tr("notice.npc_hello"))
		return
	current_quest = {"id":"npc_rabbit","name_key":"quest.npc_rabbit","event":"rabbit_kill","target":3,"reward":80}
	quest_progress = 0
	npc_quest_day = day_count
	_update_quest_label()
	_show_notice(_tr("notice.npc_quest"))

func _build_cave_npc() -> void:
	var base_x := -52.0
	var base_z := -48.0
	var base_y := _get_height(base_x, base_z)
	var pos := Vector3(base_x, base_y, base_z)

	# Magara girisi
	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.03, 0.03, 0.04)
	dark_mat.roughness = 1.0

	var cave := Node3D.new()
	cave.name = "CaveEntrance"
	cave.position = pos
	add_child(cave)

	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(2.2, 2.0, 0.4)
	hm.material = dark_mat
	hole.mesh = hm
	hole.position = Vector3(0.0, 1.0, -0.4)
	cave.add_child(hole)

	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(3.0, 0.8, 1.8)
	tm.material = rock_mat
	top.mesh = tm
	top.position = Vector3(0.0, 2.2, 0.2)
	top.rotation.z = deg_to_rad(-4.0)
	cave.add_child(top)

	for sx in [-1.5, 1.5]:
		var side := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(1.0, 2.4, 1.8)
		sm.material = rock_mat
		side.mesh = sm
		side.position = Vector3(sx, 1.1, 0.2)
		side.rotation.z = deg_to_rad(8.0 * signf(sx))
		cave.add_child(side)
		# Yan kayalara çarpışma: hayvanlar/NPC'ler mağara cephesinden geçemez
		var rock_col := StaticBody3D.new()
		var rcs := CollisionShape3D.new()
		var rbox := BoxShape3D.new()
		rbox.size = Vector3(1.0, 2.4, 1.8)
		rcs.shape = rbox
		rcs.position = Vector3(sx, 1.1, 0.2)
		rock_col.add_child(rcs)
		cave.add_child(rock_col)

	var floor_stone := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(2.8, 0.2, 1.8)
	fm.material = rock_mat
	floor_stone.mesh = fm
	floor_stone.position = Vector3(0.0, 0.05, 0.2)
	cave.add_child(floor_stone)

	# NPC (oturan figür)
	var npc := StaticBody3D.new()
	npc.name = "CaveNPC"
	npc.set_script(load("res://scripts/cave_npc.gd"))
	cave_npc_day_pos = pos + Vector3(2.3, 0.0, 1.2)
	cave_npc_home_pos = pos + Vector3(0.0, 0.15, -0.55)
	npc.position = cave_npc_day_pos
	npc.rotation.y = deg_to_rad(-35.0)
	add_child(npc)
	cave_npc = npc
	npc.add_to_group("arena_npc")
	var sirin_chest: StaticBody3D = load("res://scripts/chest.gd").new()
	sirin_chest.name = "SirinChest"
	# Sandığı mağara duvarından ve NPC'nin çarpışma alanından açıkta tut.
	sirin_chest.position = pos + Vector3(4.1, 0.0, 1.9)
	add_child(sirin_chest)

	var body_mat := MD.fabric_material(Color(0.25, 0.35, 0.55), 0.9)
	var skin_mat := MD.skin_material(Color(0.85, 0.72, 0.58), 0.72)
	var pants_mat := MD.fabric_material(Color(0.25, 0.22, 0.2), 0.95)

	var leg_l := MeshInstance3D.new()
	var llm := BoxMesh.new(); llm.size = Vector3(0.18, 0.35, 0.45); llm.material = pants_mat
	leg_l.mesh = llm; leg_l.position = Vector3(-0.12, 0.25, 0.15); npc.add_child(leg_l)
	var leg_r := MeshInstance3D.new()
	var lrm := BoxMesh.new(); lrm.size = Vector3(0.18, 0.35, 0.45); lrm.material = pants_mat
	leg_r.mesh = lrm; leg_r.position = Vector3(0.12, 0.25, 0.15); npc.add_child(leg_r)
	var torso := MeshInstance3D.new()
	var tm2 := BoxMesh.new(); tm2.size = Vector3(0.42, 0.5, 0.22); tm2.material = body_mat
	torso.mesh = tm2; torso.position = Vector3(0.0, 0.62, 0.0); torso.rotation.x = deg_to_rad(-10.0); npc.add_child(torso)
	# Şirin Dayı'nın kolları ve ayakları; script bunları hafifçe animasyonlar.
	for sx in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new(); arm_mesh.radius = 0.055; arm_mesh.height = 0.42; arm_mesh.material = body_mat
		arm.mesh = arm_mesh; arm.name = "ArmLeft" if sx < 0.0 else "ArmRight"
		arm.position = Vector3(0.28 * sx, 0.68, 0.0); npc.add_child(arm)
		var foot := MeshInstance3D.new()
		var foot_mesh := BoxMesh.new(); foot_mesh.size = Vector3(0.16, 0.12, 0.34); foot_mesh.material = pants_mat
		foot.mesh = foot_mesh; foot.name = "FootLeft" if sx < 0.0 else "FootRight"
		foot.position = Vector3(0.13 * sx, 0.08, 0.15); npc.add_child(foot)
	var head := MeshInstance3D.new()
	var hmesh := SphereMesh.new(); hmesh.radius = 0.16; hmesh.height = 0.32; hmesh.material = skin_mat
	head.mesh = hmesh; head.position = Vector3(0.0, 1.02, -0.02); npc.add_child(head)

	# Gözler (katmanlı)
	for sx in [-0.05, 0.05]:
		MD.add_eye(npc, "Eye%s" % ("L" if sx < 0.0 else "R"), Vector3(sx, 1.05, 0.13), 0.028)

	var name_label := Label3D.new()
	name_label.text = _tr("girl.name")
	name_label.position = Vector3(0.0, 1.35, 0.0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.font_size = 28
	name_label.modulate = Color(1.0, 0.95, 0.8)
	npc.add_child(name_label)

	# Sakal
	var beard_mat := StandardMaterial3D.new()
	beard_mat.albedo_color = Color(0.18, 0.14, 0.12)
	beard_mat.roughness = 1.0
	var beard := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.14, 0.14, 0.08)
	bmesh.material = beard_mat
	beard.mesh = bmesh
	beard.position = Vector3(0.0, 0.93, 0.12)
	npc.add_child(beard)
	# Burun, kaş, kulak, saç ve kemer detayları
	var nose := MeshInstance3D.new()
	var nmesh := SphereMesh.new(); nmesh.radius = 0.028; nmesh.height = 0.056; nmesh.material = skin_mat
	nose.mesh = nmesh; nose.position = Vector3(0.0, 1.0, 0.16); npc.add_child(nose)
	var brow_mat := StandardMaterial3D.new()
	brow_mat.albedo_color = Color(0.2, 0.16, 0.12)
	for sx in [-0.055, 0.055]:
		var brow := MeshInstance3D.new()
		var brm := BoxMesh.new(); brm.size = Vector3(0.06, 0.012, 0.02); brm.material = brow_mat
		brow.mesh = brm; brow.position = Vector3(sx, 1.09, 0.145); npc.add_child(brow)
		var ear := MeshInstance3D.new()
		var eam := SphereMesh.new(); eam.radius = 0.03; eam.height = 0.06; eam.material = skin_mat
		ear.mesh = eam; ear.position = Vector3(0.17 * signf(sx), 1.02, -0.01); npc.add_child(ear)
	var hair := MeshInstance3D.new()
	var hairm := SphereMesh.new(); hairm.radius = 0.165; hairm.height = 0.2; hairm.material = beard_mat
	hair.mesh = hairm; hair.position = Vector3(0.0, 1.13, -0.02); hair.scale = Vector3(1.0, 0.55, 1.0); npc.add_child(hair)
	var belt := MeshInstance3D.new()
	var belt_m := BoxMesh.new(); belt_m.size = Vector3(0.44, 0.06, 0.24); belt_m.material = StandardMaterial3D.new()
	(belt_m.material as StandardMaterial3D).albedo_color = Color(0.2, 0.14, 0.1)
	belt.mesh = belt_m; belt.position = Vector3(0.0, 0.45, 0.0); npc.add_child(belt)
	for sx in [-1.0, 1.0]:
		var hand := MeshInstance3D.new()
		var hand_m := SphereMesh.new(); hand_m.radius = 0.045; hand_m.height = 0.09; hand_m.material = skin_mat
		hand.mesh = hand_m; hand.position = Vector3(0.33 * sx, 0.48, 0.1); npc.add_child(hand)

	var seat := MeshInstance3D.new()
	var sm2 := BoxMesh.new(); sm2.size = Vector3(0.5, 0.35, 0.45); sm2.material = rock_mat
	seat.mesh = sm2; seat.position = Vector3(0.0, 0.17, -0.05); npc.add_child(seat)

	var area := Area3D.new()
	area.name = "CaveNPCQuestArea"
	area.position = pos + Vector3(1.5, 0.0, 1.5)
	add_child(area)
	cave_npc_area = area
	var acol := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = 3.2
	acol.shape = ash
	acol.position = Vector3(0, 1.0, 0)
	area.add_child(acol)
	area.body_entered.connect(func(body: Node) -> void:
		if body == null or not body.has_method("collect_meat"):
			return
		_give_npc_rabbit_quest()
	)

	# Magara gecidi: 3 tavsan avlandiktan sonra boss arenasina goturur
	cave_front_pos = pos + Vector3(0.0, 0.0, 2.6)
	cave_passage_area = Area3D.new()
	cave_passage_area.name = "CavePassage"
	cave_passage_area.position = pos + Vector3(0.0, 1.1, 1.2)
	add_child(cave_passage_area)
	var pcol := CollisionShape3D.new()
	var ps := SphereShape3D.new()
	ps.radius = 1.8
	pcol.shape = ps
	cave_passage_area.add_child(pcol)
	cave_passage_area.body_entered.connect(_on_cave_passage_entered)

	# Gecit acilinca gorunen mor isik
	cave_gate_light = OmniLight3D.new()
	cave_gate_light.name = "CaveGateLight"
	cave_gate_light.light_color = Color(0.55, 0.35, 0.95)
	cave_gate_light.light_energy = 0.0
	cave_gate_light.omni_range = 7.0
	cave_gate_light.position = pos + Vector3(0.0, 1.4, -0.2)
	add_child(cave_gate_light)

func _on_cave_passage_entered(body: Node) -> void:
	var p := get_node_or_null("Player")
	if p == null or body != p:
		return
	if boss_defeated:
		_show_notice(_tr("notice.cave_done"))
		return
	if not boss_unlocked:
		_show_notice(_tr("notice.cave_closed"))
		return
	_save_arena_checkpoint(cave_front_pos + Vector3(0.0, 0.3, 3.0))
	_teleport_player(ARENA_POS + Vector3(0.0, 1.2, 8.0))
	_show_notice(_tr("notice.arena_enter"))
	# Giris aninda oyuncuyu iyilestir
	if p.has_method("_apply_heal"):
		p._apply_heal(40.0)
	# Donus portali bastan var: oyuncu istedigi an ana haritaya donebilir
	_build_return_portal()
	# Boss yenildiyse her girisde kucuk rastgele odul birak
	if boss_defeated:
		_spawn_arena_rewards(3)

# Boss arenalarina girmeden once ana haritada checkpoint kaydeder
func _save_arena_checkpoint(spawn_pos: Vector3) -> void:
	var menu := get_node_or_null("Menu")
	if menu and menu.has_method("save_checkpoint"):
		menu.save_checkpoint(spawn_pos)

var _fade_rect: ColorRect = null
var _fade_busy := false

func _get_fade_rect() -> ColorRect:
	if _fade_rect != null and is_instance_valid(_fade_rect):
		return _fade_rect
	var hud := get_node_or_null("HUD")
	if hud == null:
		return null
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.modulate.a = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(_fade_rect)
	return _fade_rect

func _teleport_player(to: Vector3) -> void:
	var p := get_node_or_null("Player")
	if p == null:
		return
	var fade := _get_fade_rect()
	if fade == null or _fade_busy:
		p.global_position = to
		if "velocity" in p:
			p.velocity = Vector3.ZERO
		return
	_fade_busy = true
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.global_position = to
			if "velocity" in p:
				p.velocity = Vector3.ZERO
	)
	tw.tween_interval(0.1)
	tw.tween_property(fade, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void:
		_fade_busy = false
	)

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
	if session and session.has_method("save_world"):
		session.save_world(self)
	if session and session.has_method("show_loading"):
		session.show_loading("⏳ Şehre gidiliyor (-10 altın)...")
	get_tree().change_scene_to_file("res://city.tscn")

func _return_home_from_city() -> void:
	get_tree().change_scene_to_file("res://main.tscn")

func _build_city() -> void:
	var city := Node3D.new()
	city.name = "City"
	add_child(city)
	var center := Vector3(38.0, _get_height(38.0, -42.0), -42.0)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.18, 0.17, 0.16)
	road_mat.roughness = 1.0
	var road := MeshInstance3D.new()
	var road_mesh := BoxMesh.new(); road_mesh.size = Vector3(18.0, 0.04, 2.3); road_mesh.material = road_mat
	road.mesh = road_mesh; road.position = center + Vector3(0.0, 0.03, 0.0); city.add_child(road)
	var cross := MeshInstance3D.new()
	var cross_mesh := BoxMesh.new(); cross_mesh.size = Vector3(2.3, 0.045, 18.0); cross_mesh.material = road_mat
	cross.mesh = cross_mesh; cross.position = center + Vector3(0.0, 0.035, 0.0); city.add_child(cross)

	var house_mat := MD.plaster_material(Color(0.55, 0.38, 0.25), 0.9)
	var roof_mat := MD.roof_material(Color(0.28, 0.12, 0.1), 0.9)
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := float(i) / 2.0 - 1.0
		var p := center + Vector3(row * 5.0, 0.0, side * 4.0)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(3.0, 2.0, 2.5); bm.material = house_mat
		body.mesh = bm; body.position = p + Vector3(0.0, 1.0, 0.0); city.add_child(body)
		var roof := MeshInstance3D.new()
		var rm := PrismMesh.new(); rm.size = Vector3(3.4, 0.8, 2.9); rm.material = roof_mat
		roof.mesh = rm; roof.position = p + Vector3(0.0, 2.35, 0.0); city.add_child(roof)
	# Tacirin şehir dükkânı; önündeki kapı eve dönüş noktasıdır.
	var shop := StaticBody3D.new()
	shop.name = "MerchantShop"
	shop.set_script(load("res://scripts/city_shop.gd"))
	shop.position = center + Vector3(0.0, 0.0, 7.0)
	var shop_body := MeshInstance3D.new()
	var shop_mesh := BoxMesh.new(); shop_mesh.size = Vector3(3.6, 2.2, 2.8); shop_mesh.material = house_mat
	shop_body.mesh = shop_mesh; shop_body.position.y = 1.1; shop.add_child(shop_body)
	var shop_col := CollisionShape3D.new()
	var shop_shape := BoxShape3D.new(); shop_shape.size = Vector3(3.6, 2.2, 2.8); shop_col.shape = shop_shape; shop_col.position.y = 1.1; shop.add_child(shop_col)
	var sign := Label3D.new(); sign.text = _tr("city.shop"); sign.position = Vector3(0.0, 2.5, -1.45); sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sign.font_size = 28; sign.modulate = Color(1.0, 0.85, 0.45); shop.add_child(sign)
	city.add_child(shop)
	var plaza := MeshInstance3D.new()
	var plaza_mesh := CylinderMesh.new(); plaza_mesh.top_radius = 2.0; plaza_mesh.bottom_radius = 2.0; plaza_mesh.height = 0.08; plaza_mesh.material = road_mat
	plaza.mesh = plaza_mesh; plaza.position = center + Vector3(0.0, 0.08, 0.0); city.add_child(plaza)

	# Basit şehir sakinleri, kediler ve köpekler.
	var rng := RandomNumberGenerator.new(); rng.seed = 12345
	for i in 5:
		var person := Node3D.new(); person.name = "CityPerson%d" % i
		var p := center + Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		person.position = Vector3(p.x, _get_height(p.x, p.z), p.z)
		var mat := StandardMaterial3D.new(); mat.albedo_color = [Color(0.2,0.35,0.65), Color(0.65,0.25,0.25), Color(0.3,0.55,0.3)][i % 3]
		var body_mesh := CapsuleMesh.new(); body_mesh.radius = 0.16; body_mesh.height = 0.7; body_mesh.material = mat
		var body_mi := MeshInstance3D.new(); body_mi.mesh = body_mesh; body_mi.position.y = 0.45; person.add_child(body_mi)
		var head_mesh := SphereMesh.new(); head_mesh.radius = 0.14; head_mesh.height = 0.28; head_mesh.material = StandardMaterial3D.new()
		var head_mi := MeshInstance3D.new(); head_mi.mesh = head_mesh; head_mi.position.y = 0.95; person.add_child(head_mi); city.add_child(person)
	for i in 4:
		var animal := Node3D.new(); animal.name = "CityCat%d" % i if i < 2 else "CityDog%d" % i
		var p := center + Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		animal.position = Vector3(p.x, _get_height(p.x, p.z) + 0.12, p.z)
		var am := StandardMaterial3D.new(); am.albedo_color = Color(0.5, 0.3, 0.18) if i < 2 else Color(0.25, 0.18, 0.12)
		var mesh := SphereMesh.new(); mesh.radius = 0.22 if i < 2 else 0.3; mesh.height = 0.28 if i < 2 else 0.4; mesh.material = am
		var mi := MeshInstance3D.new(); mi.mesh = mesh; animal.add_child(mi); city.add_child(animal)
	var label := Label3D.new(); label.text = _tr("city.name"); label.position = center + Vector3(0.0, 3.5, 0.0); label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.font_size = 32; label.modulate = Color(1.0, 0.85, 0.45); city.add_child(label)

func _build_boss_arena() -> void:
	var arena := Node3D.new()
	arena.name = "BossArena"
	arena.position = ARENA_POS
	add_child(arena)

	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.05, 0.05, 0.07)
	dark_mat.roughness = 1.0

	# Zemin
	var ground := StaticBody3D.new()
	ground.name = "ArenaGround"
	var gm := BoxMesh.new()
	gm.size = Vector3(70.0, 1.0, 70.0)
	gm.material = rock_mat
	var gmi := MeshInstance3D.new()
	gmi.mesh = gm
	gmi.position.y = -0.5
	ground.add_child(gmi)
	var gcol := CollisionShape3D.new()
	var gcs := BoxShape3D.new()
	gcs.size = Vector3(70.0, 1.0, 70.0)
	gcol.shape = gcs
	gcol.position.y = -0.5
	ground.add_child(gcol)
	arena.add_child(ground)

	# Cevre duvarlari (gorunmez sinir)
	var walls := StaticBody3D.new()
	walls.name = "ArenaWalls"
	for i in 4:
		var wcol := CollisionShape3D.new()
		var wcs := BoxShape3D.new()
		wcs.size = Vector3(70.0, 6.0, 1.0) if i < 2 else Vector3(1.0, 6.0, 70.0)
		wcol.shape = wcs
		wcol.position = Vector3(0, 3.0, -34.5) if i == 0 else \
			Vector3(0, 3.0, 34.5) if i == 1 else \
			Vector3(-34.5, 3.0, 0) if i == 2 else Vector3(34.5, 3.0, 0)
		walls.add_child(wcol)
	arena.add_child(walls)

	# Kayaliklar (dekor)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in 10:
		var rock := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = rng.randf_range(0.8, 2.2)
		rm.height = rm.radius * 1.6
		rm.material = rock_mat
		rock.mesh = rm
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(12.0, 30.0)
		rock.position = Vector3(cos(a) * r, rm.radius * 0.3, sin(a) * r)
		rock.scale.y = rng.randf_range(0.6, 1.4)
		arena.add_child(rock)

	# Aydinlatma: soguk tepe isigi + kirmizi alarm
	var key := OmniLight3D.new()
	key.light_color = Color(0.6, 0.7, 0.9)
	key.light_energy = 1.6
	key.omni_range = 55.0
	key.position = Vector3(0, 18.0, 0)
	arena.add_child(key)
	var alarm := OmniLight3D.new()
	alarm.light_color = Color(1.0, 0.2, 0.15)
	alarm.light_energy = 1.2
	alarm.omni_range = 20.0
	alarm.position = Vector3(0, 6.0, -10.0)
	arena.add_child(alarm)

	# Boss ayi
	var bear := CharacterBody3D.new()
	bear.name = "BossBear"
	bear.set_script(load("res://scripts/boss_bear.gd"))
	bear.position = ARENA_POS + Vector3(0.0, 0.0, -8.0)
	add_child(bear)
	boss_bear = bear

func _on_boss_defeated() -> void:
	if boss_defeated:
		return
	boss_defeated = true
	var p := get_node_or_null("Player")
	if p and "has_crossbow" in p:
		p.has_crossbow = true
		if p.has_method("_update_bag_ui"):
			p._update_bag_ui()
	_show_notice(_tr("notice.boss_down"))
	_build_return_portal()
	_spawn_arena_rewards(7)

# Boss odulleri: arenaya rastgele esya birakilir, oyuncu uzerine yuruyunce alir
func _spawn_arena_rewards(count: int, center: Vector3 = ARENA_POS) -> void:
	var defs := [
		{"kind": "money", "color": Color(1.0, 0.85, 0.25), "min": 20, "max": 90, "w": 4.0},
		{"kind": "arrow", "color": Color(0.75, 0.55, 0.3), "min": 5, "max": 15, "w": 3.0},
		{"kind": "meat", "color": Color(0.8, 0.25, 0.2), "min": 1, "max": 2, "w": 2.0},
		{"kind": "cooked", "color": Color(0.95, 0.55, 0.2), "min": 1, "max": 2, "w": 2.0},
		{"kind": "dried", "color": Color(0.55, 0.3, 0.15), "min": 1, "max": 2, "w": 1.5},
		{"kind": "fruit", "color": Color(0.4, 0.8, 0.3), "min": 2, "max": 4, "w": 2.0},
		{"kind": "heal", "color": Color(0.3, 0.9, 0.9), "min": 30, "max": 60, "w": 2.0},
	]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var total_w := 0.0
	for d in defs:
		total_w += float(d.w)
	for i in count:
		var roll := rng.randf() * total_w
		var def: Dictionary = defs[0]
		for d in defs:
			roll -= float(d.w)
			if roll <= 0.0:
				def = d
				break
		var amount := rng.randi_range(int(def.min), int(def.max))
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(5.0, 24.0)
		_spawn_reward_pickup(str(def.kind), amount, center + Vector3(cos(a) * r, 0.7, sin(a) * r), def.color)

func _spawn_reward_pickup(kind: String, amount: int, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = "ArenaReward"
	body.add_to_group("arena_reward")
	body.set_meta("reward_kind", kind)
	body.set_meta("reward_amount", amount)
	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.55
	col.shape = cs
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.2
	sm.material = mat
	mi.mesh = sm
	body.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.6
	light.omni_range = 3.0
	body.add_child(light)
	body.position = pos
	add_child(body)

# Sirin Dayi [E] etkilesimi: gorevler bitmisse oyuncuyu arenaya gonderir
func _npc_send_to_arena(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	if cave_npc and cave_npc.has_method("is_npc_alerted") and cave_npc.is_npc_alerted():
		_show_notice(_tr("notice.npc_angry"))
		return
	if boss_defeated:
		_show_notice(_tr("notice.npc_done"))
		return
	if not boss_unlocked:
		_show_notice(_tr("notice.cave_closed"))
		return
	_save_arena_checkpoint(cave_front_pos + Vector3(0.0, 0.3, 3.0))
	_teleport_player(ARENA_POS + Vector3(0.0, 1.2, 8.0))
	_show_notice(_tr("notice.arena_enter"))
	if player.has_method("_apply_heal"):
		player._apply_heal(40.0)
	_build_return_portal()
	if boss_defeated:
		_spawn_arena_rewards(3)

func _build_return_portal() -> void:
	if return_portal_visual:
		return
	var portal := Node3D.new()
	portal.name = "ReturnPortal"
	portal.position = ARENA_POS + Vector3(0.0, 1.4, 20.0)
	add_child(portal)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.3, 0.8, 1.0, 0.5)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.3, 0.8, 1.0)
	glow_mat.emission_energy_multiplier = 2.5
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.7
	rm.outer_radius = 1.0
	rm.rings = 24
	rm.ring_segments = 8
	rm.material = glow_mat
	ring.mesh = rm
	portal.add_child(ring)
	return_portal_visual = ring
	return_portal_pos = portal.global_position

	var area := Area3D.new()
	area.name = "ReturnPortalArea"
	area.position = portal.position
	add_child(area)
	var acol := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = 2.0
	acol.shape = ash
	area.add_child(acol)
	area.body_entered.connect(func(body: Node) -> void:
		var p := get_node_or_null("Player")
		if p == null or body != p:
			return
		_teleport_player(cave_front_pos + Vector3(0.0, 0.0, 1.8))
		_show_notice(_tr("notice.back_home"))
	)

# ── Gül Ana külübesi + elma görevi + kartal arenası ──────────────────────────

func _build_farm() -> void:
	# Ana haritada küçük çiftlik: çitler + koyunlar + yem/su/süt görev objeleri
	# Eve daha yakın konum (ev ~0,-14 civarı)
	var base := Vector3(12.0, 0.0, 4.0)
	var offsets: Array[Vector3] = [Vector3.ZERO, Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2), Vector3(3, 0, 3), Vector3(-3, 0, 2), Vector3(4, 0, -2)]
	for off in offsets:
		var c: Vector3 = base + off
		if not _is_in_water(c.x, c.z):
			base = c
			break
	base.y = _get_height(base.x, base.z)
	var farm := Node3D.new()
	farm.name = "Farm"
	farm.position = base
	add_child(farm)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.52, 0.36, 0.2)
	wood_mat.roughness = 0.95
	var wood_dark := StandardMaterial3D.new()
	wood_dark.albedo_color = Color(0.35, 0.23, 0.13)
	wood_dark.roughness = 0.95

	var size_x := 8.0
	var size_z := 6.0
	farm_center = base
	farm_size = Vector2(size_x, size_z)
	var post_h := 1.1
	# Çit direkleri ve yatay tahtalar
	for i in range(9):
		var t := float(i) / 8.0
		var x := -size_x * 0.5 + t * size_x
		for zside in [-size_z * 0.5, size_z * 0.5]:
			_add_fence_post(farm, Vector3(x, post_h * 0.5, zside), wood_mat, post_h)
	for i in range(7):
		var t := float(i) / 6.0
		var z := -size_z * 0.5 + t * size_z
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
	var gate := StaticBody3D.new()
	gate.name = "FarmGate"
	gate.position = Vector3(size_x * 0.5, 0.0, -0.95)
	gate.set_script(load("res://scripts/farm_gate.gd"))
	farm.add_child(gate)


	# Koyunlar
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var animal_script := load("res://scripts/animal.gd")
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
		add_child(sheep)

	# Görev objeleri: yem, su, süt
	_spawn_farm_task(base + Vector3(-3.2, 0.0, -2.5), "feed")
	_spawn_farm_task(base + Vector3(0.0, 0.0, -2.7), "water")
	_spawn_farm_task(base + Vector3(3.2, 0.0, -2.5), "milk")

	# Ekim alanları: patates ve mısır (suya denk gelmesin)
	var field_a := _build_crop_field(_find_dry_spot(base + Vector3(-7.0, 0.0, -1.0), 6.0), "potato")
	var field_b := _build_crop_field(_find_dry_spot(base + Vector3(-7.0, 0.0, 3.5), 6.0), "corn")

	# Çiftlik köpeği: çiftlik ve tarlalar arasında devriye gezer, tavşanları
	# uzak tutar, oyuncuya sadık; taş ve ok ile öldürülemez.
	var dog = animal_script.new()
	dog.animal_type = "dog"
	dog.is_guard_dog = true
	dog.name = "FarmDog"
	dog.night_active = true
	dog.position = base + Vector3(6.2, 0.0, 0.0)
	dog.position.y = _get_height(dog.position.x, dog.position.z) + 0.1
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
			var ang := TAU * float(i) / 8.0
			dog_points.append(Vector3(fc.x + cos(ang) * 4.0, 0.0, fc.z + sin(ang) * 4.0))
	dog.wander_points = dog_points
	dog.wander_bias = 0.85
	add_child(dog)

# NPC yol bulma: duvar/ağaç içinden geçmesin diye ilerleme yönünün
# çevresinde kısa ışınlar atıp en açık yönü seçer.
func _npc_ray_clear(origin: Vector3, dir: Vector3, exclude: RID) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 1.6, 1)
	q.exclude = [exclude]
	return space.intersect_ray(q).is_empty()

func _npc_steer_dir(from_pos: Vector3, dir: Vector3, exclude: RID, ray_h: float = 0.9) -> Vector3:
	if dir.length_squared() < 0.0001:
		return dir
	dir = Vector3(dir.x, 0.0, dir.z).normalized()
	var origin := from_pos + Vector3(0.0, ray_h, 0.0)
	if _npc_ray_clear(origin, dir, exclude):
		return dir
	for ang in [0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]:
		var d := dir.rotated(Vector3.UP, ang)
		if _npc_ray_clear(origin, d, exclude):
			return d
	return -dir

func _is_in_farm_area(x: float, z: float, margin: float = 0.3) -> bool:
	if farm_size == Vector2.ZERO:
		return false
	return absf(x - farm_center.x) <= (farm_size.x * 0.5 + margin) and absf(z - farm_center.z) <= (farm_size.y * 0.5 + margin)

# Tarla toprak alanları (~4.6x3.0 + kenar payı). Çiftlik köpeği bunlara giremez.
func _is_in_crop_field(x: float, z: float, margin: float = 0.6) -> bool:
	for c in crop_field_centers:
		if absf(x - c.x) <= 2.5 + margin and absf(z - c.z) <= 1.75 + margin:
			return true
	return false

func _find_dry_spot(start: Vector3, radius: float) -> Vector3:
	var p := start
	if not _is_in_water(p.x, p.z):
		return p
	var offsets: Array[Vector3] = [Vector3(radius,0,0), Vector3(-radius,0,0), Vector3(0,0,radius), Vector3(0,0,-radius), Vector3(radius,0,radius), Vector3(-radius,0,radius), Vector3(radius,0,-radius), Vector3(-radius,0,-radius)]
	for off in offsets:
		var c: Vector3 = start + off
		if not _is_in_water(c.x, c.z):
			return c
	return start

func _add_fence_post(parent: Node3D, pos: Vector3, mat: Material, h: float) -> void:
	var post := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.18, h, 0.18)
	m.material = mat
	post.mesh = m
	post.position = pos
	parent.add_child(post)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = Vector3(0.18, h, 0.18)
	col.shape = sh
	body.add_child(col)
	body.position = pos
	parent.add_child(body)

func _add_fence_rail(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var rail := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	rail.mesh = m
	rail.position = pos
	parent.add_child(rail)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = size
	col.shape = sh
	body.add_child(col)
	body.position = pos
	parent.add_child(body)

func _spawn_farm_task(pos: Vector3, task_id: String) -> void:
	var node := StaticBody3D.new()
	node.set_script(load("res://scripts/farm_task.gd"))
	node.task_id = task_id
	node.position = Vector3(pos.x, _get_height(pos.x, pos.z), pos.z)
	node.name = "FarmTask_%s" % task_id
	add_child(node)

	var bucket_mat := StandardMaterial3D.new()
	bucket_mat.albedo_color = Color(0.7, 0.78, 0.85, 0.28)
	bucket_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bucket_mat.roughness = 0.25

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.34
	bm.bottom_radius = 0.28
	bm.height = 0.42
	bm.material = bucket_mat
	base.mesh = bm
	base.position.y = 0.21
	node.add_child(base)

	# İç doluluk göstergesi
	var fill := MeshInstance3D.new()
	fill.name = "Fill"
	var fm := CylinderMesh.new()
	fm.top_radius = 0.27
	fm.bottom_radius = 0.23
	fm.height = 0.28
	var fill_mat := StandardMaterial3D.new()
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

	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new(); sh.radius = 0.4; sh.height = 0.5
	col.shape = sh
	col.position.y = 0.25
	node.add_child(col)

	var label := Label3D.new()
	label.name = "Label"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 0.9, 0.0)
	label.font_size = 26
	label.modulate = Color(1.0, 0.95, 0.8)
	label.text = _tr("farm.feed") if task_id == "feed" else (_tr("farm.water") if task_id == "water" else _tr("farm.milk"))
	node.add_child(label)

func _build_crop_field(center: Vector3, crop_type: String) -> Vector3:
	var safe_center := _find_dry_spot(center, 3.0)
	crop_field_centers.append(Vector3(safe_center.x, 0.0, safe_center.z))
	var field := Node3D.new()
	field.name = "CropField_%s" % crop_type
	field.position = Vector3(safe_center.x, _get_height(safe_center.x, safe_center.z), safe_center.z)
	add_child(field)

	var soil_mat := StandardMaterial3D.new()
	soil_mat.albedo_color = Color(0.32, 0.22, 0.14)
	soil_mat.roughness = 1.0
	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = Color(0.45, 0.32, 0.2)
	border_mat.roughness = 0.95

	# Toprak zemin
	var soil := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(4.6, 0.12, 3.0)
	sm.material = soil_mat
	soil.mesh = sm
	soil.position = Vector3(0.0, 0.06, 0.0)
	field.add_child(soil)

	# Kenar tahtaları
	for sx in [-2.35, 2.35]:
		var side := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.12, 0.16, 3.1); bm.material = border_mat
		side.mesh = bm; side.position = Vector3(sx, 0.1, 0.0); field.add_child(side)
	for sz in [-1.55, 1.55]:
		var side := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(4.8, 0.16, 0.12); bm.material = border_mat
		side.mesh = bm; side.position = Vector3(0.0, 0.1, sz); field.add_child(side)

	var label := Label3D.new()
	label.text = _tr("farm.potato_field") if crop_type == "potato" else _tr("farm.corn_field")
	label.position = Vector3(0.0, 0.9, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 24
	label.modulate = Color(0.9, 1.0, 0.75)
	field.add_child(label)

	for row in 2:
		for col in 3:
			var local := Vector3(-1.4 + float(col) * 1.4, 0.0, -0.55 + float(row) * 1.1)
			var plot := StaticBody3D.new()
			plot.set_script(load("res://scripts/farm_plot.gd"))
			plot.crop_type = crop_type
			plot.name = "Plot_%s_%d_%d" % [crop_type, row, col]
			plot.position = Vector3(safe_center.x + local.x, _get_height(safe_center.x + local.x, safe_center.z + local.z) - 0.04, safe_center.z + local.z)
			add_child(plot)

			# toprak höyüğü görünümü
			var mound := MeshInstance3D.new()
			var mm := BoxMesh.new(); mm.size = Vector3(0.9, 0.12, 0.55); mm.material = soil_mat
			mound.mesh = mm; mound.position = Vector3(0.0, 0.04, 0.0); plot.add_child(mound)

			var col_shape := CollisionShape3D.new()
			var sh := BoxShape3D.new(); sh.size = Vector3(0.9, 0.12, 0.7)
			col_shape.shape = sh
			col_shape.position = Vector3(0.0, 0.04, 0.0)
			plot.add_child(col_shape)
	return safe_center

func _build_gul_hut() -> void:
	# Ters köşe: Şirin Dayı mağarasının (-52,-48) tam karşısı
	var base := Vector3(48.0, 0.0, 44.0)
	for off in [Vector3.ZERO, Vector3(6, 0, 0), Vector3(-6, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -6), Vector3(8, 0, 8), Vector3(-8, 0, -8)]:
		var c: Vector3 = base + off
		if not _is_in_water(c.x, c.z):
			base = c
			break
	var y := _get_height(base.x, base.z)
	var pos := Vector3(base.x, y, base.z)
	gul_pos = pos
	# Kapı -X yönünde (harita merkezine bakar)
	gul_front_pos = pos + Vector3(-2.4, 0.0, 0.0)

	var hut := Node3D.new()
	hut.name = "GulHut"
	hut.position = pos
	add_child(hut)
	var gul_wardrobe: StaticBody3D = load("res://scripts/chest.gd").new()
	gul_wardrobe.name = "GulWardrobe"
	# Dolap kulübenin içinde, kapının sağ tarafında.
	gul_wardrobe.position = pos + Vector3(0.8, 0.0, 1.05)
	add_child(gul_wardrobe)

	var wood_mat := MD.wood_material(Color(0.42, 0.3, 0.18), 0.9)
	var wood_dark := MD.wood_material(Color(0.3, 0.2, 0.12), 0.95)
	var roof_mat := MD.roof_material(Color(0.55, 0.25, 0.15), 0.85)
	var stone_mat := ShaderMaterial.new()
	stone_mat.shader = load("res://shaders/rock.gdshader")

	# Zemin
	var floor_mi := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(3.6, 0.2, 3.6)
	fm.material = wood_dark
	floor_mi.mesh = fm
	floor_mi.position.y = 0.1
	hut.add_child(floor_mi)
	var floor_col := StaticBody3D.new()
	var fcol := CollisionShape3D.new()
	var fcs := BoxShape3D.new()
	fcs.size = Vector3(3.6, 0.2, 3.6)
	fcol.shape = fcs
	fcol.position.y = 0.1
	floor_col.add_child(fcol)
	hut.add_child(floor_col)

	# Duvarlar: arka (+X) tam, yanlar tam, ön (-X) kapı açıklıklı
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.25, 2.0, 3.4); bm.material = wood_mat
	back.mesh = bm; back.position = Vector3(1.7, 1.0, 0); hut.add_child(back)
	for sz in [-1.7, 1.7]:
		var side := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(3.4, 2.0, 0.25); sm.material = wood_mat
		side.mesh = sm; side.position = Vector3(0, 1.0, sz); hut.add_child(side)
	# Ön duvar: kapı (genişlik 0.9) dışında iki parça
	for seg_z in [-1.35, 1.35]:
		var front := MeshInstance3D.new()
		var frm := BoxMesh.new(); frm.size = Vector3(0.25, 2.0, 1.15); frm.material = wood_mat
		front.mesh = frm; front.position = Vector3(-1.7, 1.0, seg_z); hut.add_child(front)

	# Duvar çarpışmaları: NPC'ler ve hayvanlar kulübe içine giremez,
	# duvarın çevresinden dolaşır (kapı açıklığı -X tarafında kalır).
	var wall_parts := [
		[Vector3(1.7, 1.0, 0.0), Vector3(0.25, 2.0, 3.4)],   # arka
		[Vector3(0.0, 1.0, -1.7), Vector3(3.4, 2.0, 0.25)],  # sol yan
		[Vector3(0.0, 1.0, 1.7), Vector3(3.4, 2.0, 0.25)],   # sağ yan
		[Vector3(-1.7, 1.0, -1.35), Vector3(0.25, 2.0, 1.15)], # ön sol
		[Vector3(-1.7, 1.0, 1.35), Vector3(0.25, 2.0, 1.15)],  # ön sağ
	]
	for wp in wall_parts:
		var wcol := StaticBody3D.new()
		var wcs := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = wp[1]
		wcs.shape = wbox
		wcs.position = wp[0]
		wcol.add_child(wcs)
		hut.add_child(wcol)
	# Çatı (prizma)
	var roof := MeshInstance3D.new()
	var rm := PrismMesh.new()
	rm.size = Vector3(4.0, 1.5, 4.0)
	rm.material = roof_mat
	roof.mesh = rm
	roof.position.y = 2.7
	hut.add_child(roof)

	# Taş temel (kulübe dışına, duvarların içinde taş kalmasın)
	for i in 8:
		var rock := MeshInstance3D.new()
		var rmesh := SphereMesh.new()
		rmesh.radius = randf_range(0.25, 0.4)
		rmesh.height = rmesh.radius * 1.5
		rmesh.material = stone_mat
		rock.mesh = rmesh
		var a := TAU * float(i) / 8.0 + 0.3
		var rr := 2.75 + randf_range(-0.15, 0.15)
		rock.position = Vector3(cos(a) * rr, 0.08, sin(a) * rr)
		hut.add_child(rock)

	# İç ışık
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 7.0
	lamp.position = Vector3(0.4, 1.6, 0)
	hut.add_child(lamp)
	# Pencere, kapı çerçevesi, baca ve saksı detayları
	var frame_mat := MD.wood_material(Color(0.28, 0.18, 0.1), 0.95)
	for wz in [-0.9, 0.9]:
		var frame := MeshInstance3D.new()
		var frm_m := BoxMesh.new(); frm_m.size = Vector3(0.08, 0.75, 0.75); frm_m.material = frame_mat
		frame.mesh = frm_m; frame.position = Vector3(1.72, 1.15, wz); hut.add_child(frame)
		var glass := MeshInstance3D.new()
		var gm := BoxMesh.new(); gm.size = Vector3(0.03, 0.58, 0.58)
		var gmat := MD.glass_material(Color(0.7, 0.85, 0.95, 0.35))
		gm.material = gmat
		glass.mesh = gm; glass.position = Vector3(1.7, 1.15, wz); hut.add_child(glass)
	var door_frame_l := MeshInstance3D.new()
	var dfl_m := BoxMesh.new(); dfl_m.size = Vector3(0.12, 2.05, 0.12); dfl_m.material = frame_mat
	door_frame_l.mesh = dfl_m; door_frame_l.position = Vector3(-1.7, 1.02, -0.52); hut.add_child(door_frame_l)
	var door_frame_r := MeshInstance3D.new()
	door_frame_r.mesh = dfl_m.duplicate(); door_frame_r.position = Vector3(-1.7, 1.02, 0.52); hut.add_child(door_frame_r)
	var door_top := MeshInstance3D.new()
	var dt_m := BoxMesh.new(); dt_m.size = Vector3(0.12, 0.12, 1.16); dt_m.material = frame_mat
	door_top.mesh = dt_m; door_top.position = Vector3(-1.7, 2.0, 0.0); hut.add_child(door_top)
	var chimney := MeshInstance3D.new()
	var ch_m := BoxMesh.new(); ch_m.size = Vector3(0.45, 1.2, 0.45); ch_m.material = stone_mat
	chimney.mesh = ch_m; chimney.position = Vector3(1.0, 2.8, -1.0); hut.add_child(chimney)
	var chimney_cap := MeshInstance3D.new()
	var cc_m := BoxMesh.new(); cc_m.size = Vector3(0.65, 0.12, 0.65); cc_m.material = frame_mat
	chimney_cap.mesh = cc_m; chimney_cap.position = Vector3(1.0, 3.42, -1.0); hut.add_child(chimney_cap)
	var pot := MeshInstance3D.new()
	var pot_m := CylinderMesh.new(); pot_m.top_radius = 0.18; pot_m.bottom_radius = 0.12; pot_m.height = 0.22
	var pot_mat := MD.stone_material(Color(0.55, 0.28, 0.18), 0.9)
	pot_m.material = pot_mat
	pot.mesh = pot_m; pot.position = Vector3(-2.1, 0.2, 0.9); hut.add_child(pot)
	var flower := MeshInstance3D.new()
	var flower_m := SphereMesh.new(); flower_m.radius = 0.12; flower_m.height = 0.24
	var flower_mat := MD.fabric_material(Color(0.9, 0.35, 0.45), 0.8)
	flower_m.material = flower_mat
	flower.mesh = flower_m; flower.position = Vector3(-2.1, 0.42, 0.9); hut.add_child(flower)
	# Kulübe çatısı detayları: saçak, sırt ve çıtalar
	var eave := MeshInstance3D.new()
	var eave_m := BoxMesh.new(); eave_m.size = Vector3(4.2, 0.14, 4.2); eave_m.material = wood_dark
	eave.mesh = eave_m; eave.position = Vector3(0.0, 2.0, 0.0); hut.add_child(eave)
	for rz in [-0.75, 0.75]:
		var beam := MeshInstance3D.new()
		var beam_m := BoxMesh.new(); beam_m.size = Vector3(3.8, 0.16, 0.16); beam_m.material = wood_dark
		beam.mesh = beam_m; beam.position = Vector3(0.0, 1.55, rz); hut.add_child(beam)
	# Kapı önü basamak
	var step := MeshInstance3D.new()
	var step_m := BoxMesh.new(); step_m.size = Vector3(0.7, 0.12, 1.2); step_m.material = stone_mat
	step.mesh = step_m; step.position = Vector3(-1.95, 0.06, 0.0); hut.add_child(step)

	# Gül Ana NPC (kapıya yakın, -X'e bakar)
	var npc := StaticBody3D.new()
	npc.name = "GulAna"
	npc.set_script(load("res://scripts/gul_npc.gd"))
	npc.position = pos + Vector3(0.6, 0.0, 0.4)
	npc.rotation.y = -PI / 2.0
	add_child(npc)
	gul_npc = npc

	# Geçit açılınca yanan ışık (portalın içinde; _build_gul_portal konumlandırır)
	gul_gate_light = OmniLight3D.new()
	gul_gate_light.name = "GulGateLight"
	gul_gate_light.light_color = Color(0.62, 0.35, 1.0)
	gul_gate_light.light_energy = 0.0
	gul_gate_light.omni_range = 6.0
	gul_gate_light.position = pos + Vector3(-3.0, 1.3, -3.5)
	add_child(gul_gate_light)

	# Mor portal: elma görevi bitince belirir, kartal arenasına ışınlar
	_build_gul_portal()

func _decorate_hut_task_notes(hut: Node3D) -> void:
	# Kapının iki yanındaki tahtalara asılmış, her açılışta hafifçe farklı
	# konumlanan görev notları.
	var notes := [
		_tr("quest.fire"),
		_tr("quest.meat"),
		_tr("quest.wood"),
		_tr("quest.fruit"),
		_tr("quest.cooked"),
		_tr("quest.eagle")
	]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var paper_colors := [Color("#fff0b8"), Color("#f7e3a0"), Color("#ffe9c6"), Color("#e8f0c2")]
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var note := Node3D.new()
		note.name = "TaskNote%d" % i
		note.position = Vector3(-1.86, rng.randf_range(0.72, 1.55), side * rng.randf_range(0.78, 1.38))
		note.rotation = Vector3(0.0, -PI / 2.0, rng.randf_range(-0.10, 0.10))
		hut.add_child(note)

		var paper := MeshInstance3D.new()
		var paper_mesh := BoxMesh.new()
		paper_mesh.size = Vector3(0.025, rng.randf_range(0.36, 0.48), rng.randf_range(0.46, 0.62))
		var paper_mat := StandardMaterial3D.new()
		paper_mat.albedo_color = paper_colors[rng.randi_range(0, paper_colors.size() - 1)]
		paper_mat.roughness = 0.95
		paper_mesh.material = paper_mat
		paper.mesh = paper_mesh
		note.add_child(paper)

		var label := Label3D.new()
		label.text = _tr("world.note_prefix") + notes[i]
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
	var notes := [_tr("quest.fire"), _tr("quest.meat"), _tr("quest.wood"), _tr("quest.fruit"), _tr("quest.cooked")]
	var paper_colors := [Color("#fff0b8"), Color("#f7e3a0"), Color("#ffe9c6"), Color("#e8f0c2")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2905
	# Ana evin ön duvarında, kapının iki yanında asılı notlar.
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var note := Node3D.new()
		note.name = "HomeTaskNote%d" % i
		note.position = Vector3(side * rng.randf_range(0.95, 2.35), rng.randf_range(0.85, 1.8), 4.12)
		note.rotation.z = rng.randf_range(-0.1, 0.1)
		building.add_child(note)
		var paper := MeshInstance3D.new()
		var paper_mesh := BoxMesh.new()
		paper_mesh.size = Vector3(rng.randf_range(0.42, 0.58), rng.randf_range(0.36, 0.48), 0.025)
		var paper_mat := StandardMaterial3D.new()
		paper_mat.albedo_color = paper_colors[rng.randi_range(0, paper_colors.size() - 1)]
		paper_mat.roughness = 0.95
		paper_mesh.material = paper_mat
		paper.mesh = paper_mesh
		note.add_child(paper)
		var label := Label3D.new()
		label.text = _tr("world.note_prefix") + notes[i % notes.size()]
		label.position = Vector3(0.0, 0.0, -0.018)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 22
		label.modulate = Color("#4a3028")
		label.outline_size = 3
		label.outline_modulate = Color(1.0, 0.9, 0.7, 0.8)
		label.scale = Vector3(0.72, 0.72, 0.72)
		note.add_child(label)
func _build_gul_portal() -> void:
	# Şirin Dayı mağara girişi tarzında, dağ yamacına gömülü taş kemer.
	# Kulübe kapısı -X yönünde; portal da aynı dağ yamacına hizalanır.
	var px := gul_pos.x - 3.5
	var pz := gul_pos.z
	var py := _get_height(px, pz)
	var portal := Node3D.new()
	portal.name = "GulPortal"
	portal.position = Vector3(px, py, pz)
	portal.rotation.y = -PI / 2.0 # Giriş yüzü -X yönüne, kapı ve dağ hattıyla aynı eksen.
	portal.visible = false
	add_child(portal)
	gul_portal = portal

	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.03, 0.03, 0.05)
	dark_mat.roughness = 1.0

	# Koyu açıklık (külübe tarafı, +Z)
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.9, 2.1, 0.4)
	hm.material = dark_mat
	hole.mesh = hm
	hole.position = Vector3(0.0, 1.05, 0.35)
	portal.add_child(hole)

	# Mor enerji perdesi
	var curtain_mat := StandardMaterial3D.new()
	curtain_mat.albedo_color = Color(0.55, 0.3, 0.95, 0.5)
	curtain_mat.emission_enabled = true
	curtain_mat.emission = Color(0.55, 0.3, 0.95)
	curtain_mat.emission_energy_multiplier = 2.2
	curtain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var curtain := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.7, 1.9, 0.08)
	cm.material = curtain_mat
	curtain.mesh = cm
	curtain.position = Vector3(0.0, 1.05, 0.5)
	portal.add_child(curtain)

	# Üst saçak
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(2.8, 0.7, 1.5)
	tm.material = rock_mat
	top.mesh = tm
	top.position = Vector3(0.0, 2.25, -0.1)
	top.rotation.z = deg_to_rad(-3.0)
	portal.add_child(top)

	# Yan kayalar
	for sx in [-1.15, 1.15]:
		var side := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.7, 2.3, 1.1)
		sm.material = rock_mat
		side.mesh = sm
		side.position = Vector3(sx, 1.1, -0.15)
		side.rotation.z = deg_to_rad(6.0 * signf(sx))
		portal.add_child(side)

	# Açılış tarafındaki mor ışık
	if gul_gate_light:
		gul_gate_light.position = portal.position + Vector3(0.0, 1.6, 0.2)

	var area := Area3D.new()
	area.name = "GulPortalArea"
	area.monitoring = false
	area.position = Vector3(0.0, 1.1, -0.9)
	portal.add_child(area)
	var acol := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = 1.7
	acol.shape = ash
	area.add_child(acol)
	area.body_entered.connect(_on_hut_passage_entered)
	gul_portal_area = area

func _refresh_gul_portal() -> void:
	if gul_portal == null:
		return
	gul_portal.visible = eagle_unlocked
	if gul_portal_area:
		gul_portal_area.monitoring = eagle_unlocked

func _on_hut_passage_entered(body: Node) -> void:
	var p := get_node_or_null("Player")
	if p == null or body != p:
		return
	if eagle_defeated:
		_show_notice(_tr("notice.eagle_done"))
		return
	if not eagle_unlocked:
		_show_notice(_tr("notice.gul_locked"))
		return
	if gul_portal:
		_save_arena_checkpoint(gul_portal.global_position + gul_portal.global_transform.basis * Vector3(0.0, 0.3, -3.0))
	else:
		_save_arena_checkpoint(gul_front_pos + Vector3(0.0, 0.3, -4.5))
	_teleport_player(EAGLE_ARENA_POS + Vector3(0.0, 1.2, 10.0))
	_show_notice(_tr("notice.arena_enter"))
	if p.has_method("_apply_heal"):
		p._apply_heal(40.0)
	_build_eagle_return_portal()
	if eagle_defeated:
		_spawn_arena_rewards(4, EAGLE_ARENA_POS)

func _gul_chat_line() -> String:
	_gul_chat_idx += 1
	var keys := ["gul.chat1", "gul.chat2", "gul.chat3", "gul.chat4"]
	return _tr(keys[_gul_chat_idx % keys.size()])

# Elma görevi seçeneğinin sonucu: String -> satır güncelle (seçenekler kalır),
# Dictionary -> {"line":..., "options": [...]} pencereyi günceller.
func _gul_quest_result(player: Node) -> Variant:
	if eagle_defeated:
		return {"line": _tr("notice.gul_greet"), "options": []}
	var apples := 0
	if player != null:
		apples = int(player.get("apple_count")) if player.get("apple_count") != null else 0
	if not gul_quest_given:
		gul_quest_given = true
		# Oyuncu zaten 3 elma toplamışsa görevi anında tamamla.
		if apples >= 3:
			player.set("apple_count", apples - 3)
			if player.has_method("_update_bag_ui"):
				player._update_bag_ui()
			eagle_unlocked = true
			_refresh_gul_portal()
			if gul_gate_light:
				gul_gate_light.light_energy = 1.6
			if player.has_method("_apply_heal"):
				player._apply_heal(50.0)
			return {"line": _tr("notice.gul_done"), "options": []}
		return {"line": _tr("notice.gul_quest") + "\n(" + str(apples) + "/3 elma)"}
	if apples >= 3:
		player.set("apple_count", apples - 3)
		if player.has_method("_update_bag_ui"):
			player._update_bag_ui()
		eagle_unlocked = true
		_refresh_gul_portal()
		if gul_gate_light:
			gul_gate_light.light_energy = 1.6
		if player.has_method("_apply_heal"):
			player._apply_heal(50.0)
		return {"line": _tr("notice.gul_done"), "options": []}
	return _tr("notice.gul_need") % apples

func _gul_interact(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var dlg := get_node_or_null("NpcDialog")
	if dlg == null or gul_npc == null or not dlg.has_method("open"):
		# Diyalog yoksa eski notice davranışına düş
		if eagle_defeated:
			_show_notice(_tr("notice.gul_greet"))
		elif not gul_quest_given:
			gul_quest_given = true
			_show_notice(_tr("notice.gul_quest"))
		else:
			var apples := int(player.get("apple_count"))
			if apples >= 3:
				player.set("apple_count", apples - 3)
				if player.has_method("_update_bag_ui"):
					player._update_bag_ui()
				eagle_unlocked = true
				_refresh_gul_portal()
				if gul_gate_light:
					gul_gate_light.light_energy = 1.6
				if player.has_method("_apply_heal"):
					player._apply_heal(50.0)
				_show_notice(_tr("notice.gul_done"))
			else:
				_show_notice(_tr("notice.gul_need") % apples)
		return
	if gul_npc.has_method("is_npc_alerted") and gul_npc.is_npc_alerted():
		dlg.open(player, gul_npc, _tr("gul.title"), _tr("notice.npc_angry"), [])
		return
	var options: Array = [
		{"text": _tr("gul.opt.quest"), "action": func() -> Variant: return _gul_quest_result(player)},
		{"text": _tr("npc.ask_eagle"), "action": func() -> String: return _tr("gul.chat3")},
		{"text": _tr("npc.chat"), "action": func() -> String: return _gul_chat_line()},
	]
	dlg.open(player, gul_npc, _tr("gul.title"), _gul_chat_line(), options)

func _build_south_mine_entrance() -> void:
	var pos := Vector3(0.0, _get_height(0.0, 56.0), 56.0)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.28, 0.26, 0.25)
	rock_mat.roughness = 0.92
	var portal_mat := StandardMaterial3D.new()
	portal_mat.albedo_color = Color(0.12, 0.1, 0.08)
	portal_mat.emission_enabled = true
	portal_mat.emission = Color(0.85, 0.65, 0.15)
	portal_mat.emission_energy_multiplier = 0.35

	var arch := Node3D.new()
	arch.name = "SouthMineArch"
	arch.position = pos
	add_child(arch)
	for off in [Vector3(-1.3, 1.3, 0.0), Vector3(1.3, 1.3, 0.0), Vector3(0.0, 2.5, 0.0)]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(3.4, 0.8, 1.2) if off.y > 2.0 else Vector3(0.9, 2.6, 1.2)
		pm.material = rock_mat
		pillar.mesh = pm
		pillar.position = off
		arch.add_child(pillar)

	var door := StaticBody3D.new()
	door.name = "SouthMineEntrance"
	door.position = pos + Vector3(0.0, 0.0, 0.0)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = Vector3(1.8, 2.2, 0.8)
	col.shape = sh; col.position.y = 1.1
	door.add_child(col)
	var mi := MeshInstance3D.new()
	var dm := BoxMesh.new(); dm.size = Vector3(1.7, 2.1, 0.4); dm.material = portal_mat
	mi.mesh = dm; mi.position.y = 1.05
	door.add_child(mi)
	door.set_script(load("res://scripts/mine_entrance.gd"))
	add_child(door)

func _spawn_apple_pickups() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	if tree_positions.is_empty():
		return
	# Gül Ana evi yakınındaki ağaçlara elma yerleştir (gorev icin erisilebilir olsun)
	var near_trees: Array[Vector3] = []
	for tp in tree_positions:
		if tp.distance_to(gul_pos) <= 20.0:
			near_trees.append(tp)
	if near_trees.is_empty():
		near_trees = tree_positions.duplicate()
	# Elmaları yakın ağaçların yapraklarına dağıt: 24 elma
	for i in 24:
		var tp: Vector3 = near_trees[rng.randi() % near_trees.size()]
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.4, 1.2)
		var p := Vector3(
			tp.x + cos(a) * r,
			tp.y + rng.randf_range(2.2, 3.1),
			tp.z + sin(a) * r)
		var apple := StaticBody3D.new()
		apple.name = "Apple"
		apple.set_script(load("res://scripts/apple.gd"))
		apple.position = p
		add_child(apple)

func _build_eagle_arena() -> void:
	var arena := Node3D.new()
	arena.name = "EagleArena"
	arena.position = EAGLE_ARENA_POS
	add_child(arena)

	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.35, 0.55, 0.25)
	grass_mat.roughness = 0.95
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.9, 0.92, 0.95)
	snow_mat.roughness = 0.9

	# Platosu: üst disk (çimen) + alt konik kaya
	var top := StaticBody3D.new()
	top.name = "EagleGround"
	var tm := CylinderMesh.new()
	tm.top_radius = 30.0
	tm.bottom_radius = 30.0
	tm.height = 1.5
	tm.material = grass_mat
	var tmi := MeshInstance3D.new()
	tmi.mesh = tm
	tmi.position.y = -0.75
	top.add_child(tmi)
	var tcol := CollisionShape3D.new()
	var tcs := CylinderShape3D.new()
	tcs.radius = 30.0
	tcs.height = 1.5
	tcol.shape = tcs
	tcol.position.y = -0.75
	top.add_child(tcol)
	arena.add_child(top)

	var under := MeshInstance3D.new()
	var um := CylinderMesh.new()
	um.top_radius = 30.0
	um.bottom_radius = 3.0
	um.height = 34.0
	um.material = rock_mat
	under.mesh = um
	under.position.y = -18.0
	arena.add_child(under)

	# Kar zirvesi (platonun üstünde küçük tümsek)
	var peak := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 6.0
	pm.height = 4.0
	pm.material = snow_mat
	peak.mesh = pm
	peak.position = Vector3(0, 0.4, -12)
	peak.scale = Vector3(1, 0.55, 1)
	arena.add_child(peak)

	# Kenar kayalıkları
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 12:
		var rock := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = rng.randf_range(0.8, 1.8)
		rm.height = rm.radius * 1.5
		rm.material = rock_mat
		rock.mesh = rm
		var a := TAU * float(i) / 12.0 + rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(26.0, 29.5)
		rock.position = Vector3(cos(a) * r, 0.3, sin(a) * r)
		rock.scale.y = rng.randf_range(0.7, 1.3)
		arena.add_child(rock)

	# Görünmez kenar duvarı: oyuncu platodan düşmesin
	var rim := StaticBody3D.new()
	rim.name = "EagleRim"
	for i in 16:
		var seg := CollisionShape3D.new()
		var segs := BoxShape3D.new()
		segs.size = Vector3(13.0, 5.0, 1.0)
		seg.shape = segs
		var a := TAU * float(i) / 16.0
		seg.position = Vector3(cos(a) * 30.5, 2.5, sin(a) * 30.5)
		seg.rotation.y = -a + PI / 2.0
		rim.add_child(seg)
	arena.add_child(rim)

	# Aydınlatma: dağ havası + altın alarm
	var key := OmniLight3D.new()
	key.light_color = Color(0.75, 0.85, 1.0)
	key.light_energy = 1.8
	key.omni_range = 60.0
	key.position = Vector3(0, 20.0, 0)
	arena.add_child(key)
	var alarm := OmniLight3D.new()
	alarm.light_color = Color(1.0, 0.6, 0.2)
	alarm.light_energy = 1.0
	alarm.omni_range = 18.0
	alarm.position = Vector3(0, 5.0, 8.0)
	arena.add_child(alarm)

	# Kartal boss
	var eagle := CharacterBody3D.new()
	eagle.name = "EagleBoss"
	eagle.set_script(load("res://scripts/eagle_boss.gd"))
	eagle.position = EAGLE_ARENA_POS + Vector3(0.0, 8.0, -6.0)
	eagle.set("ground_y", EAGLE_ARENA_POS.y)
	eagle.set("arena_center", EAGLE_ARENA_POS)
	add_child(eagle)
	eagle_boss = eagle

func _on_eagle_defeated() -> void:
	if eagle_defeated:
		return
	eagle_defeated = true
	_show_notice(_tr("notice.eagle_down"))
	_build_eagle_return_portal()
	_spawn_arena_rewards(7, EAGLE_ARENA_POS)

func _build_eagle_return_portal() -> void:
	if eagle_return_portal_visual:
		return
	var portal := Node3D.new()
	portal.name = "EagleReturnPortal"
	portal.position = EAGLE_ARENA_POS + Vector3(0.0, 1.4, 20.0)
	add_child(portal)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.6, 0.85, 0.5)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.6, 0.85)
	glow_mat.emission_energy_multiplier = 2.5
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.7
	rm.outer_radius = 1.0
	rm.rings = 24
	rm.ring_segments = 8
	rm.material = glow_mat
	ring.mesh = rm
	portal.add_child(ring)
	eagle_return_portal_visual = ring
	eagle_return_portal_pos = portal.global_position

	var area := Area3D.new()
	area.name = "EagleReturnPortalArea"
	area.position = portal.position
	add_child(area)
	var acol := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = 2.0
	acol.shape = ash
	area.add_child(acol)
	area.body_entered.connect(func(body: Node) -> void:
		var p := get_node_or_null("Player")
		if p == null or body != p:
			return
		_teleport_player(gul_front_pos + Vector3(0.0, 0.0, 1.8))
		_show_notice(_tr("notice.back_home"))
	)

func _build_kitchen_ladder() -> void:
	# Mutfak yanında, evin dış duvarına dayalı dik merdiven
	var ladder := Area3D.new()
	ladder.name = "KitchenLadder"
	ladder.add_to_group("ladder")
	ladder.position = Vector3(-3.3, 0.0, -18.45)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 7.4, 0.6)
	col.shape = shape
	col.position = Vector3(0.0, 3.7, 0.0)
	ladder.add_child(col)
	add_child(ladder)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.45, 0.45, 0.50)
	metal.metallic = 0.4
	metal.roughness = 0.5
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.28, 0.16)
	wood.roughness = 0.9

	for xoff in [-0.18, 0.18]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.06, 7.2, 0.06)
		rail.mesh = rm
		rail.material_override = metal
		rail.position = Vector3(xoff, 3.6, 0.0)
		ladder.add_child(rail)

	for i in range(14):
		var step := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.42, 0.04, 0.08)
		step.mesh = sm
		step.material_override = wood
		step.position = Vector3(0.0, 0.35 + float(i) * 0.48, 0.0)
		ladder.add_child(step)

func _spawn_stars(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 1.0, 0.95, 1.0)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 1.0, 0.9)
	star_mat.emission_energy_multiplier = 5.0
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.material = star_mat
	for i in count:
		var s := MeshInstance3D.new()
		s.mesh = mesh
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(20.0, 65.0)
		var height := rng.randf_range(25.0, 55.0)
		s.position = Vector3(cos(angle) * dist, height, sin(angle) * dist)
		var sc := rng.randf_range(0.4, 1.2)
		s.scale = Vector3.ONE * sc
		s.visible = false
		add_child(s)
		stars.append(s)

func _spawn_clouds(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.96, 0.97, 1.0, 0.85)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cmesh := SphereMesh.new()
	cmesh.radius = 2.6
	cmesh.height = 2.2
	cmesh.material = cmat
	for i in count:
		var cloud := Node3D.new()
		cloud.position = Vector3(rng.randf_range(-65.0, 65.0), rng.randf_range(22.0, 28.0), rng.randf_range(-65.0, 65.0))
		for p in [Vector3(0, 0, 0), Vector3(2.2, -0.3, 0.4), Vector3(-2.0, -0.2, -0.3)]:
			var puff := MeshInstance3D.new()
			puff.mesh = cmesh
			puff.position = p
			puff.scale = Vector3(1.3, 0.7, 1.1)
			cloud.add_child(puff)
		add_child(cloud)
		clouds.append(cloud)

func _sample_water_edge_points(rng: RandomNumberGenerator, count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var attempts := 0
	while points.size() < count and attempts < count * 30:
		attempts += 1
		var x := rng.randf_range(-58.0, 58.0)
		var z := rng.randf_range(-58.0, 58.0)
		if _is_in_water(x, z) or _is_on_road(x, z):
			continue
		var lake_dist := Vector2(x + 28.0, z + 24.0).length()
		var river_x := 24.0 + sin(z * 0.07) * 5.0
		var river_dist := absf(x - river_x)
		var near_lake := lake_dist >= 6.5 and lake_dist < 10.5
		var near_river := river_dist >= 2.0 and river_dist < 5.5
		if near_lake or near_river:
			points.append(Vector3(x, _get_height(x, z), z))
	return points

func _spawn_animals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var animal_script := load("res://scripts/animal.gd")
	var water_points := _sample_water_edge_points(rng, 24)
	# Normal tavşan popülasyonu; aşırı kalabalık olmasın.
	for i in 10:
		var rabbit = animal_script.new()
		rabbit.animal_type = "rabbit"
		# Şehirden dönüşte de tavşanlar yeniden görünür olsun; gece yalnızca
		# daha sakin dolaşırlar, tamamen gizlenmezler.
		rabbit.night_active = true
		if i < 5 and not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			var rp := wp + Vector3(rng.randf_range(-1.5, 1.5), 0.2, rng.randf_range(-1.5, 1.5))
			# Kenar noktası suya çok yakınsa tavşan suya doğmasın
			if _is_in_water(rp.x, rp.z):
				rp = wp + Vector3(0.0, 0.2, 0.0)
			rabbit.position = rp
			rabbit.position.y = _get_height(rabbit.position.x, rabbit.position.z) + 0.2
		elif i < 9:
			# Şirin Dayı görevi için mağara çevresinde garanti av alanı.
			var cave_x := -52.0 + rng.randf_range(-8.0, 8.0)
			var cave_z := -48.0 + rng.randf_range(-8.0, 8.0)
			if _is_in_water(cave_x, cave_z):
				cave_x += 5.0
			rabbit.position = Vector3(cave_x, _get_height(cave_x, cave_z) + 0.2, cave_z)
		else:
			var near_pos := _random_rabbit_pos(rng)
			rabbit.position = near_pos + Vector3(0.0, 0.2, 0.0)
		rabbit.wander_points = water_points
		rabbit.wander_bias = 0.45
		add_child(rabbit)
	for i in 12:
		var bird = animal_script.new()
		bird.animal_type = "bird"
		bird.night_active = i < 3
		if not tree_positions.is_empty() and i < 8:
			var tree_pos: Vector3 = tree_positions[rng.randi() % tree_positions.size()]
			var orbit_r := rng.randf_range(1.8, 3.5)
			var flight_y := tree_pos.y + rng.randf_range(3.5, 5.5)
			bird.orbit_center = Vector3(tree_pos.x, flight_y, tree_pos.z)
			bird.orbit_radius = orbit_r
			bird.orbit_speed = rng.randf_range(0.7, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
			bird.orbit_angle = rng.randf_range(0.0, TAU)
			bird.position = bird.orbit_center + Vector3(cos(bird.orbit_angle), 0.0, sin(bird.orbit_angle)) * orbit_r
		else:
			var cx := _random_pos(rng)
			var flight_y := _get_height(cx.x, cx.z) + rng.randf_range(4.0, 7.0)
			bird.orbit_center = Vector3(cx.x, flight_y, cx.z)
			bird.orbit_radius = rng.randf_range(1.5, 3.0)
			bird.orbit_speed = rng.randf_range(0.6, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)
			bird.orbit_angle = rng.randf_range(0.0, TAU)
			bird.position = bird.orbit_center + Vector3(cos(bird.orbit_angle), 0.0, sin(bird.orbit_angle)) * bird.orbit_radius
		add_child(bird)

	# Yengeçler: su kenarında, su içinde olabilir
	for i in 6:
		var crab = animal_script.new()
		crab.animal_type = "crab"
		crab.night_active = false
		if not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			crab.position = wp + Vector3(rng.randf_range(-2.0, 2.0), 0.0, rng.randf_range(-2.0, 2.0))
			crab.position.y = _get_height(crab.position.x, crab.position.z) + 0.1
		else:
			crab.position = _random_pos(rng) + Vector3(0.0, 0.1, 0.0)
		add_child(crab)

	# Sincaplar: ağaç dipllerinde
	for i in 8:
		var squirrel = animal_script.new()
		squirrel.animal_type = "squirrel"
		squirrel.night_active = false
		if not tree_positions.is_empty():
			var tree_pos: Vector3 = tree_positions[rng.randi() % tree_positions.size()]
			squirrel.position = tree_pos + Vector3(rng.randf_range(-2.0, 2.0), 0.2, rng.randf_range(-2.0, 2.0))
			squirrel.position.y = _get_height(squirrel.position.x, squirrel.position.z) + 0.2
		else:
			squirrel.position = _random_pos(rng) + Vector3(0.0, 0.2, 0.0)
		add_child(squirrel)

	# Yılanlar: kaya dipllerinde
	for i in 6:
		var snake = animal_script.new()
		snake.animal_type = "snake"
		snake.night_active = false
		snake.position = _random_pos(rng) + Vector3(0.0, 0.15, 0.0)
		add_child(snake)

	# Kaplumbağalar: su kenarında, yavaş hareket
	for i in 4:
		var turtle = animal_script.new()
		turtle.animal_type = "turtle"
		turtle.night_active = false
		if not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			turtle.position = wp + Vector3(rng.randf_range(-1.5, 1.5), 0.1, rng.randf_range(-1.5, 1.5))
			turtle.position.y = _get_height(turtle.position.x, turtle.position.z) + 0.1
		else:
			turtle.position = _random_pos(rng) + Vector3(0.0, 0.1, 0.0)
		add_child(turtle)

	# Kirpiler: ağaç diplerinde ve çalılıklarda yavaş dolaşır
	for i in 6:
		var hedgehog = animal_script.new()
		hedgehog.animal_type = "hedgehog"
		hedgehog.night_active = false
		if not tree_positions.is_empty() and rng.randf() < 0.7:
			var tree_pos: Vector3 = tree_positions[rng.randi() % tree_positions.size()]
			hedgehog.position = tree_pos + Vector3(rng.randf_range(-2.5, 2.5), 0.1, rng.randf_range(-2.5, 2.5))
			hedgehog.position.y = _get_height(hedgehog.position.x, hedgehog.position.z) + 0.1
		else:
			hedgehog.position = _random_pos(rng) + Vector3(0.0, 0.1, 0.0)
		add_child(hedgehog)

	# Ördekler: göl/nehir suyu üzerinde yüzer (karada gezmez)
	for i in 6:
		var duck = animal_script.new()
		duck.animal_type = "duck"
		duck.night_active = false
		var placed := false
		for attempt in 60:
			var wx := rng.randf_range(-58.0, 58.0)
			var wz := rng.randf_range(-58.0, 58.0)
			if _is_in_water(wx, wz):
				duck.position = Vector3(wx, -0.35, wz)
				placed = true
				break
		if not placed:
			duck.position = Vector3(-28.0, -0.35, -24.0) # göl merkezi
		add_child(duck)

	# Martılar: su kenarında uçan kuşlar
	for i in 8:
		var seagull = animal_script.new()
		seagull.animal_type = "seagull"
		seagull.night_active = false
		if not water_points.is_empty():
			var wp: Vector3 = water_points[rng.randi() % water_points.size()]
			var flight_y := wp.y + rng.randf_range(4.0, 8.0)
			seagull.orbit_center = Vector3(wp.x, flight_y, wp.z)
			seagull.orbit_radius = rng.randf_range(6.0, 12.0)
			seagull.orbit_speed = rng.randf_range(0.8, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0)
			seagull.orbit_angle = rng.randf_range(0.0, TAU)
			seagull.position = seagull.orbit_center + Vector3(cos(seagull.orbit_angle), 0.0, sin(seagull.orbit_angle)) * seagull.orbit_radius
		else:
			seagull.position = _random_pos(rng) + Vector3(0.0, rng.randf_range(5.0, 9.0), 0.0)
		add_child(seagull)

func _random_rabbit_pos(rng: RandomNumberGenerator) -> Vector3:
	# Oyuncu çevresinde görünür bir popülasyon tut; su, yol ve evin içi hariç.
	for _i in 30:
		var x := rng.randf_range(-24.0, 24.0)
		var z := rng.randf_range(-24.0, 24.0)
		if Vector2(x, z).length() < 5.0 or Vector2(x, z + 14.0).length() < 8.5:
			continue
		if _is_on_road(x, z) or _is_in_water(x, z):
			continue
		return Vector3(x, _get_height(x, z), z)
	return _random_pos(rng)

func _spawn_grass(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var grass_centers: Array[Vector3] = []
	for g in 20:
		grass_centers.append(_random_pos(rng))

	var grass_mat: Material
	var grass_shader := ShaderMaterial.new()
	grass_shader.shader = load("res://shaders/wind_vegetation.gdshader")
	grass_shader.set_shader_parameter("base_color", Color(0.22, 0.52, 0.18))
	grass_mat = grass_shader

	# Otları kutu yerine tabanı geniş, ucu sivri ince yapraklar olarak üret.
	var gmesh := CylinderMesh.new()
	gmesh.top_radius = 0.004
	gmesh.bottom_radius = 0.045
	gmesh.height = 0.38
	gmesh.radial_segments = 5
	gmesh.material = grass_mat

	var blades_per_clump := 3
	var total := count * blades_per_clump
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = gmesh
	mm.instance_count = total

	var idx := 0
	for i in count:
		var pos: Vector3
		if rng.randf() < 0.82 and not grass_centers.is_empty():
			var center := grass_centers[rng.randi() % grass_centers.size()]
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.0, 4.0)
			var gx := center.x + cos(a) * r
			var gz := center.z + sin(a) * r
			pos = Vector3(gx, _get_height(gx, gz), gz)
			if _is_on_road(gx, gz) or _is_in_water(gx, gz):
				pos = _random_pos(rng)
		else:
			pos = _random_pos(rng)
		for b in blades_per_clump:
			var t := Transform3D.IDENTITY
			t = t.rotated(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
			t = t.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
			t.origin = pos + Vector3(rng.randf_range(-0.2, 0.2), 0.15, rng.randf_range(-0.2, 0.2))
			mm.set_instance_transform(idx, t)
			idx += 1

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	mmi.visibility_range_end = 62.0
	add_child(mmi)

func _spawn_flowers(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 606

	# Sap: ince, üstte daha da incelen konik silindir
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.005
	stem_mesh.bottom_radius = 0.019
	stem_mesh.height = 0.44
	stem_mesh.radial_segments = 8
	var stem_mat: Material
	var stem_shader := ShaderMaterial.new()
	stem_shader.shader = load("res://shaders/wind_vegetation.gdshader")
	stem_shader.set_shader_parameter("base_color", Color(0.16, 0.4, 0.13))
	stem_shader.set_shader_parameter("wind_strength", 0.08)
	stem_mat = stem_shader
	stem_mesh.material = stem_mat

	# Yaprak: yassı yeşil elips
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 0.055
	leaf_mesh.height = 0.026
	leaf_mesh.radial_segments = 10
	leaf_mesh.rings = 4
	var leaf_mat: Material
	var flower_leaf_shader := ShaderMaterial.new()
	flower_leaf_shader.shader = load("res://shaders/wind_vegetation.gdshader")
	flower_leaf_shader.set_shader_parameter("base_color", Color(0.2, 0.5, 0.16))
	flower_leaf_shader.set_shader_parameter("wind_strength", 0.09)
	leaf_mat = flower_leaf_shader
	leaf_mesh.material = leaf_mat

	# Taç yaprağı ölçüleri: küçük yassı küre, instance ölçeğiyle uzatılır (renk başına ayrı mesh gerekir)

	# Merkez: küçük sarı başcık
	var center_mesh := SphereMesh.new()
	center_mesh.radius = 0.026
	center_mesh.height = 0.035
	center_mesh.radial_segments = 10
	center_mesh.rings = 4
	var center_mat: Material
	var flower_center_shader := ShaderMaterial.new()
	flower_center_shader.shader = load("res://shaders/wind_vegetation.gdshader")
	flower_center_shader.set_shader_parameter("base_color", Color(0.95, 0.78, 0.15))
	flower_center_shader.set_shader_parameter("wind_strength", 0.06)
	center_mat = flower_center_shader
	center_mesh.material = center_mat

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
		var cl := rng.randf_range(1.2, 4.5)
		var pos := c
		var found := false
		for _t in 16:
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.4, cl)
			var cand := c + Vector3(cos(a) * r, 0.0, sin(a) * r)
			# Su kontrolü: _is_in_water dar kapsamlı; arazi -0.35 altındaysa (sığ su dahil) çiçek olmaz.
			# Nehir yatağı (kaynak/şelale dahil, su üstü olsa bile) da elenir — çiçek yalnızca kıyıda.
			var cand_rx := 24.0 + sin(cand.z * 0.07) * 5.0
			if _is_in_water(cand.x, cand.z) or _is_on_road(cand.x, cand.z) or _get_height(cand.x, cand.z) < -0.3 or absf(cand.x - cand_rx) < 3.4:
				continue
			pos = Vector3(cand.x, _get_height(cand.x, cand.z), cand.z)
			found = true
			break
		# Güvenlik: geçerli kara noktası bulunamadıysa çiçeği gizle (su/ yol / nehir yatağı üstünde kalmasın)
		var pos_rx := 24.0 + sin(pos.z * 0.07) * 5.0
		if not found and (_is_in_water(pos.x, pos.z) or _is_on_road(pos.x, pos.z) or _get_height(pos.x, pos.z) < -0.3 or absf(pos.x - pos_rx) < 3.4):
			hidden.append(true)
		else:
			hidden.append(false)
		spots.append(pos)
		scales.append(rng.randf_range(0.7, 1.5))
		yaws.append(rng.randf_range(0.0, TAU))
		tilts.append(rng.randf_range(-0.18, 0.18))
		color_idx.append(rng.randi() % palette.size())
		leaf_side.append(1.0 if rng.randf() < 0.5 else -1.0)
		petal_phase.append(rng.randf_range(0.0, TAU))

	var stem_mm := MultiMesh.new()
	stem_mm.transform_format = MultiMesh.TRANSFORM_3D
	stem_mm.mesh = stem_mesh
	stem_mm.instance_count = count

	var leaf_mm := MultiMesh.new()
	leaf_mm.transform_format = MultiMesh.TRANSFORM_3D
	leaf_mm.mesh = leaf_mesh
	leaf_mm.instance_count = count * 6

	var petal_mms: Array[MultiMesh] = []
	var petal_idx: Array[int] = []
	for c in palette.size():
		var n := 0
		for ci in color_idx:
			if ci == c:
				n += 1
		var pm := MultiMesh.new()
		pm.transform_format = MultiMesh.TRANSFORM_3D
		var petal_mesh := SphereMesh.new()
		petal_mesh.radius = 0.047
		petal_mesh.height = 0.025
		petal_mesh.radial_segments = 10
		petal_mesh.rings = 4
		var pmat := ShaderMaterial.new()
		pmat.shader = load("res://shaders/wind_vegetation.gdshader")
		pmat.set_shader_parameter("base_color", palette[c])
		pmat.set_shader_parameter("wind_strength", 0.10)
		petal_mesh.material = pmat
		pm.mesh = petal_mesh
		pm.instance_count = n * 12
		petal_mms.append(pm)
		petal_idx.append(0)

	var center_mm := MultiMesh.new()
	center_mm.transform_format = MultiMesh.TRANSFORM_3D
	center_mm.mesh = center_mesh
	center_mm.instance_count = count

	for i in count:
		var pos: Vector3 = spots[i]
		var sc: float = 0.0 if hidden[i] else scales[i]
		var yaw: float = yaws[i]
		var tilt: float = tilts[i]
		var stem_euler := Vector3(tilt, yaw, tilt * 0.6)
		var stem_t := Transform3D(Basis.from_euler(stem_euler), pos + Vector3(0.0, 0.21 * sc, 0.0))
		stem_t = stem_t.scaled(Vector3(sc, sc, sc))
		stem_mm.set_instance_transform(i, stem_t)

		# Yaprak: sapın orta hizasında, rastgele yana açılmış yassı elips
		var leaf_idx := i * 6
		var leaf_pos := pos + Vector3(cos(yaw + leaf_side[i] * 1.9) * 0.045 * sc, 0.2 * sc, sin(yaw + leaf_side[i] * 1.9) * 0.045 * sc)
		var leaf_t := Transform3D(Basis.from_euler(Vector3(-0.9, yaw + leaf_side[i] * 1.9, 0.0)), leaf_pos)
		leaf_t = leaf_t.scaled(Vector3(1.7 * sc, 0.4 * sc, 0.8 * sc))
		leaf_mm.set_instance_transform(leaf_idx, leaf_t)

		# Çanak yapraklar: taçın hemen altında dışa sarkan 5 küçük yeşil yaprak
		var head_pos0 := pos + Vector3(0.0, 0.42 * sc, 0.0)
		for s in 5:
			var sa := yaw + float(s) * TAU / 5.0 + 0.4
			var sp := head_pos0 + Vector3(cos(sa) * 0.03 * sc, -0.015 * sc, sin(sa) * 0.03 * sc)
			var st := Transform3D(Basis.from_euler(Vector3(0.55, sa, 0.0)), sp)
			st = st.scaled(Vector3(0.85 * sc, 0.3 * sc, 0.55 * sc))
			leaf_mm.set_instance_transform(leaf_idx + 1 + s, st)

		# Taç: tepe noktası — dış halka 6 yatık taç + iç halka 6 dik taç + merkez
		var head_pos := pos + Vector3(0.0, 0.42 * sc, 0.0)
		var ci: int = color_idx[i]
		var phase: float = petal_phase[i]
		for p in 6:
			var a := phase + float(p) * TAU / 6.0
			var px := head_pos.x + cos(a) * 0.038 * sc
			var pz := head_pos.z + sin(a) * 0.038 * sc
			var petal_t := Transform3D(Basis.from_euler(Vector3(0.0, a, -0.5 + rng.randf_range(-0.08, 0.08))), Vector3(px, head_pos.y + 0.006 * sc, pz))
			petal_t = petal_t.scaled(Vector3(1.5 * sc, 0.45 * sc, 0.85 * sc))
			petal_mms[ci].set_instance_transform(petal_idx[ci], petal_t)
			petal_idx[ci] += 1
		for p in 6:
			var a2 := phase + (float(p) + 0.5) * TAU / 6.0
			var px2 := head_pos.x + cos(a2) * 0.02 * sc
			var pz2 := head_pos.z + sin(a2) * 0.02 * sc
			var inner_t := Transform3D(Basis.from_euler(Vector3(0.0, a2, -0.12 + rng.randf_range(-0.06, 0.06))), Vector3(px2, head_pos.y + 0.022 * sc, pz2))
			inner_t = inner_t.scaled(Vector3(1.05 * sc, 0.6 * sc, 0.7 * sc))
			petal_mms[ci].set_instance_transform(petal_idx[ci], inner_t)
			petal_idx[ci] += 1

		var center_t := Transform3D(Basis(), head_pos + Vector3(0.0, 0.012 * sc, 0.0))
		center_t = center_t.scaled(Vector3.ONE * sc)
		center_mm.set_instance_transform(i, center_t)

	var stems := MultiMeshInstance3D.new()
	stems.name = "FlowerStems"
	stems.multimesh = stem_mm
	stems.visibility_range_end = 82.0
	add_child(stems)
	var leaves := MultiMeshInstance3D.new()
	leaves.name = "FlowerLeaves"
	leaves.multimesh = leaf_mm
	leaves.visibility_range_end = 82.0
	add_child(leaves)
	var centers_mm := MultiMeshInstance3D.new()
	centers_mm.name = "FlowerCenters"
	centers_mm.multimesh = center_mm
	centers_mm.visibility_range_end = 82.0
	add_child(centers_mm)
	for c in petal_mms.size():
		var petals := MultiMeshInstance3D.new()
		petals.name = "FlowerPetals%d" % c
		petals.multimesh = petal_mms[c]
		petals.visibility_range_end = 82.0
		add_child(petals)

func _spawn_seaweed(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 707

	# Su yosunu örnekleme havuzu: yalnızca göl ve nehir yatağının içi.
	var spots: Array[Vector3] = []
	var attempts := 0
	while spots.size() < count and attempts < count * 12:
		attempts += 1
		var use_pond := rng.randf() < 0.45
		var candidate := Vector3.ZERO
		if use_pond:
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.3, 5.6)
			candidate = Vector3(-28.0 + cos(a) * r, 0.0, -24.0 + sin(a) * r)
		else:
			var z := rng.randf_range(-55.0, 55.0)
			var rx := 24.0 + sin(z * 0.07) * 5.0
			candidate = Vector3(rx + rng.randf_range(-1.3, 1.3), 0.0, z)
		if _is_in_water(candidate.x, candidate.z):
			spots.append(candidate)
	while spots.size() < count:
		# Teorik olarak yalnızca yukarıdaki göl/nehir örneklerinden gelir.
		spots.append(Vector3(-28.0, -0.5, -24.0))

	# Uzun ince yosun sapları (kelp)
	var kelp_mesh := CylinderMesh.new()
	kelp_mesh.top_radius = 0.012
	kelp_mesh.bottom_radius = 0.045
	kelp_mesh.height = 1.0
	kelp_mesh.radial_segments = 5
	var kelp_mat: Material
	var kelp_shader := ShaderMaterial.new()
	kelp_shader.shader = load("res://shaders/wind_vegetation.gdshader")
	kelp_shader.set_shader_parameter("base_color", Color(0.09, 0.32, 0.14))
	kelp_shader.set_shader_parameter("wind_strength", 0.16)
	kelp_shader.set_shader_parameter("wind_speed", 0.8)
	kelp_mat = kelp_shader
	kelp_mesh.material = kelp_mat

	var kelp_mm := MultiMesh.new()
	kelp_mm.transform_format = MultiMesh.TRANSFORM_3D
	kelp_mm.mesh = kelp_mesh
	kelp_mm.instance_count = count

	# Yassı yosun öbekleri (göl/nehir tabanındaki koyu yeşil katman)
	var moss_mesh := SphereMesh.new()
	moss_mesh.radius = 0.16
	moss_mesh.height = 0.07
	moss_mesh.radial_segments = 7
	moss_mesh.rings = 3
	var moss_mat: Material
	var moss_shader := ShaderMaterial.new()
	moss_shader.shader = load("res://shaders/wind_vegetation.gdshader")
	moss_shader.set_shader_parameter("base_color", Color(0.1, 0.28, 0.13))
	moss_shader.set_shader_parameter("wind_strength", 0.035)
	moss_mat = moss_shader
	moss_mesh.material = moss_mat

	var moss_mm := MultiMesh.new()
	moss_mm.transform_format = MultiMesh.TRANSFORM_3D
	moss_mm.mesh = moss_mesh
	moss_mm.instance_count = count

	for i in count:
		var p: Vector3 = spots[i]
		# Kelp: tabandan su yüzeyinin hemen altına uzanır (tepe ~-0.55, dip ~-1.4)
		var kh := rng.randf_range(0.8, 1.35)
		var ky := -0.55 - kh * 0.5 - rng.randf_range(0.0, 0.1)
		var kt := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))), Vector3(p.x, ky, p.z))
		kt = kt.scaled(Vector3(rng.randf_range(0.8, 1.6), kh, rng.randf_range(0.8, 1.6)))
		kelp_mm.set_instance_transform(i, kt)
		# Yosun öbeği: zemine yapışık koyu yastık
		var ms := rng.randf_range(0.7, 1.9)
		var mt := Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(p.x + rng.randf_range(-0.3, 0.3), -0.52, p.z + rng.randf_range(-0.3, 0.3)))
		mt = mt.scaled(Vector3(ms, 1.0, ms * rng.randf_range(0.7, 1.3)))
		moss_mm.set_instance_transform(i, mt)

	var kelp := MultiMeshInstance3D.new()
	kelp.name = "Seaweed"
	kelp.multimesh = kelp_mm
	kelp.visibility_range_end = 90.0
	add_child(kelp)
	var moss := MultiMeshInstance3D.new()
	moss.name = "MossPatches"
	moss.multimesh = moss_mm
	moss.visibility_range_end = 90.0
	add_child(moss)

func _spawn_bugs(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bug_script := load("res://scripts/bug.gd")
	for i in count:
		var bug := Node3D.new()
		bug.set_script(bug_script)
		bug.bug_kind = "bee" if i % 4 == 0 else "butterfly"
		var pos := _random_pos(rng)
		bug.anchor = pos
		bug.position = pos + Vector3(0.0, rng.randf_range(0.9, 1.8), 0.0)
		add_child(bug)
