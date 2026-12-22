extends Node3D
## Şehir aracı: yol şeridi çevresinde ilerler, hızlanıp yavaşlar, köşelerde yavaşlar,
## önündeki engellere göre yumuşakça fren yapar, tıkanıklıkta geri manevra yapıp
## alternatif rota arar, far/fren/geri/sinyal ışıklarını yakar ve tekerlekleri döndürür.

const GroupCache := preload("res://scripts/group_cache.gd")

const DRIVER_JAM_TR := [
	"Trafik sıkıştı, başka yola sapıyorum.",
	"Önüm kapalı, geri çıkıyorum.",
	"Bip bip! Biraz ilerleyelim.",
	"Alternatif sokak arıyorum...",
]
const DRIVER_JAM_EN := [
	"Traffic is jammed, taking another street.",
	"Blocked ahead, reversing out.",
	"Beep beep! Let's keep moving.",
	"Looking for an alternate route...",
]
const DRIVER_YIELD_TR := [
	"Geçin, bekliyorum.",
	"Yaya geçiyor, yavaşlıyorum.",
	"Buyurun geçin.",
]
const DRIVER_YIELD_EN := [
	"Go ahead, I'm waiting.",
	"Pedestrian crossing, slowing down.",
	"After you.",
]
const DRIVER_REROUTE_TR := [
	"Yan sokaktan dolaşacağım.",
	"Bu yol dolu, rota değişti.",
]
const DRIVER_REROUTE_EN := [
	"Going around via the side street.",
	"This road is full, rerouting.",
]

var route: Array[Vector3] = []
var max_speed := 5.0
var _idx := 0
var _wheels: Array[Node3D] = []
var _yaw_rate := 3.9
var _current_speed := 0.0
var _accel := 6.0
var _brake := 10.0
var _driver_style := "steady" # careful, steady, assertive
var _rng := RandomNumberGenerator.new()
var _wheel_radius := 0.3
var _horn_cooldown := 0.0

# Yakıt sistemi: 0% = tükenmiş, 100% = tam
var fuel := 100.0
var max_fuel := 100.0
var fuel_consumption_rate := 1.0 # birim sürede yakılan yakit miktarı
var is_running := true # motor çalışıyor mu?
var _fuel_label: Label3D = null

# Akıllı rota (3x3 kavşak ağı)
var _smart_routing := false
var _grid_coords: Array[float] = []
var _lane := 1.4
var _last_node := Vector2i(-999, -999)
var _target_node := Vector2i(-999, -999)
var _detour_nodes: Array[Vector2i] = []

# Tıkanıklık & geri manevra
var _stuck_time := 0.0
var _reverse_timer := 0.0
var _reroute_cooldown := 0.0
var _is_braking := false
var _is_reversing := false
var _turn_signal := 0 # -1 sol, 0 kapalı, 1 sağ
var _blink_t := 0.0

# Sollama
const OVERTAKE_SHIFT := 2.8
const OVERTAKE_HOLD_TIME := 4.2
var _overtake_offset := 0.0
var _overtake_target := 0.0
var _overtake_timer := 0.0
var _overtake_cooldown := 0.0

# Işık materyalleri
var _head_mat: StandardMaterial3D = null
var _brake_mat: StandardMaterial3D = null
var _rev_mat: StandardMaterial3D = null
var _sig_l_mat: StandardMaterial3D = null
var _sig_r_mat: StandardMaterial3D = null
var _head_beam: SpotLight3D = null
var _model_light_mats: Array[ShaderMaterial] = []
var _night_check_t := 0.0
var _night_factor := 0.0
var _last_light_state := ""
var city_goal := "steady"
## Trafik akışı gibi doğal hız dalgalanması: her araç kendi fazıyla hafif
## hızlanıp yavaşlar; tüm filonun aynı hızda robotik gitmesi engellenir.
var _pace_phase := 0.0
var _pace_speed := 0.1
var _lod_level := 0
var _local_recalc_timer := 0.0
var _city_vehicles: Array[Node3D] = []
var _city_pedestrians: Array[Node3D] = []

## Taksi yolculuğu: rota sonunda durur, ride_finished yayar ve kendini kaldırır.
signal ride_finished
var _one_shot := false

# Sürücü konuşma balonu
var _chat_label: Label3D = null
var _chat_timer := 0.0
var _chat_cooldown := 0.0
var _player_push_cooldown := 0.0
var _ped_block_time := 0.0
var _distance_update_t := 0.0
var _accum_delta := 0.0

