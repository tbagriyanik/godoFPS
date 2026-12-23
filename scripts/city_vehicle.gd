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
var _traffic_wait_time := 0.0
var _horn_response_time := 0.0
var _horn_response_cooldown := 0.0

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
var _reverse_elapsed := 0.0
var _reroute_cooldown := 0.0
var _is_braking := false
var _is_reversing := false
var _turn_signal := 0 # -1 sol, 0 kapalı, 1 sağ
var _blink_t := 0.0

# Sollama
const OVERTAKE_SHIFT := 2.8
## Eve dönüş NPC'sinin konumu (city_world.gd _build_return_npc) ve sollamanın yasak yarıçapı.
const RETURN_NPC_POS := Vector3(12.0, 0.0, 12.0)
const RETURN_NPC_CLEAR_RADIUS := 12.0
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
var _horn_indicator_timer := 0.0
var _horn_indicator_visible := false
var _horn_speaker_node: Node3D = null
var city_goal := "steady"
## Trafik akışı gibi doğal hız dalgalanması: her araç kendi fazıyla hafif
## hızlanıp yavaşlar; tüm filonun aynı hızda robotik gitmesi engellenir.
var _pace_phase := 0.0
var _pace_speed := 0.1
var _lod_level := 0
var _local_recalc_timer := 0.0

# Kavşak çakışma önlemi: aynı kavşaktaki çapraz trafiği takip eder.
var _in_intersection_key := ""
var _intersection_wait_t := 0.0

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

## Korna çalan aracın üstünde kısa süreli hoparlör simgesi gösterir.
func _ensure_horn_indicator() -> void:
	if _horn_speaker_node != null and is_instance_valid(_horn_speaker_node):
		return
	_horn_speaker_node = Label3D.new()
	_horn_speaker_node.name = "HornSpeaker"
	_horn_speaker_node.text = "📢"
	_horn_speaker_node.position = Vector3(0.0, 4.6 if name == "Bus" else 3.1, 0.0)
	_horn_speaker_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_horn_speaker_node.font_size = 64
	_horn_speaker_node.pixel_size = 0.0035
	_horn_speaker_node.modulate = Color(1.0, 0.82, 0.25)
	_horn_speaker_node.outline_size = 10
	_horn_speaker_node.outline_modulate = Color(0.15, 0.1, 0.0, 0.9)
	_horn_speaker_node.no_depth_test = false
	_horn_speaker_node.visible = false
	add_child(_horn_speaker_node)

func _show_horn_indicator() -> void:
	_ensure_horn_indicator()
	_horn_indicator_visible = true
	_horn_indicator_timer = 1.6
	if _horn_speaker_node != null and is_instance_valid(_horn_speaker_node):
		_horn_speaker_node.visible = true

func _update_horn_indicator(delta: float) -> void:
	if not _horn_indicator_visible:
		return
	_horn_indicator_timer -= delta
	if _horn_indicator_timer <= 0.0:
		_horn_indicator_visible = false
		if _horn_speaker_node != null and is_instance_valid(_horn_speaker_node):
			_horn_speaker_node.visible = false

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

func _intersection_key(pos: Vector3) -> String:
	if _grid_coords.is_empty():
		return ""
	var city := get_parent()
	var half := 4.5
	if city != null:
		var road_width: Variant = city.get("CITY_ROAD_WIDTH")
		if road_width != null:
			half = float(road_width) * 0.5
	var best_x := -1
	var best_z := -1
	var best_d := INF
	for i in _grid_coords.size():
		var sx := _grid_coords[i]
		for j in _grid_coords.size():
			var sz := _grid_coords[j]
			var d := pos.distance_to(Vector3(sx, 0.0, sz))
			if d < best_d:
				best_d = d
				best_x = sx
				best_z = sz
	if best_d > half * 1.4:
		return ""
	return "%d:%d" % [int(best_x), int(best_z)]

func _is_intersection_occupied(forward: Vector3) -> bool:
	var key := _intersection_key(global_position)
	if key == "":
		return false
	var self_fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var v_key := _intersection_key(v.global_position)
		if v_key != key:
			continue
		var v_fwd := Vector3(sin(v.rotation.y), 0.0, cos(v.rotation.y))
		# Aynı yönde giden araçlar takip mesafesiyle çözülür; sadece çapraz trafik durdurur.
		if absf(self_fwd.dot(v_fwd)) > 0.7:
			continue
		return true
	return false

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

