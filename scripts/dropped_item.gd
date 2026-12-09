extends RigidBody3D
## Çantadan düşürülen eşya yığını: yerde durur, E ile geri alınır.
## amount > 1 ise tek nesne tüm yığını taşır.

var item_var := ""
var amount := 1
var display_name := ""
var item_icon := "📦"
var item_color := Color(0.8, 0.8, 0.8)

var _label: Label3D = null

func setup(p_var: String, p_amount: int, p_name: String, p_icon: String, p_color: Color) -> void:
	item_var = p_var
	amount = p_amount
	display_name = p_name
	item_icon = p_icon
	item_color = p_color

func _ready() -> void:
	add_to_group("dropped_item")
	mass = 0.4
	linear_damp = 2.0
	angular_damp = 4.0
	_build_visual()

	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.32
	col.shape = cs
	col.position.y = 0.2
	add_child(col)

func _build_visual() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = item_color
	mat.roughness = 0.7

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.34
	sm.material = mat
	mi.mesh = sm
	mi.position.y = 0.24
	mi.scale = Vector3(1.0, 0.75, 1.0)
	add_child(mi)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.006
	_label.font_size = 64
	_label.outline_size = 10
	_label.position.y = 0.62
	add_child(_label)
	_refresh_label()

func _refresh_label() -> void:
	if _label == null:
		return
	_label.text = item_icon if amount <= 1 else "%s ×%d" % [item_icon, amount]

func interact_hint() -> String:
	if display_name == "":
		return ""
	return LanguageManager.t("hint.drop_item") % [display_name, amount]

func interact_with_player(player: Node) -> void:
	if player == null or item_var == "" or not player.has_method("add_item"):
		return
	var got: int = player.add_item(item_var, amount)
	if got <= 0:
		return
	amount -= got
	if amount <= 0:
		queue_free()
	else:
		_refresh_label()
	if player.has_method("_show_toast"):
		player._show_toast(player._tr("loot.got") % [got, display_name])
