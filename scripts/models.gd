@tool
extends RefCounted
## Prosedürel model kütüphanesi: tavşan, kuş, yengeç, sincap, yılan, kaplumbağa, kedi, köpek, martı, kirpi, taş ve kaya.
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
		_rock_mat.shader = load("res://shaders/rock.gdshader")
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
		m.radial_segments = 20
		m.rings = 12
		m.material = mat
		return m)
	return _instance(node_name, mesh, pos, scl)

static func _capsule(node_name: String, radius: float, height: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := _cached_mesh("capsule", "%.4f|%.4f|%d" % [radius, height, _mat_key(mat)], func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = maxf(height, radius * 2.0 + 0.001)
		m.radial_segments = 16
		m.rings = 6
		m.material = mat
		return m)
	return _instance(node_name, mesh, pos, scl)

static func _cone(node_name: String, bottom_radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := _cached_mesh("cone", "%.4f|%.4f|%d" % [bottom_radius, height, _mat_key(mat)], func() -> Mesh:
		var m := CylinderMesh.new()
		m.bottom_radius = bottom_radius
		m.top_radius = 0.0
		m.height = height
		m.radial_segments = 16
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

## Kabuk/sert yüzey plakaları: kaplumbağa, yengeç gibi hayvanlara doku.
static func _shell_plates(parent: Node3D, prefix: String, count: int, center: Vector3, radius: float, mat: Material, y_scale: float = 0.25) -> void:
	for i in count:
		var angle := TAU * float(i) / float(count)
		var plate := _sphere("%sPlate%d" % [prefix, i], radius, center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius), mat, Vector3(1.0, y_scale, 1.0))
		parent.add_child(plate)

# --- Tavşan -----------------------------------------------------------------

static func build_rabbit(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Rabbit"

	var tint := rng.randf_range(-0.07, 0.07)
	var fur := _material(Color(clampf(0.74 + tint, 0.0, 1.0), clampf(0.68 + tint, 0.0, 1.0), clampf(0.60 + tint * 0.8, 0.0, 1.0)), 0.98)
	var fur_light := _material(Color(clampf(0.91 + tint, 0.0, 1.0), clampf(0.88 + tint, 0.0, 1.0), clampf(0.83 + tint, 0.0, 1.0)), 0.98)
	var fur_dark := _material(Color(clampf(0.46 + tint, 0.0, 1.0), clampf(0.40 + tint, 0.0, 1.0), clampf(0.34 + tint, 0.0, 1.0)), 0.98)
	var ear_inner := _material(Color(0.84, 0.55, 0.55), 0.95)
	var nose_mat := _material(Color(0.78, 0.47, 0.47), 0.8)

	var body := _pivot("Body", Vector3(0.0, -0.03, 0.0))
	root.add_child(body)

	# Gövde: uzun gövde, arka kalça, açık renkli göğüs
	body.add_child(_sphere("Torso", 0.14, Vector3(0.0, 0.23, 0.0), fur, Vector3(1.0, 0.92, 1.30)))
	body.add_child(_sphere("Haunch", 0.135, Vector3(0.0, 0.25, -0.15), fur, Vector3(1.05, 1.0, 0.92)))
	body.add_child(_sphere("Chest", 0.115, Vector3(0.0, 0.24, 0.13), fur_light, Vector3(0.95, 0.95, 0.85)))

	# Baş: kafa, burun, gözler, yanak, bıyık
	var head := _pivot("Head", Vector3(0.0, 0.36, 0.15))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.095, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(_sphere("CheekL", 0.048, Vector3(0.045, -0.025, 0.04), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(_sphere("CheekR", 0.048, Vector3(-0.045, -0.025, 0.04), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(_sphere("Muzzle", 0.062, Vector3(0.0, -0.03, 0.075), fur_light, Vector3(0.85, 0.75, 1.0)))
	head.add_child(_sphere("Nose", 0.015, Vector3(0.0, -0.018, 0.128), nose_mat))
	_wet_highlight(head, "NoseShine", Vector3(0.0, -0.012, 0.135), 0.006)
	head.add_child(_sphere("Mouth", 0.018, Vector3(0.0, -0.05, 0.105), _material(Color(0.55, 0.35, 0.35), 0.9), Vector3(1.2, 0.45, 0.8)))
	_eye(head, "EyeL", Vector3(0.048, 0.018, 0.065), 0.019)
	_eye(head, "EyeR", Vector3(-0.048, 0.018, 0.065), 0.019)
	# Sırt tüyleri
	_fur_tufts(body, "Back", 5, Vector3(0.0, 0.34, 0.10), Vector3(0.0, 0.34, -0.16), fur_light, 0.045, 0.010)
	# Bıyıklar
	var whisker_mat := _material(Color(0.95, 0.93, 0.9), 0.6)
	for side in [1.0, -1.0]:
		for i in 3:
			var wy := -0.03 - float(i) * 0.012
			var wz := 0.11 + float(i) * 0.004
			var whisker := _box("Whisker%d_%s" % [i, "L" if side > 0.0 else "R"], Vector3(0.09, 0.003, 0.003), Vector3(0.07 * side, wy, wz), whisker_mat)
			whisker.rotation.z = 0.12 * side * (float(i) - 1.0)
			whisker.rotation.y = -0.25 * side
			head.add_child(whisker)

	# Kulaklar: birbirinden ayrık, dışa doğru açık
	for side in [1.0, -1.0]:
		var ear := _pivot("EarL" if side > 0.0 else "EarR", Vector3(0.058 * side, 0.075, -0.012))
		ear.rotation = Vector3(-0.12, 0.0, 0.30 * side)
		head.add_child(ear)
		ear.add_child(_capsule("EarMesh", 0.026, 0.20, Vector3(0.0, 0.10, 0.0), fur))
		ear.add_child(_capsule("EarInner", 0.014, 0.145, Vector3(0.0, 0.095, 0.015), ear_inner, Vector3(1.0, 1.0, 0.4)))

	# Bacaklar: önler ince, arkalar güçlü + pati detayları
	for side in [1.0, -1.0]:
		var front := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.08 * side, 0.14, 0.10))
		body.add_child(front)
		front.add_child(_capsule("Shin", 0.024, 0.12, Vector3(0.0, -0.025, 0.0), fur))
		front.add_child(_sphere("Foot", 0.030, Vector3(0.0, -0.075, 0.018), fur_dark, Vector3(0.8, 0.6, 1.25)))
		front.add_child(_sphere("Toe1", 0.012, Vector3(0.012 * side, -0.09, 0.04), fur_light, Vector3(0.7, 0.5, 1.1)))
		front.add_child(_sphere("Toe2", 0.012, Vector3(-0.012 * side, -0.09, 0.04), fur_light, Vector3(0.7, 0.5, 1.1)))

	for side in [1.0, -1.0]:
		var back := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.08 * side, 0.16, -0.12))
		body.add_child(back)
		back.add_child(_capsule("Thigh", 0.045, 0.16, Vector3(0.0, -0.015, -0.01), fur, Vector3(1.0, 1.0, 1.30)))
		back.add_child(_sphere("Foot", 0.040, Vector3(0.0, -0.075, -0.03), fur_dark, Vector3(0.9, 0.6, 1.35)))
		back.add_child(_sphere("Toe1", 0.014, Vector3(0.014 * side, -0.092, -0.06), fur_light, Vector3(0.7, 0.5, 1.2)))
		back.add_child(_sphere("Toe2", 0.014, Vector3(-0.014 * side, -0.092, -0.06), fur_light, Vector3(0.7, 0.5, 1.2)))

	body.add_child(_sphere("Tail", 0.05, Vector3(0.0, 0.29, -0.25), fur_light))
	body.add_child(_sphere("TailFluff", 0.035, Vector3(0.0, 0.31, -0.27), _material(Color(0.98, 0.96, 0.93), 1.0)))

	root.scale = Vector3.ONE * rng.randf_range(0.92, 1.08)
	return root

# --- Kuş --------------------------------------------------------------------

static func build_bird(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Bird"

	var tint := rng.randf_range(-0.06, 0.06)
	var plumage := _material(Color(clampf(0.32 + tint, 0.0, 1.0), clampf(0.44 + tint, 0.0, 1.0), clampf(0.68 + tint, 0.0, 1.0)), 0.92)
	var plumage_light := _material(Color(clampf(0.62 + tint, 0.0, 1.0), clampf(0.71 + tint, 0.0, 1.0), clampf(0.84 + tint, 0.0, 1.0)), 0.92)
	var plumage_dark := _material(Color(clampf(0.20 + tint, 0.0, 1.0), clampf(0.29 + tint, 0.0, 1.0), clampf(0.48 + tint, 0.0, 1.0)), 0.92)
	var beak_mat := _material(Color(0.92, 0.70, 0.25), 0.55)
	var leg_mat := _material(Color(0.75, 0.55, 0.30), 0.70)

	var body := _pivot("Body", Vector3.ZERO)
	root.add_child(body)

	body.add_child(_sphere("Torso", 0.115, Vector3.ZERO, plumage, Vector3(0.88, 0.92, 1.25)))
	body.add_child(_sphere("Breast", 0.085, Vector3(0.0, -0.012, 0.075), plumage_light, Vector3(0.90, 0.85, 0.85)))
	body.add_child(_sphere("Back", 0.095, Vector3(0.0, 0.035, -0.05), plumage_dark, Vector3(0.90, 0.60, 1.05)))

	# Baş: kafa, gaga, gözler
	var head := _pivot("Head", Vector3(0.0, 0.085, 0.125))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.07, Vector3.ZERO, plumage))
	var beak := _cone("Beak", 0.026, 0.09, Vector3(0.0, -0.005, 0.082), beak_mat)
	beak.rotation.x = PI / 2.0 - 0.2
	head.add_child(beak)
	_eye(head, "EyeL", Vector3(0.040, 0.012, 0.042), 0.013)
	_eye(head, "EyeR", Vector3(-0.040, 0.012, 0.042), 0.013)

	# Kanatlar: gövdeden dışarı taşan, katmanlı tüyler
	for side in [1.0, -1.0]:
		var wing := _pivot("WingL" if side > 0.0 else "WingR", Vector3(0.055 * side, 0.02, -0.01))
		body.add_child(wing)
		wing.add_child(_box("Coverts", Vector3(0.095, 0.035, 0.19), Vector3(0.045 * side, 0.0, -0.03), plumage))
		var p1 := _box("Prim1", Vector3(0.20, 0.017, 0.050), Vector3(0.115 * side, -0.004, -0.010), plumage_dark)
		p1.rotation.y = 0.30 * side
		wing.add_child(p1)
		var p2 := _box("Prim2", Vector3(0.18, 0.015, 0.045), Vector3(0.105 * side, -0.011, -0.065), plumage_dark)
		p2.rotation.y = 0.18 * side
		wing.add_child(p2)
		var p3 := _box("Prim3", Vector3(0.15, 0.013, 0.040), Vector3(0.095 * side, -0.017, -0.115), plumage_dark)
		p3.rotation.y = 0.08 * side
		wing.add_child(p3)

	# Kuyruk
	var tail := _pivot("Tail", Vector3(0.0, 0.01, -0.15))
	tail.rotation.x = 0.3
	body.add_child(tail)
	for i in [-1.0, 0.0, 1.0]:
		var feather := _box("TailFeather%d" % int(i + 2.0), Vector3(0.030, 0.008, 0.16), Vector3(0.03 * i, 0.0, -0.065), plumage_dark)
		feather.rotation.y = 0.20 * i
		tail.add_child(feather)

	# Bacaklar ve ayaklar
	for side in [1.0, -1.0]:
		var leg := _pivot("LegL" if side > 0.0 else "LegR", Vector3(0.03 * side, -0.08, 0.0))
		body.add_child(leg)
		leg.add_child(_capsule("Shin", 0.008, 0.08, Vector3(0.0, -0.04, 0.0), leg_mat))
		for toe in [-1.0, 0.0, 1.0]:
			var toe_mesh := _box("Toe%d" % int(toe + 2.0), Vector3(0.012, 0.005, 0.04), Vector3(0.012 * toe, -0.082, 0.02), leg_mat)
			toe_mesh.rotation.y = 0.45 * toe
			leg.add_child(toe_mesh)

	root.scale = Vector3.ONE * rng.randf_range(0.92, 1.08)
	return root

# --- Yengeç -----------------------------------------------------------------

static func build_crab(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Crab"

	var shell_mat := _material(Color(clampf(0.85 + rng.randf_range(-0.1, 0.1), 0.0, 1.0), clampf(0.35 + rng.randf_range(-0.1, 0.1), 0.0, 1.0), clampf(0.25 + rng.randf_range(-0.1, 0.1), 0.0, 1.0)), 0.85)
	var claw_mat := _material(Color(clampf(0.95 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.85 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.70 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.8)
	var leg_mat := _material(Color(clampf(0.75 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.20 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.9)

	var body := _pivot("Body", Vector3(0.0, 0.05, 0.0))
	root.add_child(body)

	body.add_child(_sphere("Shell", 0.16, Vector3.ZERO, shell_mat, Vector3(1.3, 0.7, 1.1)))
	body.add_child(_sphere("ShellTop", 0.12, Vector3(0.0, 0.04, 0.0), shell_mat, Vector3(1.1, 0.5, 0.9)))

	var head := _pivot("Head", Vector3(0.0, 0.0, 0.14))
	body.add_child(head)
	for side in [1.0, -1.0]:
		var eye_stalk := _pivot("EyeStalkL" if side > 0.0 else "EyeStalkR", Vector3(0.04 * side, 0.02, 0.10))
		head.add_child(eye_stalk)
		_eye(eye_stalk, "Eye", Vector3(0.0, 0.03, 0.0), 0.018)

	for side in [1.0, -1.0]:
		var claw := _pivot("ClawL" if side > 0.0 else "ClawR", Vector3(0.13 * side, 0.02, 0.08))
		body.add_child(claw)
		claw.rotation.z = 0.4 * side
		claw.add_child(_capsule("ClawUpper", 0.02, 0.14, Vector3(0.08 * side, 0.0, -0.02), claw_mat))
		claw.add_child(_capsule("ClawLower", 0.02, 0.12, Vector3(0.07 * side, 0.0, 0.02), claw_mat))

	for leg_i in 3:
		for side in [1.0, -1.0]:
			var leg := _pivot("Leg%d_L" % leg_i if side > 0.0 else "Leg%d_R" % leg_i, Vector3(0.10 * side, 0.0, 0.02 - leg_i * 0.04))
			body.add_child(leg)
			var angle: float = 0.3 * float(side) + float(leg_i) * 0.15
			leg.rotation.z = angle
			leg.add_child(_capsule("LegSeg1", 0.012, 0.10, Vector3(0.06 * side, -0.02, -0.02), leg_mat))
			leg.add_child(_capsule("LegSeg2", 0.010, 0.08, Vector3(0.05 * side, -0.06, -0.04), leg_mat))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
	return root

# --- Sincap -----------------------------------------------------------------

static func build_squirrel(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Squirrel"

	var fur := _material(Color(clampf(0.70 + rng.randf_range(-0.08, 0.08), 0.0, 1.0), clampf(0.50 + rng.randf_range(-0.08, 0.08), 0.0, 1.0), clampf(0.35 + rng.randf_range(-0.08, 0.08), 0.0, 1.0)), 0.95)
	var fur_light := _material(Color(clampf(0.90 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.70 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.95)
	var nose_mat := _material(Color(0.70, 0.45, 0.40), 0.8)

	var body := _pivot("Body", Vector3(0.0, 0.08, 0.0))
	root.add_child(body)

	body.add_child(_sphere("Torso", 0.09, Vector3(0.0, 0.08, 0.0), fur, Vector3(0.9, 0.85, 1.1)))
	body.add_child(_sphere("Chest", 0.075, Vector3(0.0, 0.06, 0.09), fur_light, Vector3(0.85, 0.85, 0.8)))
	body.add_child(_sphere("BellyStripe", 0.06, Vector3(0.0, 0.04, 0.02), fur_light, Vector3(0.75, 0.7, 1.05)))

	var head := _pivot("Head", Vector3(0.0, 0.14, 0.10))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.065, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(_sphere("CheekL", 0.03, Vector3(0.03, -0.022, 0.035), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(_sphere("CheekR", 0.03, Vector3(-0.03, -0.022, 0.035), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(_sphere("Muzzle", 0.04, Vector3(0.0, -0.02, 0.06), fur_light, Vector3(0.8, 0.75, 1.0)))
	head.add_child(_sphere("Nose", 0.01, Vector3(0.0, -0.012, 0.085), nose_mat))
	_eye(head, "EyeL", Vector3(0.035, 0.01, 0.045), 0.014)
	_eye(head, "EyeR", Vector3(-0.035, 0.01, 0.045), 0.014)
	var whisker_mat := _material(Color(0.95, 0.93, 0.9), 0.6)
	for side in [1.0, -1.0]:
		for i in 2:
			var whisker := _box("Whisker%d_%s" % [i, "L" if side > 0.0 else "R"], Vector3(0.065, 0.0025, 0.0025), Vector3(0.05 * side, -0.02 - float(i) * 0.01, 0.075), whisker_mat)
			whisker.rotation.y = -0.28 * side
			whisker.rotation.z = 0.1 * side * (float(i) - 0.5)
			head.add_child(whisker)

	for side in [1.0, -1.0]:
		var ear := _pivot("EarL" if side > 0.0 else "EarR", Vector3(0.045 * side, 0.05, -0.01))
		ear.rotation = Vector3(-0.2, 0.0, 0.35 * side)
		head.add_child(ear)
		ear.add_child(_capsule("EarMesh", 0.018, 0.12, Vector3(0.0, 0.06, 0.0), fur))
		ear.add_child(_capsule("EarInner", 0.01, 0.085, Vector3(0.0, 0.055, 0.01), _material(Color(0.92, 0.72, 0.62), 0.9), Vector3(1.0, 1.0, 0.35)))
		ear.add_child(_sphere("EarTuft", 0.012, Vector3(0.0, 0.125, 0.0), fur, Vector3(0.8, 1.2, 0.8)))

	for side in [1.0, -1.0]:
		var leg := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.06 * side, 0.06, 0.06))
		body.add_child(leg)
		leg.add_child(_capsule("Shin", 0.016, 0.08, Vector3(0.0, -0.02, 0.0), fur))
		leg.add_child(_sphere("Foot", 0.022, Vector3(0.0, -0.06, 0.015), fur))

	for side in [1.0, -1.0]:
		var leg := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.06 * side, 0.06, -0.04))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.022, 0.10, Vector3(0.0, -0.02, -0.01), fur))
		leg.add_child(_sphere("Foot", 0.025, Vector3(0.0, -0.06, -0.02), fur))

	var tail := _pivot("Tail", Vector3(0.0, 0.10, -0.08))
	tail.rotation.x = -0.8
	body.add_child(tail)
	tail.add_child(_capsule("TailBase", 0.035, 0.25, Vector3(0.0, 0.0, -0.05), fur))
	tail.add_child(_capsule("TailMid", 0.030, 0.22, Vector3(0.0, 0.02, -0.18), fur))
	tail.add_child(_capsule("TailTip", 0.025, 0.18, Vector3(0.0, 0.03, -0.30), fur_light))
	# Kuyruk tüyleri: kabarık görünüm
	_fur_tufts(tail, "Tail", 6, Vector3(0.0, 0.02, -0.04), Vector3(0.0, 0.04, -0.30), fur_light, 0.05, 0.016)

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
	return root

# --- Yılan ------------------------------------------------------------------

static func build_snake(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Snake"

	var hue := rng.randf_range(-0.06, 0.06)
	var scale_mat := _material(Color(clampf(0.30 + hue, 0.0, 1.0), clampf(0.46 + hue, 0.0, 1.0), clampf(0.24 + hue, 0.0, 1.0)), 0.82)
	var scale_dark := _material(Color(clampf(0.18 + hue * 0.5, 0.0, 1.0), clampf(0.30 + hue * 0.5, 0.0, 1.0), clampf(0.16 + hue * 0.5, 0.0, 1.0)), 0.84)
	var pattern_mat := _material(Color(clampf(0.62 + hue * 0.2, 0.0, 1.0), clampf(0.52 + hue * 0.2, 0.0, 1.0), clampf(0.24, 0.0, 1.0)), 0.88)
	var belly_mat := _material(Color(clampf(0.86 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.58 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.95)
	var tongue_mat := _material(Color(0.92, 0.18, 0.18), 0.6)
	var lip_mat := _material(Color(clampf(0.44 + hue, 0.0, 1.0), clampf(0.58 + hue, 0.0, 1.0), clampf(0.34 + hue, 0.0, 1.0)), 0.9)

	var body := _pivot("Body", Vector3(0.0, 0.05, 0.0))
	root.add_child(body)

	# Kafa: yassi ucgenimsi bas, belirgin ust cene ve alt cene
	var head := _pivot("Head", Vector3(0.0, 0.018, 0.12))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.068, Vector3.ZERO, scale_mat, Vector3(1.05, 0.72, 1.45)))
	head.add_child(_sphere("Crown", 0.054, Vector3(0.0, 0.018, -0.01), scale_dark, Vector3(0.95, 0.55, 1.2)))
	head.add_child(_sphere("SnoutUpper", 0.046, Vector3(0.0, -0.006, 0.062), scale_mat, Vector3(0.85, 0.62, 1.15)))
	head.add_child(_sphere("SnoutTip", 0.028, Vector3(0.0, -0.01, 0.095), lip_mat, Vector3(0.9, 0.7, 1.1)))
	head.add_child(_sphere("Jaw", 0.038, Vector3(0.0, -0.03, 0.052), belly_mat, Vector3(0.8, 0.45, 1.0)))
	head.add_child(_sphere("MuzzleScaleL", 0.018, Vector3(0.022, -0.008, 0.075), scale_dark, Vector3(1.0, 0.45, 1.0)))
	head.add_child(_sphere("MuzzleScaleR", 0.018, Vector3(-0.022, -0.008, 0.075), scale_dark, Vector3(1.0, 0.45, 1.0)))
	# Goz cikintilari ve gozler (yilan bakisi)
	head.add_child(_sphere("EyeBulgeL", 0.018, Vector3(0.032, 0.018, 0.04), scale_dark, Vector3(1.0, 0.8, 1.0)))
	head.add_child(_sphere("EyeBulgeR", 0.018, Vector3(-0.032, 0.018, 0.04), scale_dark, Vector3(1.0, 0.8, 1.0)))
	_eye(head, "EyeL", Vector3(0.04, 0.018, 0.046), 0.013)
	_eye(head, "EyeR", Vector3(-0.04, 0.018, 0.046), 0.013)
	head.add_child(_sphere("NostrilL", 0.006, Vector3(0.012, 0.004, 0.108), scale_dark))
	head.add_child(_sphere("NostrilR", 0.006, Vector3(-0.012, 0.004, 0.108), scale_dark))

	# Catal dil
	var tongue := _pivot("Tongue", Vector3(0.0, -0.024, 0.105))
	head.add_child(tongue)
	tongue.add_child(_box("TongueBase", Vector3(0.006, 0.003, 0.032), Vector3.ZERO, tongue_mat))
	for side in [-1.0, 1.0]:
		var prong := _box("TongueProng", Vector3(0.003, 0.0025, 0.05), Vector3(0.007 * side, 0.0, 0.04), tongue_mat)
		prong.rotation.y = 0.38 * side
		tongue.add_child(prong)

	# Govde: 16 segment, hafif S kivrimi ile daha dogal durus
	var seg_count := 20
	for i in seg_count:
		var t := float(i) / float(seg_count - 1)
		var wave := sin(t * PI * 1.6) * 0.028
		var seg := _pivot("Seg%d" % i, Vector3(wave, 0.0, 0.07 - t * 0.22))
		# baslangic kivrimi (slither hissi)
		seg.rotation.y = sin(t * PI * 1.6) * 0.18
		body.add_child(seg)
		var seg_r := lerpf(0.062, 0.018, t * t)
		var mat := scale_mat if i % 2 == 0 else scale_dark
		seg.add_child(_sphere("SegMesh", seg_r, Vector3.ZERO, mat, Vector3(1.05, 0.78, 1.2)))
		seg.add_child(_sphere("Belly", seg_r * 0.74, Vector3(0.0, -seg_r * 0.38, 0.0), belly_mat, Vector3(0.88, 0.55, 1.12)))
		for side in [-1.0, 1.0]:
			seg.add_child(_sphere("Scale%d_%d" % [i, int((side + 1.0) / 2.0)], seg_r * 0.30, Vector3(seg_r * 0.72 * side, 0.0, 0.0), scale_dark if i % 3 == 0 else scale_mat, Vector3(0.75, 0.42, 0.9)))
		# sirt deseni (elmas benzeri yamalar)
		if i % 2 == 0 and i > 0 and i < seg_count - 2:
			seg.add_child(_sphere("Pattern", seg_r * 0.55, Vector3(0.0, seg_r * 0.45, 0.0), pattern_mat, Vector3(0.85, 0.35, 0.9)))

	# Kuyruk ucu
	var tail := _pivot("TailTip", Vector3(sin(1.6 * PI) * 0.028, 0.0, 0.07 - 0.22))
	body.add_child(tail)
	tail.rotation.y = sin(PI * 1.6) * 0.18
	var tail_cone := _cone("TailCone", 0.016, 0.085, Vector3(0.0, 0.0, -0.035), scale_dark)
	tail_cone.rotation.x = -PI / 2.0
	tail.add_child(tail_cone)

	root.scale = Vector3.ONE * rng.randf_range(0.95, 1.2)
	return root

# --- Kaplumbağa -------------------------------------------------------------

static func build_turtle(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Turtle"

	var shell_mat := _material(Color(clampf(0.28 + rng.randf_range(-0.07, 0.07), 0.0, 1.0), clampf(0.42 + rng.randf_range(-0.07, 0.07), 0.0, 1.0), clampf(0.24 + rng.randf_range(-0.07, 0.07), 0.0, 1.0)), 0.82)
	var shell_dark := _material(Color(clampf(0.16 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.26 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.16 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.84)
	var shell_light := _material(Color(clampf(0.46 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.58 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.34 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.8)
	var skin_mat := _material(Color(clampf(0.44 + rng.randf_range(-0.07, 0.07), 0.0, 1.0), clampf(0.60 + rng.randf_range(-0.07, 0.07), 0.0, 1.0), clampf(0.40 + rng.randf_range(-0.07, 0.07), 0.0, 1.0)), 0.9)
	var skin_dark := _material(Color(clampf(0.30 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.44 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.9)
	var plastron_mat := _material(Color(clampf(0.78 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.72 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.56 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.9)
	var claw_mat := _material(Color(0.85, 0.80, 0.68), 0.7)

	var body := _pivot("Body", Vector3(0.0, 0.13, 0.0))
	root.add_child(body)

	# Alt kabuk (plastron)
	body.add_child(_sphere("Plastron", 0.16, Vector3(0.0, -0.06, 0.0), plastron_mat, Vector3(1.18, 0.42, 1.0)))

	# Ust kabuk: kubbe + jant + merkez sküt + kenar skütleri
	body.add_child(_sphere("Shell", 0.2, Vector3(0.0, 0.02, 0.0), shell_mat, Vector3(1.35, 0.62, 1.12)))
	body.add_child(_sphere("ShellRim", 0.185, Vector3(0.0, -0.005, 0.0), shell_dark, Vector3(1.42, 0.34, 1.18)))
	body.add_child(_sphere("ShellTop", 0.135, Vector3(0.0, 0.082, 0.0), shell_light, Vector3(1.0, 0.48, 0.86)))
	# Merkez skütler (sırt boyunca)
	for i in 5:
		var zoff := -0.105 + float(i) * 0.0525
		body.add_child(_sphere("ScuteMid%d" % i, 0.047, Vector3(0.0, 0.128, zoff), shell_dark, Vector3(0.92, 0.38, 1.0)))
	# Yan skütler
	for side in [-1.0, 1.0]:
		for i in 4:
			var zoff := -0.095 + float(i) * 0.064
			body.add_child(_sphere("ScuteSide%d_%d" % [int((side + 1.0) / 2.0), i], 0.047, Vector3(0.105 * side, 0.112, zoff), shell_dark, Vector3(0.92, 0.38, 0.95)))
	_shell_plates(body, "ShellEdge", 10, Vector3(0.0, 0.04, 0.0), 0.21, shell_light, 0.22)

	# Boyun + kafa
	var neck := _pivot("Neck", Vector3(0.0, 0.02, 0.18))
	body.add_child(neck)
	neck.add_child(_capsule("NeckMesh", 0.036, 0.1, Vector3(0.0, 0.01, 0.05), skin_mat))
	var head := _pivot("Head", Vector3(0.0, 0.06, 0.24))
	neck.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.058, Vector3.ZERO, skin_mat, Vector3(0.95, 0.82, 1.12)))
	head.add_child(_sphere("SnoutUpper", 0.036, Vector3(0.0, 0.0, 0.055), skin_dark, Vector3(0.85, 0.6, 1.0)))
	head.add_child(_sphere("Jaw", 0.03, Vector3(0.0, -0.018, 0.048), skin_mat, Vector3(0.8, 0.45, 0.9)))
	head.add_child(_sphere("BeakTip", 0.014, Vector3(0.0, -0.004, 0.082), _material(Color(0.3, 0.28, 0.22), 0.7), Vector3(1.0, 0.7, 1.1)))
	_eye(head, "EyeL", Vector3(0.034, 0.012, 0.032), 0.012)
	_eye(head, "EyeR", Vector3(-0.034, 0.012, 0.032), 0.012)

	# Bacaklar (daha kisa, yuzgecsi ayak + pence)
	for side in [1.0, -1.0]:
		var leg := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.12 * side, -0.01, 0.09))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.028, 0.1, Vector3(0.04 * side, -0.01, 0.0), skin_mat))
		leg.add_child(_capsule("Shin", 0.022, 0.085, Vector3(0.07 * side, -0.015, 0.005), skin_dark))
		leg.add_child(_sphere("Foot", 0.032, Vector3(0.09 * side, -0.03, 0.02), skin_dark, Vector3(1.2, 0.45, 1.35)))
		for toe in [-1.0, 0.0, 1.0]:
			leg.add_child(_sphere("Claw%d" % int(toe + 2.0), 0.008, Vector3(0.1 * side + 0.018 * toe, -0.035, 0.042), claw_mat))

	for side in [1.0, -1.0]:
		var leg := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.12 * side, -0.01, -0.07))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.03, 0.1, Vector3(0.04 * side, -0.01, -0.005), skin_mat))
		leg.add_child(_capsule("Shin", 0.024, 0.09, Vector3(0.07 * side, -0.015, -0.005), skin_dark))
		leg.add_child(_sphere("Foot", 0.034, Vector3(0.09 * side, -0.03, -0.02), skin_dark, Vector3(1.2, 0.45, 1.35)))
		for toe in [-1.0, 0.0, 1.0]:
			leg.add_child(_sphere("Claw%d" % int(toe + 2.0), 0.009, Vector3(0.1 * side + 0.018 * toe, -0.035, -0.038), claw_mat))

	var tail := _pivot("Tail", Vector3(0.0, -0.01, -0.18))
	body.add_child(tail)
	tail.add_child(_capsule("TailMesh", 0.014, 0.06, Vector3(0.0, 0.0, -0.025), skin_dark))

	root.scale = Vector3.ONE * rng.randf_range(0.95, 1.2)
	return root

# --- Kedi -------------------------------------------------------------------

static func build_cat(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Cat"

	var fur := _material(Color(clampf(0.30 + rng.randf_range(-0.1, 0.1), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.1, 0.1), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.1, 0.1), 0.0, 1.0)), 0.9)
	var fur_light := _material(Color(clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.9)
	var nose_mat := _material(Color(0.78, 0.47, 0.47), 0.8)

	var body := _pivot("Body", Vector3(0.0, 0.12, 0.0))
	root.add_child(body)

	body.add_child(_sphere("Torso", 0.11, Vector3(0.0, 0.08, 0.0), fur, Vector3(1.0, 0.85, 1.15)))
	body.add_child(_sphere("Chest", 0.09, Vector3(0.0, 0.06, 0.08), fur_light, Vector3(0.85, 0.85, 0.8)))

	var head := _pivot("Head", Vector3(0.0, 0.16, 0.10))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.07, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(_sphere("Muzzle", 0.045, Vector3(0.0, -0.02, 0.065), fur_light, Vector3(0.8, 0.75, 1.0)))
	head.add_child(_sphere("Nose", 0.012, Vector3(0.0, -0.012, 0.09), nose_mat))
	_eye(head, "EyeL", Vector3(0.038, 0.012, 0.05), 0.015)
	_eye(head, "EyeR", Vector3(-0.038, 0.012, 0.05), 0.015)

	for side in [1.0, -1.0]:
		var ear := _pivot("EarL" if side > 0.0 else "EarR", Vector3(0.05 * side, 0.05, -0.01))
		ear.rotation = Vector3(-0.3, 0.0, 0.4 * side)
		head.add_child(ear)
		ear.add_child(_capsule("EarMesh", 0.02, 0.14, Vector3(0.0, 0.07, 0.0), fur))

	for side in [1.0, -1.0]:
		var leg := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.07 * side, 0.06, 0.06))
		body.add_child(leg)
		leg.add_child(_capsule("Shin", 0.018, 0.10, Vector3(0.0, -0.02, 0.0), fur))
		leg.add_child(_sphere("Foot", 0.024, Vector3(0.0, -0.06, 0.015), fur))

	for side in [1.0, -1.0]:
		var leg := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.07 * side, 0.06, -0.04))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.024, 0.12, Vector3(0.0, -0.02, -0.01), fur))
		leg.add_child(_sphere("Foot", 0.026, Vector3(0.0, -0.06, -0.02), fur))

	var tail := _pivot("Tail", Vector3(0.0, 0.10, -0.08))
	tail.rotation.x = -0.6
	body.add_child(tail)
	tail.add_child(_capsule("TailBase", 0.03, 0.20, Vector3(0.0, 0.0, -0.04), fur))
	tail.add_child(_capsule("TailMid", 0.025, 0.18, Vector3(0.0, 0.02, -0.16), fur))
	tail.add_child(_capsule("TailTip", 0.02, 0.14, Vector3(0.0, 0.03, -0.24), fur_light))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Köpek ------------------------------------------------------------------

static func build_dog(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Dog"

	var fur := _material(Color(clampf(0.90 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.88 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.82 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.9)
	var fur_light := _material(Color(0.97, 0.95, 0.90), 0.9)
	var fur_dark := _material(Color(0.10, 0.09, 0.09), 0.9)
	var nose_mat := _material(Color(0.15, 0.1, 0.08), 0.8)
	var paw_mat := _material(Color(0.32, 0.22, 0.16), 0.85)

	var body := _pivot("Body", Vector3(0.0, 0.17, 0.0))
	root.add_child(body)

	body.add_child(_sphere("Torso", 0.150, Vector3(0.0, 0.11, 0.0), fur, Vector3(1.05, 0.72, 1.45)))
	body.add_child(_sphere("Chest", 0.115, Vector3(0.0, 0.10, 0.13), fur_light, Vector3(0.85, 0.75, 0.95)))
	body.add_child(_sphere("Rump", 0.125, Vector3(0.0, 0.10, -0.16), fur, Vector3(0.9, 0.78, 1.0)))
	body.add_child(_sphere("BackPatch", 0.055, Vector3(0.0, 0.205, -0.03), fur_dark, Vector3(1.0, 0.28, 1.15)))

	var head := _pivot("Head", Vector3(0.0, 0.24, 0.20))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.10, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(_sphere("Muzzle", 0.065, Vector3(0.0, -0.025, 0.10), fur_light, Vector3(0.85, 0.8, 1.05)))
	head.add_child(_sphere("Nose", 0.02, Vector3(0.0, -0.02, 0.15), nose_mat))
	head.add_child(_sphere("BrowL", 0.028, Vector3(0.055, 0.035, 0.055), fur))
	head.add_child(_sphere("BrowR", 0.028, Vector3(-0.055, 0.035, 0.055), fur))
	_eye(head, "EyeL", Vector3(0.055, 0.012, 0.075), 0.018)
	_eye(head, "EyeR", Vector3(-0.055, 0.012, 0.075), 0.018)
	# Dil: hafif sarkan pembe parça
	head.add_child(_sphere("Tongue", 0.018, Vector3(0.0, -0.045, 0.115), _material(Color(0.85, 0.35, 0.4), 0.6), Vector3(0.7, 0.5, 1.2)))
	var collar_mat := _material(Color(0.35, 0.12, 0.08), 0.7)
	var collar := _pivot("Collar", Vector3(0.0, 0.0, 0.0))
	body.add_child(collar)
	collar.position = Vector3(0.0, 0.205, 0.12)
	collar.add_child(_capsule("CollarBand", 0.018, 0.20, Vector3.ZERO, collar_mat, Vector3(1.0, 1.0, 1.2)))

	for side in [1.0, -1.0]:
		var ear := _pivot("EarL" if side > 0.0 else "EarR", Vector3(0.075 * side, 0.05, -0.03))
		ear.rotation = Vector3(-0.25, 0.0, 0.35 * side)
		head.add_child(ear)
		ear.add_child(_capsule("EarMesh", 0.028, 0.22, Vector3(0.0, 0.10, 0.0), fur))
		ear.add_child(_sphere("EarTip", 0.018, Vector3(0.0, 0.2, 0.0), paw_mat))

	# Ön bacaklar: kalça + incik + patili ayak (3 parmak)
	for side in [1.0, -1.0]:
		var leg := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.10 * side, 0.08, 0.11))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.030, 0.12, Vector3(0.0, -0.01, 0.0), fur))
		leg.add_child(_capsule("Shin", 0.024, 0.11, Vector3(0.0, -0.07, 0.005), fur))
		var paw := _pivot("Paw", Vector3(0.0, -0.125, 0.01))
		leg.add_child(paw)
		paw.add_child(_sphere("PawPad", 0.035, Vector3.ZERO, paw_mat, Vector3(1.0, 0.6, 1.3)))
		for toe in [-1.0, 0.0, 1.0]:
			paw.add_child(_sphere("Toe%d" % int(toe + 2.0), 0.012, Vector3(0.02 * toe, -0.005, 0.03), paw_mat))

	# Arka bacaklar: daha kalın but + incik + patili ayak
	for side in [1.0, -1.0]:
		var leg := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.11 * side, 0.09, -0.10))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.036, 0.13, Vector3(0.0, -0.02, -0.015), fur))
		leg.add_child(_capsule("Shin", 0.026, 0.11, Vector3(0.0, -0.08, 0.0), fur))
		var paw := _pivot("Paw", Vector3(0.0, -0.13, -0.005))
		leg.add_child(paw)
		paw.add_child(_sphere("PawPad", 0.038, Vector3.ZERO, paw_mat, Vector3(1.0, 0.6, 1.3)))
		for toe in [-1.0, 0.0, 1.0]:
			paw.add_child(_sphere("Toe%d" % int(toe + 2.0), 0.013, Vector3(0.02 * toe, -0.005, -0.03), paw_mat))

	# Kıvrık tüylü kuyruk: iki parçalı kapsül (kısa)
	var tail := _pivot("Tail", Vector3(0.0, 0.14, -0.19))
	tail.rotation.x = -0.55
	body.add_child(tail)
	tail.add_child(_capsule("TailBase", 0.038, 0.15, Vector3(0.0, 0.01, -0.03), fur_dark))
	var tip := _pivot("TailTip", Vector3(0.0, 0.045, -0.11))
	tip.rotation.x = 0.9
	tail.add_child(tip)
	tip.add_child(_capsule("TailCurl", 0.034, 0.13, Vector3(0.0, 0.0, -0.045), fur_dark))
	tip.add_child(_sphere("TailTuft", 0.04, Vector3(0.0, 0.005, -0.095), fur_dark, Vector3(1.0, 1.0, 1.3)))

	root.scale = Vector3.ONE * rng.randf_range(1.15, 1.4)
	return root

