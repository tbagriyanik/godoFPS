extends StaticBody3D
## Duvar yapısı: üs çevresini çevreler, temel koruma sağlar.

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("build_wall")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.22)
	wood.roughness = 0.9

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 3.0, 0.5)
	col.shape = shape
	col.position.y = 1.5
	add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.0, 3.0, 0.5)
	mi.mesh = bm
	mi.material_override = wood
	mi.position.y = 1.5
	add_child(mi)

	# Üst kenar saplantısı (duvarın bitişi daha net görünsün)
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(3.1, 0.2, 0.6)
	cap.mesh = cm
	cap.material_override = wood
	cap.position.y = 1.6
	add_child(cap)

func interact_hint() -> String:
	return "Duvarı düzenle"

func interact_with_player(player: Node) -> void:
	if player == null:
		return
	var world := player.get_parent()
	var building = world.get("base_building") if world else null
	if building and building.has_method("begin_edit_structure"):
		building.begin_edit_structure(self)
