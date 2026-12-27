extends StaticBody3D
## Kapı çerçevesi: ortadan geçiş sağlayan açılır/kapanır ahşap kapı.

var _is_open: bool = false
var _door_pivot: Node3D = null

func _ready() -> void:
	add_to_group("npc_doors")
	add_to_group("base_structure")
	add_to_group("build_door")
	var wood := StandardMaterial3D.new()
	# Mavi kapı çerçevesi.
	wood.albedo_color = Color(0.08, 0.30, 0.70)
	wood.roughness = 0.82

	# Sol direk, sağ direk ve üst lento (ortada 1.4 m genişliğinde, 2.2 m yüksekliğinde geçiş)
	var parts := [
		[Vector3(0.8, 3.0, 0.5), Vector3(-1.1, 1.5, 0.0)],
		[Vector3(0.8, 3.0, 0.5), Vector3(1.1, 1.5, 0.0)],
		[Vector3(1.4, 0.8, 0.5), Vector3(0.0, 2.6, 0.0)],
	]
	for p in parts:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = p[0]
		col.shape = shape
		col.position = p[1]
		add_child(col)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		mi.material_override = wood
		mi.position = p[1]
		add_child(mi)

	# Menteşeli açılır/kapanır kapı kanadı
	_door_pivot = Node3D.new()
	_door_pivot.position = Vector3(-0.7, 1.1, 0.0)
	add_child(_door_pivot)

	var leaf_body := StaticBody3D.new()
	_door_pivot.add_child(leaf_body)

	var leaf_col := CollisionShape3D.new()
	var leaf_shape := BoxShape3D.new()
	leaf_shape.size = Vector3(1.36, 2.16, 0.12)
	leaf_col.shape = leaf_shape
	leaf_col.position = Vector3(0.68, 0.0, 0.0)
	leaf_body.add_child(leaf_col)

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.05, 0.20, 0.52)
	leaf_mat.roughness = 0.85
	var leaf_mi := MeshInstance3D.new()
	var leaf_bm := BoxMesh.new()
	leaf_bm.size = Vector3(1.36, 2.16, 0.12)
	leaf_mi.mesh = leaf_bm
	leaf_mi.material_override = leaf_mat
	leaf_mi.position = Vector3(0.68, 0.0, 0.0)
	leaf_body.add_child(leaf_mi)

func toggle() -> void:
	_is_open = not _is_open
	if _door_pivot:
		_door_pivot.rotation.y = deg_to_rad(90.0) if _is_open else 0.0

func interact_hint() -> String:
	return "Kapıyı kapat" if _is_open else "Kapıyı aç"

func interact_with_player(_player: Node) -> void:
	toggle()