# --- Martı ------------------------------------------------------------------

static func build_seagull(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Seagull"

	var plumage := _material(Color(clampf(0.90 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.92 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.95 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.92)
	var wing_tip := _material(Color(0.25, 0.3, 0.35), 0.92)
	var beak_mat := _material(Color(0.98, 0.75, 0.2), 0.55)
	var leg_mat := _material(Color(0.85, 0.55, 0.30), 0.70)

	var body := _pivot("Body", Vector3.ZERO)
	root.add_child(body)

	body.add_child(_sphere("Torso", 0.10, Vector3.ZERO, plumage, Vector3(0.85, 0.9, 1.2)))
	body.add_child(_sphere("Breast", 0.075, Vector3(0.0, -0.01, 0.07), plumage, Vector3(0.88, 0.85, 0.85)))

	var head := _pivot("Head", Vector3(0.0, 0.075, 0.11))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.06, Vector3.ZERO, plumage))
	var beak := _cone("Beak", 0.022, 0.075, Vector3(0.0, -0.004, 0.07), beak_mat)
	beak.rotation.x = PI / 2.0 - 0.2
	head.add_child(beak)
	_eye(head, "EyeL", Vector3(0.035, 0.01, 0.04), 0.011)
	_eye(head, "EyeR", Vector3(-0.035, 0.01, 0.04), 0.011)

	for side in [1.0, -1.0]:
		var wing := _pivot("WingL" if side > 0.0 else "WingR", Vector3(0.05 * side, 0.015, -0.01))
		body.add_child(wing)
		wing.add_child(_box("Coverts", Vector3(0.085, 0.03, 0.18), Vector3(0.04 * side, 0.0, -0.03), plumage))
		var p1 := _box("Prim1", Vector3(0.18, 0.015, 0.045), Vector3(0.105 * side, -0.004, -0.01), wing_tip)
		p1.rotation.y = 0.30 * side
		wing.add_child(p1)
		var p2 := _box("Prim2", Vector3(0.16, 0.013, 0.04), Vector3(0.095 * side, -0.01, -0.06), wing_tip)
		p2.rotation.y = 0.18 * side
		wing.add_child(p2)

	var tail := _pivot("Tail", Vector3(0.0, 0.01, -0.12))
	tail.rotation.x = 0.25
	body.add_child(tail)
	for i in [-1.0, 0.0, 1.0]:
		var feather := _box("TailFeather%d" % int(i + 2.0), Vector3(0.025, 0.007, 0.14), Vector3(0.025 * i, 0.0, -0.06), plumage)
		feather.rotation.y = 0.15 * i
		tail.add_child(feather)

	for side in [1.0, -1.0]:
		var leg := _pivot("LegL" if side > 0.0 else "LegR", Vector3(0.025 * side, -0.07, 0.0))
		body.add_child(leg)
		leg.add_child(_capsule("Shin", 0.007, 0.07, Vector3(0.0, -0.035, 0.0), leg_mat))
		for toe in [-1.0, 0.0, 1.0]:
			var toe_mesh := _box("Toe%d" % int(toe + 2.0), Vector3(0.01, 0.004, 0.035), Vector3(0.01 * toe, -0.072, 0.018), leg_mat)
			toe_mesh.rotation.y = 0.4 * toe
			leg.add_child(toe_mesh)

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Kirpi ------------------------------------------------------------------

static func build_hedgehog(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Hedgehog"

	var fur := _material(Color(clampf(0.52 + rng.randf_range(-0.06, 0.06), 0.0, 1.0), clampf(0.40 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.95)
	var fur_light := _material(Color(clampf(0.86 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.78 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.68 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.95)
	var spine_dark := _material(Color(0.22, 0.18, 0.16), 0.9)
	var spine_light := _material(Color(0.72, 0.64, 0.54), 0.9)
	var nose_mat := _material(Color(0.18, 0.12, 0.10), 0.7)

	var body := _pivot("Body", Vector3(0.0, 0.06, 0.0))
	root.add_child(body)

	# Gövde ve dikenli sırt
	body.add_child(_sphere("Belly", 0.11, Vector3(0.0, 0.06, 0.0), fur_light, Vector3(1.05, 0.75, 1.2)))
	body.add_child(_sphere("Back", 0.12, Vector3(0.0, 0.10, -0.02), spine_dark, Vector3(1.05, 0.85, 1.2)))

	# Dikenler (küçük koniler)
	for row in 3:
		var z := -0.08 + float(row) * 0.07
		var count := 5 - row
		for i in count:
			var t := 0.0 if count <= 1 else float(i) / float(count - 1)
			var x := lerpf(-0.10, 0.10, t)
			var y := 0.14 - absf(x) * 0.25 + float(row) * 0.01
			var spine := _cone("Spine_%d_%d" % [row, i], 0.012, 0.055, Vector3(x, y, z), spine_dark if (i + row) % 2 == 0 else spine_light)
			spine.rotation.x = -0.35 - float(row) * 0.15
			spine.rotation.z = x * 1.2
			body.add_child(spine)

	var head := _pivot("Head", Vector3(0.0, 0.09, 0.14))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.06, Vector3.ZERO, fur_light, Vector3(1.0, 0.9, 1.1)))
	head.add_child(_sphere("CheekL", 0.028, Vector3(0.03, -0.02, 0.035), _material(Color(0.92, 0.86, 0.78), 0.95), Vector3(0.9, 0.75, 0.9)))
	head.add_child(_sphere("CheekR", 0.028, Vector3(-0.03, -0.02, 0.035), _material(Color(0.92, 0.86, 0.78), 0.95), Vector3(0.9, 0.75, 0.9)))
	head.add_child(_cone("Snout", 0.032, 0.09, Vector3(0.0, -0.015, 0.07), fur))
	var snout_tip := head.get_node("Snout") as MeshInstance3D
	if snout_tip:
		snout_tip.rotation.x = PI / 2.0
	head.add_child(_sphere("Nose", 0.012, Vector3(0.0, -0.012, 0.11), nose_mat))
	_eye(head, "EyeL", Vector3(0.032, 0.012, 0.05), 0.012)
	_eye(head, "EyeR", Vector3(-0.032, 0.012, 0.05), 0.012)
	var whisker_mat := _material(Color(0.95, 0.93, 0.9), 0.6)
	for side in [1.0, -1.0]:
		for i in 2:
			var whisker := _box("Whisker%d_%s" % [i, "L" if side > 0.0 else "R"], Vector3(0.05, 0.002, 0.002), Vector3(0.045 * side, -0.02 - float(i) * 0.008, 0.085), whisker_mat)
			whisker.rotation.y = -0.25 * side
			head.add_child(whisker)

	for side in [1.0, -1.0]:
		var ear := _sphere("EarL" if side > 0.0 else "EarR", 0.018, Vector3(0.04 * side, 0.035, -0.01), fur, Vector3(0.7, 1.0, 0.5))
		head.add_child(ear)

	for side in [1.0, -1.0]:
		var leg := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.07 * side, 0.03, 0.06))
		body.add_child(leg)
		leg.add_child(_capsule("Shin", 0.016, 0.07, Vector3(0.0, -0.015, 0.0), fur))
		leg.add_child(_sphere("Foot", 0.02, Vector3(0.0, -0.05, 0.012), fur))
		leg.add_child(_sphere("Paw", 0.012, Vector3(0.0, -0.058, 0.028), _material(Color(0.75, 0.62, 0.55), 0.9), Vector3(1.1, 0.5, 1.1)))

	for side in [1.0, -1.0]:
		var leg := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.07 * side, 0.03, -0.05))
		body.add_child(leg)
		leg.add_child(_capsule("Thigh", 0.018, 0.08, Vector3(0.0, -0.015, -0.005), fur))
		leg.add_child(_sphere("Foot", 0.022, Vector3(0.0, -0.05, -0.01), fur))
		leg.add_child(_sphere("Paw", 0.013, Vector3(0.0, -0.058, -0.025), _material(Color(0.75, 0.62, 0.55), 0.9), Vector3(1.1, 0.5, 1.1)))

	body.add_child(_sphere("Tail", 0.018, Vector3(0.0, 0.05, -0.16), fur, Vector3(0.8, 0.7, 1.0)))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Koyun ------------------------------------------------------------------
