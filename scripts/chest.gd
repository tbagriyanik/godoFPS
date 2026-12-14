extends StaticBody3D
## Evdeki sandık: oyuncu eşyalarını depolayıp geri alır.

var stored: Dictionary = {}
var is_open: bool = false
var lid_pivot: Node3D = null
var lid_tween: Tween = null
var _bob_phase := 0.0
## Sandık kökeni tabanındadır; suya hafifçe batık durması için lift ~0.
const FLOAT_LIFT := -0.04

const LID_CLOSED_DEG := 0.0
const LID_OPEN_DEG := -105.0
const LID_ANIM_TIME := 0.28

func _ready() -> void:
	add_to_group("storage_chest")
	add_to_group("water_ripple_objects")
	add_to_group("water_floaters")
	_bob_phase = randf() * TAU
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.15)
	wood.roughness = 0.85
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.35, 0.35, 0.42)
	metal.metallic = 0.6
	metal.roughness = 0.4

	# İçi çukur sandık gövdesi: taban + 4 duvar.
	var wall_t := 0.06
	var outer := Vector3(0.9, 0.5, 0.55)
	var inner_h := outer.y - wall_t
	_add_box(Vector3(outer.x, wall_t, outer.z), Vector3(0.0, wall_t * 0.5, 0.0), wood)
	_add_box(Vector3(outer.x, inner_h, wall_t), Vector3(0.0, wall_t + inner_h * 0.5, outer.z * 0.5 - wall_t * 0.5), wood) # ön duvar
	_add_box(Vector3(outer.x, inner_h, wall_t), Vector3(0.0, wall_t + inner_h * 0.5, -outer.z * 0.5 + wall_t * 0.5), wood) # arka duvar
	_add_box(Vector3(wall_t, inner_h, outer.z - wall_t * 2.0), Vector3(-outer.x * 0.5 + wall_t * 0.5, wall_t + inner_h * 0.5, 0.0), wood) # sol
	_add_box(Vector3(wall_t, inner_h, outer.z - wall_t * 2.0), Vector3(outer.x * 0.5 - wall_t * 0.5, wall_t + inner_h * 0.5, 0.0), wood) # sağ

	# Menteşe arka kenarda: kapak duvara (arka/-z tarafa) doğru açılır.
	lid_pivot = Node3D.new()
	lid_pivot.position = Vector3(0.0, outer.y, -outer.z * 0.5 + 0.03)
	add_child(lid_pivot)

	var lid_mesh := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.96, 0.14, outer.z + 0.07)
	lid_mesh.mesh = lm
	lid_mesh.material_override = wood
	lid_mesh.position = Vector3(0.0, 0.07, (outer.z + 0.07) * 0.5 - 0.03)
	lid_pivot.add_child(lid_mesh)

	var clasp := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.08, 0.12, 0.04)
	clasp.mesh = cm
	clasp.material_override = metal
	clasp.position = Vector3(0.0, 0.0, (outer.z + 0.07) - 0.06)
	lid_pivot.add_child(clasp)

	for zoff in [-0.18, 0.18]:
		var band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(0.92, 0.52, 0.05)
		band.mesh = band_mesh
		band.material_override = metal
		band.position = Vector3(0.0, 0.26, zoff)
		add_child(band)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.96, 0.68, 0.62)
	col.shape = shape
	col.position.y = 0.34
	add_child(col)

func _physics_process(delta: float) -> void:
	WaterFloater.update(self, delta, _bob_phase, FLOAT_LIFT)

func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

func count_of(var_name: String) -> int:
	return int(stored.get(var_name, 0))

func interact_hint() -> String:
	return LanguageManager.t("hint.chest")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var ui := get_node_or_null("../StorageUI")
	if ui and ui.has_method("toggle"):
		ui.toggle(self, player)

func set_lid_open(open: bool) -> void:
	if is_open == open:
		return
	is_open = open
	if lid_pivot == null:
		return
	if lid_tween and lid_tween.is_valid():
		lid_tween.kill()
	lid_tween = create_tween()
	lid_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	lid_tween.set_trans(Tween.TRANS_QUAD)
	lid_tween.set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	var target := deg_to_rad(LID_OPEN_DEG if open else LID_CLOSED_DEG)
	lid_tween.tween_property(lid_pivot, "rotation:x", target, LID_ANIM_TIME)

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
	if player.has_method("_has_bag_room") and not player._has_bag_room(var_name, 1):
		return
	stored[var_name] = count_of(var_name) - 1
	if int(stored[var_name]) <= 0:
		stored.erase(var_name)
	player.set(var_name, int(player.get(var_name)) + 1)
	if player.has_method("refresh_hud"):
		player.refresh_hud()
