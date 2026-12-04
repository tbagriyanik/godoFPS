@tool
extends RefCounted
## Prosedürel model kütüphanesi: tavşan, kuş, taş ve kaya.
##
## Doku yerine parçalı geometri, malzeme ve renk varyasyonu kullanır.
## Amaç: aynı oyun içi ölçekte ama anatomik olarak inandırıcı hayvan ve taşlar.

static var _material_cache: Dictionary = {}
static var _rock_mat: StandardMaterial3D = null

# --- Malzeme yardımcıları ---------------------------------------------------

static func _material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), roughness]
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	_material_cache[key] = mat
	return mat

static func _glint_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.98, 1.0)
	mat.roughness = 0.05
	mat.emission_enabled = true
	mat.emission = Color(1.0, 1.0, 1.0)
	mat.emission_energy_multiplier = 0.7
	return mat

static func _rock_material() -> StandardMaterial3D:
	if _rock_mat == null:
		_rock_mat = StandardMaterial3D.new()
		_rock_mat.albedo_color = Color(0.42, 0.40, 0.38)
		_rock_mat.vertex_color_use_as_albedo = true
		_rock_mat.roughness = 0.95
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
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mesh.material = mat
	return _instance(node_name, mesh, pos, scl)

static func _capsule(node_name: String, radius: float, height: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0 + 0.001)
	mesh.radial_segments = 12
	mesh.rings = 4
	mesh.material = mat
	return _instance(node_name, mesh, pos, scl)

static func _cone(node_name: String, bottom_radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = 0.0
	mesh.height = height
	mesh.radial_segments = 12
	mesh.material = mat
	return _instance(node_name, mesh, pos, Vector3.ONE)

static func _box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	return _instance(node_name, mesh, pos, Vector3.ONE)

# --- Tavşan -----------------------------------------------------------------

static func build_rabbit(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Rabbit"

	var tint := rng.randf_range(-0.07, 0.07)
	var fur := _material(Color(clampf(0.74 + tint, 0.0, 1.0), clampf(0.68 + tint, 0.0, 1.0), clampf(0.60 + tint * 0.8, 0.0, 1.0)), 0.98)
	var fur_light := _material(Color(clampf(0.91 + tint, 0.0, 1.0), clampf(0.88 + tint, 0.0, 1.0), clampf(0.83 + tint, 0.0, 1.0)), 0.98)
	var fur_dark := _material(Color(clampf(0.46 + tint, 0.0, 1.0), clampf(0.40 + tint, 0.0, 1.0), clampf(0.34 + tint, 0.0, 1.0)), 0.98)
	var ear_inner := _material(Color(0.84, 0.55, 0.55), 0.95)
	var eye_mat := _material(Color(0.05, 0.04, 0.04), 0.25)
	var nose_mat := _material(Color(0.78, 0.47, 0.47), 0.8)
	var glint := _glint_material()

	var body := _pivot("Body", Vector3(0.0, -0.03, 0.0))
	root.add_child(body)

	# Gövde: uzun gövde, arka kalça, açık renkli göğüs
	body.add_child(_sphere("Torso", 0.14, Vector3(0.0, 0.23, 0.0), fur, Vector3(1.0, 0.92, 1.30)))
	body.add_child(_sphere("Haunch", 0.135, Vector3(0.0, 0.25, -0.15), fur, Vector3(1.05, 1.0, 0.92)))
	body.add_child(_sphere("Chest", 0.115, Vector3(0.0, 0.24, 0.13), fur_light, Vector3(0.95, 0.95, 0.85)))

	# Baş: kafa, burun, gözler
	var head := _pivot("Head", Vector3(0.0, 0.36, 0.15))
	body.add_child(head)
	head.add_child(_sphere("HeadMesh", 0.095, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(_sphere("Muzzle", 0.062, Vector3(0.0, -0.03, 0.075), fur_light, Vector3(0.85, 0.75, 1.0)))
	head.add_child(_sphere("Nose", 0.015, Vector3(0.0, -0.018, 0.128), nose_mat))
	head.add_child(_sphere("EyeL", 0.019, Vector3(0.048, 0.018, 0.065), eye_mat))
	head.add_child(_sphere("EyeR", 0.019, Vector3(-0.048, 0.018, 0.065), eye_mat))
	head.add_child(_sphere("GlintL", 0.006, Vector3(0.056, 0.027, 0.078), glint))
	head.add_child(_sphere("GlintR", 0.006, Vector3(-0.056, 0.027, 0.078), glint))

	# Kulaklar: birbirinden ayrık, dışa doğru açık
	for side in [1.0, -1.0]:
		var ear := _pivot("EarL" if side > 0.0 else "EarR", Vector3(0.058 * side, 0.075, -0.012))
		ear.rotation = Vector3(-0.12, 0.0, 0.30 * side)
		head.add_child(ear)
		ear.add_child(_capsule("EarMesh", 0.026, 0.20, Vector3(0.0, 0.10, 0.0), fur))
		ear.add_child(_capsule("EarInner", 0.014, 0.145, Vector3(0.0, 0.095, 0.015), ear_inner, Vector3(1.0, 1.0, 0.4)))

	# Bacaklar: önler ince, arkalar güçlü
	for side in [1.0, -1.0]:
		var front := _pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.08 * side, 0.14, 0.10))
		body.add_child(front)
		front.add_child(_capsule("Shin", 0.024, 0.12, Vector3(0.0, -0.025, 0.0), fur))
		front.add_child(_sphere("Foot", 0.030, Vector3(0.0, -0.075, 0.018), fur_dark, Vector3(0.8, 0.6, 1.25)))

	for side in [1.0, -1.0]:
		var back := _pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.08 * side, 0.16, -0.12))
		body.add_child(back)
		back.add_child(_capsule("Thigh", 0.045, 0.16, Vector3(0.0, -0.015, -0.01), fur, Vector3(1.0, 1.0, 1.30)))
		back.add_child(_sphere("Foot", 0.040, Vector3(0.0, -0.075, -0.03), fur_dark, Vector3(0.9, 0.6, 1.35)))

	body.add_child(_sphere("Tail", 0.05, Vector3(0.0, 0.29, -0.25), fur_light))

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
	var eye_mat := _material(Color(0.05, 0.04, 0.04), 0.25)
	var glint := _glint_material()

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
	head.add_child(_sphere("EyeL", 0.013, Vector3(0.040, 0.012, 0.042), eye_mat))
	head.add_child(_sphere("EyeR", 0.013, Vector3(-0.040, 0.012, 0.042), eye_mat))
	head.add_child(_sphere("GlintL", 0.0045, Vector3(0.046, 0.018, 0.050), glint))
	head.add_child(_sphere("GlintR", 0.0045, Vector3(-0.046, 0.018, 0.050), glint))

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
