extends CharacterBody3D
## Seren: kartal görevinden sonra Gül Ana'nın külübesi içinde duran çocuk.
## E ile diyalog açılır: sağlık hediyesi (+10 can, günde 1 kez) alabilir,
## oyuncu ona meyve/et hediye edebilir.

const MD := preload("res://scripts/model_detail.gd")
var _world: Node = null
var _revealed := false
var _gift_day := -1
var _gift_count := 0
var _food_gift_day := -1
var _food_gift_count := 0
var greeted := false
var chat_idx := 0
var _alert_timer := 0.0
var _alert_label: Label3D = null
var _home_position := Vector3.ZERO
var _wander_target := Vector3.ZERO
var _wander_timer := 0.0
var _wander_rng := RandomNumberGenerator.new()
var _walk_time := 0.0
var _arms: Array[Node3D] = []
var _feet: Array[Node3D] = []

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
	var walking := velocity.length_squared() > 0.05
	if walking:
		_walk_time += delta * 8.0
	var step := sin(_walk_time) if walking else 0.0
	for i in _arms.size():
		_arms[i].rotation.z = deg_to_rad(12.0) * (step if i == 0 else -step)
	for i in _feet.size():
		_feet[i].position.z = 0.04 + (0.045 * step if i == 0 else -0.045 * step)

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
		if _world and _world.has_method("_get_height"):
			p.y = _world._get_height(p.x, p.z)
		if _world and _world.has_method("_is_in_water") and _world._is_in_water(p.x, p.z):
			continue
		if _world and _world.has_method("_npc_point_blocked") and _world._npc_point_blocked(p, 0.35, get_rid()):
			continue
		_wander_target = p
		_wander_timer = _wander_rng.randf_range(2.0, 5.0)
		return
	_wander_target = _home_position
	_wander_timer = _wander_rng.randf_range(2.0, 5.0)

func _wander(delta: float) -> void:
	if is_npc_alerted():
		velocity = Vector3.ZERO
		move_and_slide()
		return
	if _is_night():
		# Gece kulübeye dönsün ve kapıda beklesin.
		_wander_target = _home_position
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0 or global_position.distance_to(_wander_target) < 0.35:
			_choose_wander_target()

	var to_target := _wander_target - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.04:
		velocity = Vector3.ZERO
		return
	var direction := to_target.normalized()
	if _world and _world.has_method("_npc_steer_dir"):
		direction = _world._npc_steer_dir(global_position, direction, get_rid(), 0.9, 0.35)
	velocity = direction * WANDER_SPEED
	if _world and _world.has_method("_get_height"):
		global_position.y = _world._get_height(global_position.x, global_position.z)
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 5.0)
	move_and_slide()
	if _world and _world.has_method("_get_height"):
		global_position.y = _world._get_height(global_position.x, global_position.z)