func push_from_player(direction: Vector3, push_speed: float) -> void:
	if route.size() < 2 or _player_push_cooldown > 0.0:
		return
	var route_forward := route[_idx] - global_position
	route_forward.y = 0.0
	if route_forward.length_squared() < 0.01:
		route_forward = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	else:
		route_forward = route_forward.normalized()
	# İtme rota ekseni boyunca olur; oyuncu aracı önünden itiyorsa geri,
	# arkasından itiyorsa ileri kayar. Yana itmeler rotayı bozmasın diye
	# en yakın eksen yönü seçilir.
	var push_dir := direction
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.01:
		push_dir = route_forward
	else:
		push_dir = push_dir.normalized()
	var forward := route_forward if push_dir.dot(route_forward) >= -0.2 else -route_forward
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

	# Sabit fizik alt-adımı: hiçbir araç bir karede 0.05 s'den fazla integratesi yapmaz,
	# böylece hızlı araçlar birbirinin içinde geçemez (tünel yanı önlenir).
	var remaining := _accum_delta
	_accum_delta = 0.0
	var step_cap := 0.05
	while remaining > 0.0:
		var step := minf(remaining, step_cap)
		remaining -= step
		_move_step(step)

	# Cooldownlar tüm delta üzerinden azaltılır.
	_player_push_cooldown = maxf(_player_push_cooldown - delta, 0.0)
	_update_night_factor(delta)
	_reroute_cooldown = maxf(_reroute_cooldown - delta, 0.0)
	_horn_cooldown = maxf(_horn_cooldown - delta, 0.0)
	_horn_response_time = maxf(_horn_response_time - delta, 0.0)
	_horn_response_cooldown = maxf(_horn_response_cooldown - delta, 0.0)
	_chat_cooldown = maxf(_chat_cooldown - delta, 0.0)

	if _chat_timer > 0.0:
		_chat_timer -= delta
		if _chat_timer <= 0.0 and _chat_label:
			_chat_label.visible = false
	_update_horn_indicator(delta)

	_update_lights(delta)

