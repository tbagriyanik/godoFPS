@tool
class_name DayNightCycle
extends RefCounted

const UIIcons := preload("res://scripts/ui_icons.gd")

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const MapLookScript := preload("res://scripts/world/map_look.gd")
const PUDDLE_SHADER := preload("res://shaders/puddle.gdshader")
const PUDDLE_MAX := 24
const PUDDLE_RADIUS := 28.0
const PUDDLE_DRY_TIME := 30.0
const PUDDLE_MAX_SLOPE := 0.12

var gen
var _clock_minute: int = -1
var _puddles: Array[Dictionary] = []
var _puddle_mesh: PlaneMesh = null
var _puddle_spawn_timer: float = 0.0

func _init(g) -> void:
	gen = g

## Gün/gece görsel döngüsü: güneş/ay, ortam ışığı, bulutlar, yıldızlar,
## saat etiketi, kuş sesi geçişi ve kuş cıvıltısı. world_gen._process'ten çağrılır.
func tick(delta: float) -> void:
	var sun_height := sin((gen.time_of_day - 0.25) * TAU)
	var night_f := 1.0 - smoothstep(-0.18, 0.22, sun_height)
	if gen.sun:
		gen.sun.rotation.x = -(gen.time_of_day - 0.25) * TAU
		# Şehir haritasıyla aynı seviye (1.15): gündüz daha net gölgeler,
		# ortam ışığına göre daha yüksek kontrast.
		gen.sun.light_energy = lerpf(0.0, 1.05, smoothstep(-0.05, 0.35, sun_height))
	if gen.moon:
		gen.moon.rotation.x = -(gen.time_of_day - 0.75) * TAU
		gen.moon.light_energy = lerpf(0.0, 0.55, smoothstep(-0.05, 0.35, -sun_height))
	if gen.birds_audio:
		if sun_height > 0.0 and not gen.birds_audio.playing:
			gen.birds_audio.play()
		elif sun_height <= 0.0 and gen.birds_audio.playing:
			gen.birds_audio.stop()
	# Cırcır böcek: yalnızca geceleri şakırdar
	if gen.cricket_audio:
		if sun_height < -0.05 and not gen.cricket_audio.playing:
			gen.cricket_audio.play()
		elif sun_height >= -0.05 and gen.cricket_audio.playing:
			gen.cricket_audio.stop()
	# Ateş böcekleri: yalnızca geceleri görünür
	if gen.fireflies:
		gen.fireflies.visible = sun_height < -0.05
	MapLookScript.tick_clouds(gen.clouds, delta)
	var t_sec := Time.get_ticks_msec() * 0.001
	# Yıldızlar: gece görünür, hafif parıltı
	var star_on := night_f > 0.12
	for i in int(gen.stars.size()):
		var star: MeshInstance3D = gen.stars[i] as MeshInstance3D
		star.visible = star_on
		if star_on:
			var twinkle := 0.6 + 0.4 * (0.5 + 0.5 * sin(t_sec * 2.4 + float(i) * 1.7))
			star.scale = Vector3.ONE * (0.35 + 0.55 * twinkle)
	if gen._env == null and gen.world_env and gen.world_env.environment:
		gen._env = gen.world_env.environment
	var env: Environment = gen._env as Environment
	if env:
		var day_sky_energy := lerpf(0.18, 1.0, smoothstep(-0.20, 0.30, sun_height))
		env.background_energy_multiplier = day_sky_energy
		# Ortam ışığı, sis rengi ve glow: tüm haritalarla ortak (bkz. MapLook).
		MapLookScript.apply_daylight(env, sun_height)
	if gen.clock_label:
		var total_mins := int(gen.time_of_day * 24.0 * 60.0)
		if total_mins != _clock_minute:
			_clock_minute = total_mins
			UIIcons.set_rich_text(gen.clock_label, gen._tr("hud.clock") % [int(total_mins / 60.0) % 24, total_mins % 60], 18)
	# Kuş sesleri: kuşlara yakınken gündüzde aralıklı cıvıltı
	var cam: Camera3D = gen.get_viewport().get_camera_3d() if gen.is_inside_tree() else null as Camera3D
	if gen.bird_chirp_audio and sun_height > 0.1 and cam:
		gen.bird_chirp_timer -= delta
		if gen.bird_chirp_timer <= 0.0:
			var near_bird := false
			var near_bird_pos: Vector3 = cam.global_position
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for n in GroupCache.nodes_in_group(gen.get_tree(), "animals", 0.2):
				if n is Node3D and n.get("animal_type") == "bird" and not n.get("is_meat"):
					if n.global_position.distance_to(cam.global_position) < 15.0:
						near_bird = true
						near_bird_pos = n.global_position
						break
			if near_bird and not gen.bird_chirp_audio.playing:
				gen.bird_chirp_audio.stream = SFX.make_bird_chirp()
				gen.bird_chirp_audio.global_position = near_bird_pos
				gen.bird_chirp_audio.play()
			gen.bird_chirp_timer = rng.randf_range(20.0, 45.0)