static func build_sheep(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Sheep"

	var wool := _material(Color(0.93, 0.92, 0.88), 1.0)
	var wool_shade := _material(Color(0.82, 0.81, 0.78), 1.0)
	var skin := _material(Color(0.28, 0.26, 0.24), 0.9)

	var body := _pivot("Body", Vector3(0.0, 0.18, 0.0))
	root.add_child(body)

	# Yünlü gövde
	body.add_child(_sphere("WoolBody", 0.20, Vector3(0.0, 0.12, 0.0), wool, Vector3(1.15, 0.95, 1.45)))
	body.add_child(_sphere("WoolTop", 0.16, Vector3(0.0, 0.22, -0.02), wool, Vector3(1.1, 0.8, 1.25)))
	body.add_child(_sphere("WoolRear", 0.15, Vector3(0.0, 0.12, -0.18), wool_shade, Vector3(1.0, 0.9, 0.9)))
	body.add_child(_sphere("WoolFront", 0.14, Vector3(0.0, 0.10, 0.18), wool_shade, Vector3(1.0, 0.85, 0.9)))

	var head := _pivot("Head", Vector3(0.0, 0.22, 0.28))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.085, Vector3.ZERO, skin, Vector3(0.9, 0.95, 1.15)))
	head.add_child(_sphere("Snout", 0.055, Vector3(0.0, -0.025, 0.07), skin, Vector3(0.85, 0.7, 1.1)))
	head.add_child(_sphere("Nose", 0.02, Vector3(0.0, -0.035, 0.12), _material(Color(0.18, 0.16, 0.15), 0.7)))
	_eye(head, "EyeL", Vector3(0.055, 0.015, 0.045), 0.012)
	_eye(head, "EyeR", Vector3(-0.055, 0.015, 0.045), 0.012)
	for side in [1.0, -1.0]:
		var ear := _pivot("EarL" if side > 0.0 else "EarR", Vector3(0.075 * side, 0.01, -0.01))
		ear.rotation = Vector3(0.2, 0.0, 0.9 * side)
		head.add_child(ear)
		ear.add_child(_capsule("EarMesh", 0.018, 0.09, Vector3(0.03 * side, -0.01, 0.0), skin))

	for side in [1.0, -1.0]:
		for front in [1.0, -1.0]:
			var name := "LegF" if front > 0.0 else "LegB"
			name += "L" if side > 0.0 else "R"
			var leg := _pivot(name, Vector3(0.11 * side, 0.02, 0.14 * front))
			body.add_child(leg)
			leg.add_child(_capsule("Shin", 0.028, 0.18, Vector3(0.0, -0.09, 0.0), skin))
			leg.add_child(_sphere("Hoof", 0.03, Vector3(0.0, -0.18, 0.01), _material(Color(0.16, 0.14, 0.13), 0.8), Vector3(1.0, 0.6, 1.1)))

	var tail := _pivot("Tail", Vector3(0.0, 0.18, -0.28))
	body.add_child(tail)
	tail.add_child(_sphere("TailMesh", 0.04, Vector3(0.0, -0.01, -0.02), wool))

	root.scale = Vector3.ONE * rng.randf_range(0.95, 1.1)
	return root

