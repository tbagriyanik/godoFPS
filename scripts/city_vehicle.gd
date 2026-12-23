extends Node3D
## Şehir aracı gövdesi: rota boyunca ilerler, sürüş kararlarını TrafficBrain'den
## (city_traffic_brain.gd) alır: takip mesafesi (IDM), trafik ışığı, yayalar,
## ışıksız kavşakta sağ-öncelik, sirenli polis/ambulans önceliği. Yayaya çarpınca
## durur ve yayayı kaçırır. Araç asla geri gitmez, U dönüşü yapmaz.
## Far/fren/geri/sinyal ışıkları ve tekerlekler de bu gövde tarafından yönetilir.

const GroupCache := preload("res://scripts/group_cache.gd")
const TrafficBrain := preload("res://scripts/city_traffic_brain.gd")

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
## Yayaya çarptıktan sonra sürücünün durma süresi (s).
const HIT_STOP_TIME := 2.5

var route: Array[Vector3] = []
var max_speed := 8.0
var _idx := 0
var _wheels: Array[Node3D] = []
var _yaw_rate := 3.9
var _current_speed := 0.0
var _accel := 9.0
var _brake := 14.0
var _driver_style := "steady" # careful, steady, assertive
var _rng := RandomNumberGenerator.new()
var _wheel_radius := 0.3
## Kavşakta karşıdan/sağdan gelen araca yol verirken geçen bekleme süresi (kilitlenme sınırı için).
var _row_wait_t := 0.0

# Yakıt sistemi: 0% = tükenmiş, 100% = tam
var fuel := 100.0
var max_fuel := 100.0
var fuel_consumption_rate := 1.0 # birim sürede yakılan yakit miktarı
var is_running := true # motor çalışıyor mu?
var _fuel_label: Label3D = null

# Rota (3x3 kavşak ağı): kavşakta gidilecek yol graf üzerinden, U dönüşsüz seçilir.
var _smart_routing := false
var _grid_coords: Array[float] = []
var _lane := 1.4
var _last_node := Vector2i(-999, -999)
var _target_node := Vector2i(-999, -999)

var _is_braking := false
var _is_reversing := false
var _turn_signal := 0 # -1 sol, 0 kapalı, 1 sağ
var _blink_t := 0.0
## Yayaya çarpma sonrası kalan durma süresi.
var _hit_stop_time := 0.0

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
var _siren_red_mat: StandardMaterial3D = null
var _siren_blue_mat: StandardMaterial3D = null
var _siren_red_light: OmniLight3D = null
var _siren_blue_light: OmniLight3D = null
var _siren_t := 0.0
var _horn_indicator_timer := 0.0
var _horn_indicator_visible := false
var _horn_speaker_node: Node3D = null
var city_goal := "steady"
## Trafik akışı gibi doğal hız dalgalanması: her araç kendi fazıyla hafif
## hızlanıp yavaşlar; tüm filonun aynı hızda robotik gitmesi engellenir.
var _pace_phase := 0.0
var _pace_speed := 0.1
var _lod_level := 0
var _front_sensor: Area3D = null
var _front_sensor_shape: CollisionShape3D = null
var _front_sensor_distance := 2.0

var ignore_traffic_signals := false

## Taksi yolculuğu: rota sonunda durur, ride_finished yayar ve kendini kaldırır.
signal ride_finished
var _one_shot := false

# Sürücü konuşma balonu
var _chat_label: Label3D = null
var _chat_timer := 0.0
var _chat_cooldown := 0.0
var _player_push_cooldown := 0.0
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
	_accel = 9.0 if _driver_style == "careful" else (13.0 if _driver_style == "assertive" else 11.0)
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
	_ensure_front_sensor()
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
	_siren_red_mat = _extract_light_mat(lights.get_node_or_null("SirenRed") as MeshInstance3D)
	_siren_blue_mat = _extract_light_mat(lights.get_node_or_null("SirenBlue") as MeshInstance3D)
	_siren_red_light = lights.get_node_or_null("SirenRedLight") as OmniLight3D
	_siren_blue_light = lights.get_node_or_null("SirenBlueLight") as OmniLight3D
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

