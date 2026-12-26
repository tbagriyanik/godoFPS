extends Node3D

const UIIcons := preload("res://scripts/ui_icons.gd")
func _tr(key: String) -> String:
	return LanguageManager.t(key)

const MD := preload("res://scripts/model_detail.gd")
const NpcModels := preload("res://scripts/npc_models.gd")
const CityNPC := preload("res://scripts/city_npc.gd")
const CityTraffic := preload("res://scripts/city_traffic.gd")
const CityTaxi := preload("res://scripts/city_taxi.gd")
const CityAIDirector := preload("res://scripts/city_ai_director.gd")
const CityCrossingCoordinator := preload("res://scripts/city_crossing_coordinator.gd")
const MapOverlayScript := preload("res://scripts/map_overlay.gd")
const SkySystemScript := preload("res://scripts/world/sky_system.gd")
const MapLookScript := preload("res://scripts/world/map_look.gd")
const DayNightCycleScript := preload("res://scripts/world/day_night_cycle.gd")
const SFX := preload("res://scripts/SFX.gd")

var _returning_home := false

# Gün/gece döngüsü (city_time: 0.0=gece yarısı, 0.25=sabah, 0.5=öğle, 0.75=akşam)
# Ana haritadaki time_of_day ile aynı ölçek; kayıt üzerinden paylaşılır.
var city_time: float = 0.3
var city_day_length: float = 28800.0 # world_gen day_duration ile aynı
var city_day_count: int = 1
## Ana dünyadaki hikâye aşaması; şehir diyalogları (city_return.dialogue) bunu okur.
var story_stage: int = 0
var _day_wraps: int = 0 # şehirde geçen gün dönüşleri (ana haritada _on_new_day için)
var _clouds: Array = []
var _fx: DayNightCycle = null
var _clock_label: RichTextLabel = null
var _day_label: RichTextLabel = null
var _clock_minute: int = -1
# Yağmur/toz: DayNightCycle._setup_rain ve _setup_dust bu alanları kullanır.
var rain_timer: float = 0.0
var rain_chance: float = 0.0
var rain_enabled: bool = false
var rain_audio: AudioStreamPlayer = null
var rain_particles: GPUParticles3D = null
var rain_splash_particles: GPUParticles3D = null
var dust_particles: GPUParticles3D = null
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun: DirectionalLight3D = null
var _lamp_lights: Array[OmniLight3D] = []
var _lamp_glows: Array[MeshInstance3D] = []
var _bulb_mat: StandardMaterial3D = null
var _city_mat_cache: Dictionary = {}
var _city_ambience: AudioStreamPlayer = null
var _city_traffic_audio: AudioStreamPlayer = null
var _city_reverb: AudioEffectReverb = null
var _city_reverb_zone: Area3D = null
var _player_node: Node3D = null
var _lamp_update_t: float = 0.0
var city_events: CityEvents = null
var _event_rng := RandomNumberGenerator.new()
var sky_system: SkySystem = null
var city_npc
var city_traffic
var city_taxi
# Yayaların ihtiyaç ziyaretleri (market ve parklar) için ortak konumlar.
const SHOP_POSITION := Vector3(42.0, 0.0, 42.0)
const PARK_CENTERS := [Vector3(-12.0, 0.0, 12.0), Vector3(12.0, 0.0, -12.0), Vector3(-12.0, 0.0, -12.0)]
const FAIR_POSITION := Vector3(-42.0, 0.0, 42.0)
## Tahliye toplanma alanı: hastane önü; yayalar en yakın kaldırım köşesine gider.
const SAFE_POSITION := Vector3(-42.0, 0.0, -42.0)
const LAMP_LIGHT_RANGE := 22.0
const LANDMARK_NAMES_TR := ["Hastane", "Okul", "Postane", "İtfaiye", "Otobüs Durağı", "Benzinlik", "Fast Food", "Kafe"]
const LANDMARK_NAMES_EN := ["Hospital", "School", "Post Office", "Fire Station", "Bus Stop", "Gas Station", "Fast Food", "Cafe"]
const CITY_STREET_COORDS: Array[float] = [-24.0, 0.0, 24.0]
const CITY_ROAD_WIDTH := 9.0
const CITY_SIDEWALK_WIDTH := 2.4

func _ready() -> void:
	city_npc = CityNPC.new(self)
	city_traffic = CityTraffic.new(self)
	city_taxi = CityTaxi.new(self)
	_setup_city_environment()
	GameSettings.ensure_loaded()
	GraphicsQuality.apply(GameSettings.quality, self)
	sky_system = SkySystemScript.new()
	sky_system.setup(_env, _sun)
	_restore_shared_clock()
	_build_city()
	var crossing_coordinator := CityCrossingCoordinator.new()
	crossing_coordinator.name = "CityCrossingCoordinator"
	add_child(crossing_coordinator)
	for signal_node in get_tree().get_nodes_in_group("city_traffic_signals"):
		var crossing_axis := "z" if absf(signal_node.position.x) < 0.1 else "x"
		crossing_coordinator._signal_routes["%s:%d:%d" % [crossing_axis, int(signal_node.position.x), int(signal_node.position.z)]] = signal_node
	var ai_director := CityAIDirector.new()
	ai_director.name = "CityAIDirector"
	add_child(ai_director)
	city_events = CityEvents.new()
	city_events.name = "CityEvents"
	add_child(city_events)
	city_events.event_started.connect(_on_city_event_started)
	city_events.event_ended.connect(_on_city_event_ended)
	_event_rng.seed = 90210
	_setup_weather()
	_setup_city_ambience()
	_update_day_night()
	var player := get_node_or_null("Player")
	var session := get_node_or_null("/root/GameSession")
	if player:
		_restore_city_player_state(player, session)
		player.global_position = Vector3(0.0, 1.0, 5.5)
		# PlayerHUD is created by Player._ready; refresh once more after the
		# scene settles so the saved bag values are visible in the city HUD.
		call_deferred("_refresh_city_player_ui", player)
	var map_ui = MapOverlayScript.new()
	map_ui.name = "MapUI"
	map_ui.world_half = 160.0
	add_child(map_ui)
	if session:
		session.set("world_load_progress", 1.0)
		session.set("world_ready", true)
		if session.has_method("hide_loading"):
			session.call_deferred("hide_loading")
		if session.has_method("preload_game_scenes"):
			session.call_deferred("preload_game_scenes")