func configure(points: Array, move_speed: float, seed: int = 0, start_t: float = 0.0) -> void:
	route.clear()
	for p in points:
		route.append(p)
	max_speed = maxf(move_speed, 0.5)
	_rng.seed = seed
	_driver_style = ["steady", "careful", "assertive"][posmod(seed, 3)]
	if name == "Bus":
		_driver_style = "careful"
	_accel = 6.0 if _driver_style == "careful" else (8.5 if _driver_style == "assertive" else 7.2)
	_brake = 13.0 if _driver_style == "careful" else (10.0 if _driver_style == "assertive" else 11.5)
	_chat_cooldown = _rng.randf_range(4.0, 12.0)
	_pace_phase = _rng.randf() * TAU
	_pace_speed = _rng.randf_range(0.05, 0.16)
	if route.size() >= 2:
		# Araçlar rotanın farklı noktalarından başlar; aynı noktada üst üste spawn olmaz.
		var scaled := clampf(start_t, 0.0, 0.9999) * float(route.size())
		var seg := int(scaled)
		var f := scaled - float(seg)
		global_position = route[seg].lerp(route[(seg + 1) % route.size()], f)
		global_position.y = 0.0
		_idx = (seg + 1) % route.size()
		var init_dir := route[_idx] - global_position
		init_dir.y = 0.0
		if init_dir.length_squared() > 0.001:
			rotation.y = atan2(init_dir.x, init_dir.z)
	_wheels.clear()
	for c in find_children("WheelPivot*", "Node3D", true, false):
		_wheels.append(c)
		# Tekerleğin gerçek yarıçapını ağdan oku (car: 0.28, bus: 0.42).
		if _wheel_radius <= 0.3:
			for m in c.find_children("*", "MeshInstance3D", true, false):
				if (m as MeshInstance3D).mesh is CylinderMesh:
					_wheel_radius = maxf(((m as MeshInstance3D).mesh as CylinderMesh).top_radius, 0.05)
					break
	_bind_lights()
	_ensure_chat_label()
	_ensure_fuel_label()

func enable_smart_routing(grid_coords: Array, lane: float = 1.4) -> void:
	_grid_coords.clear()
	for c in grid_coords:
		_grid_coords.append(float(c))
	_lane = lane
	_smart_routing = _grid_coords.size() >= 2
	if _smart_routing and route.size() >= 2:
		var prev_pt := route[posmod(_idx - 1, route.size())]
		_last_node = _nearest_grid_node(prev_pt)
		_target_node = _nearest_grid_node(route[_idx])

func configure_one_shot(points: Array, move_speed: float, seed: int = 0) -> void:
	configure(points, move_speed, seed, 0.0)
	_one_shot = true
	_smart_routing = false

func apply_city_goal(action: String) -> void:
	if action in ["steady", "careful"]:
		city_goal = action

func _bind_lights() -> void:
	var lights := get_node_or_null("VehicleLights")
	if lights == null:
		return
	var hl := lights.get_node_or_null("HeadlightL") as MeshInstance3D
	var bl := lights.get_node_or_null("BrakeLightL") as MeshInstance3D
	var rl := lights.get_node_or_null("ReverseLightL") as MeshInstance3D
	var sl := lights.get_node_or_null("SignalFL") as MeshInstance3D
	var sr := lights.get_node_or_null("SignalFR") as MeshInstance3D
	_head_mat = _extract_light_mat(hl)
	_brake_mat = _extract_light_mat(bl)
	_rev_mat = _extract_light_mat(rl)
	_sig_l_mat = _extract_light_mat(sl)
	_sig_r_mat = _extract_light_mat(sr)
	_head_beam = lights.get_node_or_null("HeadlightBeam") as SpotLight3D
	_model_light_mats.clear()
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for surface in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(surface) as ShaderMaterial
			if mat and mat.shader == preload("res://scripts/city_car_lights.gdshader"):
				_model_light_mats.append(mat)

func _extract_light_mat(mi: MeshInstance3D) -> StandardMaterial3D:
	if mi == null or mi.mesh == null:
		return null
	if mi.mesh is BoxMesh:
		return (mi.mesh as BoxMesh).material as StandardMaterial3D
	return null

func _ensure_chat_label() -> void:
	if _chat_label != null and is_instance_valid(_chat_label):
		return
	_chat_label = Label3D.new()
	_chat_label.name = "DriverChatLabel"
	_chat_label.position = Vector3(0.0, 3.65 if name == "Bus" else 2.25, 0.0)
	_chat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_chat_label.font_size = 24
	_chat_label.pixel_size = 0.0055
	_chat_label.modulate = Color(1.0, 0.96, 0.8)
	_chat_label.outline_size = 6
	_chat_label.outline_modulate = Color(0.08, 0.09, 0.12, 0.9)
	_chat_label.no_depth_test = false
	_chat_label.visible = false
	add_child(_chat_label)

func _ensure_fuel_label() -> void:
	if _fuel_label != null and is_instance_valid(_fuel_label):
		return
	_fuel_label = Label3D.new()
	_fuel_label.name = "FuelLabel"
	_fuel_label.position = Vector3(0.0, 5.0 if name == "Bus" else 3.0, 0.0)
	_fuel_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_fuel_label.font_size = 18
	_fuel_label.pixel_size = 0.0055
	_fuel_label.modulate = Color(1.0, 0.8, 0.1)
	_fuel_label.outline_size = 4
	_fuel_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.8)
	_fuel_label.visible = false
	add_child(_fuel_label)

func _update_fuel_label() -> void:
	if _fuel_label != null and is_instance_valid(_fuel_label):
		_fuel_label.text = "%1.0f%%" % fuel
		_fuel_label.visible = is_running or fuel < max_fuel

func _say(text: String, duration: float = 2.8) -> void:
	if _chat_label == null or not is_instance_valid(_chat_label):
		return
	_chat_label.text = text
	_chat_label.visible = true
	_chat_timer = duration

