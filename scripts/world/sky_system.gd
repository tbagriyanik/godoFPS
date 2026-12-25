@tool
class_name SkySystem
extends RefCounted

## Gökyüzü ve gün/gece döngüsü görsel sistemi (Sky3D tarzı).
## ProceduralSkyMaterial renkleri, gökdaki güneş disc'inin konumu/rengi ve
## ay rengini time_of_day'a göre canlı olarak günceller. Mevcut
## DayNightCycle ile birlikte çalışır: o ışık şiddeti/rotasyon, ortam,
## bulut, yıldız ve sesleri yönetir; SkySystem gökyüzü malzemesini
## ve gün batımı/şafak geçişlerini yönetir.
##
## Bu sınıf herhangi bir WorldEnvironment/Environment ile çalışabilir;
## main, city, mine ve model_showcase haritalarında kullanılabilir.

var sky_mat: ProceduralSkyMaterial
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D = null

# Renk kümeleri: MapLook.PAL_* ile aynı (tek ortak palet).
const SKY_TOP_DAY := Color(0.10, 0.30, 0.62, 1)
const SKY_HORIZON_DAY := Color(0.62, 0.76, 0.90, 1)
const GROUND_BOTTOM_DAY := Color(0.03, 0.05, 0.10, 1)
const GROUND_HORIZON_DAY := Color(0.46, 0.55, 0.64, 1)

const SKY_TOP_SUNSET := Color(0.48, 0.24, 0.34, 1)
const SKY_HORIZON_SUNSET := Color(0.95, 0.56, 0.34, 1)
const GROUND_BOTTOM_SUNSET := Color(0.12, 0.07, 0.09, 1)
const GROUND_HORIZON_SUNSET := Color(0.66, 0.34, 0.24, 1)

const SKY_TOP_NIGHT := Color(0.01, 0.015, 0.05, 1)
const SKY_HORIZON_NIGHT := Color(0.025, 0.04, 0.1, 1)
const GROUND_BOTTOM_NIGHT := Color(0.005, 0.005, 0.02, 1)
const GROUND_HORIZON_NIGHT := Color(0.015, 0.025, 0.07, 1)

const SUN_COLOR_DAY := Color(1, 0.96, 0.85)
const SUN_COLOR_SUNSET := Color(1, 0.55, 0.3)
const SUN_COLOR_NIGHT := Color(0.35, 0.4, 0.6)

const MOON_COLOR := Color(0.7, 0.75, 0.95)

## Belirtilen Environment'ı gökyüzü sistemi için kurar.
## env: Environment nesnesi (WorldEnvironment'dan alınmalı)
## sun: DirectionalLight3D (güneş)
## moon: DirectionalLight3D (ay, opsiyonel)
func setup(env: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D = null) -> void:
	self.env = env
	self.sun = sun
	self.moon = moon
	if env and env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		sky_mat = env.sky.sky_material as ProceduralSkyMaterial
	else:
		sky_mat = null

## Her frame çağrılır: time_of_day'a göre gökyüzü, güneş ve ayı günceller.
## time_of_day: 0.0 = gece yarısı, 0.25 = sabah, 0.5 = öğle, 0.75 = akşam
func tick(time_of_day: float) -> void:
	if not sky_mat or not env or not sun:
		return
	var sun_height := sin((time_of_day - 0.25) * TAU)
	var day_f := smoothstep(-0.15, 0.15, sun_height)
	var night_f := 1.0 - day_f
	# Şafak / gün batışı: güneş ufukta (sun_height ≈ 0) olduğunda en güçlü.
	var twilight := 1.0 - clampf(absf(sun_height) * 2.0, 0.0, 1.0)

	# Gökyüzü renkleri: gece <-> gündüz, şafak/akşamda turuncu karışım.
	var sky_top := SKY_TOP_NIGHT.lerp(SKY_TOP_DAY, day_f)
	var sky_horizon := SKY_HORIZON_NIGHT.lerp(SKY_HORIZON_DAY, day_f)
	var ground_bottom := GROUND_BOTTOM_NIGHT.lerp(GROUND_BOTTOM_DAY, day_f)
	var ground_horizon := GROUND_HORIZON_NIGHT.lerp(GROUND_HORIZON_DAY, day_f)

	if twilight > 0.0:
		sky_top = sky_top.lerp(SKY_TOP_SUNSET, twilight * 0.75)
		sky_horizon = sky_horizon.lerp(SKY_HORIZON_SUNSET, twilight * 0.9)
		ground_bottom = ground_bottom.lerp(GROUND_BOTTOM_SUNSET, twilight * 0.6)
		ground_horizon = ground_horizon.lerp(GROUND_HORIZON_SUNSET, twilight * 0.7)

	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = ground_bottom
	sky_mat.ground_horizon_color = ground_horizon

	# Güneş disc'i konumu DirectionalLight3D rotasyonuyla belirlenir
	# (çağıran kod zaten sun.rotation.x'i time_of_day'a göre ayarlamalı).

	# Güneş rengi: gece mavi, gündüz beyaz-sarı, şafak/akşam turuncu.
	var sun_color := SUN_COLOR_NIGHT.lerp(SUN_COLOR_DAY, day_f)
	if twilight > 0.0:
		sun_color = sun_color.lerp(SUN_COLOR_SUNSET, twilight)
	sun.light_color = sun_color

	# Ay rengi: geceye doğru daha beyaz/net görünür.
	if moon:
		var moon_f := clampf(night_f * 1.5, 0.0, 1.0)
		moon.light_color = MOON_COLOR.lerp(Color(1, 1, 1), moon_f)

## Belirtilen Environment için karanlık mağara / yeraltı gökyüzünü kurar.
## Mine haritası gibi BG_COLOR tabanlı haritalar için ortamı iyileştirir.
func setup_cave(env: Environment, ambient_color: Color = Color(0.06, 0.06, 0.08), ambient_energy: float = 0.35) -> void:
	self.env = env
	sky_mat = null  # Mağarada gökyüzü yok
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	# setup_cave bir Environment alır; fog ayarları Environment kaynağındadır.
	# (WorldEnvironment sadece bu kaynağı sahneye bağlayan düğümdür.)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 5.0
	env.fog_depth_end = 40.0
	env.fog_light_color = Color(0.08, 0.08, 0.12)
	env.glow_enabled = false
	env.ssao_enabled = true
	env.ssr_enabled = false

## Belirtilen Environment için basit bir model vitrini gökyüzünü kurar.
func setup_showcase(env: Environment) -> void:
	self.env = env
	env.background_mode = Environment.BG_SKY
	if not env.sky:
		var sky := Sky.new()
		var sky_mat_new := ProceduralSkyMaterial.new()
		sky_mat_new.sky_top_color = SKY_TOP_DAY
		sky_mat_new.sky_horizon_color = SKY_HORIZON_DAY
		sky_mat_new.ground_bottom_color = GROUND_BOTTOM_DAY
		sky_mat_new.ground_horizon_color = GROUND_HORIZON_DAY
		sky_mat_new.sun_angle_max = 3.0
		sky_mat_new.sun_curve = 0.1
		sky.sky_material = sky_mat_new
		env.sky = sky
		sky_mat = sky_mat_new
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_color = Color(0.3, 0.5, 0.8)
	env.fog_depth_begin = 100.0
	env.fog_depth_end = 500.0
	env.fog_light_color = Color(0.6, 0.75, 0.9)
	env.glow_enabled = true
	env.glow_intensity = 0.1
	env.glow_strength = 0.5