## Her fizik alt-adımı: rotayı izler, çarpışmadan kaçınır, hareket eder.
func _move_step(step: float) -> void:
	if route.size() < 2:
		return

	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var right := forward.cross(Vector3.UP)
	var is_bus := name == "Bus"
	var self_half := 3.9 if is_bus else 2.3
	var self_w := 1.3 if is_bus else 1.0

	# Yakıt yalnızca hareket ederken tüketilir.
	if is_running and _current_speed > 0.1:
		fuel = maxf(0.0, fuel - fuel_consumption_rate * step)
	elif not is_running:
		fuel = minf(max_fuel, fuel + 0.5 * step)

	# Geri manevra: güvenliyse geri çıkar, değilse frenler.
	if _reverse_timer > 0.0:
		if _is_rear_clear(forward) and _body_on_road(global_position - forward * (_current_speed * step + 0.2), forward):
			_is_reversing = true
			_is_braking = false
			_turn_signal = 0
			_reverse_timer -= step
			_reverse_elapsed += step
			var rev_speed := minf(max_speed * 0.42, 2.2)
			_current_speed = move_toward(_current_speed, rev_speed, _accel * step)
			global_position -= forward * _current_speed * step
			# Geri manevrada direksiyon yalnızca ilk ~0.9 sn kırılır; araç
			# yolda çapraz kalmasın, kalan sürede düz geri çıkar.
			if _reverse_elapsed < 0.9:
				rotation.y += step * 0.45
			for w in _wheels:
				var rev_spin := w.get_node_or_null("Spin") as Node3D
				if rev_spin:
					rev_spin.rotate_object_local(Vector3(0.0, 1.0, 0.0), step * _current_speed / _wheel_radius)
			return
		else:
			_reverse_timer = 0.0
			_is_reversing = false
			_is_braking = true
			_current_speed = move_toward(_current_speed, 0.0, _brake * step)
			return
	_is_reversing = false

	# Rota hedefi.
	var target := route[_idx]
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	var arrive_dist := 1.4 if is_bus else 1.0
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

	# Köşe yakınında yavaşla ve dönüş sinyali.
	var next := route[posmod(_idx + 1, route.size())]
	var turn_dir := (next - target)
	turn_dir.y = 0.0
	var turn_norm := turn_dir.normalized() if turn_dir.length_squared() > 0.001 else dir
	var turn_sharpness := absf(dir.dot(turn_norm))
	var style_limit := 0.92 if _driver_style == "careful" else (1.12 if _driver_style == "assertive" else 1.02)
	_pace_phase += step * _pace_speed
	var pace := 1.0 + 0.05 * sin(_pace_phase) + 0.03 * sin(_pace_phase * 2.63 + 1.7)
	var target_speed := max_speed * style_limit * pace * (0.8 if city_goal == "careful" else 1.0)
	var max_steer := 0.34 if is_bus else 0.52
	var turn_start_near := 12.0 if is_bus else 8.0
	var turn_start_sharp := 9.0 if is_bus else 6.0
	_turn_signal = 0
	var steer_angle := 0.0
	if turn_sharpness < 0.5:
		target_speed = minf(target_speed, max_speed * (0.62 if is_bus else 0.55))
		if dist < turn_start_near:
			_turn_signal = 1 if dir.cross(turn_norm).y < 0.0 else -1
			steer_angle = -0.45 * float(_turn_signal)
	elif turn_sharpness < 0.8:
		target_speed = minf(target_speed, max_speed * 0.82)
		if dist < turn_start_sharp:
			_turn_signal = 1 if dir.cross(turn_norm).y < 0.0 else -1
			steer_angle = -0.28 * float(_turn_signal)
	var yaw_diff := angle_difference(rotation.y, atan2(dir.x, dir.z))
	if absf(yaw_diff) > 0.05:
		steer_angle += yaw_diff * 0.65
	steer_angle = clampf(steer_angle, -max_steer, max_steer)

	# ---------------- Çarpışma kaçınma ----------------
	var speed_limit := max_speed
	var safe_distance := INF
	var blocked_by_vehicle := false
	var blocked_by_ped := false
	var blocked_by_signal := false

	# Trafik ışığı: kırmızı/sarı/yaya fazında kavşak önünde dur.
	for sig in ([] if _one_shot else GroupCache.nodes_in_group(get_tree(), "city_traffic_signals", 0.3)):
		if is_instance_valid(sig) and sig.has_method("vehicle_must_stop"):
			var signal_stop_dist := 6.0 + maxf(0.0, _current_speed - 5.0) * 0.35
			if bool(sig.call("vehicle_must_stop", self, dir, signal_stop_dist)):
				speed_limit = 0.0
				blocked_by_vehicle = true
				blocked_by_signal = true
				break

	# Kavşak kutu meşguliyeti: aynı kavşaktaki çapraz trafik durdurur.
	var cur_key := _intersection_key(global_position)
	var at_intersection := cur_key != ""
	if at_intersection:
		if cur_key != _in_intersection_key:
			_in_intersection_key = cur_key
			_intersection_wait_t = 0.0
		if _is_intersection_occupied(dir):
			speed_limit = 0.0
			blocked_by_vehicle = true
		_intersection_wait_t += step
	else:
		_in_intersection_key = ""
		_intersection_wait_t = 0.0

	# Diğer araçlarla takip mesafesi ve çarpışma önleme.
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var v_forward := Vector3(sin(v.rotation.y), 0.0, cos(v.rotation.y))
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(dir)
		var lateral := absf(offset.dot(right))
		var lead_half := 3.9 if v.name == "Bus" else 2.3
		var other_w := 1.3 if v.name == "Bus" else 1.0

		# Fiziksel çarpışma (gövdeler üst üste): kesin dur. Sadece kendi
		# karesi içinde önde veya yan yana olan araç engeller; arkadakinden
		# ileriye gitmek engellenmemeli.
		if ahead > -1.0 and ahead < self_half + lead_half and lateral < self_w + other_w:
			speed_limit = 0.0
			blocked_by_vehicle = true
			continue

		# Aynı yönde önde olan araç: dinamik takip mesafesi.
		if ahead > 0.0 and v_forward.dot(dir) > 0.7 and lateral < max(self_w, other_w) + 1.0:
			var min_gap := self_half + lead_half + 0.8
			var dynamic_gap := min_gap * clampf(_current_speed / maxf(max_speed, 0.1), 0.8, 2.0)
			if ahead < dynamic_gap:
				var available_gap := maxf(0.0, ahead - dynamic_gap)
				safe_distance = minf(safe_distance, available_gap)
				var veh_lim := sqrt(2.0 * _brake * maxf(0.0, available_gap))
				if veh_lim < speed_limit:
					speed_limit = veh_lim
					if veh_lim < max_speed * 0.35:
						blocked_by_vehicle = true
			continue

		# Çapraz yönde çok yakınsa: hafif yavaşla (kavşak yakınındaki çapraz trafik).
		if ahead > -2.5 and ahead < 3.5 and lateral < 2.3 and v_forward.dot(dir) < 0.7:
			var cross_lim := max_speed * clampf((ahead + 0.5) / 4.0, 0.06, 0.6)
			if cross_lim < speed_limit:
				speed_limit = cross_lim

	# Yayalar: önünde yavaşla, dur.
	for p in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
		if not is_instance_valid(p):
			continue
		var offset: Vector3 = p.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(dir)
		if ahead <= 0.0 or ahead > self_half + 5.0:
			continue
		if absf(offset.dot(right)) > (1.9 if is_bus else 1.5):
			continue
		var stop_distance := self_half + 0.8
		safe_distance = minf(safe_distance, maxf(0.0, ahead - stop_distance))
		var closing := 1.0
		if p.has_method("current_velocity"):
			var pv = p.call("current_velocity")
			if pv is Vector3:
				closing = clampf(1.0 - (pv as Vector3).dot(dir) * 0.25, 0.5, 1.5)
		var brake_gap := stop_distance + maxf(1.0, _current_speed * closing)
		var ped_lim := max_speed * clampf((ahead - stop_distance) / maxf(brake_gap - stop_distance, 0.001), 0.0, 1.0)
		if ped_lim < speed_limit:
			speed_limit = ped_lim
			if ped_lim < max_speed * 0.35:
				blocked_by_ped = true

	# Korna sonrası öndeki araçlar biraz ilerler; ama sinyal veya dolu
	# kavşak kontrolü korna tepkisiyle ezilmez.
	if _horn_response_time > 0.0 and not blocked_by_signal and cur_key == "":
		speed_limit = maxf(speed_limit, max_speed * 0.38)
	target_speed = minf(target_speed, speed_limit)

	# Sollama: engel varsa, sol şerit boşsa, kavşakta değilse sola geç.
	var tailgating := safe_distance < 3.5 and _current_speed > 0.8
	var speed_difference_factor := 1.0
	if _current_speed > 6.0:
		speed_difference_factor = 0.8
	elif _current_speed > 4.0:
		speed_difference_factor = 0.9
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var v_offset: Vector3 = v.global_position - global_position
		v_offset.y = 0.0
		if v_offset.dot(dir) > 0.0 and v_offset.dot(dir) < 20.0:
			var v_speed: float = v._current_speed
			var speed_diff := _current_speed - v_speed
			if absf(speed_diff) > 1.0:
				speed_difference_factor *= 0.9

	_overtake_cooldown = maxf(_overtake_cooldown - step, 0.0)
	if _overtake_timer > 0.0:
		_overtake_timer = maxf(_overtake_timer - step, 0.0)
		if _overtake_timer <= 0.0:
			if _right_lane_busy(dir, right):
				_overtake_timer = 0.8
			elif (blocked_by_vehicle or tailgating) and _can_overtake_left(dir, right) \
					and cur_key == "" and speed_difference_factor > 0.7:
				_overtake_timer = 1.0
			else:
				_overtake_target = 0.0
	if (not is_bus and not _one_shot and (blocked_by_vehicle or tailgating) \
			and not blocked_by_signal and not blocked_by_ped
			and turn_sharpness >= 0.8 and cur_key == ""
			and _overtake_target == 0.0 and _overtake_cooldown <= 0.0
			and speed_difference_factor > 0.7
			and _can_overtake_left(dir, right)):
		_overtake_target = -OVERTAKE_SHIFT
		_overtake_timer = OVERTAKE_HOLD_TIME * 0.75
		_overtake_cooldown = 3.2
		_turn_signal = -1
	elif _overtake_target < -0.1:
		_turn_signal = -1
		if _overtake_offset < -0.5 and not _can_overtake_left(dir, right):
			_overtake_target = 0.0

	# Yaya engeli ile sohbet / korna.
	if blocked_by_ped and _current_speed < 0.8 and _chat_cooldown <= 0.0 and _rng.randf() < 0.35:
		_say(_pick_line(DRIVER_YIELD_TR, DRIVER_YIELD_EN), 2.4)
		_chat_cooldown = _rng.randf_range(10.0, 18.0)
	if blocked_by_ped and _current_speed < 0.6:
		_ped_block_time += step
		if _ped_block_time > 2.8 and _horn_cooldown <= 0.0:
			_horn_cooldown = 3.5
			_ped_block_time = 0.0
			SFX.play_3d_at(SFX.make_horn(), global_position + Vector3(0.0, 1.0, 0.0), 20.0, 9.0)
			_show_horn_indicator()
			_notify_nearby_traffic_horn()
			_say(_pick_line(DRIVER_YIELD_TR, DRIVER_YIELD_EN), 2.4)
	else:
		_ped_block_time = maxf(_ped_block_time - step * 2.0, 0.0)

	# Tıkanıklık tespiti -> alternatif rota / geri manevra.
	var is_stuck := blocked_by_vehicle and _current_speed < 0.8 and target_speed < max_speed * 0.5
	is_stuck = is_stuck or (blocked_by_signal and _intersection_wait_t > 2.0)
	if is_stuck:
		_stuck_time += step
		if _stuck_time >= 0.5 and _reroute_cooldown <= 0.0:
			var rerouted := false
			if _smart_routing:
				rerouted = _reroute_around_jam()
			# Reroute başarısız olsa bile uzun süre kilitli kalan araç pes etmez;
			# arkası açıksa geri çıkıp trafiği kendi kendine açar.
			var desperate := not _smart_routing or _stuck_time > 6.0
			if (rerouted or desperate) and _is_rear_clear(forward):
				_stuck_time = 0.0
				_reverse_elapsed = 0.0
				_reverse_timer = _rng.randf_range(1.1, 1.65) if rerouted else _rng.randf_range(1.8, 2.6)
				_current_speed = move_toward(_current_speed, 0.0, _brake * step)
				if _chat_cooldown <= 0.0:
					_say(_pick_line(DRIVER_JAM_TR, DRIVER_JAM_EN), 3.0)
					_chat_cooldown = _rng.randf_range(8.0, 14.0)
			elif rerouted:
				_stuck_time = 0.0
				if _chat_cooldown <= 0.0:
					_say(_pick_line(DRIVER_REROUTE_TR, DRIVER_REROUTE_EN), 2.8)
					_chat_cooldown = _rng.randf_range(8.0, 14.0)
	else:
		_stuck_time = maxf(_stuck_time - step * 2.0, 0.0)
	if blocked_by_vehicle and _current_speed < 0.25:
		_traffic_wait_time += step
		if _traffic_wait_time >= 5.0 and _horn_cooldown <= 0.0:
			_traffic_wait_time = 0.0
			_horn_cooldown = 5.5
			SFX.play_3d_at(SFX.make_horn(), global_position + Vector3(0.0, 1.0, 0.0), 20.0, 9.0)
			_show_horn_indicator()
			_notify_nearby_traffic_horn()
	else:
		_traffic_wait_time = maxf(_traffic_wait_time - step * 2.0, 0.0)

	# Hızlanma / frenleme.
	var prev_speed := _current_speed
	if _current_speed < target_speed:
		_current_speed = minf(_current_speed + _accel * step, target_speed)
	else:
		_current_speed = maxf(_current_speed - _brake * step, target_speed)
	_is_braking = (_current_speed < prev_speed - 0.04) or (target_speed < 0.35 and (blocked_by_vehicle or blocked_by_ped)) or (_current_speed < 0.2 and target_speed < 0.5)

	# Mesafe: hız, hedef mesafe, güvenli araç aralığı ile sınırlı.
	var travel := minf(minf(_current_speed * step, dist), safe_distance)
	if step > 0.0 and travel < _current_speed * step:
		_current_speed = travel / step
		_is_braking = true

	# Yana kayma (sollama) + ileri hareket, çarpışma kontrolü ile.
	var prev_overtake := _overtake_offset
	_overtake_offset = move_toward(_overtake_offset, _overtake_target, step * 3.2)
	var lateral_step := _overtake_offset - prev_overtake
	var next_position := global_position + dir * travel + right * lateral_step

	# Swept-box çarpışma kontrolü: yeni pozisyon başka bir aracın içinde mi?
	if not _move_is_safe(next_position, dir):
		next_position = global_position + dir * travel
		_overtake_offset = prev_overtake
		if _overtake_target < 0.0:
			_overtake_target = 0.0
			_overtake_timer = 0.0

	# Yol sınırları kontrolü.
	if not _body_on_road(next_position, dir):
		next_position = global_position + dir * travel
		_overtake_offset = prev_overtake
		if _overtake_target < 0.0:
			_overtake_target = 0.0
			_overtake_timer = 0.0
	if not _body_on_road(next_position, dir):
		_current_speed = move_toward(_current_speed, 0.0, _brake * step)
		_is_braking = true
		_stuck_time = maxf(_stuck_time + step, 0.0)
		return

	global_position = next_position

	# Yön ve tekerlekler.
	var steer_dir := dir
	if absf(_overtake_target - _overtake_offset) > 0.05:
		steer_dir = (dir + right * clampf((_overtake_target - _overtake_offset) * 0.45, -0.4, 0.4)).normalized()
	var target_yaw := atan2(steer_dir.x, steer_dir.z)
	var corner_assist := 1.0 if turn_sharpness >= 0.8 else (1.35 if turn_sharpness >= 0.5 else 1.6)
	var yaw_speed := step * _yaw_rate * corner_assist * (0.55 + 0.45 * turn_sharpness) * (0.7 if is_bus else 1.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(yaw_speed, 0.0, 1.0))
	for w in _wheels:
		if w.position.z > 0.2:
			w.rotation.y = lerp_angle(w.rotation.y, steer_angle, clampf(step * 6.0, 0.0, 1.0))
		var spin := w.get_node_or_null("Spin") as Node3D
		if spin:
			spin.rotate_object_local(Vector3(0.0, 1.0, 0.0), -step * _current_speed / _wheel_radius)