func _restore_city_player_state(player: Node, session: Node) -> void:
	if session and session.has_method("restore_player"):
		session.restore_player(player)
	# Şehirde yay, arbalet ve kılıç kullanılamaz; kayıtlı silah ne olursa olsun taş modu.
	if "weapon_mode" in player:
		player.set("weapon_mode", 1)
	if player.has_method("_sync_weapon_view"):
		player.call("_sync_weapon_view")
	if player.has_method("_update_hotbar"):
		player.call("_update_hotbar")
	if player.has_method("_update_bag_ui"):
		player.call("_update_bag_ui")

func _refresh_city_player_ui(player: Node) -> void:
	if not is_instance_valid(player):
		return
	if player.has_method("refresh_hud"):
		player.call("refresh_hud")
	if player.has_method("_update_hotbar"):
		player.call("_update_hotbar")
	if player.has_method("_update_bag_ui"):
		player.call("_update_bag_ui")

func _get_height(_x: float, _z: float) -> float:
	return 0.0

func _is_in_water(_x: float, _z: float) -> bool:
	return false

## Sokak şeritleri: kaldırım/araç ayırımı tüm şehirde aynı genişliği kullanır.
func _is_on_road(x: float, z: float) -> bool:
	for street: float in CITY_STREET_COORDS:
		if absf(z - street) <= CITY_ROAD_WIDTH * 0.5 and absf(x) <= 60.0:
			return true
		if absf(x - street) <= CITY_ROAD_WIDTH * 0.5 and absf(z) <= 60.0:
			return true
	return false

## Harita dışına düşen oyuncu için kurtarma noktası (şehre giriş noktası).
func nearest_rescue_point(_from_pos: Vector3) -> Vector3:
	return Vector3(0.0, 1.0, 5.5)

func _process(delta: float) -> void:
	_advance_time(delta / city_day_length)
	_update_day_night(delta)
	sky_system.tick(city_time)
	MapLookScript.tick_clouds(_clouds, delta)
	_update_weather(delta)
	_update_city_events()
	_update_city_audio(delta)
	_update_clock_label()

## Şehir olaylarını şehir saatine bağlar: yağmur gerçek hava durumunu izler,
## gece sakinliği hava karardığında başlar, pazar hafta sonları, festival ve
## elektrik/acil durum gün tohumundan türeyen kısa pencerelerde oluşur.
func _update_city_events() -> void:
	if city_events == null:
		return
	city_events.ensure_event(CityEvents.EventType.RAIN, rain_enabled)
	var elev := sin((city_time - 0.25) * TAU)
	var hour := city_time * 24.0
	var day := city_day_count
	city_events.ensure_event(CityEvents.EventType.NIGHT_CALM, elev < -0.08)
	city_events.ensure_event(CityEvents.EventType.MARKET_DAY,
		CityLifeSimulation.is_weekend_day(day) and hour >= 8.0 and hour < 20.0)
	city_events.ensure_event(CityEvents.EventType.FESTIVAL,
		_is_festival_day(day) and hour >= 9.0 and hour < 21.0)
	city_events.ensure_event(CityEvents.EventType.BLACKOUT, _rare_day_window(day, 17, hour))
	city_events.ensure_event(CityEvents.EventType.EMERGENCY, _rare_day_window(day, 91, hour))

## Festival günleri ~11 günde bir, gün batımına dek süren panayır.
func _is_festival_day(day: int) -> bool:
	return posmod(day * 13 + 4, 11) == 0

## Güne özgü deterministik saat penceresi; yalnızca ender günlerde kısa
## elektrik kesintisi / acil durum üretir (aynı gün her girişte aynı sonucu verir).
func _rare_day_window(day: int, salt: int, hour: float) -> bool:
	var h := absi((day * 73856093) ^ (salt * 19349663))
	if h % 9 != 0:
		return false
	var start := 7.0 + float((h / 11) % 1400) / 100.0
	# Oyun saati cinsinden uzunluk; 1 oyun saati = city_day_length/24 gerçek saniye.
	var length := 0.05 + float((h / 13) % 8) / 100.0
	return hour >= start and hour < start + length

func _on_city_event_started(event_type: int, _event_name: String) -> void:
	match event_type:
		CityEvents.EventType.FESTIVAL:
			city_npc.spawn_event_pedestrians(8, event_type, _event_rng)
		CityEvents.EventType.MARKET_DAY:
			city_npc.spawn_event_pedestrians(4, event_type, _event_rng)

func _on_city_event_ended(event_type: int, _event_name: String) -> void:
	match event_type:
		CityEvents.EventType.FESTIVAL, CityEvents.EventType.MARKET_DAY:
			city_npc.despawn_event_pedestrians(event_type)

func _update_city_audio(delta: float) -> void:
	if _city_ambience == null or _city_traffic_audio == null:
		return
	var player := get_node_or_null("Player") as Node3D
	if player == null:
		return
	var edge_distance := maxf(absf(player.global_position.x), absf(player.global_position.z))
	var city_mix := clampf(1.0 - maxf(edge_distance - 34.0, 0.0) / 18.0, 0.0, 1.0)
	var target_db := lerpf(-28.0, -16.0, city_mix)
	_city_ambience.volume_db = lerpf(_city_ambience.volume_db, target_db, clampf(delta * 3.0, 0.0, 1.0))
	var traffic_db := lerpf(-35.0, -23.0, city_mix)
	_city_traffic_audio.volume_db = lerpf(_city_traffic_audio.volume_db, traffic_db, clampf(delta * 3.0, 0.0, 1.0))
	if _city_reverb != null:
		_city_reverb.wet = lerpf(0.02, 0.12, city_mix)

