@tool
class_name DayNightCycle
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")

var gen

func _init(g) -> void:
	gen = g
func _setup_environment() -> void:
	if not gen.world_env or not gen.world_env.environment:
		return
	var env = gen.world_env.environment
	gen._env = env
	# Ton haritası: daha canlı renkler ve kontrast
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 2.0
	# Hafif sis: uzak manzarayı yumuşatır ama görüşü kapatmaz.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 120.0
	env.fog_depth_end = 450.0
	env.fog_light_color = Color(0.75, 0.82, 0.9)
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sky_mat = env.sky.sky_material as ProceduralSkyMaterial
		sky_mat.sky_top_color = Color(0.05, 0.22, 0.65)
		sky_mat.sky_horizon_color = Color(0.55, 0.78, 0.98)
		sky_mat.ground_bottom_color = Color(0.02, 0.04, 0.10)
		sky_mat.ground_horizon_color = Color(0.45, 0.58, 0.72)
		sky_mat.sun_angle_max = 2.5
		sky_mat.sun_curve = 0.1
		# Güneş flaresi / bloom
	env.glow_enabled = true
	env.glow_bloom = 0.7
	env.glow_intensity = 0.2
	env.glow_strength = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# SSAO (Godot 4) - daha kaliteli gölgelendirme
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	# SSR (yansıtma) - yüksek kalitede açık
	env.ssr_enabled = true
	env.ssr_max_steps = 16
	env.ssr_fade_in = 0.9
	env.ssr_fade_out = 1.0
	# Grafik kalitesi ön ayarı bu efektleri ayarlayabilir.
	_apply_quality_to_env(env)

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

func _update_rain(delta: float, cam: Camera3D) -> void:
	gen.rain_timer -= delta
	if gen.rain_timer <= 0.0:
		gen.rain_timer = randf_range(40.0, 110.0)
		gen.rain_chance = randf()
		gen.rain_enabled = gen.rain_chance < 0.3
		gen.rain_particles.emitting = gen.rain_enabled
		if gen.rain_audio:
			if gen.rain_enabled and not gen.rain_audio.playing:
				gen.rain_audio.play()
			elif not gen.rain_enabled and gen.rain_audio.playing:
				gen.rain_audio.stop()
		if gen.rain_splash_particles:
			gen.rain_splash_particles.emitting = gen.rain_enabled
	# Yağmur üreteçleri kamerayı takip eder
	gen.rain_particles.global_position = cam.global_position + Vector3(0.0, 14.0, 0.0)
	if gen.rain_splash_particles:
		var p = cam.global_position
		gen.rain_splash_particles.global_position = Vector3(p.x, gen._get_height(p.x, p.z) + 0.15, p.z)

	# Yağmur varken yangınlar söner
	if gen.rain_enabled:
		for n in gen.get_tree().get_nodes_in_group("fires"):
			if n and n.has_method("extinguish") and not bool(n.get("is_extinguished")):
				n.extinguish(delta * 0.35)

func _apply_day_night_activity(night: bool) -> void:
	for n in gen.get_tree().get_nodes_in_group("animals"):
		if not is_instance_valid(n):
			continue
		if n.has_method("set_night_hidden"):
			var is_night_active: bool = n.get("night_active") == true
			n.set_night_hidden(night and not is_night_active)
	if gen.cave_npc_area:
		gen.cave_npc_area.monitoring = not night
