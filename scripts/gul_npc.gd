extends StaticBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Gul Ana: kulubede oturan nine NPC. E ile elma gorevini yonetir.

const NpcModels := preload("res://scripts/npc_models.gd")
var _alert_timer := 0.0
var _alert_label: Label3D = null

const NPC_ALERT_TIME := 20.0

func _ready() -> void:
	add_to_group("gul_npc")
	add_to_group("water_ripple_objects")
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.5
	col.shape = cs
	col.position.y = 0.75
	add_child(col)
	_build_visual()
	_setup_npc_alert()

func _process(delta: float) -> void:
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

func _build_visual() -> void:
	# Quaternius modern kadın modeli (CC0): yaşlı nine için elbiseli kadın.
	var model := NpcModels.spawn("WomanDress.glb", 1.7, self)
	if model:
		NpcModels.play(model, "Idle")

	var label := Label3D.new()
	label.text = _tr("gul.name")
	label.position = Vector3(0, 2.0, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 30
	label.modulate = Color(1.0, 0.9, 0.85)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(label)

func _setup_npc_alert() -> void:
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 64
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 14
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 2.15, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func is_npc_alerted() -> bool:
	return _alert_timer > 0.0

func _trigger_npc_alert() -> void:
	_alert_timer = NPC_ALERT_TIME
	if _alert_label:
		_alert_label.visible = true

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> void:
	_trigger_npc_alert()

func hit_by_stone(_vel: Vector3) -> void:
	_trigger_npc_alert()

func _npc_alert_notice() -> void:
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(LanguageManager.t("notice.npc_angry"))

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return LanguageManager.t("hint.gul")

func interact_with_player(player: Node) -> void:
	if is_npc_alerted():
		_npc_alert_notice()
		return
	var w := get_parent()
	if w and w.has_method("_gul_interact"):
		w._gul_interact(player)
