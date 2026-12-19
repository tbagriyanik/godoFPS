extends Node3D

var claimed := false

func _ready() -> void:
	add_to_group("discovery_sites")
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.35
	shape.bottom_radius = 0.55
	shape.height = 1.2
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.45, 0.58)
	material.emission_enabled = true
	material.emission = Color(0.08, 0.3, 0.5)
	material.emission_energy_multiplier = 0.8
	shape.material = material
	mesh.mesh = shape
	mesh.position.y = 0.6
	add_child(mesh)
	var light := OmniLight3D.new()
	light.light_color = Color(0.3, 0.8, 1.0)
	light.light_energy = 0.8
	light.omni_range = 5.0
	add_child(light)

func interact_hint() -> String:
	if claimed:
		return ""
	if bool(get_meta("night_only", false)) and not _is_night():
		return "Yalnızca gece açılır (20:00-05:00)"
	var did := str(get_meta("discovery_id", ""))
	if did == "treasure_map":
		return "Hazine haritasını al"
	if did == "ancient_relic":
		return "Kadim emaneti topla"
	return "Keşfi araştır"

func _is_night() -> bool:
	var world := get_parent()
	if world == null:
		return false
	var hour := float(_prop(world, "time_of_day", 0.0)) * 24.0
	return hour >= 20.0 or hour < 5.0

# Object.get() takes a single argument in Godot 4, so read properties with a fallback here.
func _prop(obj: Object, key: String, default: Variant) -> Variant:
	return obj.get(key) if key in obj else default

func interact_with_player(player: Node) -> void:
	if claimed or player == null:
		return
	if bool(get_meta("night_only", false)) and not _is_night():
		if player.has_method("_show_toast"):
			player._show_toast("Bu alan yalnızca gece açılır.")
		return
	claimed = true
	var world := get_parent()
	var did := str(get_meta("discovery_id", ""))
	if world != null:
		var claims: Dictionary = _prop(world, "discovery_claims", {})
		claims[did] = true
		world.set("discovery_claims", claims)
	var amount := int(get_meta("reward", 25))
	if did == "hidden_cave":
		var world_state := get_parent()
		world_state.set("exploration_keys", int(_prop(world_state, "exploration_keys", 0)) + 1)
		if player.has_method("_show_toast"):
			player._show_toast("Eski bir anahtar buldun.")
	elif did == "treasure_map":
		if player.has_method("_show_toast"):
			player._show_toast("Hazine haritası: Drone hazinesi kuzeydeki yüksek kayalıkta (0, 18, -42)!")
	elif did == "ancient_relic":
		if player.has_method("_show_toast"):
			player._show_toast("Koleksiyon eşyası: Kadim Emanet bulundu!")
	if "money" in player:
		player.money = int(player.money) + amount
	if player.has_method("_show_toast"):
		player._show_toast("Keşif ödülü: %d altın" % amount)
	if player.has_method("_update_bag_ui"):
		player._update_bag_ui()
	queue_free()