func _build_visual() -> void:
	# Yeni malzeme kütüphanesi: triplanar renk varyasyonu + normal + rim.
	var dress_mat := MD.fabric_material(Color(0.85, 0.55, 0.6), 0.9)
	var ribbon_mat := MD.fabric_material(Color(0.95, 0.82, 0.35), 0.75)
	var skin_mat := MD.skin_material(Color(0.9, 0.75, 0.62), 0.72)
	var hair_mat := MD.hair_material(Color(0.25, 0.15, 0.1))
	var shoe_mat := MD.leather_material(Color(0.3, 0.2, 0.15), 0.5)

	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.28
	cs.height = 1.15
	col.shape = cs
	col.position.y = 0.58
	add_child(col)

	# Elbise + kuşak
	var dress := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.18
	dm.bottom_radius = 0.3
	dm.height = 0.85
	dm.material = dress_mat
	dress.mesh = dm
	dress.position.y = 0.43
	add_child(dress)
	var sash := MeshInstance3D.new()
	var sash_m := BoxMesh.new()
	sash_m.size = Vector3(0.28, 0.05, 0.22)
	sash_m.material = ribbon_mat
	sash.mesh = sash_m
	sash.position = Vector3(0.0, 0.72, 0.04)
	add_child(sash)

	# Kollar + eller
	for sx in [-0.22, 0.22]:
		var arm := MeshInstance3D.new()
		var am := CapsuleMesh.new()
		am.radius = 0.045
		am.height = 0.35
		am.material = dress_mat
		arm.mesh = am
		arm.name = "ArmLeft" if sx < 0.0 else "ArmRight"
		arm.position = Vector3(sx, 0.72, 0.03)
		arm.rotation.z = deg_to_rad(10.0 * signf(-sx))
		add_child(arm)
		_arms.append(arm)
		var hand := MeshInstance3D.new()
		var hand_m := SphereMesh.new()
		hand_m.radius = 0.04
		hand_m.height = 0.08
		hand_m.material = skin_mat
		hand.mesh = hand_m
		hand.position = Vector3(sx * 1.05, 0.55, 0.08)
		add_child(hand)

	# Bas
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.16
	hm.height = 0.32
	hm.material = skin_mat
	head.mesh = hm
	head.position.y = 1.05
	add_child(head)

	# Saclar (arka) + perçem
	var hair := MeshInstance3D.new()
	var hairm := SphereMesh.new()
	hairm.radius = 0.17
	hairm.height = 0.34
	hairm.material = hair_mat
	hair.mesh = hairm
	hair.position = Vector3(0, 1.08, -0.03)
	hair.scale = Vector3(1.0, 0.95, 0.9)
	add_child(hair)
	var bangs := MeshInstance3D.new()
	var bangs_m := BoxMesh.new()
	bangs_m.size = Vector3(0.2, 0.06, 0.08)
	bangs_m.material = hair_mat
	bangs.mesh = bangs_m
	bangs.position = Vector3(0.0, 1.16, 0.1)
	add_child(bangs)

	# Iki topuz + kurdele
	for sx in [-0.15, 0.15]:
		var bun := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.06
		bm.height = 0.12
		bm.material = hair_mat
		bun.mesh = bm
		bun.position = Vector3(sx, 1.18, -0.02)
		add_child(bun)
		var ribbon := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(0.05, 0.03, 0.06)
		rbm.material = ribbon_mat
		ribbon.mesh = rbm
		ribbon.position = Vector3(sx, 1.18, 0.02)
		add_child(ribbon)

	# Gozler (katmanli: sklera + iris + pupila + parlaklik) + kirpik + agiz
	for sx in [-0.055, 0.055]:
		MD.add_eye(self, "Eye%s" % ("L" if sx < 0.0 else "R"), Vector3(sx, 1.06, 0.14), 0.019)
		var lash := MeshInstance3D.new()
		var lash_m := BoxMesh.new()
		lash_m.size = Vector3(0.04, 0.008, 0.01)
		lash_m.material = hair_mat
		lash.mesh = lash_m
		lash.position = Vector3(sx, 1.085, 0.145)
		add_child(lash)
	var nose := MeshInstance3D.new()
	var nose_m := SphereMesh.new()
	nose_m.radius = 0.02
	nose_m.height = 0.04
	nose_m.material = skin_mat
	nose.mesh = nose_m
	nose.position = Vector3(0.0, 1.04, 0.155)
	add_child(nose)
	var mouth := MeshInstance3D.new()
	var mouth_m := BoxMesh.new()
	mouth_m.size = Vector3(0.05, 0.01, 0.015)
	var mouth_mat := StandardMaterial3D.new()
	mouth_mat.albedo_color = Color(0.75, 0.35, 0.4)
	mouth.mesh = mouth_m
	mouth.material_override = mouth_mat
	mouth.position = Vector3(0.0, 1.0, 0.15)
	add_child(mouth)

	# Ayakkabilar
	for sx in [-0.07, 0.07]:
		var shoe := MeshInstance3D.new()
		var shm := BoxMesh.new()
		shm.size = Vector3(0.1, 0.07, 0.18)
		shm.material = shoe_mat
		shoe.mesh = shm
		shoe.name = "FootLeft" if sx < 0.0 else "FootRight"
		shoe.position = Vector3(sx, 0.035, 0.04)
		add_child(shoe)
		_feet.append(shoe)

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
	SFX.play_2d(SFX.make_pickup_sound())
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
