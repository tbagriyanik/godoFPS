extends StaticBody3D

var gold_amount := 250
var opened := false
var _lid: MeshInstance3D

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _ready() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.55, 0.65)
	col.shape = shape
	col.position.y = 0.28
	add_child(col)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.28, 0.12, 0.045)
	wood.roughness = 0.85
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.72, 0.12)
	gold.metallic = 0.8
	gold.roughness = 0.2
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.45, 0.05)
	gold.emission_energy_multiplier = 1.2

	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(0.9, 0.45, 0.65)
	base_mesh.material = wood
	base.mesh = base_mesh
	base.position.y = 0.225
	add_child(base)

	_lid = MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.94, 0.16, 0.68)
	lid_mesh.material = gold
	_lid.mesh = lid_mesh
	_lid.position.y = 0.53
	add_child(_lid)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.12)
	light.light_energy = 1.8
	light.omni_range = 4.5
	light.position.y = 0.8
	add_child(light)

func interact_hint() -> String:
	return "Hazine Sandığını Aç" if not opened else "Boş Hazine Sandığı"

func interact_with_player(player: Node) -> void:
	if opened or player == null:
		return
	opened = true
	if _lid:
		_lid.rotation_degrees.x = -55.0
		_lid.position = Vector3(0.0, 0.58, -0.16)
	if "money" in player:
		player.money = int(player.money) + gold_amount
	if "mine_end_reward_claimed" in player:
		player.mine_end_reward_claimed = true
	if player.has_method("_show_toast"):
		player._show_toast(_tr("mine.end_reward") % gold_amount)
	if player.has_method("_update_bag_ui"):
		player._update_bag_ui()
	SFX.play_2d(SFX.make_pickup_sound())
	queue_free()
