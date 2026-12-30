@tool
class_name MapLook
extends RefCounted

## Tüm haritaların ortak kamera efektleri ve ışık ayarları (ana harita referans alınır).
## Gökyüzü renkleri ve güneş/ay rotasyonu harita kendi scriptinde kalır.

const FOG_DEPTH_BEGIN := 80.0
const FOG_DEPTH_END := 360.0
const UIIcons := preload("res://scripts/ui_icons.gd")
const GQ := preload("res://scripts/graphics_quality.gd")

## --- Ortak renk paleti ---
## Gökyüzü, sis, su, bitki ve taş aynı sıcaklıkta: hafif serin mavi ışık,
## nötr-sıcak gri taş, deniz yeşili su ve kontrollü yeşil bitki.
## Shader varsayılanları bu değerlerle aynı tutulmalıdır.
const PAL_SKY_TOP := Color(0.10, 0.30, 0.62)
const PAL_SKY_HORIZON := Color(0.62, 0.76, 0.90)
const PAL_GROUND_BOTTOM := Color(0.03, 0.05, 0.10)
const PAL_GROUND_HORIZON := Color(0.46, 0.55, 0.64)
const SUNSET_TOP := Color(0.48, 0.24, 0.34)
const SUNSET_HORIZON := Color(0.95, 0.56, 0.34)
const PAL_FOG_DAY := Color(0.66, 0.73, 0.82)
const PAL_FOG_NIGHT := Color(0.10, 0.13, 0.20)
const PAL_AMBIENT_DAY := Color(0.93, 0.95, 1.0)
const PAL_AMBIENT_NIGHT := Color(0.55, 0.68, 0.95)
const PAL_WATER_SHALLOW := Color(0.28, 0.60, 0.66)
const PAL_WATER_DEEP := Color(0.05, 0.24, 0.36)
const PAL_ROCK := Color(0.44, 0.42, 0.39)
const PAL_ROCK_DARK := Color(0.25, 0.24, 0.23)
const PAL_ROCK_LIGHT := Color(0.63, 0.61, 0.57)
const PAL_LEAF := Color(0.20, 0.42, 0.22)
const PAL_LEAF_DARK := Color(0.09, 0.24, 0.10)
const PAL_LEAF_LIGHT := Color(0.44, 0.58, 0.26)

## Gökyüzü gradyanı: tüm haritalar bu tek paleti kullanır.
static func apply_sky_look(env: Environment) -> void:
	if env == null or env.sky == null:
		return
	var sky_mat = env.sky.sky_material
	if sky_mat is ProceduralSkyMaterial:
		var m := sky_mat as ProceduralSkyMaterial
		m.sky_top_color = PAL_SKY_TOP
		m.sky_horizon_color = PAL_SKY_HORIZON
		m.ground_bottom_color = PAL_GROUND_BOTTOM
		m.ground_horizon_color = PAL_GROUND_HORIZON
		m.sun_angle_max = 3.0
		m.sun_curve = 0.1

## Ton haritası, renk derecelendirme, bloom, SSAO/SSR ve volumetrik sis.
## Sis mesafesi ve ortam ışığı burada değildir (bkz. apply_fog_look / apply_daylight).
static func apply_post_look(env: Environment) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	env.glow_bloom = 0.22
	env.glow_strength = 0.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# Parlak yüzeyler ve ışık kaynakları için kontrollü sinematik bloom.
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	env.ssao_radius = 1.8
	env.ssao_detail = 1.0
	env.ssao_intensity = 2.4
	# AO doğrudan ışığa da etki eder: çim/çalı/nesnelerin zemine temas
	# ettiği yerler koyulaşır, nesneler havada asılı görünmez.
	env.ssao_light_affect = 0.35
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.9
	env.ssr_max_steps = 32
	env.ssr_fade_in = 0.9
	env.ssr_fade_out = 1.0
	env.volumetric_fog_density = 0.01
	env.volumetric_fog_albedo = Color(0.75, 0.82, 0.9, 1)
	env.volumetric_fog_sky_affect = 0.0

## Mesafeye bağlı sis aralığı. fog_enabled'a dokunulmaz (kalite ön ayarı ve menü yönetir).
static func apply_fog_look(env: Environment) -> void:
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = FOG_DEPTH_BEGIN
	env.fog_depth_end = FOG_DEPTH_END
	env.fog_sky_affect = 0.0