## Verilen sonraki pozisyonun başka bir aracın gövdesiyle çakışmadığını (swept-box) doğrular.
func _move_is_safe(next_position: Vector3, dir: Vector3) -> bool:
	var right := dir.cross(Vector3.UP)
	var self_half := 3.9 if name == "Bus" else 2.3
	var self_w := 1.3 if name == "Bus" else 1.0
	var sweep: Vector3 = (next_position - global_position)
	sweep.y = 0.0
	var sweep_len := sweep.length()
	var sweep_fwd := sweep.normalized() if sweep_len > 0.001 else dir

	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var other_half := 3.9 if v.name == "Bus" else 2.3
		var other_w := 1.3 if v.name == "Bus" else 1.0

		# Mevcut pozisyonda çakışma?
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		if absf(offset.dot(dir)) < self_half + other_half and absf(offset.dot(right)) < self_w + other_w:
			return false

		# Hedef pozisyonda çakışma?
		var offset2: Vector3 = v.global_position - next_position
		offset2.y = 0.0
		if absf(offset2.dot(dir)) < self_half + other_half and absf(offset2.dot(right)) < self_w + other_w:
			return false

		# Swept yol boyunca çakışma: diğer araç hareket hattının üzerindeyse.
		if sweep_len > 0.001:
			var proj: float = offset.dot(sweep_fwd)
			if proj > -(self_half + other_half) and proj < sweep_len + self_half + other_half:
				var perp: float = (offset - sweep_fwd * proj).length()
				if perp < self_w + other_w + 0.6:
					return false
	return true