func _setup_environment() -> void:
	if not gen.world_env or not gen.world_env.environment:
		return
	var env = gen.world_env.environment
	gen._env = env
	# Ton haritası, renk derecelendirme, bloom, SSAO/SSR ve sis aralığı tüm haritalarla ortak.
	# fog_enabled ve glow/ssao/ssr bayrakları burada değil: kalite ön ayarı (CUSTOM dahil)
	# ve menüdeki "Sis" checkbox'ı bunları belirler; koşulsuz yazmak kullanıcı tercihini ezerdi.
	MapLookScript.apply_post_look(env)
	MapLookScript.apply_fog_look(env)
	# Güneş gölgeleri de tüm haritalarla ortak ayarı kullanır.
	if gen.sun:
		MapLookScript.apply_sun_look(gen.sun)
	# Gökyüzü gradyanı tek paletten gelir (bkz. MapLook.PAL_*).
	MapLookScript.apply_sky_look(env)
	# Glow, SSAO ve SSR açık; grafik kalitesi ön ayarı bunları ayrıca ayarlayabilir.
	env.glow_enabled = true
	env.ssao_enabled = true
	env.ssr_enabled = true
	_apply_quality_to_env(env)

func _apply_quality_to_env(env: Environment) -> void:
	GameSettings.ensure_loaded()
	var p: Dictionary = GQ.preset(GameSettings.quality)
	if p.is_empty():
		return
	env.fog_enabled = bool(p["fog"])
	env.glow_enabled = bool(p["glow"])
	env.ssao_enabled = bool(p["ssao"])
	env.ssil_enabled = bool(p.get("ssil", false))
	env.ssr_enabled = bool(p["ssr"])
	env.sdfgi_enabled = bool(p.get("sdfgi", false))
	env.volumetric_fog_enabled = bool(p.get("volumetric_fog", false))

func _setup_bird_audio() -> void:
	gen.bird_chirp_audio = AudioStreamPlayer3D.new()
	gen.bird_chirp_audio.name = "BirdChirpAudio"
	gen.bird_chirp_audio.stream = SFX.make_bird_chirp()
	gen.bird_chirp_audio.max_distance = 15.0
	gen.bird_chirp_audio.volume_db = -8.0
	gen.bird_chirp_audio.bus = SFX.BUS_AMBIENT
	gen.bird_chirp_audio.autoplay = false
	gen.add_child(gen.bird_chirp_audio)

	# Rüzgar ambient sesi
	var wind_audio = AudioStreamPlayer.new()
	wind_audio.name = "WindAmbient"
	wind_audio.stream = SFX.make_wind_ambient()
	wind_audio.volume_db = -18.0
	wind_audio.bus = SFX.BUS_AMBIENT
	wind_audio.autoplay = true
	gen.add_child(wind_audio)

	# Gece cırcır böcek ambiyansı (gündüz kapalı, tick gündüz/geceye göre açar)
	gen.cricket_audio = AudioStreamPlayer.new()
	gen.cricket_audio.name = "CricketAmbient"
	gen.cricket_audio.stream = SFX.make_cricket_loop()
	gen.cricket_audio.volume_db = -17.0
	gen.cricket_audio.bus = SFX.BUS_AMBIENT
	gen.cricket_audio.autoplay = false
	gen.add_child(gen.cricket_audio)

