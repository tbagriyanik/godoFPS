extends StaticBody3D
## Çatı yapısı: duvarların üzerine konur, üsü kaplar.

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("build_roof")
	var wood := StandardMaterial3D.new()
	# Kırmızı çatı kaplaması.
	wood.albedo_color = Color(0.68, 0.12, 0.08)
	wood.roughness = 0.88

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 0.4, 4.0)
	col.shape = shape
	col.position.y = 3.2
	add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.0, 0.4, 4.0)
	mi.mesh = bm
	mi.material_override = wood
	mi.position.y = 3.2
	add_child(mi)

	# Kepenin altı gölgelendirme
	var under := MeshInstance3D.new()
	var um := BoxMesh.new()
	um.size = Vector3(3.8, 0.1, 3.8)
	under.mesh = um
	var umat := StandardMaterial3D.new()
	umat.albedo_color = Color(0.36, 0.08, 0.05)
	under.material_override = umat
	under.position.y = 3.35
	add_child(under)

func interact_hint() -> String:
	return ""

func interact_with_player(player: Node) -> void:
	pass
