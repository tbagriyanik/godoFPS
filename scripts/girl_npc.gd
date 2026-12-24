extends CharacterBody3D
## Seren: kartal görevinden sonra Gül Ana'nın külübesi içinde duran çocuk.
## E ile diyalog açılır: sağlık hediyesi (+10 can, günde 1 kez) alabilir,
## oyuncu ona meyve/et hediye edebilir.

const NpcModels := preload("res://scripts/npc_models.gd")
const NpcLocomotion := preload("res://scripts/npc_locomotion.gd")
var _world: Node = null
var _revealed := false
var _gift_day := -1
var _gift_count := 0
var _food_gift_day := -1
var _food_gift_count := 0
var greeted := false
var chat_idx := 0
var song_idx := 0
var _alert_timer := 0.0
var _alert_label: Label3D = null
var _home_position := Vector3.ZERO
var _wander_target := Vector3.ZERO
var _wander_timer := 0.0
var _wander_rng := RandomNumberGenerator.new()
var _heading := 0.0
var _move_speed := 0.0
var _model: Node3D = null
var _current_anim := ""

var _dialogue_action: String = ""

const WANDER_RADIUS := 4.5
const WANDER_SPEED := 1.25
const FOOD_GIFT_DAILY_LIMIT := 2

const NPC_ALERT_TIME := 20.0

func _ready() -> void:
	add_to_group("girl_npc")
	add_to_group("water_ripple_objects")
	_world = get_parent()
	_home_position = global_position
	_wander_target = _home_position
	_wander_rng.randomize()
	collision_layer = 0
	collision_mask = 0
	visible = false
	rotation.y = -PI / 2.0 # kapıya (-X) bakar
	_heading = rotation.y
	_build_visual()
	_setup_npc_alert()

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _world_unlocked() -> bool:
	return _world != null and "eagle_defeated" in _world and _world.eagle_defeated

func _physics_process(delta: float) -> void:
	_tick_npc_alert(delta)
	if not _revealed:
		if not _world_unlocked():
			return
		_revealed = true
		visible = true
		collision_layer = 1
		collision_mask = 0
		_home_position = global_position
		_wander_target = global_position
	_wander(delta)
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	_current_anim = "Walking_A" if planar_speed > 0.2 else "Idle"
	NpcModels.sync(_model, _current_anim, planar_speed)

func _is_night() -> bool:
	if _world == null or not ("time_of_day" in _world):
		return false
	return sin((float(_world.time_of_day) - 0.25) * TAU) < -0.02

func _choose_wander_target() -> void:
	# Duvar/ağaç/su içine denk gelen hedefleri ele; hepsi uygunsuzsa eve dön
	for _try in 6:
		var angle := _wander_rng.randf_range(0.0, TAU)
		var radius := _wander_rng.randf_range(1.2, WANDER_RADIUS)
		var p := _home_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		if _world and _world.has_method("_walk_height"):
			p.y = _world._walk_height(p.x, p.z)
		elif _world and _world.has_method("_get_height"):
			p.y = _world._get_height(p.x, p.z)
		var on_bridge: bool = _world.has_method("_is_on_bridge") and _world._is_on_bridge(p.x, p.z)
		if _world and _world.has_method("_is_in_water") and _world._is_in_water(p.x, p.z) and not on_bridge:
			continue
		# Seren yalnızca toprak zeminde (kulübe avlusu / yol izi) dolaşır
		if _world and _world.has_method("_is_dirt_ground") and not _world._is_dirt_ground(p.x, p.z):
			continue
		if _world and _world.has_method("_npc_point_blocked") and _world._npc_point_blocked(p, 0.35, get_rid()):
			continue
		_wander_target = p
		_wander_timer = _wander_rng.randf_range(2.0, 5.0)
		return
	_wander_target = _home_position
	_wander_timer = _wander_rng.randf_range(2.0, 5.0)

func _wander(delta: float) -> void:
	# Yön/hız anında değişmez: dönüşler sınırlı hızla yay çizer, hız
	# ivmeyle değişir, varışa yaklaştıkça doğal şekilde yavaşlanır.
	var dir := Vector3.ZERO
	var dist := 0.0
	if not is_npc_alerted():
		if _is_night():
			# Gece kulübeye dönsün ve kapıda beklesin.
			_wander_target = _home_position
		else:
			_wander_timer -= delta
			if _wander_timer <= 0.0 or global_position.distance_to(_wander_target) < 0.35:
				_choose_wander_target()
		var to_target := _wander_target - global_position
		to_target.y = 0.0
		dist = to_target.length()
		if dist >= 0.2:
			dir = to_target / dist
			if _world and _world.has_method("_npc_steer_dir"):
				dir = _world._npc_steer_dir(global_position, dir, get_rid(), 0.9, 0.35)
	var target_speed := 0.0
	if dir.length_squared() > 0.001:
		target_speed = WANDER_SPEED * clampf(dist / 1.2, 0.2, 1.0)
		_heading = NpcLocomotion.turn(_heading, atan2(dir.x, dir.z), 3.0, delta)
	_move_speed = NpcLocomotion.ease_speed(_move_speed, target_speed, 3.0, 4.5, delta)
	velocity = NpcLocomotion.velocity(_heading, _move_speed)
	if _world and _world.has_method("_walk_height"):
		global_position.y = _world._walk_height(global_position.x, global_position.z)
	elif _world and _world.has_method("_get_height"):
		global_position.y = _world._get_height(global_position.x, global_position.z)
	rotation.y = _heading
	move_and_slide()
	if _world and _world.has_method("_walk_height"):
		global_position.y = _world._walk_height(global_position.x, global_position.z)
	elif _world and _world.has_method("_get_height"):
		global_position.y = _world._get_height(global_position.x, global_position.z)

