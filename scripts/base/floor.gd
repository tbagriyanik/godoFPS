extends StaticBody3D
## Zemin (yer) yapısı: 3x3 m ahşap-taş platform.

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("build_floor")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.34, 0.22)
	mat.roughness = 0.88

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 0.25, 3.0)
	col.shape = shape
	col.position.y = 0.125
	add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.0, 0.25, 3.0)
	mi.mesh = bm
	mi.material_override = mat
	mi.position.y = 0.125
	add_child(mi)

func interact_hint() -> String:
	return "Zemini düzenle"

func interact_with_player(player: Node) -> void:
	if player == null:
		return
	var world := player.get_parent()
	var building = world.get("base_building") if world else null
	if building and building.has_method("begin_edit_structure"):
		building.begin_edit_structure(self)
