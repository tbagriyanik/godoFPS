extends StaticBody3D
## Evdeki sandık: oyuncu eşyalarını depolayıp geri alır.

var stored: Dictionary = {}
var is_open: bool = false
var lid: MeshInstance3D = null
var lid_tween: Tween = null

func _ready() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.15)
	wood.roughness = 0.85
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.35, 0.35, 0.42)
	metal.metallic = 0.6
	metal.roughness = 0.4

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.5, 0.55)
	body.mesh = bm
	body.material_override = wood
	body.position.y = 0.25
	add_child(body)

	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.96, 0.14, 0.62)
	lid.mesh = lm
	lid.material_override = wood
	lid.position.y = 0.56
	add_child(lid)

	for zoff in [-0.18, 0.18]:
		var band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(0.92, 0.52, 0.05)
		band.mesh = band_mesh
		band.material_override = metal
		band.position = Vector3(0.0, 0.26, zoff)
		add_child(band)

	var clasp := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.08, 0.12, 0.04)
	clasp.mesh = cm
	clasp.material_override = metal
	clasp.position = Vector3(0.0, 0.5, 0.32)
	add_child(clasp)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.96, 0.68, 0.62)
	col.shape = shape
	col.position.y = 0.34
	add_child(col)

func count_of(var_name: String) -> int:
	return int(stored.get(var_name, 0))

func interact_with_player(player: Node) -> void:
	if player == null or bool(player.get("in_drone")):
		return
	var ui := get_node_or_null("../StorageUI")
	if ui and ui.has_method("toggle"):
		ui.toggle(self, player)

func deposit(var_name: String, player: Node) -> void:
	if player == null:
		return
	var cur := int(player.get(var_name))
	if cur <= 0:
		return
	player.set(var_name, cur - 1)
	stored[var_name] = count_of(var_name) + 1
	if player.has_method("refresh_hud"):
		player.refresh_hud()

func withdraw(var_name: String, player: Node) -> void:
	if player == null or count_of(var_name) <= 0:
		return
	if player._bag_load() >= player.bag_capacity:
		return
	stored[var_name] = count_of(var_name) - 1
	if int(stored[var_name]) <= 0:
		stored.erase(var_name)
	player.set(var_name, int(player.get(var_name)) + 1)
	if player.has_method("refresh_hud"):
		player.refresh_hud()
