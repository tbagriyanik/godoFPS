extends CharacterBody3D
## Seren: kartal görevinden sonra Gül Ana'nın külübesi içinde duran çocuk.
## E ile diyalog açılır: sağlık hediyesi (+10 can, günde 1 kez) alabilir,
## oyuncu ona meyve/et hediye edebilir.

const NpcModels := preload("res://scripts/npc_models.gd")
const NpcLocomotion := preload("res://scripts/npc_locomotion.gd")
const Models := preload("res://scripts/models.gd")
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
var _stone_throw_timer: float = 0.0
var _shout_timer: float = 0.0
const STONE_THROW_COOLDOWN := 2.0
const SHOUT_COOLDOWN := 3.0
const ENEMY_DETECT_RANGE := 12.0
const STONE_THROW_RANGE := 10.0
var _wander_target := Vector3.ZERO
var _wander_timer := 0.0
var _wander_rng := RandomNumberGenerator.new()
var _heading := 0.0
var _move_speed := 0.0
var _model: Node3D = null
var _current_anim := ""

# İnşa başladığında Seren'in çiftlik görevi.
var _farm_work_active := false
var _farm_work_phase := "idle" # to_farm | harvest | feed | water | deliver | return
var _farm_work_target: Node3D = null
var _farm_work_timer: float = 0.0
var _farm_phase_elapsed: float = 0.0
const FARM_PHASE_TIMEOUT := 25.0
var _carry_potato := 0
var _carry_corn := 0
var _carry_milk := 0
var _carry_max := 20 # Maksimum taşıma kapasitesi
var _home_chest: Node = null
var _home_door: Node = null
var _door_was_open := false
var _deliver_door_done := false # Teslimat için kapı açıldı mı
var _deliver_exit_door := false # Sandıktan sonra kapıdan çıkılıyor mu
var _farm_gate: Node = null
var _farm_gate_was_open := false
var _daily_routine_started := false
var _route_points: Array[Vector3] = []
var _route_index := 0
var _route_last_target := Vector3.INF
var _route_last_position := Vector3.INF
var _route_stuck_time := 0.0
var _hop_offset := 0.0
var _hop_vy := 0.0
var _route_retry := 0

var _dialogue_action: String = ""
var _prev_farm_work_phase := ""

# Seren - Tacir Eren arası sohbet
var _seren_chat_label: Label3D = null
var _seren_greet_cooldown := 0.0
const SEREN_GREET_CHANCE := 0.15 # Her saniye ~%15 şansla selamlaşma denemesi
const SEREN_GREET_RADIUS := 4.0 # Eren ile bu mesafe içindeyse sohbet
const SEREN_GREET_MIN_INTERVAL := 30.0 # İki selamlaşma arasında minimum saniye

const WANDER_RADIUS := 4.5
const WANDER_SPEED := 1.25
const FOOD_GIFT_DAILY_LIMIT := 2

const NPC_ALERT_TIME := 20.0

func _add_milk_to_carry(amount: int) -> void:
	var total := _carry_potato + _carry_corn + _carry_milk
	var space := _carry_max - total
	if space <= 0:
		return
	_carry_milk = minf(_carry_milk + amount, _carry_max - _carry_potato - _carry_corn)
	if _farm_work_active and _farm_work_phase != "deliver" and (_carry_potato > 0 or _carry_corn > 0 or _carry_milk > 0):
		_farm_work_phase = "deliver"
		_farm_work_target = null

func _can_carry_more() -> bool:
	return (_carry_potato + _carry_corn + _carry_milk) < _carry_max

func _find_home_door() -> Node:
	if _home_door != null and is_instance_valid(_home_door):
		return _home_door
	# Ana sahnedeki kapıyı bul
	var root := get_tree().current_scene
	if root == null:
		return null
	var door := root.get_node_or_null("Building/DoorPivot/Door")
	if door == null:
		# Yedek: tüm sahnede ara
		for node in root.find_children("*", "StaticBody3D", true, false):
			if node.name == "Door" and node.get_parent() != null and node.get_parent().name == "DoorPivot":
				door = node
				break
	if door != null:
		_home_door = door
	return _home_door

func _get_door_state() -> bool:
	var door := _find_home_door()
	return door != null and bool(door.get("is_open"))

