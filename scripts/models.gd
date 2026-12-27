@tool
extends RefCounted
## Prosedürel model kütüphanesi: tavşan, kuş, yengeç, sincap, yılan (kertengele), kedi, köpek, martı, kirpi, taş ve kaya.
##
## Doku yerine parçalı geometri, malzeme ve renk varyasyonu kullanır.
## Amaç: aynı oyun içi ölçekte ama anatomik olarak inandırıcı hayvan ve taşlar.

const MD := preload("res://scripts/model_detail.gd")
static var _material_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _rock_mat: ShaderMaterial = null

## Primitive mesh'ler (küre/kapsül/koni/kutu) aynı parametre + malzeme için
## tek örnek paylaşır: yüzlerce hayvan parçası için yüzlerce ayrı mesh
## allocation'ı yerine tek mesh. Mesh'ler immutable kabul edilir.
static func _cached_mesh(kind: String, params_key: String, builder: Callable) -> Mesh:
	var key := kind + "|" + params_key
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m := builder.call() as Mesh
	_mesh_cache[key] = m
	return m

static func _mat_key(mat: Material) -> int:
	return mat.get_instance_id() if mat != null else 0

# --- Malzeme yardımcıları ---------------------------------------------------

## Kürk/yün yüzeyleri: triplanar gürültü dokusu + kenar aydınlatması ile
## düz renkli plastik görünümünü kırar.
static func _material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), roughness]
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D
	var mat := MD.fur_material(color, roughness)
	_material_cache[key] = mat
	return mat

## Göz küresi: beyazlık + iris + pupila + parlaklık noktası.
## Düz siyah küre yerine katmanlı göz modele canlılık katar.
## Ortak kütüphanedeki MD.add_eye ile paylaşılır.
static func _eye(parent: Node3D, node_name: String, pos: Vector3, radius: float = 0.019) -> void:
	MD.add_eye(parent, node_name, pos, radius)

static func _rock_material() -> ShaderMaterial:
	if _rock_mat == null:
		_rock_mat = ShaderMaterial.new()
		_rock_mat.shader = load("res://shaders/rock_improved.gdshader")
	return _rock_mat

# --- Geometri yardımcıları --------------------------------------------------

static func _instance(node_name: String, mesh: Mesh, pos: Vector3, scl: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	return mi

static func _pivot(node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	return n

static func _sphere(node_name: String, radius: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := _cached_mesh("sphere", "%.4f|%d" % [radius, _mat_key(mat)], func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = 24
		m.rings = 16
		m.material = mat
		return m)
	return _instance(node_name, mesh, pos, scl)

static func _capsule(node_name: String, radius: float, height: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := _cached_mesh("capsule", "%.4f|%.4f|%d" % [radius, height, _mat_key(mat)], func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = maxf(height, radius * 2.0 + 0.001)
		m.radial_segments = 20
		m.rings = 8
		m.material = mat
		return m)
	return _instance(node_name, mesh, pos, scl)

static func _cone(node_name: String, bottom_radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := _cached_mesh("cone", "%.4f|%.4f|%d" % [bottom_radius, height, _mat_key(mat)], func() -> Mesh:
		var m := CylinderMesh.new()
		m.bottom_radius = bottom_radius
		m.top_radius = 0.0
		m.height = height
		m.radial_segments = 20
		m.material = mat
		return m)
	return _instance(node_name, mesh, pos, Vector3.ONE)

static func _box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := _cached_mesh("box", "%s|%d" % [size, _mat_key(mat)], func() -> Mesh:
		var m := BoxMesh.new()
		m.size = size
		m.material = mat
		return m)
	return _instance(node_name, mesh, pos, Vector3.ONE)

## Sırt boyunca ince tüy tutamları: silueti kırar, kürk hissini güçlendirir.
static func _fur_tufts(parent: Node3D, prefix: String, count: int, from: Vector3, to: Vector3, mat: Material, height: float = 0.05, radius: float = 0.012) -> void:
	for i in count:
		var t := 0.0 if count <= 1 else float(i) / float(count - 1)
		var base := from.lerp(to, t)
		var tuft := _cone("%sTuft%d" % [prefix, i], radius, height, base + Vector3(0.0, height * 0.4, 0.0), mat)
		tuft.rotation.x = randf_range(-0.25, 0.15)
		tuft.rotation.z = randf_range(-0.2, 0.2)
		parent.add_child(tuft)

## Burun/parlaklık: küçük parlak nokta ile ıslak burun hissi.
static func _wet_highlight(parent: Node3D, node_name: String, pos: Vector3, radius: float = 0.008) -> void:
	var shine := _sphere(node_name, radius, pos, MD.glint_material(), Vector3(1.0, 0.8, 0.6))
	parent.add_child(shine)

## Kabuk/sert yüzey plakaları: yengeç gibi hayvanlara doku.
static func _shell_plates(parent: Node3D, prefix: String, count: int, center: Vector3, radius: float, mat: Material, y_scale: float = 0.25) -> void:
	for i in count:
		var angle := TAU * float(i) / float(count)
		var plate := _sphere("%sPlate%d" % [prefix, i], radius, center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius), mat, Vector3(1.0, y_scale, 1.0))
		parent.add_child(plate)


# --- Model kayýtlarý (kategorik dosyalara daðýlýþtý) -----------------------
## Aþaðýdaki derleme fonksiyonlarýnýn gerçek gövdeleri models_animals.gd ve
## models_rocks.gd'da; bu sýnýf yalnızca API'nin eski çaðrıcıları için
## yükleþtirme (delege) sarmalleyicisi sunar.

static func build_rabbit(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_rabbit(rng)
static func build_bird(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_bird(rng)
static func build_crab(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_crab(rng)
static func build_squirrel(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_squirrel(rng)
static func build_snake(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_snake(rng)
static func build_cat(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_cat(rng)
static func build_dog(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_dog(rng)
static func build_seagull(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_seagull(rng)
static func build_hedgehog(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_hedgehog(rng)
static func build_sheep(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_sheep(rng)
static func build_turtle(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_turtle(rng)
static func build_wolf(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_wolf(rng)
static func build_wild_dog(rng: RandomNumberGenerator) -> Node3D:
	return load("res://scripts/models_animals.gd").build_wild_dog(rng)
static func build_stone(rng: RandomNumberGenerator, radius: float = 0.09) -> Node3D:
	return load("res://scripts/models_rocks.gd").build_stone(rng, radius)
static func build_rock(rng: RandomNumberGenerator, radius: float) -> Node3D:
	return load("res://scripts/models_rocks.gd").build_rock(rng, radius)
static func _rock_mesh(rng: RandomNumberGenerator, radius: float, radial_segments: int = 11, rings: int = 7, noise_strength: float = 0.30) -> ArrayMesh:
	return load("res://scripts/models_rocks.gd")._rock_mesh(rng, radius, radial_segments, rings, noise_strength)