func set_ai_thinking(active: bool) -> void:
	_ensure_chat_label()
	if _chat_label == null or not is_instance_valid(_chat_label):
		return
	if active:
		if _chat_timer <= 0.0:
			_chat_label.text = "💭"
			_chat_label.visible = true
	elif _chat_label.text == "💭":
		_chat_label.visible = false
		_chat_label.text = ""

func _pick_line(tr_lines: Array, en_lines: Array) -> String:
	var pool: Array = en_lines if LanguageManager.lang == "en" else tr_lines
	if pool.is_empty():
		return ""
	return str(pool[_rng.randi_range(0, pool.size() - 1)])

func _nearest_grid_node(pos: Vector3) -> Vector2i:
	var best_x := 0
	var best_dx := INF
	var best_z := 0
	var best_dz := INF
	for i in _grid_coords.size():
		var dx := absf(pos.x - _grid_coords[i])
		if dx < best_dx:
			best_dx = dx
			best_x = i
		var dz := absf(pos.z - _grid_coords[i])
		if dz < best_dz:
			best_dz = dz
			best_z = i
	return Vector2i(best_x, best_z)

func _node_world_pos(node: Vector2i) -> Vector3:
	return Vector3(_grid_coords[node.x], 0.0, _grid_coords[node.y])

func _lane_waypoint(from_node: Vector2i, to_node: Vector2i) -> Vector3:
	var p := _node_world_pos(to_node)
	var d := _node_world_pos(to_node) - _node_world_pos(from_node)
	d.y = 0.0
	if d.length_squared() < 0.01:
		return p
	var right := d.normalized().cross(Vector3.UP)
	return p + right * _lane

func _valid_neighbors(node: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var max_i := _grid_coords.size() - 1
	var offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for off in offsets:
		var n: Vector2i = node + off
		if n.x >= 0 and n.x <= max_i and n.y >= 0 and n.y <= max_i:
			out.append(n)
	return out

func _edge_blocked_score(a: Vector2i, b: Vector2i) -> int:
	var pa := _node_world_pos(a)
	var pb := _node_world_pos(b)
	var dir := (pb - pa).normalized()
	var seg_len := pa.distance_to(pb)
	var count := 0
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var rel: Vector3 = v.global_position - pa
		rel.y = 0.0
		var proj := rel.dot(dir)
		if proj < -1.0 or proj > seg_len + 1.0:
			continue
		var perp := (rel - dir * proj).length()
		if perp < 2.6:
			count += 1
	return count

func _reroute_around_jam() -> bool:
	if not _smart_routing or _grid_coords.size() < 2:
		return false
	# Araç zaten _last_node -> _target_node şeridinde; yeni rota bu kavşaktan, aynı şeridin girişinden başlar.
	var start := _target_node
	var came_from := _last_node
	if came_from.x < 0 or start.x < 0:
		return false
	var blocked_b := _target_node
	var neighbors := _valid_neighbors(start)
	if neighbors.is_empty():
		return false

	# En az yoğun komşu sokaktan geçecek yeni hedef seç (geri dönüş ve tıkanık kenar hariç).
	var candidates: Array[Vector2i] = []
	for n in neighbors:
		if n == came_from or n == blocked_b:
			continue
		candidates.append(n)
	if candidates.is_empty():
		return false

	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _edge_blocked_score(start, a) < _edge_blocked_score(start, b)
	)
	var best_score := _edge_blocked_score(start, candidates[0])
	var best_pool: Array[Vector2i] = []
	for c in candidates:
		if _edge_blocked_score(start, c) <= best_score:
			best_pool.append(c)
	var chosen: Vector2i = best_pool[_rng.randi_range(0, best_pool.size() - 1)]

	# Yeni rota: önce kavşağa gelen şerit noktası, sonra seçilen sokağın sağ şeridi.
	var new_pts: Array[Vector3] = []
	new_pts.append(_lane_waypoint(came_from, start))
	new_pts.append(_lane_waypoint(start, chosen))
	var cur := start
	var nxt := chosen
	for _step in 3:
		var nexts := _valid_neighbors(nxt)
		nexts.erase(cur)
		if nexts.is_empty():
			break
		var pick: Vector2i = nexts[_rng.randi_range(0, nexts.size() - 1)]
		new_pts.append(_lane_waypoint(nxt, pick))
		cur = nxt
		nxt = pick

	route = new_pts
	_idx = 0
	_last_node = start
	_target_node = chosen
	_reroute_cooldown = _rng.randf_range(5.0, 9.0)
	return true

func _body_on_road(center: Vector3, fwd: Vector3) -> bool:
	var city := get_parent()
	if city == null or not city.has_method("_is_on_road"):
		return true
	var half_len := 3.9 if name == "Bus" else 2.3
	var half_w := 1.3 if name == "Bus" else 1.0
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	for along in [-1.0, 1.0]:
		for across in [-1.0, 1.0]:
			var corner: Vector3 = center + fwd * along * half_len + right * across * half_w
			if not city.call("_is_on_road", corner.x, corner.z):
				return false
	return true

