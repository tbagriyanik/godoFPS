extends RigidBody3D
## Çantadan düşürülen eşya yığını: yerde durur, E ile geri alınır.
## amount > 1 ise tek nesne tüm yığını taşır.
## Su içinde yüzen ve yavaşça kayan davranış.

var item_var := ""
var amount := 1
var display_name := ""
var item_icon := "res://assets/ui_icons/chest.svg"
var item_color := Color(0.8, 0.8, 0.8)

var _label: Label3D = null
var _icon_sprite: Sprite3D = null
var _is_in_water := false
var _bob_phase := 0.0
# Bırakıldıktan sonra kısa süre geri alınamaz (oyuncu yanındayken otomatik toplanmasın).
var pickup_lock := 0.0
const WATER_LEVEL := -0.35

func setup(p_var: String, p_amount: int, p_name: String, p_icon: String, p_color: Color) -> void:
	item_var = p_var
	amount = p_amount
	display_name = p_name
	item_icon = p_icon
	item_color = p_color

func _ready() -> void:
	add_to_group("dropped_item")
	add_to_group("water_ripple_objects")
	add_to_group("water_floaters")
	_bob_phase = randf() * TAU
	mass = 0.4
	linear_damp = 2.0
	angular_damp = 4.0
	_is_in_water = false
	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.32
	col.shape = cs
	col.position.y = 0.2
	add_child(col)
	_build_visual()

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

	_icon_sprite = Sprite3D.new()
	_icon_sprite.texture = load(item_icon) as Texture2D
	if _icon_sprite.texture == null:
		push_error("DroppedItem: SVG ikon yüklenemedi: " + item_icon)
	_icon_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon_sprite.pixel_size = 0.006
	_icon_sprite.position.y = 0.58
	add_child(_icon_sprite)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.006
	_label.font_size = 32
	_label.outline_size = 6
	_label.position.y = 0.36
	add_child(_label)
	_refresh_label()

func _physics_process(delta: float) -> void:
	if pickup_lock > 0.0:
		pickup_lock = maxf(0.0, pickup_lock - delta)
	var world := get_parent()
	var near_water: bool = world != null and world.has_method("_is_in_water") \
		and world._is_in_water(global_position.x, global_position.z) \
		and global_position.y < WATER_LEVEL + 0.55
	if near_water and not _is_in_water:
		_is_in_water = true
	elif not near_water and _is_in_water:
		_is_in_water = false

	if _is_in_water:
		gravity_scale = 0.0
		sleeping = false
		# Köken nesnenin tabanı: görselin altı ~0.09 yukarıda. Yüzeyde
		# durması için köken su düzleminin biraz altına hedeflenir.
		WaterFloater.update_rigid_vertical(self, delta, _bob_phase, -0.10, 0.03, 2.4)
		linear_velocity.x = move_toward(linear_velocity.x, 0.0, 1.4 * delta)
		linear_velocity.z = move_toward(linear_velocity.z, 0.0, 1.4 * delta)
		linear_damp = lerpf(linear_damp, 1.0, delta * 2.0)
		angular_damp = lerpf(angular_damp, 2.0, delta * 2.0)
	else:
		gravity_scale = 1.0
		linear_damp = lerpf(linear_damp, 2.0, delta * 2.0)
		angular_damp = lerpf(angular_damp, 4.0, delta * 2.0)

func _refresh_label() -> void:
	if _label == null:
		return
	_label.text = "×%d" % amount if amount > 1 else ""

func interact_hint() -> String:
	if display_name == "":
		return ""
	return LanguageManager.t("hint.drop_item") % [display_name, amount]

func interact_with_player(player: Node) -> void:
	if player == null or item_var == "" or not player.has_method("add_item"):
		return
	if pickup_lock > 0.0:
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
