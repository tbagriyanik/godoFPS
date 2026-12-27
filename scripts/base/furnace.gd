extends StaticBody3D
## Fırın: et pişirme ve kaynak eritme.

const CATEGORY := "furnace"

var _cook_timer: float = 0.0
var _cooking: bool = false
var _cook_target: String = ""

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("craft_station")
	_build_visuals()

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 1.4, 0.9)
	col.shape = shape
	col.position.y = 0.7
	add_child(col)

func _build_visuals() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.45, 0.43, 0.4)
	stone.roughness = 0.8

	var fire_mat := StandardMaterial3D.new()
	fire_mat.albedo_color = Color(1.0, 0.4, 0.05)
	fire_mat.emission_enabled = true
	fire_mat.emission = Color(1.0, 0.35, 0.02)
	fire_mat.emission_energy_multiplier = 2.0
	fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Gövde
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 1.4, 0.9)
	body.mesh = bm
	body.material_override = stone
	body.position.y = 0.7
	add_child(body)

	# Ateş deliği
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.5, 0.5, 0.2)
	hole.mesh = hm
	hole.material_override = fire_mat
	hole.position = Vector3(0, 0.55, 0.46)
	add_child(hole)

	# Ateş parıltısı
	var glow := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.55, 0.55, 0.22)
	glow.mesh = gm
	glow.material_override = fire_mat
	glow.position = Vector3(0, 0.55, 0.47)
	add_child(glow)

	# Çıtı
	var pipe := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.radius = 0.12
	pm.height = 0.6
	pipe.mesh = pm
	pipe.material_override = stone
	pipe.position = Vector3(0.4, 1.35, 0)
	add_child(pipe)

func _process(delta: float) -> void:
	if _cooking:
		_cook_timer += delta
		if _cook_timer >= 4.0:
			_finish_cook()

func _finish_cook() -> void:
	_cooking = false
	_cook_timer = 0.0
	if _cook_target == "meat" and player_near():
		var p := _find_player()
		if p:
			p.cooked_meat_count = int(p.get("cooked_meat_count")) + 1
			if p.has_method("refresh_hud"):
				p.refresh_hud()
			SFX.play_2d(SFX.make_cook_sound())
			if p and p.has_method("_show_toast"):
				p._show_toast(LanguageManager.t("craft.cooked_meat_ready"))
	_cook_target = ""

func player_near() -> bool:
	var p := _find_player()
	return p != null and global_position.distance_to(p.global_position) < 5.0

func _find_player() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Player") as Node

func craft_category() -> String:
	return CATEGORY

func interact_hint() -> String:
	if _cooking:
		return LanguageManager.t("craft.cooking")
	var p := _find_player()
	if p and int(p.get("meat_count")) > 0:
		return LanguageManager.t("build.hint.furnace")
	return ""

func interact_with_player(player: Node) -> void:
	if _cooking:
		return
	if player == null:
		return
	if int(player.get("meat_count")) > 0:
		player.meat_count = int(player.meat_count) - 1
		_cooking = true
		_cook_timer = 0.0
		_cook_target = "meat"
		if player.has_method("refresh_hud"):
			player.refresh_hud()
		var world := get_tree().current_scene
		# BaseBuilding bir Node değil, WorldGen üzerinde RefCounted olarak tutulur.
		var bb := world.get("base_building") if world else null
		if bb == null and world and world.has_meta("BaseBuilding"):
			bb = world.get_meta("BaseBuilding")
		if bb and bb.has_method("open_crafting"):
			bb.open_crafting(self)