## Ana haritadaki saat ve gün kaydını şehirde de kullanır (kayıt varsa).
func _restore_shared_clock() -> void:
	var session := get_node_or_null("/root/GameSession")
	if session == null or session.get("has_world_state") != true:
		return
	var ws: Dictionary = session.get("world_state")
	city_time = float(ws.get("time_of_day", city_time))
	city_day_count = int(ws.get("day_count", city_day_count))
	story_stage = int(ws.get("story_stage", story_stage))

## Zamanı ilerletir; gün değişirse sayaçları artırır (dönüşte ana haritaya aktarılır).
func _advance_time(day_fraction: float) -> void:
	city_time += day_fraction
	while city_time >= 1.0:
		city_time -= 1.0
		city_day_count += 1
		_day_wraps += 1

## Ana haritadaki yağmur/toz sistemini ve bulutları şehirde de kurar.
func _setup_weather() -> void:
	_fx = DayNightCycleScript.new(self)
	var session := get_node_or_null("/root/GameSession")
	var restored: bool = session != null and session.get("has_world_state") == true
	var ws: Dictionary = session.get("world_state") if restored else {}
	_fx._setup_rain()
	_fx._setup_dust()
	if restored:
		rain_enabled = bool(ws.get("rain_enabled", false))
		rain_chance = float(ws.get("rain_chance", 0.0))
		rain_timer = float(ws.get("rain_timer", rain_timer))
	_fx.sync_rain_emitters()
	MapLookScript.spawn_clouds(self, 10, _clouds)
	var hud := get_node_or_null("HUD")
	if hud:
		var labels: Dictionary = MapLookScript.build_watch_panel(hud, self)
		_clock_label = labels["clock"]
		_day_label = labels["day"]
		_update_clock_label()

func _update_weather(delta: float) -> void:
	if _fx == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		_fx.update_weather_fx(delta, cam)

func _setup_city_ambience() -> void:
	_city_ambience = AudioStreamPlayer.new()
	_city_ambience.name = "CityAmbience"
	_city_ambience.stream = SFX.make_birds_loop()
	_city_ambience.bus = SFX.BUS_AMBIENT
	_city_ambience.volume_db = -16.0
	_city_ambience.autoplay = true
	add_child(_city_ambience)
	_city_traffic_audio = AudioStreamPlayer.new()
	_city_traffic_audio.name = "CityTrafficAmbience"
	_city_traffic_audio.stream = SFX.make_city_traffic_loop()
	_city_traffic_audio.bus = SFX.BUS_AMBIENT
	_city_traffic_audio.volume_db = -23.0
	_city_traffic_audio.autoplay = true
	add_child(_city_traffic_audio)
	var reverb_bus := AudioServer.get_bus_index(SFX.BUS_AMBIENT)
	if reverb_bus >= 0 and AudioServer.get_bus_effect_count(reverb_bus) == 0:
		_city_reverb = AudioEffectReverb.new()
		_city_reverb.room_size = 0.55
		_city_reverb.damping = 0.7
		_city_reverb.wet = 0.12
		AudioServer.add_bus_effect(reverb_bus, _city_reverb)
	elif reverb_bus >= 0:
		_city_reverb = AudioServer.get_bus_effect(reverb_bus, 0) as AudioEffectReverb

## Saat etiketi yalnızca dakika değişince yenilenir.
func _update_clock_label() -> void:
	if _clock_label == null:
		return
	var total_mins := int(city_time * 24.0 * 60.0)
	if total_mins == _clock_minute:
		return
	_clock_minute = total_mins
	UIIcons.set_rich_text(_clock_label, _tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60], 18)
	if _day_label:
		UIIcons.set_rich_text(_day_label, _tr("hud.day") % city_day_count, 13)

# city_time: 0=gece yarısı, 0.25=sabah, 0.5=öğle, 0.75=akşam
func _update_day_night(delta: float = 0.0) -> void:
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
		_sun.light_energy = 1.35 * day_f
	else:
		_sun.light_color = Color(0.55, 0.68, 1.0)
		_sun.light_energy = 0.32 * night_f

