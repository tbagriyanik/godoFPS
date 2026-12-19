extends StaticBody3D
## Çatı yapısı: duvarların üzerine konur, üsü kaplar.

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("build_roof")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.18)
	wood.roughness = 0.9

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
	umat.albedo_color = Color(0.25, 0.2, 0.15)
	under.material_override = umat
	under.position.y = 3.35
	add_child(under)

func interact_hint() -> String:
	return ""

func interact_with_player(player: Node) -> void:
	pass