func _ensure_door_open() -> void:
	var door := _find_home_door()
	if door == null:
		return
	# Kapı kapalıysa aç
	if not bool(door.get("is_open")):
		if door.has_method("toggle"):
			door.toggle()
		_door_was_open = false
	else:
		_door_was_open = true

func _ensure_door_closed() -> void:
	var door := _find_home_door()
	if door == null:
		return
	# Seren açtıysa kapat
	if not _door_was_open and bool(door.get("is_open")):
		if door.has_method("toggle"):
			door.toggle()

func _find_farm_gate() -> Node:
	if _farm_gate != null and is_instance_valid(_farm_gate):
		return _farm_gate
	# Çiftlik kapısını bul
	var root := get_tree().current_scene
	if root == null:
		return null
	var gate := root.get_node_or_null("Farm/FarmGate")
	if gate == null:
		# Yedek: tüm sahnede ara
		for node in root.find_children("*", "StaticBody3D", true, false):
			if node.name == "FarmGate":
				gate = node
				break
	if gate != null:
		_farm_gate = gate
	return _farm_gate

func _get_farm_gate_state() -> bool:
	var gate := _find_farm_gate()
	return gate != null and bool(gate.get("is_open"))

func _ensure_farm_gate_open() -> void:
	var gate := _find_farm_gate()
	if gate == null:
		return
	if not bool(gate.get("is_open")):
		if gate.has_method("toggle"):
			gate.toggle()
		_farm_gate_was_open = false
	else:
		_farm_gate_was_open = true

func _ensure_farm_gate_closed() -> void:
	var gate := _find_farm_gate()
	if gate == null:
		return
	if not _farm_gate_was_open and bool(gate.get("is_open")):
		if gate.has_method("toggle"):
			gate.toggle()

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
	_stone_throw_timer = maxf(_stone_throw_timer - delta, 0.0)
	_shout_timer = maxf(_shout_timer - delta, 0.0)
	_detect_and_react_to_enemies(delta)
	# Teslimat aşamasına girişte kapı durumu bayraklarını sıfırla
	if _prev_farm_work_phase != _farm_work_phase:
		_farm_phase_elapsed = 0.0
		if _farm_work_phase == "deliver":
			_deliver_door_done = false
			_deliver_exit_door = false
	_prev_farm_work_phase = _farm_work_phase
	if not _revealed:
		if not _world_unlocked():
			return
		_revealed = true
		visible = true
		collision_layer = 1
		collision_mask = 0
		_home_position = global_position
		_wander_target = global_position
		if not _daily_routine_started and not _is_night():
			_daily_routine_started = true
			start_farm_work()
	if _farm_work_active:
		_farm_work(delta)
	else:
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
				dir = _world._npc_steer_dir(global_position, dir, get_rid(), 0.9, 0.35, true)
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

## İnşaat başlarken çağrılır. Seren kilitli hikâye durumunda görünmez kalır;
## açılmışsa mevcut işini yarıda kesmeden çiftliğe gider.
func start_farm_work() -> void:
	if _world == null or not _world_unlocked() or _farm_work_active:
		return
	_revealed = true
	visible = true
	collision_layer = 1
	if _is_night():
		_farm_work_phase = "return"
		_begin_bridge_route(true)
	else:
		_farm_work_phase = "to_farm"
		_begin_bridge_route(false)
	_farm_work_active = true
	_farm_work_target = null
	_farm_work_timer = 0.0