func _setup_rain() -> void:
	gen.rain_timer = randf_range(30.0, 90.0)
	gen.rain_audio = AudioStreamPlayer.new()
	gen.rain_audio.name = "RainAmbient"
	gen.rain_audio.stream = SFX.make_rain_ambient()
	gen.rain_audio.volume_db = -24.0
	gen.rain_audio.bus = SFX.BUS_AMBIENT
	gen.rain_audio.autoplay = false
	gen.add_child(gen.rain_audio)

	gen.rain_particles = GPUParticles3D.new()
	gen.rain_particles.name = "Rain"
	# Kalite ayarına göre parçacık sayısı
	GameSettings.ensure_loaded()
	var pq = GQ.get_preset(GameSettings.quality)
	var rain_amount = int(700 * float(pq.get("particle_count", 1.0)))
	gen.rain_particles.amount = rain_amount
	gen.rain_particles.lifetime = 1.1
	gen.rain_particles.emitting = false
	gen.rain_particles.local_coords = false
	gen.rain_particles.visibility_aabb = AABB(Vector3(-35.0, -45.0, -35.0), Vector3(70.0, 50.0, 70.0))
	var pm = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, -1.0, 0.12)
	pm.spread = 8.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3.ZERO
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28.0, 0.5, 28.0)
	var streak = BoxMesh.new()
	streak.size = Vector3(0.02, 0.55, 0.02)
	var smat = StandardMaterial3D.new()
	smat.albedo_color = Color(0.55, 0.65, 0.85, 0.55)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = smat
	gen.rain_particles.draw_pass_1 = streak
	gen.rain_particles.process_material = pm
	gen.add_child(gen.rain_particles)

	gen.rain_splash_particles = GPUParticles3D.new()
	gen.rain_splash_particles.name = "RainSplash"
	gen.rain_splash_particles.amount = 250
	gen.rain_splash_particles.lifetime = 0.45
	gen.rain_splash_particles.emitting = false
	gen.rain_splash_particles.local_coords = false
	gen.rain_splash_particles.visibility_aabb = AABB(Vector3(-35.0, -5.0, -35.0), Vector3(70.0, 10.0, 70.0))
	var spm = ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 35.0
	spm.initial_velocity_min = 1.5
	spm.initial_velocity_max = 3.5
	spm.gravity = Vector3(0.0, -9.8, 0.0)
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(28.0, 0.2, 28.0)
	var drop = SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	var dmat = StandardMaterial3D.new()
	dmat.albedo_color = Color(0.6, 0.7, 0.9, 0.6)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dmat
	gen.rain_splash_particles.draw_pass_1 = drop
	gen.rain_splash_particles.process_material = spm
	gen.add_child(gen.rain_splash_particles)

