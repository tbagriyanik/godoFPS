extends StaticBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Şelale dibindeki minik hazine sandığı: tek seferlik altın hediyesi verir.

var opened := false
var gold_amount := 100
var _lid: MeshInstance3D = null
var _bob_phase := 0.0
## Köken tabanındadır; suya hafifçe batık durması için lift ~0.
const FLOAT_LIFT := -0.04

func _ready() -> void:
	add_to_group("water_ripple_objects")
	add_to_group("water_floaters")
	_bob_phase = randf() * TAU
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.5, 0.4, 0.36)
	col.shape = sh
	col.position = Vector3(0.0, 0.2, 0.0)
	add_child(col)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.38, 0.22, 0.1)
	wood_mat.roughness = 0.85

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.78, 0.18)
	gold_mat.metallic = 0.85
	gold_mat.roughness = 0.25
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.95, 0.75, 0.15)
	gold_mat.emission_energy_multiplier = 0.45

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.48, 0.24, 0.34)
	bm.material = wood_mat
	base.mesh = bm
	base.position = Vector3(0.0, 0.12, 0.0)
	add_child(base)

	_lid = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.5, 0.1, 0.36)
	lm.material = gold_mat
	_lid.mesh = lm
	_lid.position = Vector3(0.0, 0.29, 0.0)
	add_child(_lid)

func _physics_process(delta: float) -> void:
	WaterFloater.update(self, delta, _bob_phase, FLOAT_LIFT)

func interact_hint() -> String:
	var tr := LanguageManager.lang == "tr"
	if opened:
		return "Boş Hazine Sandığı" if tr else "Empty Treasure Chest"
	return "[E] 🪙 Hazine Sandığını Aç" if tr else "[E] 🪙 Open Treasure Chest"

func interact_with_player(player: Node) -> void:
	if opened or player == null:
		return
	opened = true
	if _lid:
		_lid.rotation_degrees.x = -55.0
		_lid.position = Vector3(0.0, 0.34, -0.1)
	if "money" in player:
		player.money = int(player.money) + gold_amount
	if player.has_method("_show_toast"):
		player._show_toast(_tr("waterfall.treasure") % gold_amount)
	if player.has_method("_update_bag_ui"):
		player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())