func _farm_work(delta: float) -> void:
	# Gün biter bitmez işi bırakıp güvenli şekilde kulübeye dönsün.
	if _is_night() and _farm_work_phase != "return":
		_farm_work_phase = "return"
		_farm_work_target = null
		_begin_bridge_route(true)
	_farm_work_timer = maxf(_farm_work_timer - delta, 0.0)
	_farm_phase_elapsed += delta
	if _farm_phase_elapsed >= FARM_PHASE_TIMEOUT and _farm_work_phase != "return":
		_farm_phase_elapsed = 0.0
		_farm_work_target = null
		match _farm_work_phase:
			"to_farm": _farm_work_phase = "harvest"
			"harvest": _farm_work_phase = "feed"
			"feed": _farm_work_phase = "water"
			"water": _farm_work_phase = "milk"
			"milk": _farm_work_phase = "deliver" if (_carry_potato > 0 or _carry_corn > 0 or _carry_milk > 0) else "to_farm"
			"deliver": _farm_work_phase = "return"

	# Elde ürün varsa eve sandıkta boşalt (geceyse eve dönüş önceliklidir)
	if not _is_night() and (_carry_potato > 0 or _carry_corn > 0 or _carry_milk > 0):
		_farm_work_phase = "deliver"
		_farm_work_target = null

	match _farm_work_phase:
		"to_farm":
			var gate: Vector3 = _world.farm_center + Vector3(5.0, 0.0, -2.8)
			if _route_index < _route_points.size():
				gate = _route_points[_route_index]
			# Çiftlik kapısını aç
			var farm_gate := _find_farm_gate()
			if farm_gate != null and not bool(farm_gate.get("is_open")):
				_ensure_farm_gate_open()
			if _farm_move_to(gate, delta, 1.1):
				if _route_index < _route_points.size():
					_route_index += 1
				else:
					_farm_work_phase = "harvest"
				# Çiftlik kapısını kapat
				if farm_gate != null and bool(farm_gate.get("is_open")):
					_ensure_farm_gate_closed()
		"harvest":
			if _farm_work_target == null or not is_instance_valid(_farm_work_target):
				_farm_work_target = _next_ready_crop()
			if _farm_work_target == null:
				if _carry_potato > 0 or _carry_corn > 0 or _carry_milk > 0:
					_farm_work_phase = "deliver"
				else:
					_farm_work_phase = "feed"
			else:
				if _farm_move_to(_farm_work_target.global_position, delta, 1.0):
					if _farm_work_timer <= 0.0:
						if not _can_carry_more():
							_farm_work_phase = "deliver"
							_farm_work_target = null
						else:
							var crop_type := str(_farm_work_target.get("crop_type"))
							if crop_type == "potato":
								_carry_potato = minf(_carry_potato + 2, _carry_max)
							else:
								_carry_corn = minf(_carry_corn + 2, _carry_max)
							# Tarla durumunu empty yap, ürünü çantaya değil elimizde biriktir
							_farm_work_target.set("_state", "empty")
							_farm_work_target.set("_growth", 0.0)
							_farm_work_target.call("_update_visual")
							_farm_work_target.call("_request_save")
							_farm_work_timer = 0.45
							_farm_work_target = null
							# Taşıma kapasitesi dolduysa sandığa bırak
							if not _can_carry_more():
								_farm_work_phase = "deliver"
								_farm_work_target = null
		"feed":
			if _farm_work_target == null or not is_instance_valid(_farm_work_target):
				_farm_work_target = _farm_task("feed")
			if _farm_work_target == null:
				_farm_work_phase = "water"
			elif _farm_move_to(_farm_work_target.global_position, delta, 1.0):
				if _farm_work_timer <= 0.0:
					_farm_work_target.service_by_seren()
					_farm_work_timer = 0.5
					_farm_work_target = null
		"water":
			if _farm_work_target == null or not is_instance_valid(_farm_work_target):
				_farm_work_target = _farm_task("water")
			if _farm_work_target == null:
				if _carry_potato > 0 or _carry_corn > 0 or _carry_milk > 0:
					_farm_work_phase = "deliver"
				else:
					_farm_work_phase = "milk" # Süt sağımına geç
			elif _farm_move_to(_farm_work_target.global_position, delta, 1.0):
				if _farm_work_timer <= 0.0:
					_farm_work_target.service_by_seren()
					_farm_work_timer = 0.5
					_farm_work_target = null
		"milk":
			# Süt sağımı - süt kovası dolduğunda
			if _farm_work_target == null or not is_instance_valid(_farm_work_target):
				_farm_work_target = _farm_task("milk")
			if _farm_work_target == null:
				if _carry_potato > 0 or _carry_corn > 0 or _carry_milk > 0:
					_farm_work_phase = "deliver"
				else:
					_farm_work_phase = "return"
			elif _farm_move_to(_farm_work_target.global_position, delta, 1.0):
				if _farm_work_timer <= 0.0:
					if not _can_carry_more():
						_farm_work_phase = "deliver"
						_farm_work_target = null
					else:
						# Süt kovası dolu mu kontrol et
						var fill := float(_farm_work_target.get("fill_level"))
						if fill >= 0.95:
							# Süt sağ, çantaya değil elimizde biriktir
							_carry_milk = minf(_carry_milk + 2, _carry_max)
							_farm_work_target.set("fill_level", 0.0)
							_farm_work_target.call("_apply_fill_visual")
							_farm_work_target.call("_play_sfx", SFX.make_milk_sound())
							_farm_work_timer = 0.5
							# Taşıma kapasitesi dolduysa sandığa bırak
							if not _can_carry_more():
								_farm_work_phase = "deliver"
								_farm_work_target = null
							else:
								_farm_work_target = null
						else:
							# Henüz dolmadı, bekle
							_farm_work_timer = 1.0
		"deliver":
			# Evin sandığını bul (bir kere)
			if _home_chest == null or not is_instance_valid(_home_chest):
				for n in get_tree().get_nodes_in_group("storage_chest"):
					if n is Node3D and n.name == "Chest":
						_home_chest = n
						break
				if _home_chest == null:
					# Sandık yoksa kulübeye dön
					_farm_work_phase = "return"
					return
			# İlk olarak kapıya git ve aç, sonra içeri gir
			if not _deliver_door_done:
				var door := _find_home_door()
				if door == null:
					# Kapı yoksa direkt sandığa git
					_deliver_door_done = true
				else:
					var door_pos := (door as Node3D).global_position
					# Kapının önüne gel (kapı kapanıkken erişilebilir konum)
					var to_door := door_pos - global_position
					to_door.y = 0.0
					if to_door.length() > 1.8:
						_farm_move_to(door_pos, delta, 1.8)
					else:
						# Kapıya vardık, aç
						if not bool(door.get("is_open")):
							if door.has_method("toggle"):
								door.toggle()
						_deliver_door_done = true
					return
			# Kapı açıldıktan sonra sandıktan çıkışta önce kapıya git, kapalıysa aç, dışarı çık
			if _deliver_exit_door:
				var exit_door := _find_home_door()
				if exit_door != null:
					var ed_pos := (exit_door as Node3D).global_position
					var chest_p := (_home_chest as Node3D).global_position
					var out_dir := ed_pos - chest_p
					out_dir.y = 0.0
					out_dir = out_dir.normalized() if out_dir.length_squared() > 0.01 else Vector3.BACK
					var outside_pos := ed_pos + out_dir * 2.4
					# Kapıya yaklaştığında kapalıysa aç
					var to_ed := ed_pos - global_position
					to_ed.y = 0.0
					if to_ed.length() <= 2.4 and not bool(exit_door.get("is_open")):
						if exit_door.has_method("toggle"):
							exit_door.toggle()
					# Kapıdan tamamen dışarı çıkana kadar yürü
					if not _farm_move_to(outside_pos, delta, 0.9):
						return
					# Dışarı çıktıktan sonra kapıyı kapat
					_ensure_door_closed()
				_deliver_exit_door = false
				_deliver_door_done = false
				_farm_work_phase = "to_farm"
				var farm_gate := _find_farm_gate()
				if farm_gate != null and not bool(farm_gate.get("is_open")):
					_ensure_farm_gate_open()
				return
			# Kapı açıldı, artık sandığa gir
			var chest_pos := (_home_chest as Node3D).global_position
			if _farm_move_to(chest_pos, delta, 1.5):
				if _farm_work_timer <= 0.0:
					# Sandığa koy
					if _carry_potato > 0:
						_home_chest.stored["potato_count"] = int(_home_chest.stored.get("potato_count", 0)) + _carry_potato
						_carry_potato = 0
					if _carry_corn > 0:
						_home_chest.stored["corn_count"] = int(_home_chest.stored.get("corn_count", 0)) + _carry_corn
						_carry_corn = 0
					if _carry_milk > 0:
						_home_chest.stored["milk_count"] = int(_home_chest.stored.get("milk_count", 0)) + _carry_milk
						_carry_milk = 0
					_farm_work_timer = 0.3
					# Sandık boşaltıldı: önce kapıdan çık, sonra çiftliğe dön
					if _carry_potato == 0 and _carry_corn == 0 and _carry_milk == 0:
						_deliver_exit_door = true
		"return":
			var home := _home_position
			if _route_index < _route_points.size():
				home = _route_points[_route_index]
			# İlk olarak kapıya git ve aç, sonra içeri gir
			if not _deliver_door_done:
				var door := _find_home_door()
				if door == null:
					_deliver_door_done = true
				else:
					var door_pos := (door as Node3D).global_position
					var to_door := door_pos - global_position
					to_door.y = 0.0
					if to_door.length() > 1.8:
						_farm_move_to(door_pos, delta, 1.8)
					else:
						if not bool(door.get("is_open")):
							if door.has_method("toggle"):
								door.toggle()
						_deliver_door_done = true
					return
			# Kapı açıldı, artık eve gir
			if _farm_move_to(home, delta, 0.9):
				if _route_index < _route_points.size():
					_route_index += 1
				else:
					_farm_work_active = false
					_farm_work_phase = "idle"
					_farm_work_target = null
				_home_chest = null
				# Seren kulübeye döndükten sonra kapıyı kapat
				_ensure_door_closed()
				# Çiftlik kapısını da kapat
				var farm_gate := _find_farm_gate()
				if farm_gate != null and bool(farm_gate.get("is_open")):
					_ensure_farm_gate_closed()