func _build_visual() -> void:
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.28
	cs.height = 1.45
	col.shape = cs
	col.position.y = 0.73
	add_child(col)

	# Quaternius modern kadın modeli (CC0): cocuk, FPS oyuncusu (1.8 m)
	# ile orantili ~1.4 m boyunda.
	_model = NpcModels.spawn("WomanCasual.glb", 1.4, self)
	if _model:
		NpcModels.play(_model, "Idle")
		_current_anim = "Idle"

	var label := Label3D.new()
	label.text = _tr("girl.name")
	label.position = Vector3(0, 1.55, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.modulate = Color(1.0, 0.8, 0.85)
	label.outline_size = 8
	label.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(label)

# --- Diyalog mantigi (GirlUI tarafindan cagrilir) ---

func dialog_line() -> String:
	if not greeted:
		return _tr("girl.hi")
	var keys := ["girl.chat", "girl.chat2", "girl.chat3", "girl.chat4", "girl.chat5", "girl.chat6", "girl.chat7", "girl.chat8"]
	return _tr(keys[chat_idx % keys.size()])

func next_chat_line() -> String:
	chat_idx += 1
	return dialog_line()

func mark_greeted() -> void:
	greeted = true

func can_health_gift(player: Node) -> bool:
	if player == null or float(player.get("health")) >= 100.0:
		return false
	return _gift_day != _world_day()

func _world_day() -> int:
	if _world and "day_count" in _world:
		return int(_world.day_count)
	return 0

func give_health_gift(player: Node) -> bool:
	if not can_health_gift(player):
		return false
	player.health = minf(float(player.health) + 10.0, 100.0)
	if player.get("health_bar"):
		player.health_bar.value = player.health
	_gift_day = _world_day()
	_gift_count += 1
	if player.has_method("refresh_hud"):
		player.refresh_hud()
	SFX.play_2d(SFX.make_eat_sound())
	return true

func _food_vars() -> Array:
	return [
		{"var": "fruit_count", "key": "item.fruit"},
		{"var": "apple_count", "key": "item.apple"},
		{"var": "meat_count", "key": "item.meat"},
		{"var": "cooked_meat_count", "key": "item.cooked"},
		{"var": "dried_meat_count", "key": "item.dried"},
	]

func has_food_gift(player: Node) -> bool:
	if player == null:
		return false
	for f in _food_vars():
		var v: String = f.var
		if int(player.get(v)) > 0:
			return true
	return false

func food_gift_name(player: Node) -> String:
	if player == null:
		return ""
	for f in _food_vars():
		var v: String = f.var
		if int(player.get(v)) > 0:
			return _tr(str(f.key))
	return ""

func can_food_gift(player: Node) -> bool:
	if _food_gift_day == _world_day() and _food_gift_count >= FOOD_GIFT_DAILY_LIMIT:
		return false
	return has_food_gift(player)

func give_food_gift(player: Node) -> bool:
	if player == null or not can_food_gift(player):
		return false
	for f in _food_vars():
		var v: String = f.var
		if int(player.get(v)) > 0:
			player.set(v, int(player.get(v)) - 1)
			break
	if _food_gift_day != _world_day():
		_food_gift_day = _world_day()
		_food_gift_count = 0
	_food_gift_count += 1
	_gift_count += 1
	if player.has_method("_update_bag_ui"):
		player._update_bag_ui()
	if _world and "score" in _world:
		_world.score += 10
		if _world.has_method("_update_score_label"):
			_world._update_score_label()
	SFX.play_2d(SFX.make_coin_sound())
	return true

func gift_thanks_line() -> String:
	var lines := ["girl.thanks1", "girl.thanks2", "girl.thanks3"]
	return _tr(lines[_gift_count % lines.size()])

func _setup_npc_alert() -> void:
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 56
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 12
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 1.85, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func is_npc_alerted() -> bool:
	return _alert_timer > 0.0

func _trigger_npc_alert() -> void:
	_alert_timer = NPC_ALERT_TIME
	if _alert_label:
		_alert_label.visible = true

func _tick_npc_alert(delta: float) -> void:
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> void:
	_trigger_npc_alert()

func hit_by_stone(_vel: Vector3) -> void:
	_trigger_npc_alert()

func _npc_alert_notice() -> void:
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(_tr("notice.npc_angry"))

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return _tr("hint.girl")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	if is_npc_alerted():
		_npc_alert_notice()
		return
	if not _world_unlocked():
		return
	var w := get_parent()
	if w == null:
		return
	_dialogue_action = ""
	DialogueManager.passed_cue.connect(_on_seren_passed_cue)
	DialogueFlow.start_dialogue("res://dialogues/seren.dialogue", "start", player, [w, self], func() -> void:
		DialogueManager.passed_cue.disconnect(_on_seren_passed_cue)
		if _dialogue_action == "health_gift":
			if give_health_gift(player):
				pass
		elif _dialogue_action == "food_gift":
			if give_food_gift(player):
				pass
		_dialogue_action = ""
	)

func _on_seren_passed_cue(cue: String) -> void:
	if cue == "health_gift" or cue == "food_gift":
		_dialogue_action = cue
