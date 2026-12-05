extends StaticBody3D
## Şirin Dayı: mağara girişindeki NPC. Ok/taş yiyince "!" gösterir ve
## bir süre etkileşime kapanır; sonra normale döner.

var _alert_timer := 0.0
var _alert_label: Label3D = null

const NPC_ALERT_TIME := 20.0

func _ready() -> void:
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
