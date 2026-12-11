extends RefCounted

## Ortak model malzeme ve dokuma kutuphanesi.
##
## Hayvan, NPC ve ev modelleri prosedurel primitiflerden (kure/kapsul/kutu)
## olusuruluyor. Duz renkli StandardMaterial3D yerine burada uretilen
## malzemeler kullanilir:
##   - Triplanar renk varyasyonu: duz renkli plastik yuzeyleri kirar.
##   - Normal haritasi: yuzeye hafif kabartma/grain verir.
##   - Rim (kenar) aydinlatmasi: kurk, sac, kumas gibi yumusak yuzeylerde
##     siluetleri okunur kilar.
##   - Deri icin subsurface scattering, cam icin clearcoat.

static var _noise_cache: Dictionary = {}
static var _albedo_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _geo_cache: Dictionary = {}

# --- Dokular ---------------------------------------------------------------

## Onbellekli, seamless (dikissiz) gurultu dokusu.
## kind: "grain" | "fur" | "fabric" | "stone" | "wood"
static func noise_texture(kind: String, frequency: float = 0.06, size: int = 256) -> NoiseTexture2D:
	var key := "%s|%.3f|%d" % [kind, frequency, size]
	if _noise_cache.has(key):
		return _noise_cache[key] as NoiseTexture2D
	var noise := FastNoiseLite.new()
	noise.seed = hash(kind)
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	match kind:
		"fur":
			noise.fractal_octaves = 4
			noise.fractal_lacunarity = 2.4
		"fabric":
			noise.fractal_octaves = 3
		"stone":
			noise.fractal_octaves = 5
			noise.fractal_gain = 0.55
		"wood":
			noise.fractal_octaves = 4
		_:
			noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.generate_mipmaps = true
	_noise_cache[key] = tex
	return tex

## Gurultuden normal haritasi uretir (bump icin).
static func noise_normal(kind: String, frequency: float = 0.06, strength: float = 2.0, size: int = 256) -> NoiseTexture2D:
	var key := "n|%s|%.3f|%.2f|%d" % [kind, frequency, strength, size]
	if _noise_cache.has(key):
		return _noise_cache[key] as NoiseTexture2D
	var tex := (noise_texture(kind, frequency, size) as NoiseTexture2D).duplicate() as NoiseTexture2D
	tex.as_normal_map = true
	tex.bump_strength = strength
	_noise_cache[key] = tex
	return tex

## Gurultuden yuzey varyasyonu dokusu uretir.
## Dokunun rengi 1.0 civarinda gri tonludur; bu yuzden albedo_color ile
## carpilir ve temel renk her zaman korunur.
## Not: Uretilen gri tonlama taban renginden bagimsizdir; cache anahtarinda
## rengi tutmak ayni dokunun onlarca kez uretilmesine yol aciyordu. Ayni
## kind/frekans/kontrast icin tek doku paylasilir, malzeme rengi albedo_color
## ile uygulanir.
static func noise_albedo(kind: String, base: Color, frequency: float = 0.08, contrast: float = 0.22, size: int = 256) -> NoiseTexture2D:
	var key := "a|%s|%.3f|%.2f|%d" % [kind, frequency, contrast, size]
	if _albedo_cache.has(key):
		return _albedo_cache[key] as NoiseTexture2D
	var tex := (noise_texture(kind, frequency, size) as NoiseTexture2D).duplicate() as NoiseTexture2D
	var ramp := Gradient.new()
	ramp.set_offset(0, 0.0)
	ramp.set_offset(1, 1.0)
	var lo := clampf(1.0 - contrast, 0.05, 1.0)
	var hi := 1.0 + contrast * 0.9
	ramp.set_color(0, Color(lo, lo, lo))
	ramp.set_color(1, Color(hi, hi, hi))
	tex.color_ramp = ramp
	_albedo_cache[key] = tex
	return tex

# --- Malzemeler ------------------------------------------------------------

## Kurk / yun / tuy yuzeyleri: triplanar renk varyasyonu + normal + rim.
static func fur_material(color: Color, roughness: float = 0.95) -> StandardMaterial3D:
	var key := "fur|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("fur", color, 0.14, 0.2)
	mat.roughness = roughness
	mat.metallic_specular = 0.18
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(6.0, 6.0, 6.0)
	mat.uv1_triplanar_sharpness = 1.6
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("fur", 0.12, 1.6)
	mat.normal_scale = 0.6
	mat.rim_enabled = true
	mat.rim = 0.35
	mat.rim_tint = 0.6
	_mat_cache[key] = mat
	return mat

