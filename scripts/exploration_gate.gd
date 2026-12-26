extends StaticBody3D

var opened := false

func _ready() -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.5, 2.0, 0.35)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.18, 0.23)
	mat.roughness = 0.9
	box.material = mat
	mesh.mesh = box
	mesh.position.y = 1.0
	add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position.y = 1.0
	add_child(col)

func interact_hint() -> String:
	if opened:
		return ""
	return "Kilitli keşif kapısı" if LanguageManager.lang == "tr" else "Locked exploration gate"

func interact_with_player(player: Node) -> void:
	if opened or player == null:
		return
	var world := get_parent()
	if world == null or int(world.get("exploration_keys") or 0) <= 0:
		if player.has_method("_show_toast"):
			player._show_toast(LanguageManager.t("gate.needs_key"))
		return
	world.set("exploration_keys", int(world.get("exploration_keys") or 0) - 1)
	var claims = world.get("discovery_claims")
	if not claims is Dictionary:
		claims = {}
	claims["locked_ruin_gate"] = true
	world.set("discovery_claims", claims)
	opened = true
	visible = false
	var col := get_node_or_null("CollisionShape3D")
	if col:
		col.set_deferred("disabled", true)
	if player.has_method("_show_toast"):
		player._show_toast(LanguageManager.t("gate.secret_opened"))
