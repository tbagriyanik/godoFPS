extends StaticBody3D
## Çalışma masası: ok, mısır okçuluğu ve temel eşya üretimi.

const CATEGORY := "workbench"

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("craft_station")
	# Masa evin zemin/duvar hizasına göre biraz yukarıda dursun.
	call_deferred("_raise_to_wall_level")
	_build_visuals()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, 0.9, 0.8)
	col.shape = shape
	col.position.y = 0.45
	add_child(col)

func _raise_to_wall_level() -> void:
	position.y += 0.12

func _build_visuals() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.22)
	wood.roughness = 0.9

	# Masa gövdesi
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.7, 0.8)
	body.mesh = bm
	body.material_override = wood
	body.position.y = 0.35
	add_child(body)

	# Masa ağı
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.6, 0.15, 1.0)
	top.mesh = tm
	top.material_override = wood
	top.position.y = 0.78
	add_child(top)

	# Bacaklar
	for lx in [-0.55, 0.55]:
		for lz in [-0.3, 0.3]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.1, 0.6, 0.1)
			leg.mesh = lm
			leg.material_override = wood
			leg.position = Vector3(lx, 0.3, lz)
			add_child(leg)

	# Üsteki ince tahta parça
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.2, 0.08, 0.6)
	slab.mesh = sm
	slab.material_override = wood
	slab.position.y = 0.85
	add_child(slab)

func craft_category() -> String:
	return CATEGORY

func interact_hint() -> String:
	return LanguageManager.t("build.hint.workbench")

func interact_with_player(player: Node) -> void:
	var world := get_tree().current_scene
	# BaseBuilding bir Node değil, WorldGen üzerinde RefCounted olarak tutulur.
	var bb := world.get("base_building") if world else null
	if bb == null and world and world.has_meta("BaseBuilding"):
		bb = world.get_meta("BaseBuilding")
	if bb and bb.has_method("open_crafting"):
		bb.open_crafting(self)
