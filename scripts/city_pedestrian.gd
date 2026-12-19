extends Node3D

const NpcModels := preload("res://scripts/npc_models.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const WalkerAvoidance := preload("res://scripts/city_walker_avoidance.gd")

const AVOID_RADIUS := 2.2
const CHAT_RADIUS := 2.7
const VEHICLE_YIELD_DIST := 4.2

const GREETING_PAIRS_TR := [
	["Selam!", "Selam, nasılsın?"],
	["Günaydın komşu!", "Günaydın, hayırlı işler."],
	["Merhaba!", "Merhaba, iyi günler."],
]
const GREETING_PAIRS_EN := [
	["Hi!", "Hey, how are you?"],
	["Good morning, neighbor!", "Morning, good luck today."],
	["Hello!", "Hello, have a nice day."],
]
const PROFESSIONS_TR := ["Fırıncı", "Öğretmen", "Doktor", "Postacı", "Öğrenci", "Bakkal", "Mühendis", "Emekli"]
const PROFESSIONS_EN := ["Baker", "Teacher", "Doctor", "Mail carrier", "Student", "Grocer", "Engineer", "Retiree"]
const PLACES_TR := ["Fırın", "Okul", "Eczane", "Pazar", "Park", "Kütüphane", "Kafe", "Kitapçı"]
const PLACES_EN := ["Bakery", "School", "Pharmacy", "Market", "Park", "Library", "Cafe", "Bookshop"]

const NAMES_TR := ["Ali", "Ayşe", "Mehmet", "Zeynep", "Emre", "Elif", "Can", "Selin"]
const NAMES_EN := ["Alex", "Emma", "Liam", "Olivia", "Noah", "Mia", "Ethan", "Ava"]

var display_name := ""
var profession := ""
var destination_name := ""
var _dest_corner := 0
var _tag_label: Label3D = null
var _last_transcript := ""
var _route: Array[Vector3] = []
var _target_index := 0
var _base_speed := 1.2
var _speed := 1.2
var _cruise_speed := 1.2
var _wait_timer := 0.0
var _waiting := false
var _current_anim := ""
var _walk_anim := "Walking_A"
var _rng := RandomNumberGenerator.new()
var personality := "friendly"
var city_goal := "walk"
var _vehicle_wait_timer := 0.0

# Sohbet durumu
var _chatting := false
var _chat_partner: Node3D = null
var _chat_timer := 0.0
var _chat_step := 0
var _chat_lines: Array[String] = []
var _chat_is_initiator := false
var _chat_cooldown := 0.0
var _chat_check_t := 0.0
var _chat_label: Label3D = null
var _bubble_timer := 0.0

func configure_route(points: Array[Vector3], start_index: int, walking_speed: float, seed: int = 0) -> void:
	_route = points.duplicate()
	if _route.size() < 2:
		return
	_rng.seed = seed
	personality = ["friendly", "curious", "reserved", "hurried"][posmod(seed, 4)]
	_chat_cooldown = _rng.randf_range(3.0, 9.0)
	var names: Array = NAMES_EN if LanguageManager.lang == "en" else NAMES_TR
	display_name = str(names[_rng.randi_range(0, names.size() - 1)])
	var en := LanguageManager.lang == "en"
	var profs: Array = PROFESSIONS_EN if en else PROFESSIONS_TR
	profession = str(profs[_rng.randi_range(0, profs.size() - 1)])
	_dest_corner = _rng.randi_range(0, _route.size() - 1)
	_pick_place_name()
	var start := posmod(start_index, _route.size())
	global_position = _route[start]
	_target_index = posmod(start + 1, _route.size())
	_base_speed = maxf(walking_speed, 0.1)
	_walk_anim = ["Walking_A", "Walking_B", "Walking_C"][posmod(seed, 3)]
	_cruise_speed = _base_speed * _rng.randf_range(0.85, 1.15)
	_speed = _cruise_speed
	_ensure_chat_label()
	_ensure_tag_label()

func _ensure_tag_label() -> void:
	_tag_label = Label3D.new()
	_tag_label.name = "PedestrianTag"
	_tag_label.position = Vector3(0.0, 2.4, 0.0)
	_tag_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag_label.font_size = 18
	_tag_label.pixel_size = 0.004
	_tag_label.modulate = Color(0.85, 0.92, 1.0)
	_tag_label.outline_size = 5
	_tag_label.outline_modulate = Color(0.08, 0.1, 0.14, 0.9)
	add_child(_tag_label)
	_update_tag()

func _update_tag() -> void:
	if _tag_label != null and is_instance_valid(_tag_label):
		_tag_label.text = "%s · %s → %s" % [display_name, profession, destination_name]

# Hedef: rotadaki bir köşe ve o köşeye karşılık gelen bir yer.
func _pick_place_name() -> void:
	var places: Array = PLACES_EN if LanguageManager.lang == "en" else PLACES_TR
	destination_name = str(places[_rng.randi_range(0, places.size() - 1)])
	_update_tag()

func _arrive_at_destination() -> void:
	_waiting = true
	_wait_timer = _rng.randf_range(3.0, 6.0)
	_speed = 0.0
	_dest_corner = posmod(_dest_corner + _rng.randi_range(1, _route.size() - 1), _route.size())
	_pick_place_name()

# Kısa selamlaşma ya da meslek/hedef/şehir sohbeti; iki satır döner.
func _build_chat_lines(partner: Node3D) -> Array:
	var en := LanguageManager.lang == "en"
	var kind := _rng.randi_range(0, 2)
	if kind == 0:
		var greetings: Array = GREETING_PAIRS_EN if en else GREETING_PAIRS_TR
		return greetings[_rng.randi_range(0, greetings.size() - 1)]
	var other_prof := _partner_text(partner, "profession")
	var other_place := _partner_text(partner, "destination_name")
	if kind == 1:
		if en:
			return ["I'm a %s, heading to the %s." % [profession, destination_name],
				"I'm a %s too, heading to the %s." % [other_prof, other_place]]
		return ["Ben bir %s, hedefim %s." % [profession, destination_name],
			"Ben de bir %s, hedefim %s." % [other_prof, other_place]]
	if en:
		return ["The city is busy today, isn't it?", "Yes, it's busy around the %s." % other_place]
	return ["Şehir bugün çok canlı, değil mi?", "Evet, %s civarı çok kalabalık." % other_place]

func _partner_text(partner: Node3D, key: String) -> String:
	var value: Variant = partner.get(key)
	return str(value) if value != null else ""

func _ensure_chat_label() -> void:
	if _chat_label != null and is_instance_valid(_chat_label):
		return
	_chat_label = Label3D.new()
	_chat_label.name = "PedestrianChatLabel"
	_chat_label.position = Vector3(0.0, 2.75, 0.0)
	_chat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_chat_label.font_size = 26
	_chat_label.pixel_size = 0.0052
	_chat_label.modulate = Color(0.98, 0.99, 1.0)
	_chat_label.outline_size = 6
	_chat_label.outline_modulate = Color(0.08, 0.1, 0.14, 0.92)
	_chat_label.no_depth_test = false
	_chat_label.visible = false
	add_child(_chat_label)

func _show_bubble(text: String, duration: float = 2.6) -> void:
	if _chat_label == null or not is_instance_valid(_chat_label):
		return
	_chat_label.text = text
	_chat_label.visible = true
	_bubble_timer = duration

func is_chatting() -> bool:
	return _chatting

func can_chat() -> bool:
	return not _chatting and _chat_cooldown <= 0.0

func set_ai_thinking(active: bool) -> void:
	_ensure_chat_label()
	if _chat_label == null or not is_instance_valid(_chat_label):
		return
	if active:
		if not _chatting and _bubble_timer <= 0.0:
			_chat_label.text = "💭"
			_chat_label.visible = true
	elif _chat_label.text == "💭":
		_chat_label.visible = false
		_chat_label.text = ""

func apply_city_goal(action: String) -> void:
	if _route.size() < 2:
		return
	match action:
		"walk":
			city_goal = action
		"pause":
			city_goal = action
			if not _chatting:
				_waiting = true
				_wait_timer = 2.0
				_speed = 0.0
		"reverse":
			city_goal = action
			var previous := posmod(_target_index - 1, _route.size())
			_route.reverse()
			_target_index = _route.size() - 1 - previous
			_dest_corner = _route.size() - 1 - _dest_corner

func start_chat_with(partner: Node3D, lines: Array, is_initiator: bool) -> void:
	_chatting = true
	_chat_partner = partner
	_chat_is_initiator = is_initiator
	_chat_lines.clear()
	for l in lines:
		_chat_lines.append(str(l))
	_chat_step = 0
	_speed = 0.0
	_waiting = false
	# Satır 0 başlatana, satır 1 karşı tarafa ait.
	var partner_name := str(partner.get("display_name")) if partner.get("display_name") != null else "?"
	var first_name := display_name if is_initiator else partner_name
	var second_name := partner_name if is_initiator else display_name
	if _chat_lines.size() >= 2:
		_last_transcript = "%s: %s\n%s: %s" % [first_name, _chat_lines[0], second_name, _chat_lines[1]]
	if is_initiator and _chat_lines.size() > 0:
		_show_bubble("%s: %s" % [display_name, _chat_lines[0]], 2.6)
		_chat_timer = 2.7
		_chat_step = 1
	else:
		_chat_timer = 2.7

func _end_chat() -> void:
	_chatting = false
	_chat_partner = null
	# Son konuşma, isimleriyle birlikte kısa süre yanda kalır.
	if _last_transcript != "":
		_show_bubble(_last_transcript, 8.0)
	_chat_cooldown = _rng.randf_range(16.0, 28.0)
	_cruise_speed = _base_speed * _rng.randf_range(0.85, 1.15)
	_speed = _cruise_speed

func _try_start_chat_with_neighbor(delta: float) -> void:
	if not can_chat():
		return
	_chat_check_t -= delta
	if _chat_check_t > 0.0:
		return
	_chat_check_t = 0.5
	var chance := 0.65 if personality == "friendly" else (0.18 if personality == "reserved" else 0.4)
	if _rng.randf() > chance:
		return
	for p in GroupCache.nodes_in_group(get_tree(), "city_pedestrians", 0.3):
		if p == self or not is_instance_valid(p):
			continue
		if not p.has_method("can_chat") or not bool(p.call("can_chat")):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < CHAT_RADIUS and d > 0.5:
			var chosen: Array = _build_chat_lines(p)
			start_chat_with(p, chosen, true)
			p.call("start_chat_with", self, chosen, false)
			return

func _vehicle_too_close_ahead(forward: Vector3) -> bool:
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var dist := offset.length()
		if dist > VEHICLE_YIELD_DIST:
			continue
		var lateral := absf(offset.dot(forward.cross(Vector3.UP)))
		var clearance := 1.9 if v.name == "Bus" else 1.5
		if dist > 0.1 and lateral < clearance and offset.normalized().dot(forward) > 0.45:
			return true
	return false

## Araçların öngörülü fren yapabilmesi için yayanın anlık hız vektörü.
func current_velocity() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * _speed

func _ready() -> void:
	add_to_group("water_ripple_objects")
	add_to_group("city_walkers")

func _process(delta: float) -> void:
	if _route.size() < 2 or not is_inside_tree():
		return

	_chat_cooldown = maxf(_chat_cooldown - delta, 0.0)
	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and _chat_label:
			_chat_label.visible = false

	# Sohbet modu: partnerine dön, sırayla konuş, bitince yürümeye devam et.
	if _chatting:
		_current_anim = "Idle"
		NpcModels.sync(self, "Idle", 0.0)
		if _chat_partner and is_instance_valid(_chat_partner):
			var to_p := _chat_partner.global_position - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), delta * 5.0)
		else:
			_end_chat()
			return
		_chat_timer -= delta
		if _chat_timer <= 0.0:
			if not _chat_is_initiator and _chat_step == 0 and _chat_lines.size() > 1:
				_show_bubble("%s: %s" % [display_name, _chat_lines[1]], 2.8)
				_chat_step = 1
				_chat_timer = 2.9
			else:
				_end_chat()
		return

	# KayKit/Quaternius rig animasyonu: beklerken Idle, yürürken Walking_*.
	# sync() speed_scale'i gerçek hıza göre ayarlayarak ayak kaymasını önler.
	var want := "Idle" if (_waiting or _speed < 0.3) else _walk_anim
	_current_anim = want
	NpcModels.sync(self, want, _speed)

	# Yakındaki bir yayayla sohbet başlatmayı dene
	if not _waiting:
		_try_start_chat_with_neighbor(delta)
		if _chatting:
			return

	# Diğer yayalara yaklaşınca yavaşla ve hafifçe yan sap; mesafe korunur.
	var too_close := false
	for p in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
		if p == self or not is_instance_valid(p):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < AVOID_RADIUS:
			too_close = true
	if _waiting:
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			_waiting = false
			city_goal = "walk"
			_cruise_speed = _base_speed * _rng.randf_range(0.85, 1.15)
			_speed = _cruise_speed
		return

	var target := _route[_target_index]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.09:
		var reached := _target_index
		_target_index = posmod(_target_index + 1, _route.size())
		if reached == _dest_corner:
			_arrive_at_destination()
			return
		_cruise_speed = _base_speed * _rng.randf_range(0.85, 1.15)
		# Rastgele bekleme (0 - 2.5 sn)
		if _rng.randf() < 0.35:
			_waiting = true
			_wait_timer = _rng.randf_range(0.5, 2.5)
			_speed = 0.0
		return

	var forward_dir := to_target.normalized()
	var waiting_for_signal := false
	for sig in GroupCache.nodes_in_group(get_tree(), "city_traffic_signals", 0.3):
		if is_instance_valid(sig) and sig.has_method("is_crossing_walk_phase"):
			var to_sig: Vector3 = sig.global_position - global_position
			to_sig.y = 0.0
			if to_sig.length() < 6.5 and to_sig.dot(forward_dir) > 0.0:
				if not bool(sig.call("is_crossing_walk_phase")):
					waiting_for_signal = true
					break
	if waiting_for_signal or _vehicle_too_close_ahead(forward_dir):
		_vehicle_wait_timer += delta
		_speed = lerp(_speed, 0.0, delta * 5.0)
		if _vehicle_wait_timer >= 4.0:
			apply_city_goal("reverse")
			_vehicle_wait_timer = 0.0
	elif too_close:
		_vehicle_wait_timer = 0.0
		# Tam duruş yerine yavaş sürüklenme: iki yaya birbirini kilitlemez.
		_speed = lerp(_speed, _base_speed * 0.55, delta * 2.0)
	else:
		_vehicle_wait_timer = 0.0
		_speed = lerp(_speed, _cruise_speed, delta * 2.0)

	var direction := WalkerAvoidance.steer(self, forward_dir, AVOID_RADIUS)
	var next_pos := global_position + direction * minf(_speed * delta, to_target.length())
	var previous: Vector3 = _route[posmod(_target_index - 1, _route.size())]
	global_position = WalkerAvoidance.constrain_to_segment(next_pos, previous, target, 0.65)
	if direction.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 4.0)