## Görünmez ön sensör; fizik katmanında yalnız araç collider'larını algılar.
func _ensure_front_sensor() -> void:
	if _front_sensor != null and is_instance_valid(_front_sensor):
		return
	_front_sensor = Area3D.new()
	_front_sensor.name = "FrontCollisionSensor"
	_front_sensor.collision_layer = 0
	_front_sensor.collision_mask = 8
	_front_sensor.monitoring = true
	_front_sensor.monitorable = false
	_front_sensor.position = Vector3(0.0, 0.8, 2.3 + _front_sensor_distance * 0.5)
	_front_sensor_shape = CollisionShape3D.new()
	var sensor_box := BoxShape3D.new()
	sensor_box.size = Vector3(2.1, 1.7, _front_sensor_distance)
	_front_sensor_shape.shape = sensor_box
	_front_sensor.add_child(_front_sensor_shape)
	add_child(_front_sensor)

func _front_sensor_nearest_vehicle(forward: Vector3) -> Node3D:
	if _front_sensor == null or not is_instance_valid(_front_sensor):
		return null
	var nearest: Node3D = null
	var nearest_distance := INF
	for body in _front_sensor.get_overlapping_bodies():
		if body == null or not body.is_in_group("city_vehicle_colliders"):
			continue
		var vehicle := body.get_parent() as Node3D
		if vehicle == null or vehicle == self or not is_instance_valid(vehicle):
			continue
		var delta := vehicle.global_position - global_position
		delta.y = 0.0
		var ahead := delta.dot(forward)
		if ahead > 0.0 and ahead < nearest_distance:
			nearest = vehicle
			nearest_distance = ahead
	return nearest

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

## Rota ucuna yeni düğümler ekler; geçilen eski noktaları atar. Dönüşsüz (U dönüşü yok) seçim yapar.
func _maintain_route() -> void:
	if _idx > 12:
		for i in 6:
			route.remove_at(0)
		_idx -= 6
	while route.size() < _idx + 4:
		var tail := _nearest_grid_node(route[route.size() - 1])
		var prev := _nearest_grid_node(route[maxi(route.size() - 2, 0)])
		var nxt: Vector2i = TrafficBrain.pick_next_node(_valid_neighbors(tail), prev, _rng)
		if nxt == Vector2i(-1, -1):
			break
		route.append(_lane_waypoint(tail, nxt))

func _consider_obstacle(best: Dictionary, gap: float, speed: float, kind: String) -> void:
	if gap < best.gap:
		best.gap = gap
		best.speed = speed
		best.kind = kind

## Kavşak düğümünde çalışan (elektriği olan) bir trafik ışığı varsa sağdan gelene yol verme kuralı uygulanmaz.
func _node_has_live_signal(node_pos: Vector3) -> bool:
	for sig in GroupCache.nodes_in_group(get_tree(), "city_traffic_signals", 0.3):
		if not is_instance_valid(sig) or not (sig is Node3D):
			continue
		if sig.get("powered") == false:
			continue
		if (sig as Node3D).global_position.distance_to(node_pos) < 2.0:
			return true
	return false

func _vehicle_speed(v: Node) -> float:
	var s: Variant = v.get("_current_speed")
	return float(s) if s != null else 0.0

func _body_on_road(center: Vector3, fwd: Vector3) -> bool:
	var city := get_parent()
	if city == null or not city.has_method("_is_on_road"):
		return true
	var road_width := float(city.get("CITY_ROAD_WIDTH")) if city.get("CITY_ROAD_WIDTH") != null else 9.0
	var margin := 1.45 if name == "Bus" else 1.2
	var limit := road_width * 0.5 - margin
	var coords: Array = _grid_coords if not _grid_coords.is_empty() else [0.0]
	# Her araç merkezi yol ağına göre kontrol edilir: yolda kesişen dik sokak
	# kaldırım tarafına kaçışı meşru saymamalı.
	for street in coords:
		var near_z := absf(center.z - float(street)) <= limit and absf(center.x) <= 60.0
		var near_x := absf(center.x - float(street)) <= limit and absf(center.z) <= 60.0
		if near_z or near_x:
			return true
	return false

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
	# Oyuncu da geri manevrayı engeller; araç oyuncunun üzerine geri çıkamaz.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and is_instance_valid(player):
		var offset: Vector3 = player.global_position - global_position
		offset.y = 0.0
		var behind := -offset.dot(forward)
		var lateral := absf(offset.dot(right))
		if behind > 0.0 and behind < (self_half + 1.6) and lateral < 2.2:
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
	_sync_vehicle_collider()
	_current_speed = maxf(_current_speed, minf(max_speed * 0.45, push_speed * 0.5))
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
	_chat_cooldown = maxf(_chat_cooldown - delta, 0.0)

	if _chat_timer > 0.0:
		_chat_timer -= delta
		if _chat_timer <= 0.0 and _chat_label:
			_chat_label.visible = false
	_update_horn_indicator(delta)

	_update_lights(delta)
	_update_siren(delta)

