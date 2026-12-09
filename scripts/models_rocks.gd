@tool
extends RefCounted

## Taþ ve kaya modelleri: taþ, kaya.
## Yardımcı metodlar için models.gd üzerindeki Models sabitine baðlýdýr.

const Models := preload("res://scripts/models.gd")
const MD := preload("res://scripts/model_detail.gd")

# --- Taş ve kaya ------------------------------------------------------------

static func build_stone(rng: RandomNumberGenerator, radius: float = 0.09) -> Node3D:
	var root := Node3D.new()
	root.name = "Stone"
	var mi := MeshInstance3D.new()
	mi.name = "StoneMesh"
	# Atılan taş low-poly olsun: az segment, keskin yüzeyler.
	mi.mesh = _rock_mesh(rng, radius, 5, 3, 0.22)
	mi.material_override = Models._rock_material()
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
	mi.material_override = Models._rock_material()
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
	mesh.surface_set_material(0, Models._rock_material())
	return mesh