# Gökyüzü renkleri SkySystem tarafından yönetilir (sky_system.tick).
	# Ortam ışığı ve sis: tüm haritalarla ortak gündüz/gece eğrisi (bkz. MapLook).
	MapLookScript.apply_daylight(_env, elev)
	# Tek güneşin gölgede bıraktığı sokaklar çok koyu kalmasın: ortam ışığına gündüz tabanı.
	_env.ambient_light_energy = maxf(_env.ambient_light_energy, lerpf(0.6, 0.9, day_f))

	# Sokak lambaları: gece parlar, ampul emissive olur.
	# Işık yalnızca oyuncu yakındayken aktif (Forward+ maliyeti).
	# Lamba görünürlüğü ve emissive 0.25 sn'de bir tazelenir.
	_lamp_update_t -= delta
	if _lamp_update_t <= 0.0:
		_lamp_update_t = 0.25
		if _player_node == null or not is_instance_valid(_player_node):
			_player_node = get_node_or_null("Player") as Node3D
		var lamp_pp: Vector3 = _player_node.global_position if _player_node else Vector3.INF
		var lamp_range_sq := LAMP_LIGHT_RANGE * LAMP_LIGHT_RANGE
		var blackout := city_events != null and city_events.is_active(CityEvents.EventType.BLACKOUT)
		var lamps_on := night_f > 0.03 and not blackout
		for l in _lamp_lights:
			l.light_energy = 2.6 * night_f
			l.visible = lamps_on and (lamp_pp == Vector3.INF or l.global_position.distance_squared_to(lamp_pp) < lamp_range_sq)
		for glow in _lamp_glows:
			if is_instance_valid(glow):
				glow.visible = lamps_on and night_f > 0.25
		if _bulb_mat:
			_bulb_mat.emission_enabled = night_f > 0.5 and not blackout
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
	# Dönüş yolu 1 saat sürer (gidiş-dönüş toplam 2 saat); ana harita bu değerleri kayıttan alır.
	_advance_time(1.0 / 24.0)
	if session and session.get("has_world_state") == true:
		var ws: Dictionary = session.get("world_state")
		ws["time_of_day"] = city_time
		ws["day_count"] = city_day_count
		ws["city_day_wraps"] = _day_wraps
		ws["rain_enabled"] = rain_enabled
		ws["rain_chance"] = rain_chance
		ws["rain_timer"] = rain_timer
		var pedestrian_states: Array = []
		for p in get_tree().get_nodes_in_group("city_pedestrians"):
			if is_instance_valid(p) and not p.has_meta("event_type") and p.has_method("get_save_state"):
				pedestrian_states.append(p.call("get_save_state"))
		ws["pedestrians"] = pedestrian_states
		# Şehir dışındayken hayat devam etsin: pedestrian durumlarını
		# arka-plan yaşam simülasyonuna aktar.
		var sim := CityLifeSimulation
		if sim != null:
			sim.exit_city(pedestrian_states, city_time, city_day_count)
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
	# Şehir haritası ortam ayarlarını ana haritaya uyumlu tutar.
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
	sky.sky_material = sky_mat
	env.sky = sky
	# Renkler ana haritayla aynı paletten gelir.
	MapLookScript.apply_sky_look(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(1, 1, 1, 1)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.09
	env.glow_strength = 0.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_detail = 1.0
	env.ssao_light_affect = 0.35
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.9
	env.ssr_enabled = true
	env.ssr_max_steps = 16
	env.ssr_fade_in = 0.9
	env.ssr_fade_out = 1.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.01
	env.volumetric_fog_albedo = Color(0.75, 0.82, 0.9, 1)
	env.volumetric_fog_sky_affect = 0.5
	# Tonemap, renk derecelendirme, bloom, SSAO/SSR ve sis ana haritayla ortak.
	MapLookScript.apply_post_look(env)
	MapLookScript.apply_fog_look(env)
	# Şehirde nesnelerin zemin temas noktaları aşırı koyulaşmasın: SSAO'nun
	# ışığa etkisini yumuşat (yalnızca bu ortam, ana harita etkilenmez).
	env.ssao_light_affect = 0.25
	env.fog_enabled = true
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
	MapLookScript.apply_sun_look(sun)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.72
	_sun = sun

	var ground := StaticBody3D.new()
	ground.name = "CityGround"
	var ground_mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(240.0, 0.25, 240.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.24, 0.34, 0.22)
	ground_mat.roughness = 1.0
	plane.material = ground_mat
	ground_mesh.mesh = plane
	ground_mesh.position.y = -0.14
	ground.add_child(ground_mesh)
	var ground_col := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(240.0, 0.25, 240.0)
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
	var out: Array = []
	for pair in [
		["MerchantShop", "map.shop", Color(1.0, 0.55, 0.1), "₺", "npc"],
		["CityHospital", "map.hospital", Color(0.95, 0.3, 0.3), "✚", "poi"],
		["CityQuestNpc", "map.quest", Color(0.4, 0.9, 0.5), "✉", "quest"],
		["FairArea", "map.fair", Color(1.0, 0.3, 0.7), "★", "poi"],
	]:
		var n := get_node_or_null(str(pair[0])) as Node3D
		if n:
			out.append({"pos": n.global_position, "text": LanguageManager.t(str(pair[1])), "color": pair[2], "icon": pair[3], "kind": pair[4]})
	for i in PARK_CENTERS.size():
		out.append({"pos": PARK_CENTERS[i], "text": LanguageManager.t("map.park"), "color": Color(0.3, 0.85, 0.4), "icon": "◆", "kind": "poi"})
	# Sarı landmark simgeleri geçici olarak haritadan gizli.
	return out

func _build_city() -> void:
	var road_mat := _city_material(Color(0.16, 0.17, 0.19), 0.98)
	var pavement_mat := _city_material(Color(0.48, 0.49, 0.47), 0.9)
	var marking_mat := _city_material(Color(0.88, 0.76, 0.38), 0.8)
	var crosswalk_mat := _city_material(Color(0.92, 0.92, 0.88), 0.84)
	var curb_mat := _city_material(Color(0.32, 0.33, 0.32), 0.9)
	var signal_red_mat := _city_material(Color(0.9, 0.04, 0.025), 0.38)
	var signal_amber_mat := _city_material(Color(1.0, 0.52, 0.025), 0.38)
	var signal_green_mat := _city_material(Color(0.025, 0.82, 0.18), 0.38)
	_build_roads(road_mat, pavement_mat, marking_mat, crosswalk_mat, curb_mat)
	_build_traffic_signals(curb_mat, signal_red_mat, signal_amber_mat, signal_green_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var house_index := 0
	for house_z: float in [-42.0, -12.0, 12.0, 42.0]:
		for house_x: float in [-42.0, -12.0, 12.0, 42.0]:
			# Dört köşe özel yapılar, dört merkez blok meydan/park olarak ayrıldı.
			if absf(house_x) >= 35.0 and absf(house_z) >= 35.0:
				continue
			if absf(house_x) < 20.0 and absf(house_z) < 20.0:
				continue
			_build_residential_house(house_index, Vector3(house_x, 0.0, house_z), rng, pavement_mat)
			house_index += 1

	for park_center in PARK_CENTERS:
		_build_city_park(park_center, 4.5)
	_build_shop()
	_build_return_npc()
	_build_hospital()
	_build_quest_npc()
	_build_street_lamps()
	city_npc._spawn_pedestrians(rng)
	city_npc._spawn_city_pets(rng)
	city_traffic._spawn_city_vehicles(rng)
	_build_fair_area(rng)
	_register_workplaces()

	var city_label := Label3D.new()
	city_label.text = LanguageManager.t("city.name")
	city_label.position = Vector3(0.0, 3.5, 0.0)
	city_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	city_label.font_size = 32
	city_label.modulate = Color(1.0, 0.85, 0.45)
	add_child(city_label)

## Haritadaki bina slotlarına resimdeki gibi yer adı tabelası koyar (çatının üstünde, yalnızca görsel).
func _build_residential_house_landmarks() -> void:
	var names: Array = LANDMARK_NAMES_EN if LanguageManager.lang == "en" else LANDMARK_NAMES_TR
	var slots := [
		Vector3(-6.4, 0.0, -6.4), Vector3(-34.0, 0.0, -29.0), Vector3(-25.5, 0.0, -29.0), Vector3(-7.2, 0.0, -29.0),
		Vector3(7.2, 0.0, -29.0), Vector3(25.5, 0.0, -29.0), Vector3(-34.0, 0.0, 29.0), Vector3(-25.5, 0.0, 29.0),
	]
	for i in mini(slots.size(), names.size()):
		var sign_label := Label3D.new()
		sign_label.name = "Landmark_%02d" % i
		sign_label.text = str(names[i])
		sign_label.position = slots[i] + Vector3(0.0, 4.8, 0.0)
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_label.font_size = 40
		sign_label.pixel_size = 0.01
		sign_label.modulate = Color(1.0, 0.95, 0.8)
		sign_label.outline_size = 8
		sign_label.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
		sign_label.add_to_group("city_landmarks")
		add_child(sign_label)
	var school_label := Label3D.new()
	school_label.name = "Landmark_School"
	school_label.text = str(names[1])
	school_label.position = Vector3(-25.5, 4.8, -29.0)
	school_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	school_label.font_size = 40
	school_label.pixel_size = 0.01
	school_label.modulate = Color(1.0, 0.95, 0.8)
	school_label.outline_size = 8
	school_label.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
	school_label.add_to_group("city_landmarks")
	add_child(school_label)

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

func _add_box_occluder(parent: Node3D, size: Vector3, at: Vector3) -> void:
	# Büyük ve opak yapı kütleleri arkalarındaki şehir geometrisini gizleyebilir.
	# Cam/bitki gibi geçirgen nesneler için kullanılmaz; yanlış culling riskini önler.
	var instance := OccluderInstance3D.new()
	var occluder := BoxOccluder3D.new()
	occluder.size = size
	instance.occluder = occluder
	instance.position = at
	instance.name = "Occluder_%s" % parent.name
	parent.add_child(instance)

func _build_roads(asphalt: Material, pavement: Material, marking: Material, crosswalk: Material, curb: Material) -> void:
	# Roads stay continuous across intersections; sidewalks only occupy the area outside the curb.
	for street_z: float in CITY_STREET_COORDS:
		_add_city_box(self, "StreetZ_%s" % street_z, Vector3(120.0, 0.05, CITY_ROAD_WIDTH), Vector3(0.0, 0.025, street_z), asphalt)
		for side: float in [-1.0, 1.0]:
			var curb_z := street_z + side * (CITY_ROAD_WIDTH * 0.5 + 0.08)
			var sidewalk_z := street_z + side * (CITY_ROAD_WIDTH * 0.5 + 0.08 + CITY_SIDEWALK_WIDTH * 0.5)
			_add_road_edge_segments("CurbZ_%s_%s" % [street_z, side], true, curb_z, 0.16, 0.16, 0.08, curb)
			_add_road_edge_segments("SidewalkZ_%s_%s" % [street_z, side], true, sidewalk_z, CITY_SIDEWALK_WIDTH, 0.12, 0.06, pavement)
		for x in range(-36, 37, 8):
			if _near_city_intersection(float(x)):
				continue
			_add_city_box(self, "CenterMarkZ_%s_%s" % [street_z, x], Vector3(2.2, 0.015, 0.09), Vector3(float(x), 0.058, street_z), marking)

	for street_x: float in CITY_STREET_COORDS:
		_add_city_box(self, "StreetX_%s" % street_x, Vector3(CITY_ROAD_WIDTH, 0.05, 120.0), Vector3(street_x, 0.03, 0.0), asphalt)
		for side: float in [-1.0, 1.0]:
			var curb_x := street_x + side * (CITY_ROAD_WIDTH * 0.5 + 0.08)
			var sidewalk_x := street_x + side * (CITY_ROAD_WIDTH * 0.5 + 0.08 + CITY_SIDEWALK_WIDTH * 0.5)
			_add_road_edge_segments("CurbX_%s_%s" % [street_x, side], false, curb_x, 0.16, 0.16, 0.08, curb)
			_add_road_edge_segments("SidewalkX_%s_%s" % [street_x, side], false, sidewalk_x, CITY_SIDEWALK_WIDTH, 0.12, 0.06, pavement)
		for z in range(-36, 37, 8):
			if _near_city_intersection(float(z)):
				continue
			_add_city_box(self, "CenterMarkX_%s_%s" % [street_x, z], Vector3(0.09, 0.015, 2.2), Vector3(street_x, 0.063, float(z)), marking)
		for cross_street: float in CITY_STREET_COORDS:
			var cross_start := cross_street - CITY_ROAD_WIDTH * 0.5 - 2.3
			for stripe in 6:
				var stripe_x := cross_start + float(stripe) * 0.76
				_add_city_box(self, "CrosswalkZ_%s_%s_%s" % [street_x, cross_street, stripe],
					Vector3(0.44, 0.02, 2.2), Vector3(stripe_x, 0.062, cross_street), crosswalk)
				_add_city_box(self, "CrosswalkZ2_%s_%s_%s" % [street_x, cross_street, stripe],
					Vector3(0.44, 0.02, 2.2), Vector3(stripe_x, 0.062, cross_street), crosswalk)
			for stripe in 6:
				var stripe_z := cross_start + float(stripe) * 0.76
				_add_city_box(self, "CrosswalkX_%s_%s_%s" % [street_x, cross_street, stripe],
					Vector3(2.2, 0.02, 0.44), Vector3(street_x, 0.062, stripe_z), crosswalk)
				_add_city_box(self, "CrosswalkX2_%s_%s_%s" % [street_x, cross_street, stripe],
					Vector3(2.2, 0.02, 0.44), Vector3(street_x, 0.062, stripe_z), crosswalk)

## Kaldırım ve bordür şeritlerini, kesişen caddelerin asfaltına girmeyecek parçalara böler.
func _add_road_edge_segments(prefix: String, along_x: bool, fixed: float, thickness: float, height: float, y: float, material: Material) -> void:
	var pieces: Array[Vector2] = []
	var cursor := -60.0
	for street: float in CITY_STREET_COORDS:
		pieces.append(Vector2(cursor, street - CITY_ROAD_WIDTH * 0.5))
		cursor = street + CITY_ROAD_WIDTH * 0.5
	pieces.append(Vector2(cursor, 60.0))
	for i in pieces.size():
		var piece := pieces[i]
		var length := piece.y - piece.x
		if length <= 0.01:
			continue
		var centre := (piece.x + piece.y) * 0.5
		var size := Vector3(length, height, thickness) if along_x else Vector3(thickness, height, length)
		var at := Vector3(centre, y, fixed) if along_x else Vector3(fixed, y, centre)
		_add_city_box(self, "%s_%d" % [prefix, i], size, at, material)

## Verilen dikdörtgenin (x/z sınırları) herhangi bir yol şeridiyle çakışıp çakışmadığını döndürür.
func _rect_overlaps_road(min_x: float, max_x: float, min_z: float, max_z: float) -> bool:
	for street: float in CITY_STREET_COORDS:
		var half := CITY_ROAD_WIDTH * 0.5
		if max_x > -60.0 and min_x < 60.0 and max_z > street - half and min_z < street + half:
			return true
		if max_z > -60.0 and min_z < 60.0 and max_x > street - half and min_x < street + half:
			return true
	return false

func _near_city_intersection(value: float) -> bool:
	for street in CITY_STREET_COORDS:
		if absf(value - street) < CITY_ROAD_WIDTH * 0.5 + 2.2:
			return true
	return false

## Her kavşakta tek bir sinyal denetleyicisi; her ikisi de
## (CITY_SIGNAL_CONTROLLER state makinesi ile) hem Z hem X eksenini yönetir.
func _build_traffic_signals(pole_mat: Material, red_mat: Material, amber_mat: Material, green_mat: Material) -> void:
	var intersection_count := 0
	for street_x in CITY_STREET_COORDS:
		for street_z in CITY_STREET_COORDS:
			var controller := Node3D.new()
			controller.name = "TrafficSignal_%d_%d" % [int(street_x), int(street_z)]
			controller.set_script(load("res://scripts/city_signal_controller.gd"))
			# street_axis artık sadece rologlama için; denetleyici ikisini de yönetir.
			controller.street_axis = "z" if int(street_x) % 2 == 0 else "x"
			# Yakın kavşaklar arasında hafif faz saplaması (yeşil dalga ipucu).
			controller.phasing_offset = (int(street_x / 8.0) + int(street_z / 8.0)) % 4
			controller.position = Vector3(street_x, 0.0, street_z)
			controller.add_to_group("city_traffic_signals")
			add_child(controller)
			intersection_count += 1
			for corner in 4:
				var position := Vector3(street_x + (-1.0 if corner < 2 else 1.0) * (CITY_ROAD_WIDTH * 0.5 + 0.28),
					0.0,
					street_z + (-1.0 if corner % 2 == 0 else 1.0) * (CITY_ROAD_WIDTH * 0.5 + 0.28))
				_build_signal_post(controller, position, pole_mat, red_mat, amber_mat, green_mat)

func _build_signal_post(parent: Node3D, at: Vector3, pole_mat: Material, red_mat: Material, amber_mat: Material, green_mat: Material) -> void:
	_add_city_box(parent, "SignalPole", Vector3(0.12, 3.1, 0.12), at + Vector3(0.0, 1.55, 0.0), pole_mat)
	_add_city_box(parent, "SignalHead", Vector3(0.42, 0.9, 0.32), at + Vector3(0.0, 3.45, 0.0), pole_mat)
	for i in 3:
		var colors: Array[Material] = [red_mat, amber_mat, green_mat]
		_add_city_box(parent, "SignalLamp%d" % i, Vector3(0.21, 0.2, 0.06),
			at + Vector3(0.0, 3.74 - float(i) * 0.28, 0.195), colors[i])

func _build_house_sidewalk(house: Node3D, width: float, depth: float, pavement: Material) -> void:
	# Kaldırım yollar boyunca uzanmaz; sadece evin önü, arkası ve yanlarında olur.
	# Evin child'ı olduğu için evin dönüşüyle birlikte yönelir; yol çakışması dünya koordinatında kontrol edilir.
	var m := 1.8
	var walk_y := 0.07
	var boxes := [
		["SidewalkFront", Vector3(width + m * 2.0, 0.12, m), Vector3(0.0, walk_y, depth * 0.5 + m * 0.5)],
		["SidewalkBack", Vector3(width + m * 2.0, 0.12, m), Vector3(0.0, walk_y, -depth * 0.5 - m * 0.5)],
		["SidewalkSide", Vector3(m, 0.12, depth), Vector3(-width * 0.5 - m * 0.5, walk_y, 0.0)],
		["SidewalkSideR", Vector3(m, 0.12, depth), Vector3(width * 0.5 + m * 0.5, walk_y, 0.0)],
	]
	for box: Array in boxes:
		var size: Vector3 = box[1]
		var at: Vector3 = box[2]
		var min_x := INF
		var max_x := -INF
		var min_z := INF
		var max_z := -INF
		for corner in 4:
			var offset := size * 0.5 * Vector3(1.0 if (corner & 1) != 0 else -1.0, 0.0, 1.0 if (corner & 2) != 0 else -1.0)
			var world := house.to_global(at + offset)
			min_x = minf(min_x, world.x)
			max_x = maxf(max_x, world.x)
			min_z = minf(min_z, world.z)
			max_z = maxf(max_z, world.z)
		if _rect_overlaps_road(min_x, max_x, min_z, max_z):
			continue
		_add_city_box(house, box[0], size, at, pavement)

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
	_add_box_occluder(house, Vector3(width, height + 1.0, depth), Vector3(0.0, (height + 1.0) * 0.5, 0.0))
	var rest_spot := Marker3D.new()
	rest_spot.name = "HomeFrontRestSpot"
	rest_spot.position = Vector3(0.0, 0.07, depth * 0.5 + 1.5)
	rest_spot.add_to_group("city_rest_spots")
	house.add_child(rest_spot)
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
	lamp.add_to_group("city_lights")
	house.add_child(lamp)
	var lamp_body := MD.soft_sphere(0.11, 0.2, MD.metal_material(Color(0.2, 0.16, 0.1), 0.4), 14, 8)
	lamp_body.name = "DoorLamp"
	lamp_body.position = Vector3(0.0, 2.12, depth * 0.5 + 0.42)
	house.add_child(lamp_body)

func _build_shop() -> void:
	var shop := StaticBody3D.new()
	shop.name = "MerchantShop"
	shop.set_script(load("res://scripts/city_shop.gd"))
	shop.position = SHOP_POSITION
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
	_add_box_occluder(shop, shop_size, Vector3(0.0, shop_size.y * 0.5, 0.0))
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

	var shop_icon := Sprite3D.new()
	shop_icon.texture = UIIcons.icon_texture("cart")
	shop_icon.position = Vector3(0.0, 3.75, 2.62)
	shop_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shop_icon.pixel_size = 0.008
	shop.add_child(shop_icon)
	add_child(shop)

func _build_return_npc() -> void:
	var return_npc := StaticBody3D.new()
	return_npc.name = "CityReturnNpc"
	return_npc.set_script(load("res://scripts/city_return_npc.gd"))
	return_npc.position = Vector3(12.0, 0.0, 12.0)
	# Quaternius modern karakter (CC0): şehir girişindeki rehber NPC.
	var model := NpcModels.spawn("Casual.glb", 1.75, return_npc)
	if model:
		NpcModels.play(model, "Idle")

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

## Şehir meydanındaki hastane: E ile diyalog açıp ücret karşılığı tam iyileşme.
func _build_hospital() -> void:
	var hospital := StaticBody3D.new()
	hospital.name = "CityHospital"
	hospital.set_script(load("res://scripts/city_hospital.gd"))
	hospital.position = Vector3(-42.0, 0.0, -42.0)
	hospital.rotation.y = PI * 0.25
	add_child(hospital)

## Meydandaki posta memuru: adadan getirilen öğünleri altın karşılığı teslim alır.
func _build_quest_npc() -> void:
	var quest_npc := StaticBody3D.new()
	quest_npc.name = "CityQuestNpc"
	quest_npc.set_script(load("res://scripts/city_quest_npc.gd"))
	quest_npc.position = Vector3(42.0, 0.0, -42.0)
	quest_npc.rotation.y = -PI * 0.25
	add_child(quest_npc)

## Yayaların GOAP iş planı için işyeri konumları: mevcut POI'lar "city_workplaces"
## grubuna work_kind meta'sıyla kaydedilir; okul ve ofis için görünmez işaretçiler eklenir.
func _register_workplaces() -> void:
	for pair in [
		["MerchantShop", "shop"], ["CityHospital", "hospital"],
		["CityQuestNpc", "post"], ["FairArea", "fair"],
	]:
		var node := get_node_or_null(str(pair[0]))
		if node:
			node.add_to_group("city_workplaces")
			node.set_meta("work_kind", str(pair[1]))
	for spec in [
		["SchoolWorkplace", "school", Vector3(16.5, 0.0, -8.0)],
		["OfficeWorkplace", "office", Vector3(-16.5, 0.0, 8.0)],
	]:
		var marker := Marker3D.new()
		marker.name = str(spec[0])
		marker.position = spec[2]
		marker.add_to_group("city_workplaces")
		marker.set_meta("work_kind", str(spec[1]))
		add_child(marker)

func _build_street_lamps() -> void:
	var pole_mat := _city_material(Color(0.12, 0.13, 0.15), 0.45)
	var bulb_mat := _city_material(Color(1.0, 0.82, 0.48), 0.25)
	for at in [Vector3(-30.0, 0.0, -30.0), Vector3(30.0, 0.0, -30.0), Vector3(-30.0, 0.0, 30.0), Vector3(30.0, 0.0, 30.0)]:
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
		# Halo glow: yuvarlak bir emissive alan ekle
		var glow := MeshInstance3D.new()
		glow.name = "LampGlow"
		var glow_mesh := SphereMesh.new()
		glow_mesh.radius = 0.35
		glow_mesh.height = 0.7
		var glow_mat := StandardMaterial3D.new()
		glow_mat.albedo_color = Color(1.0, 0.82, 0.45, 0.35)
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.75, 0.35)
		glow_mat.emission_energy_multiplier = 2.5
		glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_mesh.material = glow_mat
		glow.mesh = glow_mesh
		glow.position = Vector3(0.65, 3.8, 0.0)
		glow.scale = Vector3(1.2, 1.2, 1.2)
		glow.visible = false
		glow.add_to_group("street_lamp_glows")
		lamp.add_child(glow)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.78, 0.46)
		light.light_energy = 0.0
		light.omni_range = 9.0
		light.position = Vector3(0.65, 3.8, 0.0)
		light.add_to_group("street_lights")
		lamp.add_child(light)
		_lamp_lights.append(light)
		_lamp_glows.append(glow)
		_bulb_mat = bulb_mat
		add_child(lamp)