# --- Taş ve kaya ------------------------------------------------------------

static func build_stone(rng: RandomNumberGenerator, radius: float = 0.09) -> Node3D:
	var root := Node3D.new()
	root.name = "Stone"
	var mi := MeshInstance3D.new()
	mi.name = "StoneMesh"
	# Atılan taş low-poly olsun: az segment, keskin yüzeyler.
	mi.mesh = _rock_mesh(rng, radius, 5, 3, 0.22)
	mi.material_override = _rock_material()
	mi.rotation = Vector3(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU))
	root.add_child(mi)
	return root

static func build_rock(rng: RandomNumberGenerator, radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Rock"
	var mi := MeshInstance3D.new()
	mi.name = "RockMesh"
	# Çevre kayaları biraz daha detaylı.
	mi.mesh = _rock_mesh(rng, radius, 13, 8, 0.34)
	mi.material_override = _rock_material()
	mi.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0, TAU), rng.randf_range(-0.25, 0.25))
	root.add_child(mi)
	return root

## Küreyi düzensiz bir kaya kabuğuna dönüştürür: köşe başına düz (faceted) normal,
## köşe renginden gelen benekli gri-kahverengi taş dokusu.
static func _rock_mesh(rng: RandomNumberGenerator, radius: float, radial_segments: int = 11, rings: int = 7, noise_strength: float = 0.30) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = radial_segments
	sphere.rings = rings
	var arrays := sphere.surface_get_arrays(0)
	var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 1.7
	noise.fractal_octaves = 2

	## Köşe renkleri albedo'yu çarpan olarak modüle eder (beyaza kaçmamak için).
	var base := Color(1.00, 0.98, 0.95)
	var warm := Color(1.15, 1.00, 0.82)
	var cold := Color(0.88, 0.94, 1.06)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(src_indices.size())
	normals.resize(src_indices.size())
	colors.resize(src_indices.size())

	var slot := 0
	for t in range(0, src_indices.size(), 3):
		var moved := PackedVector3Array()
		var corner_colors := PackedColorArray()
		for k in 3:
			var v: Vector3 = src_verts[src_indices[t + k]]
			var d := 1.0 + noise.get_noise_3d(v.x * 1.5, v.y * 1.5, v.z * 1.5) * noise_strength
			var nv := v * d
			if nv.y < -0.45:
				nv.y = lerpf(nv.y, -0.45, 0.55)
			moved.append(nv * radius)
			var shade := noise.get_noise_3d(nv.x * 8.0, nv.y * 8.0, nv.z * 8.0) * 0.5 + 0.5
			var col := base.lerp(warm if shade > 0.62 else cold, absf(shade - 0.5) * 0.9)
			var height_factor := clampf(nv.y * 0.5 + 0.5, 0.0, 1.0)
			col = col.lerp(Color(0.86, 0.86, 0.90), (1.0 - height_factor) * 0.28)
			corner_colors.append(col)

		var a := moved[0]
		var b := moved[1]
		var c := moved[2]
		var fn := (b - a).cross(c - a)
		if fn.length_squared() > 0.000001:
			fn = fn.normalized()
			if fn.dot((a + b + c) / 3.0) < 0.0:
				fn = -fn
		else:
			fn = Vector3.UP

		for k in 3:
			verts[slot] = moved[k]
			normals[slot] = fn
			colors[slot] = corner_colors[k]
			slot += 1

	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, _rock_material())
	return mesh
