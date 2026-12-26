class_name GraphicsQuality
extends RefCounted

## Grafik kalitesi ön ayarları (Düşük / Orta / Yüksek / Özel / Ultra).
##
## Tek bir seçimle şunları birden ayarlar:
## MSAA, yönlü ışık gölgeleri (ve yumuşatma), sis, glow, SSAO, SSR ve
## 3D çözünürlük ölçeği (scaling_3d_scale).
##
## Kullanım:
##   GraphicsQuality.apply(GraphicsQuality.Level.HIGH, get_tree().current_scene)

enum Level { LOW = 0, MEDIUM = 1, HIGH = 2, ULTRA = 3, CUSTOM = 4 }

const MSAA_MODES := [
	Viewport.MSAA_DISABLED,
	Viewport.MSAA_2X,
	Viewport.MSAA_4X,
	Viewport.MSAA_8X,
]

## Ön ayar tanımları. "custom" için boş sözlük döner (elle ayarlar korunur).
static func preset(level: int) -> Dictionary:
	match level:
		Level.LOW:
			return {
				"msaa": 0,
				"shadows": false,
				"shadow_blur": 0.0,
				"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL,
				"shadow_distance": 80.0,
				"fog": true,
				"glow": false,
				"ssao": false,
				"ssil": false,
				"ssr": false,
				"sdfgi": false,
				"volumetric_fog": false,
				"taa": false,
				"debanding": false,
				"scale": 0.7,
				"lod_distance": 40.0,
				"particle_count": 0.5,
			}
		Level.MEDIUM:
			return {
				# TAA kenar yumusatmayi MSAA'dan daha ucuza yapar; Orta seviyede
				# MSAA kapali, TAA acik (modern varsayilan).
				"msaa": 0,
				"shadows": true,
				"shadow_blur": 1.5,
				"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
				"shadow_distance": 160.0,
				"fog": true,
				"glow": true,
				"ssao": true,
				"ssil": true,
				"ssr": true,
				"sdfgi": false,
				"volumetric_fog": false,
				"taa": true,
				"debanding": true,
				"scale": 1.0,
				"lod_distance": 60.0,
				"particle_count": 0.75,
			}
		Level.HIGH:
			return {
				"msaa": 2,
				"shadows": true,
				"shadow_blur": 2.0,
				"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
				"shadow_distance": 200.0,
				"fog": true,
				"glow": true,
				"ssao": true,
				"ssil": true,
				"ssr": true,
				"sdfgi": false,
				"volumetric_fog": false,
				"taa": true,
				"debanding": true,
				"scale": 1.0,
				"lod_distance": 80.0,
				"particle_count": 1.0,
			}
		Level.ULTRA:
			return {
				"msaa": 3,
				"shadows": true,
				"shadow_blur": 2.5,
				"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
				"shadow_distance": 240.0,
				"fog": true,
				"glow": true,
				"ssao": true,
				"ssil": true,
				"ssr": true,
				"sdfgi": true,
				"volumetric_fog": true,
				"taa": true,
				"debanding": true,
				"scale": 1.0,
				"lod_distance": 120.0,
				"particle_count": 1.5,
			}
	return {}

## Verilen ön ayarı çalışma zamanında uygular.
## root: WorldEnvironment ve DirectionalLight3D düğümlerinin aranacağı sahne kökü.
static func apply(level: int, root: Node) -> void:
	var p := preset(level)
	if p.is_empty():
		return

	var vp: Viewport = null
	if root != null:
		vp = root.get_viewport()
	if vp == null:
		return

	vp.msaa_3d = MSAA_MODES[clampi(int(p["msaa"]), 0, MSAA_MODES.size() - 1)] as Viewport.MSAA
	vp.scaling_3d_scale = float(p["scale"])
	vp.use_taa = bool(p.get("taa", false))
	vp.use_debanding = bool(p.get("debanding", false))

	# Bitki, taş ve diğer uzak geometri için tanımlı visibility range'leri
	# kalite önayarındaki LOD mesafesine bağla. Temel değer metadata'da tutulur;
	# menüden kalite değiştirince mesafe üst üste çarpılmaz.
	var lod_scale := float(p.get("lod_distance", 80.0)) / 80.0
	for geometry_node in _collect(root, "GeometryInstance3D"):
		var geometry := geometry_node as GeometryInstance3D
		if geometry == null or geometry.visibility_range_end <= 0.0:
			continue
		if not geometry.has_meta("base_visibility_range_end"):
			geometry.set_meta("base_visibility_range_end", geometry.visibility_range_end)
			geometry.set_meta("base_visibility_range_begin", geometry.visibility_range_begin)
		geometry.visibility_range_end = float(geometry.get_meta("base_visibility_range_end")) * lod_scale
		geometry.visibility_range_begin = float(geometry.get_meta("base_visibility_range_begin")) * lod_scale

	for env_node in _collect(root, "WorldEnvironment"):
		var env: Environment = env_node.get("environment")
		if env == null:
			continue
		env.fog_enabled = bool(p["fog"])
		env.glow_enabled = bool(p["glow"])
		env.ssao_enabled = bool(p["ssao"])
		env.ssil_enabled = bool(p.get("ssil", false))
		env.ssr_enabled = bool(p["ssr"])
		env.sdfgi_enabled = bool(p.get("sdfgi", false))
		env.volumetric_fog_enabled = bool(p.get("volumetric_fog", false))

	for light_node in _collect(root, "DirectionalLight3D"):
		var sun: DirectionalLight3D = light_node
		# Dolgu ışığı yalnızca gölgeleri açar; ikinci bir gölge kaynağı
		# sahnede çift gölge ve kirli kenarlar oluşturmasın.
		if sun.name == "FillLight3D":
			sun.shadow_enabled = false
			continue
		sun.shadow_enabled = bool(p["shadows"])
		sun.shadow_blur = float(p["shadow_blur"])
		sun.directional_shadow_mode = p["shadow_mode"] as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(p.get("shadow_distance", sun.directional_shadow_max_distance))

	# Parcacik yogunlugu: onek "particle_count" degerini GPU parcaciklarina uygular.
	# Parcacik sistemleri silinmez, yalnizca ornek sayisi azalir (perf kazanci).
	var ratio := clampf(float(p.get("particle_count", 1.0)), 0.1, 1.0)
	for pnode in _collect(root, "GPUParticles3D"):
		if "amount_ratio" in pnode:
			pnode.amount_ratio = ratio

## Ön ayar sözlüğünü döndürür (harici sistemler için).
static func get_preset(level: int) -> Dictionary:
	return preset(level)

## Sahne ağacında verilen türe ait düğümleri (alt düğümler dahil) toplar.
static func _collect(root: Node, type_name: String) -> Array:
	var out: Array = []
	if root == null:
		return out
	_walk(root, type_name, out)
	return out

static func _walk(node: Node, type_name: String, out: Array) -> void:
	for child in node.get_children():
		if child.is_class(type_name):
			out.append(child)
		_walk(child, type_name, out)