## Güneş gölge/aydınlatma ayarları: tek kaynak (grafik kalitesi ön ayarı).
## Gölge bulanıklığı, bölme sayısı ve menzil başka yerde tekrar yazılmamalı.
static func apply_sun_look(sun: DirectionalLight3D) -> void:
	sun.light_angular_distance = 0.5
	# Yüzeylerde gölge akne ve Peter-panning azaltılır.
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	GameSettings.ensure_loaded()
	var p: Dictionary = GQ.preset(GameSettings.quality)
	if p.is_empty():
		return
	sun.shadow_enabled = bool(p.get("shadows", true))
	sun.shadow_blur = float(p.get("shadow_blur", 1.5))
	sun.directional_shadow_mode = p.get("shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS) as DirectionalLight3D.ShadowMode
	sun.directional_shadow_max_distance = float(p.get("shadow_distance", 160.0))

## Gün/gece ortam ışığı ve sis rengi. sun_height: -1 (gece yarısı) .. 1 (öğle).
static func apply_daylight(env: Environment, sun_height: float) -> void:
	var day_f := smoothstep(-0.18, 0.22, sun_height)
	var night_f := 1.0 - day_f
	var day_sky_energy := lerpf(0.18, 1.0, smoothstep(-0.20, 0.30, sun_height))
	env.glow_intensity = lerpf(0.04, 0.09, day_f)
	env.ambient_light_color = PAL_AMBIENT_NIGHT.lerp(PAL_AMBIENT_DAY, day_f)
	# Gündüz ortam ışığı sınırlı: zeminin fazla parlamasını ve beyaz yüzeylerin blown-out görünmesini engeller.
	var night_energy := lerpf(0.15, 0.55, night_f)
	var day_energy := day_sky_energy * 0.38
	env.ambient_light_energy = lerpf(night_energy, day_energy, day_f)
	env.fog_light_color = PAL_FOG_NIGHT.lerp(PAL_FOG_DAY, day_f)
	# Gün batımında sis, gökyüzüyle aynı sıcak tona döner.
	# Gökyüzü gradyanının tek sahibi SkySystem'dir; burada yalnızca sis boyanır.
	var twilight := 1.0 - clampf(absf(sun_height) * 2.5, 0.0, 1.0)
	if twilight > 0.0:
		env.fog_light_color = env.fog_light_color.lerp(SUNSET_HORIZON, twilight * 0.35)

## Bulutlar: tüm haritalarda aynı tohum, aynı yerleşim. Üretilenler parent'a eklenir ve out'a yazılır.
static func spawn_clouds(parent: Node3D, count: int, out: Array) -> void:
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
		parent.add_child(cloud)
		out.append(cloud)

## Bulut hareketi ve hafif ölçek titreşimi; her haritanın tick'inde çağrılır.
static func tick_clouds(clouds: Array, delta: float) -> void:
	var t_sec := Time.get_ticks_msec() * 0.001
	for c: Node3D in clouds:
		c.position.x += delta * 1.2
		c.position.y += sin(t_sec * 0.7 + c.position.z) * delta * 0.18
		var s := 1.0 + sin(t_sec * 0.5 + c.position.z) * 0.06
		c.scale = Vector3.ONE * s
		if c.position.x > 75.0:
			c.position.x = -75.0

## Sol üst saat/gün paneli. Dönen sözlük: "clock" ve "day" etiketleri. tr_owner._tr ile çevrilir.
static func build_watch_panel(hud: Node, tr_owner) -> Dictionary:
	var watch_panel := PanelContainer.new()
	watch_panel.name = "WatchPanel"
	watch_panel.position = Vector2(16, 12)
	watch_panel.custom_minimum_size = Vector2(156, 0)
	watch_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var watch_style := StyleBoxFlat.new()
	watch_style.bg_color = Color(0.05, 0.08, 0.07, 0.82)
	watch_style.border_color = Color(0.25, 0.7, 0.45, 0.9)
	watch_style.set_border_width_all(2)
	watch_style.corner_radius_top_left = 8
	watch_style.corner_radius_top_right = 8
	watch_style.corner_radius_bottom_left = 8
	watch_style.corner_radius_bottom_right = 8
	watch_style.content_margin_left = 10
	watch_style.content_margin_right = 10
	watch_style.content_margin_top = 6
	watch_style.content_margin_bottom = 6
	watch_panel.add_theme_stylebox_override("panel", watch_style)
	hud.add_child(watch_panel)

	var watch_vbox := VBoxContainer.new()
	watch_vbox.add_theme_constant_override("separation", 0)
	watch_vbox.custom_minimum_size = Vector2(140, 0)
	watch_panel.add_child(watch_vbox)

	var clock_label := RichTextLabel.new()
	clock_label.name = "ClockLabel"
	clock_label.fit_content = true
	clock_label.custom_minimum_size = Vector2(140, 28)
	clock_label.scroll_active = false
	UIIcons.set_rich_text(clock_label, tr_owner._tr("hud.clock") % [7, 12], 18)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.add_theme_font_size_override("font_size", 22)
	clock_label.add_theme_color_override("default_color", Color(0.55, 1.0, 0.65))
	watch_vbox.add_child(clock_label)

	var day_label := RichTextLabel.new()
	day_label.name = "DayLabel"
	day_label.fit_content = true
	day_label.custom_minimum_size = Vector2(140, 22)
	day_label.scroll_active = false
	UIIcons.set_rich_text(day_label, tr_owner._tr("hud.day") % 1, 13)
	day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_label.add_theme_font_size_override("font_size", 12)
	day_label.add_theme_color_override("default_color", Color(0.75, 0.95, 0.8))
	watch_vbox.add_child(day_label)
	return {"clock": clock_label, "day": day_label}
