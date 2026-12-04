extends RigidBody3D
## Basketbol topu: turuncu, dikişli, zıplayan fizik topu.
## Potaya giriş Area3D (world_gen._build_basketball) skoru yönetir.

var spawn_pos := Vector3.ZERO
var _lost_timer: float = 0.0

func _ready() -> void:
	add_to_group("basketball")
	mass = 0.6
	linear_damp = 0.08
	angular_damp = 0.4
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.78
	pm.friction = 0.55
	physics_material_override = pm

	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 24
	mesh.rings = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_texture()
	mat.roughness = 0.55
	mesh.material = mat
	mi.mesh = mesh
	add_child(mi)

	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.22
	col.shape = cs
	add_child(col)

	spawn_pos = global_position

static func _make_texture() -> ImageTexture:
	# Equirect prosedürel dikiş dokusu: turuncu zemin + siyah ekvator/meridyen çizgileri
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var orange := Color(0.95, 0.45, 0.10)
	var black := Color(0.04, 0.03, 0.03)
	for y in h:
		for x in w:
			var u := float(x) / w
			var v := float(y) / h
			var theta := u * TAU
			var phi := v * PI
			var sinp := sin(phi)
			var seam := absf(phi - PI * 0.5) < 0.045
			if not seam:
				for c in [0.0, PI * 0.5]:
					var d1 := absf(wrapf(theta - c, -PI, PI)) * sinp
					var d2 := absf(wrapf(theta - (c + PI), -PI, PI)) * sinp
					if minf(d1, d2) < 0.05:
						seam = true
						break
			img.set_pixel(x, y, black if seam else orange)
	return ImageTexture.create_from_image(img)

func _respawn() -> void:
	global_position = spawn_pos + Vector3(0.0, 0.3, 0.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	_lost_timer += delta
	if _lost_timer >= 1.0:
		_lost_timer = 0.0
		# Haritadan çıktıysa veya suya/derinliğe düştüyse başa döndür
		if global_position.y < -3.0 or global_position.distance_to(spawn_pos) > 60.0:
			_respawn()