func _begin_bridge_route(returning: bool) -> void:
	_route_points.clear()
	_route_index = 0
	if _world == null or _world.farm_center == Vector3.ZERO or _world.gul_pos == Vector3.ZERO:
		return
	# Nehir geçişi için köprünün iki ucunu zorunlu ara hedef yap.
	var bridge_east := Vector3(30.0, 0.0, -17.0)
	var bridge_west := Vector3(13.0, 0.0, -17.0)
	if returning:
		_route_points = [bridge_west, bridge_east, _world.gul_front_pos]
	else:
		_route_points = [_world.gul_front_pos, bridge_east, bridge_west]

func _next_ready_crop() -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for n in get_tree().get_nodes_in_group("farm_plots"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if str(n.get("_state")) != "ready":
			continue
		var d := global_position.distance_squared_to(n.global_position)
		if d < best_dist:
			best_dist = d
			best = n
	return best

func _farm_task(task_id: String) -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for n in get_tree().get_nodes_in_group("farm_tasks"):
		if n is Node3D and is_instance_valid(n) and str(n.get("task_id")) == task_id:
			var d := global_position.distance_squared_to(n.global_position)
			if d < best_dist:
				best_dist = d
				best = n
	return best

func _farm_move_to(target: Vector3, delta: float, stop_distance: float) -> bool:
	if _route_last_target == Vector3.INF or _route_last_target.distance_to(target) > 0.8:
		_route_last_target = target
		_route_last_position = global_position
		_route_stuck_time = 0.0
		_route_retry = 0
	_open_nearby_doors()
	var to_target := target - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	if dist <= stop_distance:
		velocity = Vector3.ZERO
		return true
	var dir := to_target / dist
	if _world and _world.has_method("_npc_steer_dir"):
		dir = _world._npc_steer_dir(global_position, dir, get_rid(), 0.9, 0.35, true)
	# Aynı yerde kalırsa doğrudan hatta takılı kalmasın; alternatif açıları
	# sırayla deneyerek rotayı yeniden hesapla.
	var moved := global_position.distance_to(_route_last_position)
	var start_hop := false
	if moved < 0.035:
		_route_stuck_time += delta
	else:
		_route_stuck_time = 0.0
		_route_last_position = global_position
	if _route_stuck_time > 1.0:
		_route_retry += 1
		_route_stuck_time = 0.0
		_route_last_position = global_position
		# Birkaç açı denemesi de işe yaramadıysa kısa bir zıplamayla kurtulmayı dene.
		start_hop = _route_retry >= 2
		var angles := [0.75, -0.75, 1.45, -1.45, 2.2, -2.2, PI]
		dir = dir.rotated(Vector3.UP, angles[mini(_route_retry - 1, angles.size() - 1)])
		_open_nearby_doors()
	var hop_state := NpcLocomotion.hop(_hop_offset, _hop_vy, delta, start_hop)
	_hop_offset = hop_state.x
	_hop_vy = hop_state.y
	_heading = NpcLocomotion.turn(_heading, atan2(dir.x, dir.z), 3.0, delta)
	_move_speed = NpcLocomotion.ease_speed(_move_speed, WANDER_SPEED * 1.35, 3.0, 4.5, delta)
	velocity = NpcLocomotion.velocity(_heading, _move_speed)
	rotation.y = _heading
	if _world and _world.has_method("_walk_height"):
		global_position.y = _world._walk_height(global_position.x, global_position.z) + _hop_offset
	move_and_slide()
	if _world and _world.has_method("_walk_height"):
		global_position.y = _world._walk_height(global_position.x, global_position.z) + _hop_offset
	return false

func _open_nearby_doors() -> void:
	for node in get_tree().get_nodes_in_group("npc_doors"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var door := node as Node3D
		if global_position.distance_to(door.global_position) > 2.8:
			continue
		if "is_open" in node:
			if not bool(node.get("is_open")) and node.has_method("toggle"):
				node.toggle()
		# İnşa kapılarında kullanılan özel durum adı.
		elif "_is_open" in node and not bool(node.get("_is_open")) and node.has_method("toggle"):
			node.toggle()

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
		{"var": "potato_count", "key": "item.potato"},
		{"var": "corn_count", "key": "item.corn"},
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

## Yakındaki düşmanları tespit eder ve taş atıp bağırarak tepki verir.
func _detect_and_react_to_enemies(delta: float) -> void:
	if not is_instance_valid(self) or not visible:
		return
	var enemies := _find_nearby_enemies()
	if enemies.is_empty():
		return
	# En yakın düşmanı seç
	var nearest: Node3D = null
	var nearest_dist := ENEMY_DETECT_RANGE
	for e in enemies:
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var d := global_position.distance_to(e.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest = e
	if nearest == null:
		return
	# Düşman çok yakınsa bağır ve uyarı ver
	if nearest_dist < 6.0 and _shout_timer <= 0.0:
		_shout_at_enemy()
		_trigger_npc_alert()
	# Menzildeyse taş at
	if nearest_dist <= STONE_THROW_RANGE and _stone_throw_timer <= 0.0:
		_throw_stone_at_enemy(nearest)

## Menzildeki düşmanları döndürür (kurt, yaban köpeği, ördek, gece yaratanı, mine örümceği).
func _find_nearby_enemies() -> Array:
	var result: Array = []
	var groups := ["animals", "mine_spiders", "night_creatures"]
	for g in groups:
		for n in get_tree().get_nodes_in_group(g):
			if not (n is Node3D) or not is_instance_valid(n):
				continue
			if n == self:
				continue
			# Yalnızca agresif türler: kurt, yaban köpeği, gece yaratanı, mine örümceği
			var raw_type = n.get("animal_type")
			var a_type := str(raw_type) if raw_type != null else ""
			if g == "animals" and a_type not in ["wolf", "wild_dog"]:
				continue
			var d := global_position.distance_to(n.global_position)
			if d <= ENEMY_DETECT_RANGE:
				result.append(n)
	return result

## Belirtilen düşmana doğru taş fırlatır.
func _throw_stone_at_enemy(enemy: Node3D) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	SFX.play_2d(SFX.make_throw_sound())
	var stone = RigidBody3D.new()
	stone.mass = 0.6
	stone.contact_monitor = true
	stone.max_contacts_reported = 2
	stone.collision_layer = 2
	stone.collision_mask = 1
	var stone_model = Models.build_stone(RandomNumberGenerator.new())
	if stone_model:
		stone.add_child(stone_model)
	var stone_col = CollisionShape3D.new()
	var stone_shape = SphereShape3D.new()
	stone_shape.radius = 0.08
	stone_col.shape = stone_shape
	stone.add_child(stone_col)
	var spawn_pos = global_position + Vector3(0, 1.2, 0)
	stone.global_position = spawn_pos
	var dir = (enemy.global_position - spawn_pos).normalized()
	# Hafif bir yukarı eğimiyle fırlat
	dir = dir + Vector3(0, 0.4, 0)
	stone.linear_velocity = dir.normalized() * 12.0
	get_tree().current_scene.add_child(stone)
	get_tree().create_timer(5.0).timeout.connect(stone.queue_free)
	_stone_throw_timer = STONE_THROW_COOLDOWN

## Düşmana karşı bağırır ve uyarı verir.
func _shout_at_enemy() -> void:
	SFX.play_2d(SFX.make_bear_roar())
	_trigger_npc_alert()
	if _world and _world.has_method("_show_notice"):
		_world._show_notice(_tr("notice.seren_shout"))
	_shout_timer = SHOUT_COOLDOWN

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
