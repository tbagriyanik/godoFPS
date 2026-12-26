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
	if not opened:
		return "Hazine Sandığını Aç" if LanguageManager.lang == "tr" else "Open Treasure Chest"
	return "Boş Hazine Sandığı" if LanguageManager.lang == "tr" else "Empty Treasure Chest"

func interact_with_player(player: Node) -> void:
	if opened or player == null:
		return
	if has_meta("drone_only") and bool(get_meta("drone_only")):
		var drone := player.get_parent().get_node_or_null("Drone") if player.get_parent() else null
		if drone == null or not bool(drone.get("visible")):
			if player.has_method("_show_toast"):
				player._show_toast(LanguageManager.t("treasure.drone_only"))
			return
	opened = true
	if _lid:
		_lid.rotation_degrees.x = -55.0
		_lid.position = Vector3(0.0, 0.58, -0.16)
	if "money" in player:
		player.money = int(player.money) + gold_amount
	if "mine_end_reward_claimed" in player:
		player.mine_end_reward_claimed = true
	var discovery_id := str(get_meta("discovery_id", ""))
	if not discovery_id.is_empty():
		var world := get_parent()
		# Not: Node.get() tek argüman alır; varsayılan değer "in" kontrolüyle verilir.
		var claims: Dictionary = world.get("discovery_claims") if (world and "discovery_claims" in world) else {}
		claims[discovery_id] = true
		if world:
			world.set("discovery_claims", claims)
	if player.has_method("_show_toast"):
		player._show_toast(_tr("mine.end_reward") % gold_amount)
	if player.has_method("_update_bag_ui"):
		player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())
	# Büyük ödül anı: uçan yazı, altın patlaması, ekran parlaması ve hit-stop.
	var burst_pos := global_position + Vector3(0.0, 1.0, 0.0)
	if player.has_method("_show_floating_text"):
		player._show_floating_text("+%d 🪙" % gold_amount, burst_pos, Color(1.0, 0.88, 0.32), 32, 60.0)
	if player.has_method("_impact_freeze"):
		player._impact_freeze(0.22, 0.07)
	if "hud" in player and player.hud:
		player.hud.flash_screen(Color(1.0, 0.85, 0.3), 0.34, 0.6)
	SFX.spawn_sparkle_particles(burst_pos, Color(1.0, 0.85, 0.25), 36)
	queue_free()