func _setup_dust() -> void:
	gen.dust_particles = GPUParticles3D.new()
	gen.dust_particles.name = "AirDust"
	GameSettings.ensure_loaded()
	var pq = GQ.get_preset(GameSettings.quality)
	gen.dust_particles.amount = int(60 * float(pq.get("particle_count", 1.0)))
	gen.dust_particles.lifetime = 7.0
	gen.dust_particles.emitting = true
	gen.dust_particles.local_coords = false
	gen.dust_particles.visibility_aabb = AABB(Vector3(-12.0, -6.0, -12.0), Vector3(24.0, 12.0, 24.0))
	var pm = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.2
	pm.gravity = Vector3(0.0, -0.02, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.0, 3.0, 8.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var mote = SphereMesh.new()
	mote.radius = 0.018
	mote.height = 0.036
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.92, 0.82, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.material = mat
	gen.dust_particles.draw_pass_1 = mote
	gen.dust_particles.process_material = pm
	gen.add_child(gen.dust_particles)

## Yağmur/dust üreticilerini kameraya bağlar; world_gen._process'ten çağrılır.
func update_weather_fx(delta: float, cam: Camera3D) -> void:
	if gen.rain_particles:
		_update_rain(delta, cam)
	_update_puddles(delta, cam)
	if gen.dust_particles:
		gen.dust_particles.global_position = cam.global_position + Vector3(0.0, 1.5, 0.0)

## Yağmurda zeminde küçük birikintiler oluşturur; yağmur bitince yavaşça küçülüp kaybolurlar.
func _update_puddles(delta: float, cam: Camera3D) -> void:
	var raining: bool = gen.rain_enabled
	if raining:
		_puddle_spawn_timer -= delta
		if _puddle_spawn_timer <= 0.0 and _puddles.size() < PUDDLE_MAX:
			_puddle_spawn_timer = randf_range(0.2, 0.6)
			_try_spawn_puddle(cam)
	var i := _puddles.size() - 1
	while i >= 0:
		var entry: Dictionary = _puddles[i]
		var node: Variant = entry["node"]
		if not is_instance_valid(node):
			_puddles.remove_at(i)
		else:
			# Yağmur yeniden başlarsa kuruyan birikinti tekrar dolar
			if raining:
				entry["dry"] = maxf(0.0, float(entry["dry"]) - delta * 2.0)
			else:
				entry["dry"] = float(entry["dry"]) + delta
			var t: float = clampf(float(entry["dry"]) / PUDDLE_DRY_TIME, 0.0, 1.0)
			if t >= 1.0:
				node.queue_free()
				_puddles.remove_at(i)
			else:
				var s: float = float(entry["base"]) * (1.0 - t)
				node.scale = Vector3(s, 1.0, s)
		i -= 1

func _try_spawn_puddle(cam: Camera3D) -> void:
	var angle := randf() * TAU
	var dist := sqrt(randf()) * PUDDLE_RADIUS + 2.0
	var x: float = cam.global_position.x + cos(angle) * dist
	var z: float = cam.global_position.z + sin(angle) * dist
	if gen._is_in_water(x, z) or (gen.has_method("_is_in_lake") and gen._is_in_lake(x, z)):
		return
	var h: float = gen._get_height(x, z)
	# Eğimli yerlerde birikinti oluşmasın
	var slope := 0.0
	for off in [Vector2(0.7, 0.0), Vector2(-0.7, 0.0), Vector2(0.0, 0.7), Vector2(0.0, -0.7)]:
		slope = maxf(slope, absf(gen._get_height(x + off.x, z + off.y) - h))
	if slope > PUDDLE_MAX_SLOPE:
		return
	if _puddle_mesh == null:
		_puddle_mesh = PlaneMesh.new()
		_puddle_mesh.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = PUDDLE_SHADER
	var node := MeshInstance3D.new()
	node.mesh = _puddle_mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var base := randf_range(1.2, 2.2)
	node.scale = Vector3(base, 1.0, base)
	node.rotation.y = randf() * TAU
	gen.add_child(node)
	node.global_position = Vector3(x, h + 0.03, z)
	_puddles.append({"node": node, "base": base, "dry": 0.0})

## gen.rain_enabled durumunu yağmur üreteçlerine ve yağmur sesine uygular (kayıt yüklemesinden sonra da çağrılır).
func sync_rain_emitters() -> void:
	if gen.rain_particles:
		gen.rain_particles.emitting = gen.rain_enabled
	if gen.rain_splash_particles:
		gen.rain_splash_particles.emitting = gen.rain_enabled
	if gen.rain_audio:
		if gen.rain_enabled and not gen.rain_audio.playing:
			gen.rain_audio.play()
		elif not gen.rain_enabled and gen.rain_audio.playing:
			gen.rain_audio.stop()

func _update_rain(delta: float, cam: Camera3D) -> void:
	gen.rain_timer -= delta
	if gen.rain_timer <= 0.0:
		gen.rain_timer = randf_range(40.0, 110.0)
		gen.rain_chance = randf()
		gen.rain_enabled = gen.rain_chance < 0.3
		sync_rain_emitters()
	# Yağmur üreteçleri kamerayı takip eder
	gen.rain_particles.global_position = cam.global_position + Vector3(0.0, 14.0, 0.0)
	if gen.rain_splash_particles:
		var p = cam.global_position
		gen.rain_splash_particles.global_position = Vector3(p.x, gen._get_height(p.x, p.z) + 0.15, p.z)

	# Yağmur varken yangınlar söner
	if gen.rain_enabled:
		for n in GroupCache.nodes_in_group(gen.get_tree(), "fires", 0.3):
			if n and n.has_method("extinguish") and not bool(n.get("is_extinguished")):
				n.extinguish(delta * 0.35)

func _apply_day_night_activity(night: bool) -> void:
	for n in GroupCache.nodes_in_group(gen.get_tree(), "animals", 0.2):
		if not is_instance_valid(n):
			continue
		if n.has_method("set_night_hidden"):
			var is_night_active: bool = n.get("night_active") == true
			n.set_night_hidden(night and not is_night_active)
	if gen.cave_npc_area:
		gen.cave_npc_area.monitoring = not night
