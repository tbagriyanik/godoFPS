extends StaticBody3D
## Şirin Dayı: mağara girişindeki NPC. Ok/taş yiyince "!" gösterir ve
## bir süre etkileşime kapanır; sonra normale döner.

const NpcModels := preload("res://scripts/npc_models.gd")
const NpcLocomotion := preload("res://scripts/npc_locomotion.gd")

var _alert_timer := 0.0
var _alert_label: Label3D = null
var kaykit_model: Node3D = null
var _current_anim := ""
var _walking := false
var _base_rotation_y := 0.0
var _step_speed := 0.0

const NPC_ALERT_TIME := 20.0
const WALK_SPEED := 1.9

func _ready() -> void:
	add_to_group("cave_npc")
	add_to_group("water_ripple_objects")
	_base_rotation_y = rotation.y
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

## Ev/iş noktası arasında sabit hızla yürür; ışınlanma veya ani sıçrama yok.
## Hız ivmeyle değişir, varışa yaklaştıkça yavaşlar — ani duruş olmaz.
func step_toward(target: Vector3, delta: float) -> void:
	var to := target - position
	var dist := to.length()
	var desired := 0.0
	if dist > 0.0001:
		desired = WALK_SPEED * clampf(dist / 0.8, 0.15, 1.0)
	_step_speed = NpcLocomotion.ease_speed(_step_speed, desired, 3.0, 4.0, delta)
	if dist <= 0.0001 or _step_speed <= 0.01:
		_walking = false
		return
	var step := minf(_step_speed * delta, dist)
	position += to / dist * step
	_walking = (dist - step) > 0.02
	if _walking:
		var flat := Vector3(to.x, 0.0, to.z)
		if flat.length_squared() > 0.0001:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 6.0, 0.0, 1.0))

func _process(delta: float) -> void:
	# Evine (gece) yaklaşınca otur, gün doğunca ayağa kalk; yolda yürür.
	if kaykit_model:
		var w := get_parent()
		var near_home := w != null and "cave_npc_home_pos" in w \
			and position.distance_to(w.cave_npc_home_pos) < 0.4
		if _walking:
			_current_anim = "Walking_A"
			NpcModels.sync(kaykit_model, "Walking_A", WALK_SPEED)
		else:
			rotation.y = lerp_angle(rotation.y, _base_rotation_y, clampf(delta * 6.0, 0.0, 1.0))
			var want := "Sit_Chair_Idle" if near_home else "Idle"
			if want != _current_anim:
				_current_anim = want
				NpcModels.play(kaykit_model, want)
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
	DialogueFlow.start_dialogue("res://dialogues/sirin.dialogue", "start", player, [w, self], func() -> void:
		# Diyalog bittikten sonra eylemleri işle (ör. mağara geçidi açılması)
		pass
	)