func _build_fair_area(_rng: RandomNumberGenerator) -> void:
	var base := FAIR_POSITION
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

	# Balonlar (arka panoya dizili)
	var colors := [Color(0.95,0.2,0.2), Color(0.2,0.7,1.0), Color(0.2,0.9,0.35), Color(1.0,0.85,0.2), Color(0.9,0.4,0.9), Color(1.0,0.55,0.2)]
	var idx := 0
	for row in 2:
		for col_i in 5:
			var bpos := base + Vector3(-1.6 + float(col_i) * 0.8, 1.2 + float(row) * 0.7, -2.0)
			_spawn_balloon(fair, bpos - base, colors[idx % colors.size()])
			idx += 1

	# Tabela
	var sign_label := Label3D.new()
	sign_label.text = _tr("city.fair_name")
	sign_label.position = Vector3(0.0, 2.9, 0.2)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font_size = 30
	sign_label.modulate = Color(1.0, 0.9, 0.3)
	sign_label.outline_size = 8
	fair.add_child(sign_label)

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
	var bm = SphereMesh.new()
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
	# Parkın ortasında taş kenarlı, sığ görünümlü mini gölet.
	var shore := MeshInstance3D.new()
	var shore_mesh := CylinderMesh.new(); shore_mesh.top_radius = 1.55; shore_mesh.bottom_radius = 1.55; shore_mesh.height = 0.14
	var shore_mat := StandardMaterial3D.new(); shore_mat.albedo_color = Color(0.48, 0.47, 0.38); shore_mesh.material = shore_mat
	shore.mesh = shore_mesh; shore.position = center + Vector3(0.0, 0.1, 0.0); add_child(shore)
	var pond := MeshInstance3D.new()
	var pond_mesh := CylinderMesh.new(); pond_mesh.top_radius = 1.3; pond_mesh.bottom_radius = 1.3; pond_mesh.height = 0.08
	var water_mat := StandardMaterial3D.new(); water_mat.albedo_color = Color(0.08, 0.43, 0.58, 0.88); water_mat.roughness = 0.16; water_mat.metallic = 0.12; water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pond_mesh.material = water_mat; pond.mesh = pond_mesh; pond.position = center + Vector3(0.0, 0.18, 0.0); add_child(pond)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var stone := MeshInstance3D.new(); var stone_mesh := SphereMesh.new(); stone_mesh.radius = 0.22; stone_mesh.height = 0.24
		var stone_mat := StandardMaterial3D.new(); stone_mat.albedo_color = Color(0.56, 0.55, 0.47); stone_mesh.material = stone_mat
		stone.mesh = stone_mesh; stone.position = center + Vector3(cos(angle) * 2.05, 0.2, sin(angle) * 2.05); stone.scale = Vector3(1.2, 0.7, 0.9); add_child(stone)
	var rest_spot := Marker3D.new()
	rest_spot.name = "ParkRestSpot"
	rest_spot.position = center + Vector3(0.0, 0.07, 0.0)
	rest_spot.add_to_group("city_rest_spots")
	add_child(rest_spot)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var tree := MeshInstance3D.new(); var trunk := CylinderMesh.new(); trunk.top_radius = 0.12; trunk.bottom_radius = 0.16; trunk.height = 1.1
		var trunk_mat := StandardMaterial3D.new(); trunk_mat.albedo_color = Color(0.28, 0.15, 0.07); trunk.material = trunk_mat; tree.mesh = trunk; tree.position = center + Vector3(cos(a) * radius * 0.72, 0.55, sin(a) * radius * 0.72); add_child(tree)
		var crown := MeshInstance3D.new(); var crown_mesh := SphereMesh.new(); crown_mesh.radius = 0.65; crown_mesh.height = 1.3; var leaf_mat := StandardMaterial3D.new(); leaf_mat.albedo_color = Color(0.15, 0.38, 0.16); crown_mesh.material = leaf_mat; crown.mesh = crown_mesh; crown.position = tree.position + Vector3(0.0, 0.7, 0.0); add_child(crown)
	var bench_mat := StandardMaterial3D.new(); bench_mat.albedo_color = Color(0.36, 0.2, 0.09)
	for zoff in [-2.35, 2.35]:
		var bench := MeshInstance3D.new(); var bench_mesh := BoxMesh.new(); bench_mesh.size = Vector3(2.0, 0.18, 0.45); bench_mesh.material = bench_mat; bench.mesh = bench_mesh; bench.position = center + Vector3(0.0, 0.45, zoff); add_child(bench)
		# Oturma noktaları: bankın önünde, gölete (parka) dönük; yayalar buraya
		# yürüyüp oturur. Her bankta iki yer var, işgal meta'sıyla çakışma olmaz.
		var bench_yaw := atan2(0.0, -signf(zoff))
		for xoff in [-0.55, 0.55]:
			var seat := Marker3D.new()
			seat.name = "ParkBenchSpot"
			seat.position = center + Vector3(xoff, 0.0, zoff - signf(zoff) * 0.32)
			seat.set_meta("bench", true)
			seat.set_meta("bench_yaw", bench_yaw)
			seat.add_to_group("city_rest_spots")
			add_child(seat)