## Insan/NPC teni: subsurface scattering + hafif grain.
static func skin_material(color: Color, roughness: float = 0.72) -> StandardMaterial3D:
	var key := "skin|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("grain", color, 0.28, 0.07)
	mat.roughness = roughness
	mat.metallic_specular = 0.35
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("grain", 0.2, 0.8)
	mat.normal_scale = 0.35
	mat.subsurf_scatter_enabled = true
	mat.subsurf_scatter_strength = 0.22
	mat.subsurf_scatter_transmittance_enabled = true
	mat.subsurf_scatter_transmittance_color = color.lightened(0.35)
	mat.rim_enabled = true
	mat.rim = 0.25
	mat.rim_tint = 0.5
	_mat_cache[key] = mat
	return mat

## Kumas (elbise, pantolon, pelerin): orgu dokusu + yumusak rim.
static func fabric_material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var key := "fabric|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("fabric", color, 0.2, 0.12)
	mat.roughness = roughness
	mat.metallic_specular = 0.2
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(8.0, 8.0, 8.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("fabric", 0.15, 1.1)
	mat.normal_scale = 0.5
	mat.rim_enabled = true
	mat.rim = 0.3
	mat.rim_tint = 0.6
	_mat_cache[key] = mat
	return mat

## Deri (ayakkabi, canta, kemer): siki doku, hafif parlaklik.
static func leather_material(color: Color, roughness: float = 0.6) -> StandardMaterial3D:
	var key := "leather|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("grain", color, 0.35, 0.16)
	mat.roughness = roughness
	mat.metallic_specular = 0.4
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(9.0, 9.0, 9.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("grain", 0.4, 1.4)
	mat.normal_scale = 0.45
	_mat_cache[key] = mat
	return mat

## Sac: ince, parlak, rim agirlikli.
static func hair_material(color: Color) -> StandardMaterial3D:
	var key := "hair|%s" % color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("fur", color, 0.5, 0.28)
	mat.roughness = 0.42
	mat.metallic_specular = 0.55
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(14.0, 14.0, 14.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("fur", 0.6, 1.2)
	mat.normal_scale = 0.35
	mat.rim_enabled = true
	mat.rim = 0.55
	mat.rim_tint = 0.8
	_mat_cache[key] = mat
	return mat

## Tas / duvar / harc: sert, kaba yuzey.
static func stone_material(color: Color, roughness: float = 0.95) -> StandardMaterial3D:
	var key := "stone|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("stone", color, 0.12, 0.2)
	mat.roughness = roughness
	mat.metallic_specular = 0.15
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(4.0, 4.0, 4.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("stone", 0.14, 2.2)
	mat.normal_scale = 0.9
	_mat_cache[key] = mat
	return mat

## Siva / kerpic duvar: yumusak, gozenekli yuzey.
static func plaster_material(color: Color, roughness: float = 0.94) -> StandardMaterial3D:
	var key := "plaster|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("stone", color, 0.06, 0.1)
	mat.roughness = roughness
	mat.metallic_specular = 0.12
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(2.5, 2.5, 2.5)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("stone", 0.08, 1.2)
	mat.normal_scale = 0.5
	_mat_cache[key] = mat
	return mat

## Ahsap: damar dokusu.
static func wood_material(color: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var key := "wood|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("wood", color, 0.1, 0.18)
	mat.roughness = roughness
	mat.metallic_specular = 0.2
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(2.0, 6.0, 2.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("wood", 0.18, 1.8)
	mat.normal_scale = 0.8
	_mat_cache[key] = mat
	return mat

## Kiremit / cini cati: koyu, mat, hafif kirmizi varyasyon.
static func roof_material(color: Color, roughness: float = 0.88) -> StandardMaterial3D:
	var key := "roof|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = noise_albedo("stone", color, 0.22, 0.16)
	mat.roughness = roughness
	mat.metallic_specular = 0.14
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	mat.normal_enabled = true
	mat.normal_texture = noise_normal("stone", 0.5, 2.0)
	mat.normal_scale = 0.8
	_mat_cache[key] = mat
	return mat

## Cam: saydam, yansimali, clearcoat.
static func glass_material(color: Color = Color(0.55, 0.75, 0.85, 0.45)) -> StandardMaterial3D:
	var key := "glass|%s" % color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.06
	mat.metallic_specular = 0.7
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.8
	mat.clearcoat_roughness = 0.05
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = mat
	return mat

## Metal: kapi kolu, mentece, aletler.
static func metal_material(color: Color, roughness: float = 0.3) -> StandardMaterial3D:
	var key := "metal|%s|%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = 0.85
	mat.metallic_specular = 0.6
	_mat_cache[key] = mat
	return mat

## Parlayan goz noktasi / isik yansimasi.
static func glint_material() -> StandardMaterial3D:
	var key := "glint"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.98, 1.0)
	mat.roughness = 0.05
	mat.metallic_specular = 0.9
	mat.emission_enabled = true
	mat.emission = Color(1.0, 1.0, 1.0)
	mat.emission_energy_multiplier = 0.7
	_mat_cache[key] = mat
	return mat

static func eye_sclera_material() -> StandardMaterial3D:
	var key := "eye_sclera"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.93, 0.9)
	mat.roughness = 0.18
	mat.metallic_specular = 0.7
	_mat_cache[key] = mat
	return mat

static func eye_iris_material() -> StandardMaterial3D:
	var key := "eye_iris"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.22, 0.08)
	mat.roughness = 0.12
	mat.metallic_specular = 0.85
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.16, 0.05)
	mat.emission_energy_multiplier = 0.25
	_mat_cache[key] = mat
	return mat

static func eye_pupil_material() -> StandardMaterial3D:
	var key := "eye_pupil"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.015, 0.012)
	mat.roughness = 0.1
	mat.metallic_specular = 0.9
	_mat_cache[key] = mat
	return mat

# --- Geometri yardimcilari -------------------------------------------------

static func _mat_id(mat: Material) -> int:
	return mat.get_instance_id() if mat != null else 0

## Ayni olcu + malzeme icin tek mesh ornegi. Modeller yuzlerce primitif
## olusturdugundan, her seferinde yeni SphereMesh/CapsuleMesh tahsis etmek
## yukleme sirasinda belirgin maliyet ve bellek kullanimi yapiyordu.
static func _cached_geo(key: String, builder: Callable) -> Mesh:
	if _geo_cache.has(key):
		return _geo_cache[key] as Mesh
	var mesh := builder.call() as Mesh
	_geo_cache[key] = mesh
	return mesh

## Katmanli goz: beyazlik + iris + pupila + parlaklik noktasi.
static func add_eye(parent: Node3D, node_name: String, pos: Vector3, radius: float = 0.019) -> void:
	var sclera := soft_sphere(radius * 1.05, radius * 2.1, eye_sclera_material(), 16, 10)
	sclera.name = node_name
	sclera.position = pos
	parent.add_child(sclera)
	var iris := soft_sphere(radius * 0.72, radius * 1.44, eye_iris_material(), 14, 8)
	iris.name = node_name + "Iris"
	iris.position = pos + Vector3(0.0, 0.0, radius * 0.5)
	parent.add_child(iris)
	var pupil := soft_sphere(radius * 0.38, radius * 0.76, eye_pupil_material(), 12, 8)
	pupil.name = node_name + "Pupil"
	pupil.position = pos + Vector3(0.0, 0.0, radius * 0.8)
	parent.add_child(pupil)
	var glint := soft_sphere(radius * 0.3, radius * 0.6, glint_material(), 10, 6)
	glint.name = node_name + "Glint"
	glint.position = pos + Vector3(radius * 0.4, radius * 0.4, radius * 0.85)
	parent.add_child(glint)

## Yuksek cozunurluklu kure (yumusak siluet icin fazla segment).
static func soft_sphere(radius: float, height: float, mat: Material, radial: int = 24, rings: int = 16) -> MeshInstance3D:
	var key := "sphere|%.4f|%.4f|%d|%d|%d" % [radius, height, radial, rings, _mat_id(mat)]
	var mesh := _cached_geo(key, func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = radius
		m.height = height
		m.radial_segments = radial
		m.rings = rings
		m.material = mat
		return m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

## Yuksek cozunurluklu kapsul.
static func soft_capsule(radius: float, height: float, mat: Material, radial: int = 20, rings: int = 8) -> MeshInstance3D:
	var fixed_height := maxf(height, radius * 2.0 + 0.001)
	var key := "capsule|%.4f|%.4f|%d|%d|%d" % [radius, fixed_height, radial, rings, _mat_id(mat)]
	var mesh := _cached_geo(key, func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = fixed_height
		m.radial_segments = radial
		m.rings = rings
		m.material = mat
		return m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

## Yuksek cozunurluklu silindir (bacak, govde, direk).
static func soft_cylinder(top_radius: float, bottom_radius: float, height: float, mat: Material, radial: int = 24) -> MeshInstance3D:
	var key := "cylinder|%.4f|%.4f|%.4f|%d|%d" % [top_radius, bottom_radius, height, radial, _mat_id(mat)]
	var mesh := _cached_geo(key, func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = top_radius
		m.bottom_radius = bottom_radius
		m.height = height
		m.radial_segments = radial
		m.material = mat
		return m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

## Yumusak kenarli kutu (ahsap kiris, tas blok).
## Ileride gercek pah geometrisi icin genisletilebilir; mevcut kullanimlar
## icin paylasilan BoxMesh yeterli ve en hafif secenek.
static func bevel_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var key := "box|%.4f|%.4f|%.4f|%d" % [size.x, size.y, size.z, _mat_id(mat)]
	var mesh := _cached_geo(key, func() -> Mesh:
		var m := BoxMesh.new()
		m.size = size
		m.material = mat
		return m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi
