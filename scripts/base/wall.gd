extends StaticBody3D
## Duvar yapısı: üs çevresini çevreler, temel koruma sağlar.

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("build_wall")
	var wood := StandardMaterial3D.new()
	# Krem rengi tuğla duvar.
	wood.albedo_color = Color(0.86, 0.76, 0.59)
	wood.roughness = 0.92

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