func _is_rear_clear(forward: Vector3) -> bool:
	var right := forward.cross(Vector3.UP)
	var self_half := 3.9 if name == "Bus" else 2.3
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var behind := -offset.dot(forward)
		var lateral := absf(offset.dot(right))
		var other_half := 3.9 if v.name == "Bus" else 2.3
		if behind > 0.0 and behind < (self_half + other_half + 1.6) and lateral < 2.2:
			return false
	for p in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
		if not is_instance_valid(p):
			continue
		var offset: Vector3 = p.global_position - global_position
		offset.y = 0.0
		var behind := -offset.dot(forward)
		var lateral := absf(offset.dot(right))
		if behind > 0.0 and behind < (self_half + 2.2) and lateral < 2.2:
			return false
	return true

func _update_night_factor(delta: float) -> void:
	_night_check_t -= delta
	if _night_check_t > 0.0:
		return
	_night_check_t = 0.4
	var p := get_parent()
	if p and "city_time" in p:
		var ct := float(p.city_time)
		var elev := sin((ct - 0.25) * TAU)
		var day_f := clampf((elev + 0.18) / 0.4, 0.0, 1.0)
		_night_factor = 1.0 - day_f
	else:
		_night_factor = 0.0

func _update_lights(delta: float) -> void:
	_blink_t += delta
	var blink_on := fmod(_blink_t, 0.7) < 0.35
	var sig_l := _turn_signal < 0 and blink_on
	var sig_r := _turn_signal > 0 and blink_on
	var head_on := _night_factor > 0.25
	var state_key := "%d|%d|%d|%d|%d|%.1f" % [
		1 if head_on else 0,
		1 if _is_braking else 0,
		1 if _is_reversing else 0,
		1 if sig_l else 0,
		1 if sig_r else 0,
		_night_factor,
	]
	if state_key == _last_light_state:
		return
	_last_light_state = state_key

	for mat in _model_light_mats:
		mat.set_shader_parameter("head_on", head_on)
		mat.set_shader_parameter("braking", _is_braking)
		mat.set_shader_parameter("reversing", _is_reversing)
		mat.set_shader_parameter("signal_left", sig_l)
		mat.set_shader_parameter("signal_right", sig_r)
		mat.set_shader_parameter("night_factor", _night_factor)

	if _head_mat:
		_head_mat.emission_enabled = head_on
		if head_on:
			_head_mat.emission = Color(1.0, 0.96, 0.8)
			_head_mat.emission_energy_multiplier = 2.4 * _night_factor + 0.5
		else:
			_head_mat.emission_energy_multiplier = 0.0
	if _head_beam:
		_head_beam.visible = head_on
		_head_beam.light_energy = 2.2 * _night_factor if head_on else 0.0

	if _brake_mat:
		var tail_on := head_on or _is_braking
		_brake_mat.emission_enabled = tail_on
		if _is_braking:
			_brake_mat.albedo_color = Color(1.0, 0.12, 0.08)
			_brake_mat.emission = Color(1.0, 0.1, 0.06)
			_brake_mat.emission_energy_multiplier = 3.2
		elif head_on:
			_brake_mat.albedo_color = Color(0.75, 0.08, 0.06)
			_brake_mat.emission = Color(0.9, 0.08, 0.05)
			_brake_mat.emission_energy_multiplier = 0.85 * _night_factor
		else:
			_brake_mat.albedo_color = Color(0.55, 0.06, 0.06)
			_brake_mat.emission_energy_multiplier = 0.0

	if _rev_mat:
		_rev_mat.emission_enabled = _is_reversing
		if _is_reversing:
			_rev_mat.albedo_color = Color(1.0, 1.0, 1.0)
			_rev_mat.emission = Color(0.95, 0.98, 1.0)
			_rev_mat.emission_energy_multiplier = 3.0
		else:
			_rev_mat.albedo_color = Color(0.82, 0.86, 0.9)
			_rev_mat.emission_energy_multiplier = 0.0

	if _sig_l_mat:
		_sig_l_mat.emission_enabled = sig_l
		_sig_l_mat.emission = Color(1.0, 0.62, 0.05)
		_sig_l_mat.emission_energy_multiplier = 2.6 if sig_l else 0.0
	if _sig_r_mat:
		_sig_r_mat.emission_enabled = sig_r
		_sig_r_mat.emission = Color(1.0, 0.62, 0.05)
		_sig_r_mat.emission_energy_multiplier = 2.6 if sig_r else 0.0

func _finish_ride() -> void:
	_one_shot = false
	set_process(false)
	remove_from_group("city_vehicles")
	ride_finished.emit()
	queue_free()

func is_braking() -> bool:
	return _is_braking

func is_reversing() -> bool:
	return _is_reversing

func refuel(amount: float = 100.0) -> void:
	"""Araç park edildiğinde yakiti doldurur."""
	fuel = minf(max_fuel, fuel + amount)
	_update_fuel_label()