func _notify_nearby_traffic_horn() -> void:
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	for vehicle in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if vehicle == self or not is_instance_valid(vehicle) or not vehicle.has_method("_hear_traffic_horn"):
			continue
		var offset: Vector3 = vehicle.global_position - global_position
		offset.y = 0.0
		if offset.length() <= 16.0 and offset.dot(forward) >= -4.0:
			vehicle.call("_hear_traffic_horn")

func _hear_traffic_horn() -> void:
	if _horn_response_cooldown > 0.0:
		return
	_horn_response_cooldown = 7.0
	_horn_response_time = 1.8

## Sollama bitip kendi şeridimize dönerken o şerit gerçekten boş mu?
## Aynı şerit hattında (sağ-sol ±1.3 m) önümüzde araç varsa dönmek riskli.
func _right_lane_busy(forward: Vector3, right: Vector3) -> bool:
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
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
	# Eve dönüş NPC'sinin önünde sol şeride geçme; oyuncu orayı kapatan araç yüzünden yaklaşamasın.
	if test_pos.distance_to(RETURN_NPC_POS) < RETURN_NPC_CLEAR_RADIUS:
		return false
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(forward)
		var lateral := offset.dot(right)
		# Sol şerit (-OVERTAKE_SHIFT civarı) ön ve arka tarafta boş olmalı.
		# Otobüs gibi uzun araçların yarı boyu pencereyi genişletir; aksi halde yanında
		# hâlâ otobüs varken sola kayılıp birbirine girilir.
		var other_half := 3.9 if v.name == "Bus" else 2.3
		if ahead > -(2.3 + other_half + 0.5) and ahead < 16.0 + other_half \
				and absf(lateral + OVERTAKE_SHIFT) < 2.1:
			return false
	return true
