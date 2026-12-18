extends StaticBody3D
## Evdeki telefon: E ile açılır, rehberdeki kişilerle sohbet için PhoneUI'yi gösterir.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.24, 0.12)
	wood.roughness = 0.85
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.12, 0.12, 0.14)
	plastic.roughness = 0.5
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.25, 0.55, 0.9)
	screen.emission_enabled = true
	screen.emission = Color(0.2, 0.45, 0.8)
	screen.emission_energy_multiplier = 0.6

	# Küçük komodin ve üstündeki telefon.
	_add_box(Vector3(0.5, 0.05, 0.5), Vector3(0.0, 0.75, 0.0), wood)
	for x in [-0.2, 0.2]:
		for z in [-0.2, 0.2]:
			_add_box(Vector3(0.05, 0.75, 0.05), Vector3(x, 0.375, z), wood)
	_add_box(Vector3(0.22, 0.04, 0.16), Vector3(0.0, 0.8, 0.0), plastic)
	_add_box(Vector3(0.18, 0.005, 0.12), Vector3(0.0, 0.822, 0.0), screen)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.8, 0.5)
	col.shape = shape
	col.position.y = 0.4
	add_child(col)

func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

func interact_hint() -> String:
	return LanguageManager.t("hint.phone")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var phone_ui := get_parent().get_node_or_null("PhoneUI")
	if phone_ui and phone_ui.has_method("open"):
		phone_ui.open(player)