func push_from_player(_direction: Vector3, push_speed: float) -> void:
	if route.size() < 2 or _player_push_cooldown > 0.0:
		return
	var forward := route[_idx] - global_position
	forward.y = 0.0
	if forward.length_squared() < 0.01:
		forward = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	else:
		forward = forward.normalized()
	var distance := clampf(0.35 + push_speed * 0.2, 0.7, 1.5)
	var pushed_position := global_position + forward * distance
	if not _body_on_road(pushed_position, forward):
		return
	var right := forward.cross(Vector3.UP)
	var self_half := 3.9 if name == "Bus" else 2.3
	for vehicle in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.2):
		if vehicle == self or not is_instance_valid(vehicle):
			continue
		var offset: Vector3 = vehicle.global_position - pushed_position
		offset.y = 0.0
		var other_half := 3.9 if vehicle.name == "Bus" else 2.3
		if offset.dot(forward) > 0.0 and offset.dot(forward) < self_half + other_half + 0.4 \
				and absf(offset.dot(right)) < 2.2:
			return
	for walker in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.2):
		if not is_instance_valid(walker):
			continue
		var offset: Vector3 = walker.global_position - pushed_position
		offset.y = 0.0
		if offset.dot(forward) > 0.0 and offset.dot(forward) < self_half + 1.0 \
				and absf(offset.dot(right)) < 1.6:
			return
	global_position = pushed_position
	_current_speed = maxf(_current_speed, minf(max_speed * 0.45, push_speed * 0.5))
	_stuck_time = 0.0
	_reverse_timer = 0.0
	_is_reversing = false
	_is_braking = false
	_player_push_cooldown = 0.55
	_update_fuel_label()

