extends StaticBody3D
## Pencere (cam) duvarı: ortasında açılır/kapanır yarı saydam cam bulunan duvar.

var _is_open: bool = false
var _pane_pivot: Node3D = null

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("build_window")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.22)
	wood.roughness = 0.9

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.68, 0.88, 0.98, 0.42)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.15

	# Alt duvar, üst lento, sol/sağ direk (ortada pencere açıklığı)
	var frame_parts := [
		[Vector3(3.0, 1.0, 0.5), Vector3(0.0, 0.5, 0.0)],
		[Vector3(3.0, 0.8, 0.5), Vector3(0.0, 2.6, 0.0)],
		[Vector3(0.7, 1.2, 0.5), Vector3(-1.15, 1.6, 0.0)],
		[Vector3(0.7, 1.2, 0.5), Vector3(1.15, 1.6, 0.0)],
	]
	for p in frame_parts:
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

	# Menteşeli açılır/kapanır cam kanat
	_pane_pivot = Node3D.new()
	_pane_pivot.position = Vector3(-0.8, 1.6, 0.0)
	add_child(_pane_pivot)

	var pane := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.6, 1.2, 0.1)
	pane.mesh = pm
	pane.material_override = glass
	pane.position = Vector3(0.8, 0.0, 0.0)
	_pane_pivot.add_child(pane)

func toggle() -> void:
	_is_open = not _is_open
	if _pane_pivot:
		_pane_pivot.rotation.y = deg_to_rad(85.0) if _is_open else 0.0

func interact_hint() -> String:
	return "Pencereyi kapat" if _is_open else "Pencereyi aç"

func interact_with_player(_player: Node) -> void:
	toggle()
