extends StaticBody3D
## Demirci: silah ve zırh üretimi.

const CATEGORY := "blacksmith"

var _forge_timer: float = 0.0
var _forging: bool = false

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("craft_station")
	_build_visuals()

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, 1.2, 1.0)
	col.shape = shape
	col.position.y = 0.6
	add_child(col)

func _build_visuals() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.45, 0.43, 0.4)
	stone.roughness = 0.8

	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.55, 0.55, 0.6)
	iron.metallic = 0.8
	iron.roughness = 0.3

	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.45, 0.1)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.4, 0.05)
	fire.emission_energy_multiplier = 2.5
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Ön
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 1.0, 1.0)
	body.mesh = bm
	body.material_override = stone
	body.position.y = 0.5
	add_child(body)

	# Ön cam / açık
	var front := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.6, 0.5, 0.1)
	front.mesh = fm
	front.material_override = fire
	front.position = Vector3(0, 0.35, 0.51)
	add_child(front)

	# Demir birikintisi
	var ingot := MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.15, 0.3, 0.15)
	ingot.mesh = im
	ingot.material_override = iron
	ingot.position = Vector3(-0.35, 0.75, 0.45)
	add_child(ingot)

	# Ocağın üstü
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.6, 0.15, 1.2)
	top.mesh = tm
	top.material_override = iron
	top.position.y = 1.08
	add_child(top)

	# Çıtı
	var pipe := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.radius = 0.1
	pm.height = 0.5
	pipe.mesh = pm
	pipe.material_override = iron
	pipe.position = Vector3(0.45, 1.3, 0)
	add_child(pipe)

func _process(delta: float) -> void:
	if _forging:
		_forge_timer += delta
		if _forge_timer >= 5.0:
			_finish_forge()

func _finish_forge() -> void:
	_forging = false
	_forge_timer = 0.0
	var p := _find_player()
	if p and p.has_method("refresh_hud"):
		p.refresh_hud()

func _find_player() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Player") as Node

func craft_category() -> String:
	return CATEGORY

func interact_hint() -> String:
	return LanguageManager.t("build.hint.blacksmith")

func interact_with_player(player: Node) -> void:
	var world := get_tree().current_scene
	# BaseBuilding bir Node değil, WorldGen üzerinde RefCounted olarak tutulur.
	var bb := world.get("base_building") if world else null
	if bb == null and world and world.has_meta("BaseBuilding"):
		bb = world.get_meta("BaseBuilding")
	if bb and bb.has_method("open_crafting"):
		bb.open_crafting(self)