func _process(delta: float) -> void:
	if route.size() < 2 or not is_inside_tree():
		return
	_accum_delta += delta
	var camera := get_viewport().get_camera_3d()
	var dist_sq := global_position.distance_squared_to(camera.global_position) if camera != null else 0.0
	_lod_level = 0 if dist_sq <= 900.0 else (1 if dist_sq <= 2500.0 else 2)
	var city_actor_far := _lod_level >= 2
	_distance_update_t -= delta
	if _lod_level > 0 and _distance_update_t > 0.0:
		return
	var step_delta := minf(_accum_delta, 0.12 if _lod_level < 2 else 0.16)
	_accum_delta = 0.0
	_distance_update_t = 0.0 if _lod_level == 0 else (0.05 if _lod_level == 1 else 0.15)
	delta = step_delta

	_player_push_cooldown = maxf(_player_push_cooldown - delta, 0.0)
	_update_night_factor(delta)
	_reroute_cooldown = maxf(_reroute_cooldown - delta, 0.0)
	_horn_cooldown = maxf(_horn_cooldown - delta, 0.0)
	_chat_cooldown = maxf(_chat_cooldown - delta, 0.0)

	# Yakıt yalnızca araç hareket ederken tüketilir.
	var current_velocity := Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * _current_speed
	var velocity_magnitude := current_velocity.length()

	if is_running and velocity_magnitude > 0.1:
		# Araç hareket ederken yakit tüket
		fuel = maxf(0.0, fuel - fuel_consumption_rate * delta)
	elif not is_running:
		# Motor kapalıysa yavaşlıca yakit artabilir veya tutabiliriz
		fuel = minf(max_fuel, fuel + 0.5 * delta)
	# Park halindeyken (velocity ≈ 0) ve motor çalışıyorsa yakıt tükenmez
	if _chat_timer > 0.0:
		_chat_timer -= delta
		if _chat_timer <= 0.0 and _chat_label:
			_chat_label.visible = false

	# Korna: önünde bir yaya/engel varsa çalar (H tuşu)
	if Input.is_key_pressed(KEY_H) and _horn_cooldown <= 0.0:
		var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var ahead_pos := global_position + fwd * 8.0
		var hit := false
		var actors := GroupCache.nodes_in_group(get_tree(), "city_pedestrians", 0.3)
		for actor in actors:
			if is_instance_valid(actor) and actor.global_position.distance_to(ahead_pos) < 6.0:
				hit = true
				break
		if not hit:
			actors = GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3)
			for actor in actors:
				if is_instance_valid(actor) and actor.global_position.distance_to(ahead_pos) < 6.0 and actor != self:
					hit = true
					break
		if hit:
			_horn_cooldown = 1.0
			SFX.play_2d(SFX.make_horn())
			_say("Bip bip! Biraz ilerleyelim.", 3.0)

	# Geri manevra aktifse güvenli şekilde geri çıkıp direksiyon kır
	if _reverse_timer > 0.0:
		var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var ahead_pos := global_position - fwd * (absf(_current_speed) * delta + 0.2)
		if _is_rear_clear(fwd) and _body_on_road(ahead_pos, fwd):
			_is_reversing = true
			_is_braking = false
			_turn_signal = 0
			_reverse_timer -= delta
			var rev_speed := minf(max_speed * 0.42, 2.2)
			_current_speed = move_toward(_current_speed, rev_speed, _accel * delta)
			global_position -= fwd * _current_speed * delta
			rotation.y += delta * 0.45
			for w in _wheels:
				var rev_spin := w.get_node_or_null("Spin") as Node3D
				if rev_spin:
					rev_spin.rotate_object_local(Vector3(0.0, 1.0, 0.0), delta * _current_speed / _wheel_radius)
			_update_lights(delta)
			return
		else:
			# Arkası dolu: geri manevrayı bitir ve fren yap
			_reverse_timer = 0.0
			_is_reversing = false
			_is_braking = true
			# Ani sıfırlama yerine normal fren eğrisiyle yavaşla.
			_current_speed = move_toward(_current_speed, 0.0, _brake * delta)
			_update_lights(delta)
			return
	_is_reversing = false

	var target := route[_idx]
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	var arrive_dist := 1.4 if name == "Bus" else 1.0
	if dist < arrive_dist:
		if _one_shot and _idx == route.size() - 1:
			_finish_ride()
			return
		if _smart_routing:
			_last_node = _target_node
		_idx = posmod(_idx + 1, route.size())
		target = route[_idx]
		if _smart_routing:
			_target_node = _nearest_grid_node(target)
		to = target - global_position
		to.y = 0.0
		dist = to.length()
	if dist < 0.05:
		return
	var dir := to / dist

	# Köşe/geçiş noktası yakınında yavaşla ve dönüş sinyalini yak
	var next := route[posmod(_idx + 1, route.size())]
	var turn_dir := (next - target)
	turn_dir.y = 0.0
	var turn_norm := turn_dir.normalized() if turn_dir.length_squared() > 0.001 else dir
	var turn_sharpness := absf(dir.dot(turn_norm))
	var style_limit := 0.92 if _driver_style == "careful" else (1.12 if _driver_style == "assertive" else 1.02)
	_pace_phase += delta * _pace_speed
	var pace := 1.0 + 0.05 * sin(_pace_phase) + 0.03 * sin(_pace_phase * 2.63 + 1.7)
	var target_speed := max_speed * style_limit * pace * (0.8 if city_goal == "careful" else 1.0)
	# Otobüs daha uzun ve geniş bir yay ile döner: erken dönüş, düşük direksiyon ve yaw hızı.
	var is_bus := name == "Bus"
	var max_steer := 0.34 if is_bus else 0.52
	var turn_start_near := 12.0 if is_bus else 8.0
	var turn_start_sharp := 9.0 if is_bus else 6.0
	_turn_signal = 0
	var steer_angle := 0.0
	if turn_sharpness < 0.5:
		# Keskin dönüşte tüm hızı kesmek yerine dönüş açısına göre akıp dön.
		target_speed = minf(target_speed, max_speed * (0.62 if is_bus else 0.55))
		if dist < turn_start_near:
			_turn_signal = 1 if dir.cross(turn_norm).y < 0.0 else -1
			steer_angle = -0.45 * float(_turn_signal) # araç +Z'ye bakar; pozitif direksiyon sola (+X) kırar
	elif turn_sharpness < 0.8:
		target_speed = minf(target_speed, max_speed * 0.82)
		if dist < turn_start_sharp:
			_turn_signal = 1 if dir.cross(turn_norm).y < 0.0 else -1
			steer_angle = -0.28 * float(_turn_signal)
	# Sürüş yönü ile hedef yön arasındaki açıya göre de hafif direksiyon kır.
	var yaw_diff := angle_difference(rotation.y, atan2(dir.x, dir.z))
	if absf(yaw_diff) > 0.05:
		steer_angle += yaw_diff * 0.65
	steer_angle = clampf(steer_angle, -max_steer, max_steer)

	_local_recalc_timer -= delta
	var traffic_refresh := _local_recalc_timer <= 0.0
	if traffic_refresh:
		_local_recalc_timer = 0.08 if _lod_level == 0 else (0.15 if _lod_level == 1 else 0.3)
		_city_vehicles.clear()
		_city_pedestrians.clear()
		for vehicle in ([] if _one_shot else GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3)):
			if vehicle != self and is_instance_valid(vehicle):
				_city_vehicles.append(vehicle)
		for pedestrian in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
			if is_instance_valid(pedestrian):
				_city_pedestrians.append(pedestrian)

	# Çarpışma kaçınma: önümüzdeki, aynı şeritteki ve kavşakta kesişen araçlar.
	var forward := dir
	var right := forward.cross(Vector3.UP)
	var speed_limit := max_speed
	var safe_distance := INF
	var blocked_by_vehicle := false
	var blocked_by_ped := false
	var blocked_by_signal := false
	# Trafik ışığı kontrolü: kırmızı/sarı ışıkta kavşak önünde dur.
	# Tek seferlik taksiler (kozmetik) ışık ve araç kontrolünü atlar; trafik kilitlenmez.
	for sig in ([] if _one_shot else GroupCache.nodes_in_group(get_tree(), "city_traffic_signals", 0.3)):
		if is_instance_valid(sig) and sig.has_method("vehicle_must_stop"):
			# Kavşak öncesi dur mesafesi, hıza göre biraz uzatılır (ani fren yığılmasın).
			var signal_stop_dist := 6.0 + maxf(0.0, _current_speed - 5.0) * 0.35
			if bool(sig.call("vehicle_must_stop", self, forward, signal_stop_dist)):
				speed_limit = 0.0
				blocked_by_vehicle = true
				blocked_by_signal = true
				break
	# Takip mesafesi gövde uzunluklarına ve hıza göre: araçlar birbirine giremez.
	var self_half := 3.9 if name == "Bus" else 2.3
	for v in _city_vehicles:
		if v == self or not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var v_forward := Vector3(sin(v.rotation.y), 0.0, cos(v.rotation.y))
		var ahead := offset.dot(forward)
		var lateral := absf(offset.dot(right))
		var crossing := v_forward.dot(forward) < 0.3
		# Kavşak kesişimini takip freninden ayrı tut; aksi halde karşıdan gelen araç gereksiz durur.
		# Kavşak içindeki araç gibsem mesafeye göre güçlü yavaşla; araç tam
		# önümdeyse neredeyse dur — iki araç kavşakta iç içe geçmez.
		if crossing and ahead > -2.5 and ahead < 3.5 and lateral < 2.3:
			var cross_lim := max_speed * clampf((ahead + 0.5) / 4.0, 0.06, 0.6)
			if cross_lim < speed_limit:
				speed_limit = cross_lim
		var lead_half := 3.9 if v.name == "Bus" else 2.3
		var min_gap := self_half + lead_half + 0.8
		# Karşı yöndeki araçlarla takip mesafesi uygulama (farklı şerit).
		if crossing:
			if ahead > 6.0:
				continue
			continue
		if ahead <= 0.2 or ahead > min_gap + _current_speed * 0.6 + 1.5:
			continue
		if lateral > 2.2:
			continue
		var available_gap := maxf(0.0, ahead - min_gap)
		safe_distance = minf(safe_distance, available_gap)
		# Frenleme mesafesine göre hız sınırı; önceki dar doğrusal aralık
		# araçların neredeyse tam hızdan aniden dur-kalk yapmasına yol açıyordu.
		var veh_lim := sqrt(2.0 * _brake * available_gap)
		if veh_lim < speed_limit:
			speed_limit = veh_lim
			if veh_lim < max_speed * 0.35:
				blocked_by_vehicle = true

	for p in _city_pedestrians:
		if not is_instance_valid(p):
			continue
		var offset: Vector3 = p.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(forward)
		if ahead <= 0.0 or ahead > self_half + 5.0:
			continue
		if absf(offset.dot(right)) > (1.9 if name == "Bus" else 1.5):
			continue
		# Yaya bize doğru yürüyorsa daha erken ve daha güçlü fren yap.
		var closing := 1.0
		if p.has_method("current_velocity"):
			var pv = p.call("current_velocity")
			if pv is Vector3:
				closing = clampf(1.0 - (pv as Vector3).dot(forward) * 0.25, 0.5, 1.5)
		var stop_distance := self_half + 0.8
		safe_distance = minf(safe_distance, maxf(0.0, ahead - stop_distance))
		# Yaya yavaşlasın/geçsin diye aracı durdurup kilitlemek yerine yumuşak
		# yavaşla; yaya geçtikten sonra araç hemen hızlanır.
		var brake_gap := stop_distance + maxf(1.0, _current_speed * closing)
		var ped_lim := max_speed * clampf((ahead - stop_distance) / (brake_gap - stop_distance), 0.0, 1.0)
		if ped_lim < speed_limit:
			speed_limit = ped_lim
			if ped_lim < max_speed * 0.35:
				blocked_by_ped = true

	target_speed = minf(target_speed, speed_limit)

	# Takip mesafesi iyice kapandıysa ("takıldı") da sollama adayı sayılır;
	# sol şerit gerçekten boşsa (_can_overtake_left) manevra yapılır.
	var tailgating := safe_distance < 3.5 and _current_speed > 0.8

	# Sollama kararı: önünde yavaş/duran araç varsa ve sol şerit boşsa sola geç
	# Sollama süreleri kısaltıldı; araçlar uzun süre sol şeritte kalıp trafiği
	# yavaşlatmaz.
	_overtake_cooldown = maxf(_overtake_cooldown - delta, 0.0)
	if _overtake_timer > 0.0:
		_overtake_timer = maxf(_overtake_timer - delta, 0.0)
		if _overtake_timer <= 0.0:
			if _right_lane_busy(forward, right):
				# Sollanan araç hâlâ kendi şeridimizde önümüzde; sollamayı uzat.
				_overtake_timer = 0.8
			elif (blocked_by_vehicle or tailgating) and _can_overtake_left(forward, right):
				_overtake_timer = 1.0
			else:
				_overtake_target = 0.0
	if (not is_bus and not _one_shot and (blocked_by_vehicle or tailgating) \
			and not blocked_by_signal and not blocked_by_ped
			and turn_sharpness >= 0.8 and _overtake_target == 0.0 and _overtake_cooldown <= 0.0
			and _can_overtake_left(forward, right)):
		_overtake_target = -OVERTAKE_SHIFT
		_overtake_timer = OVERTAKE_HOLD_TIME * 0.75
		_overtake_cooldown = 3.2
		_turn_signal = -1
	elif _overtake_target < -0.1:
		_turn_signal = -1
		# Sollama sırasında sol şerit dolarsa kendi şeridine erken dön.
		if _overtake_offset < -0.5 and not _can_overtake_left(forward, right):
			_overtake_target = 0.0

	# Yaya yol verirken arada nazik kısa mesaj
	if blocked_by_ped and _current_speed < 0.8 and _chat_cooldown <= 0.0 and _rng.randf() < 0.35:
		_say(_pick_line(DRIVER_YIELD_TR, DRIVER_YIELD_EN), 2.4)
		_chat_cooldown = _rng.randf_range(10.0, 18.0)

	# Yaya yüzünden uzun süre bekleyen araç kornaya sarılır; gerçek hayatta
	# olduğu gibi önce uyarı, hâlâ geçilmiyorsa tekrar.
	if blocked_by_ped and _current_speed < 0.6:
		_ped_block_time += delta
		if _ped_block_time > 2.8 and _horn_cooldown <= 0.0:
			_horn_cooldown = 3.5
			_ped_block_time = 0.0
			SFX.play_2d(SFX.make_horn())
			_say(_pick_line(DRIVER_YIELD_TR, DRIVER_YIELD_EN), 2.4)
	else:
		_ped_block_time = maxf(_ped_block_time - delta * 2.0, 0.0)

	# Tıkanıklık tespiti -> alternatif rota arama & geri manevra
	if blocked_by_vehicle and _current_speed < 0.45 and target_speed < max_speed * 0.4:
		_stuck_time += delta
		if _smart_routing and _stuck_time >= 1.0 and _reroute_cooldown <= 0.0:
			var rerouted := _reroute_around_jam()
			if rerouted:
				_stuck_time = 0.0
				var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
				if _is_rear_clear(fwd):
					_reverse_timer = _rng.randf_range(1.1, 1.65)
					_current_speed = move_toward(_current_speed, 0.0, _brake * delta)
					if _chat_cooldown <= 0.0:
						_say(_pick_line(DRIVER_JAM_TR, DRIVER_JAM_EN), 3.0)
						_chat_cooldown = _rng.randf_range(8.0, 14.0)
				else:
					if _chat_cooldown <= 0.0:
						_say(_pick_line(DRIVER_REROUTE_TR, DRIVER_REROUTE_EN), 2.8)
						_chat_cooldown = _rng.randf_range(8.0, 14.0)
				_update_lights(delta)
				return
	else:
		_stuck_time = maxf(_stuck_time - delta * 1.5, 0.0)

	# Hızlanma / frenleme ve fren lambası durumu
	var prev_speed := _current_speed
	if _current_speed < target_speed:
		_current_speed = minf(_current_speed + _accel * delta, target_speed)
	else:
		_current_speed = maxf(_current_speed - _brake * delta, target_speed)
	_is_braking = (_current_speed < prev_speed - 0.04) or (target_speed < 0.35 and (blocked_by_vehicle or blocked_by_ped)) or (_current_speed < 0.2 and target_speed < 0.5)

	var travel := minf(minf(_current_speed * delta, dist), safe_distance)
	if delta > 0.0 and travel < _current_speed * delta:
		_current_speed = travel / delta
		_is_braking = true
	var prev_overtake := _overtake_offset
	_overtake_offset = move_toward(_overtake_offset, _overtake_target, delta * 3.2)
	var lateral_step := _overtake_offset - prev_overtake
	var next_position := global_position + dir * travel + right * lateral_step
	if not _body_on_road(next_position, dir):
		next_position = global_position + dir * travel
		_overtake_offset = prev_overtake
		if _overtake_target < 0.0:
			_overtake_target = 0.0
			_overtake_timer = 0.0
	if not _body_on_road(next_position, dir):
		_current_speed = move_toward(_current_speed, 0.0, _brake * delta)
		_is_braking = true
		_stuck_time += delta
		_update_lights(delta)
		return
	global_position = next_position
	var steer_dir := dir
	if absf(_overtake_target - _overtake_offset) > 0.05:
		steer_dir = (dir + right * clampf((_overtake_target - _overtake_offset) * 0.45, -0.4, 0.4)).normalized()
	var target_yaw := atan2(steer_dir.x, steer_dir.z)
	# Dönüşte daha çevik dönüş: yaw_rate artırıldı, dönerken yavaşlamayı azalt.
	var corner_assist := 1.0 if turn_sharpness >= 0.8 else (1.35 if turn_sharpness >= 0.5 else 1.6)
	var yaw_speed := delta * _yaw_rate * corner_assist * (0.55 + 0.45 * turn_sharpness) * (0.7 if is_bus else 1.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(yaw_speed, 0.0, 1.0))
	# Ön tekerlekler yalnızca direksiyon pivotunda döner; dönme (spin) iç düğümde kalır.
	for w in _wheels:
		if w.position.z > 0.2:
			w.rotation.y = lerp_angle(w.rotation.y, steer_angle, clampf(delta * 6.0, 0.0, 1.0))
		var spin := w.get_node_or_null("Spin") as Node3D
		if spin:
			spin.rotate_object_local(Vector3(0.0, 1.0, 0.0), -delta * _current_speed / _wheel_radius)
	_update_lights(delta)

## Sollama bitip kendi şeridimize dönerken o şerit gerçekten boş mu?
## Aynı şerit hattında (sağ-sol ±1.3 m) önümüzde araç varsa dönmek riskli.
func _right_lane_busy(forward: Vector3, right: Vector3) -> bool:
	for v in _city_vehicles:
		if v == self or not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(forward)
		if ahead <= 0.5 or ahead > 14.0:
			continue
		if absf(offset.dot(right)) < 1.3:
			return true
	return false

func _can_overtake_left(forward: Vector3, right: Vector3) -> bool:
	var test_pos := global_position - right * OVERTAKE_SHIFT + forward * 3.0
	if not _body_on_road(test_pos, forward):
		return false
	for v in _city_vehicles:
		if v == self or not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(forward)
		var lateral := offset.dot(right)
		# Sol şerit (-OVERTAKE_SHIFT civarı) ön ve arka tarafta boş olmalı
		if ahead > -4.5 and ahead < 16.0 and absf(lateral + OVERTAKE_SHIFT) < 2.1:
			return false
	return true
