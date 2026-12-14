extends StaticBody3D
## Şirin Dayı: mağara girişindeki NPC. Ok/taş yiyince "!" gösterir ve
## bir süre etkileşime kapanır; sonra normale döner.

var _alert_timer := 0.0
var _alert_label: Label3D = null
var _anim_time := 0.0

const NPC_ALERT_TIME := 20.0

func _ready() -> void:
	add_to_group("water_ripple_objects")
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.5
	col.shape = cs
	col.position.y = 0.75
	add_child(col)
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 56
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 12
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 1.7, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func _process(delta: float) -> void:
	_anim_time += delta
	var left_arm := get_node_or_null("ArmLeft") as Node3D
	var right_arm := get_node_or_null("ArmRight") as Node3D
	var left_foot := get_node_or_null("FootLeft") as Node3D
	var right_foot := get_node_or_null("FootRight") as Node3D
	var step := sin(_anim_time * 2.0)
	if left_arm:
		left_arm.rotation.z = deg_to_rad(8.0) * step
	if right_arm:
		right_arm.rotation.z = -deg_to_rad(8.0) * step
	if left_foot:
		left_foot.position.z = 0.15 + step * 0.025
	if right_foot:
		right_foot.position.z = 0.15 - step * 0.025
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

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

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return LanguageManager.t("hint.sirin")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	if is_npc_alerted():
		var alert_world := get_parent()
		if alert_world and alert_world.has_method("_show_notice"):
			alert_world._show_notice(LanguageManager.t("notice.npc_angry"))
		return
	var w := get_parent()
	if w == null:
		return
	DialogueFlow.start_dialogue("res://dialogues/sirin.dialogue", "start", player, [w], func() -> void:
		# Diyalog bittikten sonra eylemleri işle (ör. mağara geçidi açılması)
		pass
	)