## Sirenler dönüşümlü yanar: kırmızı ve mavi sırayla.
func _update_siren(delta: float) -> void:
	if _siren_red_mat == null or _siren_blue_mat == null:
		return
	_siren_t += delta
	var red_on := fmod(_siren_t, 0.5) < 0.25
	_siren_red_mat.emission_enabled = true
	_siren_red_mat.emission_energy_multiplier = 4.0 if red_on else 0.0
	_siren_blue_mat.emission_enabled = true
	_siren_blue_mat.emission_energy_multiplier = 0.0 if red_on else 4.0
	if _siren_red_light:
		_siren_red_light.light_energy = 3.0 if red_on else 0.0
	if _siren_blue_light:
		_siren_blue_light.light_energy = 0.0 if red_on else 3.0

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

	# Araç geri gitmez; her zaman ileri (rota yönünde) sürer.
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
		if _smart_routing:
			# Akıllı rota sonsuz: geçilen noktalar atılır, ileri rota üretilir.
			_idx += 1
			_maintain_route()
		else:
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
	# Araç +Z'ye bakar: sağ taraf -X, sol taraf +X. turn_side > 0 sol dönüştür.
	# Sinyal (-1 sol / 1 sağ) ve direksiyon bu işaretten türetilir.
	var turn_side := dir.cross(turn_norm).y
	var style_limit := 1.0 if _driver_style == "careful" else (1.25 if _driver_style == "assertive" else 1.12)
	_pace_phase += step * _pace_speed
	var pace := 1.0 + 0.05 * sin(_pace_phase) + 0.03 * sin(_pace_phase * 2.63 + 1.7)
	var target_speed := max_speed * style_limit * pace * (0.8 if city_goal == "careful" else 1.0)
	var max_steer := 0.34 if is_bus else 0.52
	var turn_start_near := 12.0 if is_bus else 8.0
	var turn_start_sharp := 9.0 if is_bus else 6.0
	# Köşeye yaklaşırken sağa dönüşte iç tarafa kes, sola dönüşte dıştan geniş yay çiz.
	if turn_sharpness < 0.8 and dist < turn_start_near:
		var right_vec := dir.cross(Vector3.UP)
		var bias := 0.35 if turn_side < 0.0 else 0.2
		dir = (dir + right_vec * bias).normalized()
	_turn_signal = 0
	var steer_angle := 0.0
	# Hız tavanı yalnız dönüşe yaklaşınca uygulanır; önü boş araç düz yolda hızlanabilsin.
	if turn_sharpness < 0.5:
		if dist < turn_start_near:
			target_speed = minf(target_speed, max_speed * (0.7 if is_bus else 0.65))
			_turn_signal = -1 if turn_side > 0.0 else 1
			steer_angle = -0.45 * float(_turn_signal)
	elif turn_sharpness < 0.8:
		if dist < turn_start_sharp:
			target_speed = minf(target_speed, max_speed * 0.9)
			_turn_signal = -1 if turn_side > 0.0 else 1
			steer_angle = -0.28 * float(_turn_signal)
	var yaw_diff := angle_difference(rotation.y, atan2(dir.x, dir.z))
	if absf(yaw_diff) > 0.05:
		steer_angle += yaw_diff * 0.65
	steer_angle = clampf(steer_angle, -max_steer, max_steer)

	# ---------------- Sürüş kuralları ----------------
	# Tüm engeller tek bir en yakın engel (boşluk + hız) olarak değerlendirilir;
	# IDM ivmesi bu engele göre hesaplanır. Engel yoksa boşluk sonsuzdur.
	var lead := {"gap": INF, "speed": 0.0, "kind": ""}
	var speed_cap := max_speed
	var emergency := is_in_group("emergency_vehicles")
	var blocked_by_signal := false

	# Trafik ışığı: kırmızı/sarı fazda durma çizgisinde dur. Durma çizgisini geçmiş araç
	# (boşluk <= 0) ışığa uymaz ve kavşağı temizler.
	if not (_one_shot or ignore_traffic_signals or emergency):
		for sig in GroupCache.nodes_in_group(get_tree(), "city_traffic_signals", 0.3):
			if not is_instance_valid(sig) or not sig.has_method("vehicle_must_stop"):
				continue
			var node_offset: Vector3 = sig.global_position - global_position
			node_offset.y = 0.0
			var node_dist := node_offset.dot(dir)
			if node_dist <= 0.0 or not bool(sig.call("vehicle_must_stop", self, dir, 45.0)):
				continue
			var signal_gap := TrafficBrain.stop_line_gap(node_dist, self_half)
			if signal_gap > 0.0:
				blocked_by_signal = true
				_consider_obstacle(lead, signal_gap, 0.0, "signal")

	# Park halindeki araç (city_vehicles grubunda değil) sensörde görülürse engeldir.
	var sensor_vehicle := _front_sensor_nearest_vehicle(dir)
	if sensor_vehicle != null and not sensor_vehicle.is_in_group("city_vehicles"):
		var static_offset: Vector3 = sensor_vehicle.global_position - global_position
		static_offset.y = 0.0
		var static_ahead := static_offset.dot(dir)
		if static_ahead > 0.0 and absf(static_offset.dot(right)) < self_w + 1.0:
			_consider_obstacle(lead, static_ahead - self_half - 2.3, 0.0, "static")

	# Aynı şeritte önde giden araç: takip mesafesi.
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
		# Sirenli polis/ambulans yaklaşınca diğer araçlar yol verir: hızları düşer.
		if not emergency and v.is_in_group("emergency_vehicles") and offset.length() < 32.0 and lateral < 9.0:
			speed_cap = minf(speed_cap, max_speed * 0.25)
		if ahead <= 0.0 or v_forward.dot(dir) <= 0.7 or lateral > (self_w + other_w) * 0.7:
			continue
		_consider_obstacle(lead, ahead - self_half - lead_half, _vehicle_speed(v), "vehicle")

	# Yayalar: önünde yavaşla ve dur. Yaya tam önümüzde ve araç hâlâ hızlıysa
	# frenle yetişilmez; çarpma olur, yaya kaçar, araç kısa süre durur.
	for p in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
		if not is_instance_valid(p):
			continue
		var p_offset: Vector3 = p.global_position - global_position
		p_offset.y = 0.0
		var p_ahead := p_offset.dot(dir)
		var p_lat := absf(p_offset.dot(right))
		if p_ahead <= 0.0 or p_ahead > 12.0 or p_lat > self_w + 0.9:
			continue
		var p_gap := p_ahead - self_half - 0.5
		if p_gap <= 0.0 and p_lat <= self_w + 0.5 and _current_speed > 1.0 \
				and p.has_method("on_hit_by_vehicle") and bool(p.call("on_hit_by_vehicle", self)):
			_hit_stop_time = HIT_STOP_TIME
			SFX.play_3d_at(SFX.make_horn(), global_position + Vector3(0.0, 1.0, 0.0), 20.0, 9.0)
			_show_horn_indicator()
		var p_speed := 0.0
		if p.has_method("current_velocity"):
			var pv: Variant = p.call("current_velocity")
			if pv is Vector3:
				p_speed = maxf((pv as Vector3).dot(dir), 0.0)
		_consider_obstacle(lead, p_gap, p_speed, "ped")
		if p_gap < 1.0 and _current_speed < 0.8 and _chat_cooldown <= 0.0 and _rng.randf() < 0.35:
			_say(_pick_line(DRIVER_YIELD_TR, DRIVER_YIELD_EN), 2.4)
			_chat_cooldown = _rng.randf_range(10.0, 18.0)

	# Oyuncu: yolundaki oyuncuya yaklaşır ve gerektiğinde durur.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and is_instance_valid(player):
		var pl_offset: Vector3 = player.global_position - global_position
		pl_offset.y = 0.0
		var pl_ahead := pl_offset.dot(dir)
		if pl_ahead > 0.0 and absf(pl_offset.dot(right)) < (2.1 if is_bus else 1.8):
			_consider_obstacle(lead, pl_ahead - self_half - 0.9, 0.0, "player")

	# Işıksız geçiş ve sola dönüş: kavşağa yaklaşan araç, sağından gelen ve kavşağa
	# daha yakın araca yol verir. Sola dönen araç karşıdan gelen trafiğe yol verir.
	# Kavşak kutusundaki araç yoluna devam eder; kilitlenmeye karşı bekleme sınırlıdır.
	var yield_active := false
	var row_gap := 0.0
	if _smart_routing and not _one_shot and not emergency and _target_node != Vector2i(-999, -999):
		var node_pos := _node_world_pos(_target_node)
		var to_node := node_pos - global_position
		to_node.y = 0.0
		var my_node_dist := to_node.length()
		if to_node.dot(dir) > 0.0 and my_node_dist <= TrafficBrain.CROSS_WATCH_RANGE and not _node_has_live_signal(node_pos):
			row_gap = TrafficBrain.stop_line_gap(my_node_dist, self_half)
			var turning_left := turn_side > 0.0 and turn_sharpness < 0.8
			for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
				if v == self or not is_instance_valid(v):
					continue
				var v_fwd := Vector3(sin(v.rotation.y), 0.0, cos(v.rotation.y))
				var v_to_node: Vector3 = node_pos - v.global_position
				v_to_node.y = 0.0
				var v_dist: float = v_to_node.length()
				if v_dist > TrafficBrain.CROSS_WATCH_RANGE or v_to_node.dot(v_fwd) < -TrafficBrain.BOX_RADIUS \
						or _vehicle_speed(v) < 0.5:
					continue
				var v_dot := v_fwd.dot(dir)
				var v_emergency: bool = v.is_in_group("emergency_vehicles")
				if v_dot <= -0.7:
					if v_emergency or turning_left:
						yield_active = true
				elif absf(v_dot) < 0.7:
					var other_on_right: bool = (v.global_position - global_position).dot(right) > 0.0
					if TrafficBrain.must_yield_to(my_node_dist, v_dist, other_on_right, v.get_instance_id() < get_instance_id(), v_emergency):
						yield_active = true
	if yield_active:
		_row_wait_t += step
		if _row_wait_t < TrafficBrain.ROW_MAX_WAIT and row_gap > 0.0:
			_consider_obstacle(lead, row_gap, 0.0, "row")
	else:
		_row_wait_t = 0.0

	target_speed = minf(target_speed, speed_cap)
	if _hit_stop_time > 0.0:
		_hit_stop_time = maxf(_hit_stop_time - step, 0.0)
		target_speed = 0.0

	# IDM: en yakın engele (lead) göre ivme; engel yoksa hedef hıza doğru sürülür.
	var accel := TrafficBrain.idm_accel(_current_speed, target_speed, lead.gap, _current_speed - float(lead.speed), _accel, TrafficBrain.COMFORT_DECEL)
	_current_speed = maxf(0.0, _current_speed + accel * step)
	_is_braking = accel < -0.5 or (_current_speed < 0.2 and target_speed < 0.5)

	# Bu adımda ilerlenen mesafe; önde engel varsa boşluğun ötesine geçilmez.
	var travel := minf(_current_speed * step, dist)
	if lead.gap < INF:
		travel = minf(travel, maxf(0.0, lead.gap))
	var next_position := global_position + dir * travel

	# Yol sınırları: kaldırıma çıkmadan, kısa adımlarla güvenli konuma yaklaş.
	if not _body_on_road(next_position, dir):
		var safe_position := global_position
		for fraction in [0.75, 0.5, 0.25, 0.0]:
			var candidate := global_position.lerp(next_position, fraction)
			if _body_on_road(candidate, dir):
				safe_position = candidate
				break
		next_position = safe_position
		if next_position.distance_squared_to(global_position) < 0.0001:
			_current_speed = move_toward(_current_speed, 0.0, _brake * step)
			_is_braking = true
			return

	global_position = next_position
	_sync_vehicle_collider()

	# Yön ve tekerlekler.
	# Şerit değişimi gövdeyi çapraz döndürmez; araç burnu her zaman
	# takip edilen yol yönüne bakar, yana kayma yalnızca konumu değiştirir.
	var target_yaw := atan2(dir.x, dir.z)
	var corner_assist := 1.0 if turn_sharpness >= 0.8 else (1.35 if turn_sharpness >= 0.5 else 1.6)
	var yaw_speed := step * _yaw_rate * 1.65 * corner_assist * (0.55 + 0.45 * turn_sharpness) * (0.7 if is_bus else 1.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(yaw_speed, 0.0, 1.0))
	for w in _wheels:
		if w.position.z > 0.2:
			w.rotation.y = lerp_angle(w.rotation.y, steer_angle, clampf(step * 6.0, 0.0, 1.0))
		var spin := w.get_node_or_null("Spin") as Node3D
		if spin:
			spin.rotate_object_local(Vector3(0.0, 1.0, 0.0), -step * _current_speed / _wheel_radius)

func _sync_vehicle_collider() -> void:
	var body := get_node_or_null("VehicleCollider") as AnimatableBody3D
	if body != null:
		body.global_transform = global_transform
