extends Node3D
## Şehir aracı gövdesi: rota boyunca ilerler, sürüş kararlarını TrafficBrain'den
## (city_traffic_brain.gd) alır: takip mesafesi (IDM), trafik ışığı, yayalar,
## ışıksız kavşakta sağ-öncelik, sirenli polis/ambulans önceliği. Yayaya çarpınca
## durur ve yayayı kaçırır. Sıkışma halinde arkası boşsa kısa geri manevra veya
## güvenli yan kaçış yapar; U dönüşü yapmaz.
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
## Hedef hızın yumuşatılmış hâli: köşe/engel geçişlerinde ani sıçramayı önler.
var _smooth_target_speed := 0.0
var _accel := 2.2
var _brake := 3.2
var _rng := RandomNumberGenerator.new()
var _wheel_radius := 0.3
## Süspansiyon (yalnızca görsel): gövde modeli fren/hızlanmada eğilir, dönüşte yana yatar.
const SUSPENSION_STIFFNESS := 8.0
const SUSPENSION_PITCH_PER_ACCEL := 0.015
const SUSPENSION_ROLL_PER_LAT_ACCEL := 0.0125
const SUSPENSION_MAX_PITCH := 0.05
const SUSPENSION_MAX_ROLL := 0.07
var _suspension_node: Node3D = null
var _pitch := 0.0
var _roll := 0.0## Kavşakta karşıdan/sağdan gelen araca yol verirken geçen bekleme süresi (kilitlenme sınırı için).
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
var _at_dead_end := false

# Kavşak sırası: ilk gelen ilk geçer. Düğüm -> o düğüme yaklaşan araçlar (14 m içinde).
const NO_NODE := Vector2i(-999, -999)
const JUNCTION_APPROACH_RANGE := 14.0
static var _junction_queues := {}
var _queued_node := NO_NODE
var _arrival_time := 0.0
var _yield_rank := 0.0
var _intersection_wait_t := 0.0

# Sabit fizik alt-adımı sayacı (harici testler için).
var _local_recalc_timer := 0.0

# Tıkanıklık ve geri manevra
var _stuck_time := 0.0
var _side_step_cooldown := 0.0
var _reroute_cooldown := 0.0

# Sollama
const OVERTAKE_SHIFT := 2.8
const OVERTAKE_HOLD_TIME := 4.2
var _overtake_offset := 0.0
var _overtake_target := 0.0
var _overtake_timer := 0.0
var _overtake_cooldown := 0.0

# Korna ve yaya engeli takibi
var _horn_cooldown := 0.0
var _horn_response_time := 0.0
var _ped_block_time := 0.0
var _traffic_wait_time := 0.0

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
var _engine_audio: AudioStreamPlayer3D = null
var _squeal_audio: AudioStreamPlayer3D = null
var _squeal_volume_db := -60.0
var _horn_audio: AudioStreamPlayer3D = null
var _siren_audio: AudioStreamPlayer3D = null
var _dust_particles: CPUParticles3D = null
var _skidding := false
var _skid_has_last := false
var _skid_last_pos := Vector3.ZERO
static var _skid_marks: Array[Node3D] = []
static var _skid_quad: QuadMesh = null
static var _skid_mat: StandardMaterial3D = null
const SKID_MAX := 240
var _sound_last_speed := 0.0
var _horn_indicator_timer := 0.0
var _horn_indicator_visible := false
var _horn_speaker_node: Node3D = null
var city_goal := "steady"
## Trafik akışı gibi doğal hız dalgalanması: her araç kendi fazıyla hafif
## hızlanıp yavaşlar; tüm filonun aynı hızda robotik gitmesi engellenir.
var _pace_phase := 0.0
var _pace_speed := 0.1
var _lod_level := 0
var _cosmetic_accum := 0.0
var _distance_update_t := 0.0
var _front_sensor: Area3D = null
var _front_sensor_shape: CollisionShape3D = null
var _front_sensor_distance := 2.0

## Araçlar trafik ışıklarını tamamen yok sayar; yalnızca diğer araçlar ve yayalar durdurur.
var ignore_traffic_signals := true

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
	_at_dead_end = false
	for p in points:
		route.append(p)
	max_speed = maxf(move_speed, 0.5)
	_rng.seed = seed
	# Sakin sürüş: herkes doğal ivme/frenleme ile sürer. Polis (sirenli) daha hızlıdır.
	_accel = 2.2
	_brake = 3.2
	if is_in_group("emergency_vehicles"):
		max_speed *= 1.35
		_accel = 4.5
		_brake = 5.5
	_smooth_target_speed = _current_speed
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
	_suspension_node = get_node_or_null("VehicleModel") as Node3D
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

## Bir düğümdeki şerit ortası noktası (gelen yöne göre).
func _lane_waypoint(from_node: Vector2i, to_node: Vector2i) -> Vector3:
	var p := _node_world_pos(to_node)
	var d := p - _node_world_pos(from_node)
	d.y = 0.0
	if d.length_squared() < 0.01:
		return p
	return p + d.normalized().cross(Vector3.UP) * _lane

## Kavşakta gelen ve giden şerit merkezlerinin kesişim noktası.
## Böylece düz cadde boyunca waypoint'ler tam şerit hizasında kalır;
## yön değişimi kavşak içinde yapılır, şerit dışına taşma olmaz.
func _lane_corner(from_node: Vector2i, node: Vector2i, to_node: Vector2i) -> Vector3:
	var p := _node_world_pos(node)
	var d_in := p - _node_world_pos(from_node)
	var d_out := _node_world_pos(to_node) - p
	d_in.y = 0.0
	d_out.y = 0.0
	if d_in.length_squared() < 0.01 or d_out.length_squared() < 0.01:
		return _lane_waypoint(from_node, node)
	var r_in := d_in.normalized().cross(Vector3.UP)
	var r_out := d_out.normalized().cross(Vector3.UP)
	# Düz geçişte tek şerit ofseti; 90° dönüşte gelen/giden şeritlerin kesişimi.
	if r_in.dot(r_out) > 0.9:
		return p + r_in * _lane
	return p + (r_in + r_out) * _lane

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
## Çıkmazda false döner; araç mevcut düğümde durur.
func _maintain_route() -> bool:
	if _idx > 12:
		for i in 6:
			route.remove_at(0)
		_idx -= 6
	while route.size() < _idx + 4:
		var tail := _nearest_grid_node(route[route.size() - 1])
		var prev := _nearest_grid_node(route[maxi(route.size() - 2, 0)])
		var nxt: Vector2i = TrafficBrain.pick_next_node(_valid_neighbors(tail), prev, _rng)
		if nxt == Vector2i(-1, -1):
			return false
		# Giden yön belli oldu: kavşak noktasını iki şeridin kesişimine oturt.
		route[route.size() - 1] = _lane_corner(prev, tail, nxt)
		route.append(_lane_waypoint(tail, nxt))
	return true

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
			# Halo glow effect: headlight beacon
			_head_mat.emission_energy_multiplier = max(_head_mat.emission_energy_multiplier, 3.0)
		else:
			_head_mat.emission_energy_multiplier = 0.0

	if _head_beam:
		_head_beam.visible = head_on
		# Halo glow: headlight ring when on
		if head_on:
			_head_beam.light_energy = max(2.2 * _night_factor, 3.5)
		else:
			_head_beam.light_energy = 0.0

	if _brake_mat:
		var tail_on := head_on or _is_braking
		_brake_mat.emission_enabled = tail_on
		if _is_braking:
			_brake_mat.albedo_color = Color(1.0, 0.12, 0.08)
			_brake_mat.emission = Color(1.0, 0.1, 0.06)
			_brake_mat.emission_energy_multiplier = max(3.2, 5.0) # Enhanced glow
		elif head_on:
			_brake_mat.albedo_color = Color(0.75, 0.08, 0.06)
			_brake_mat.emission = Color(0.9, 0.08, 0.05)
			_brake_mat.emission_energy_multiplier = max(0.85 * _night_factor, 2.0)
		else:
			_brake_mat.albedo_color = Color(0.55, 0.06, 0.06)
			_brake_mat.emission_energy_multiplier = 0.0

	if _rev_mat:
		_rev_mat.emission_enabled = _is_reversing
		if _is_reversing:
			_rev_mat.albedo_color = Color(1.0, 1.0, 1.0)
			_rev_mat.emission = Color(0.95, 0.98, 1.0)
			_rev_mat.emission_energy_multiplier = max(3.0, 4.0) # Enhanced reverse glow
		else:
			_rev_mat.albedo_color = Color(0.82, 0.86, 0.9)
			_rev_mat.emission_energy_multiplier = 0.0

	if _sig_l_mat:
		_sig_l_mat.emission_enabled = sig_l
		_sig_l_mat.emission = Color(1.0, 0.62, 0.05)
		_sig_l_mat.emission_energy_multiplier = max(2.6 if sig_l else 0.0, 4.0) # Enhanced signal glow
	if _sig_r_mat:
		_sig_r_mat.emission_enabled = sig_r
		_sig_r_mat.emission = Color(1.0, 0.62, 0.05)
		_sig_r_mat.emission_energy_multiplier = max(2.6 if sig_r else 0.0, 4.0) # Enhanced signal glow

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
	# Uzak araclari seyrek guncelle (LOD): hareket korunur, CPU dusurulur.
	if _lod_level == 2:
		_distance_update_t -= delta
		if _distance_update_t > 0.0:
			return
		_distance_update_t = 0.12
	elif _lod_level == 1:
		_distance_update_t -= delta
		if _distance_update_t > 0.0:
			return
		_distance_update_t = 0.04
	else:
		_distance_update_t = 0.0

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
	_chat_cooldown = maxf(_chat_cooldown - delta, 0.0)

	if _chat_timer > 0.0:
		_chat_timer -= delta
		if _chat_timer <= 0.0 and _chat_label:
			_chat_label.visible = false
	_update_horn_indicator(delta)

	# Uzak araçlarda kozmetik güncellemeleri seyrekleştir (performans).
	_cosmetic_accum += delta
	var run_cosmetic := _lod_level < 2 or _cosmetic_accum >= 0.2
	var cdelta := _cosmetic_accum if run_cosmetic else delta
	if not run_cosmetic:
		return
	_cosmetic_accum = 0.0

	_update_night_factor(cdelta)
	_update_lights(cdelta)
	_update_siren(cdelta)
	_update_vehicle_sounds(cdelta)
	_update_tire_effects()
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
	# Acil araç siren sesi
	if _siren_audio == null:
		_siren_audio = AudioStreamPlayer3D.new()
		_siren_audio.name = "SirenSound"
		_siren_audio.stream = SFX.make_siren_loop()
		_siren_audio.bus = SFX.BUS_SFX
		_siren_audio.max_distance = 60.0
		_siren_audio.unit_size = 7.0
		_siren_audio.volume_db = -10.0
		add_child(_siren_audio)
		_siren_audio.play()
	_siren_audio.stream_paused = _lod_level == 2

## Motor sesi hıza göre tonlanır ve sesi yükselir; sert frenlemede lastik cıyaklar.
## Dinamik ses: motor hızı (speed) göre pitch ve volume değişir.
## Tüm LOD'larda ses çalınmasını sağlamak için stream_paused kullanılmaz; yerine max_distance ayarlanır.
func _update_vehicle_sounds(delta: float) -> void:
	_horn_cooldown = maxf(_horn_cooldown - delta, 0.0)
	# Motor sesini her frame güncelle: route olmadan da çalınsın.
	if _engine_audio == null:
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.name = "EngineSound"
		_engine_audio.stream = SFX.make_vehicle_engine_loop()
		_engine_audio.bus = SFX.BUS_SFX
		_engine_audio.max_distance = 60.0 if name == "Bus" else 50.0
		_engine_audio.unit_size = 2.5 if name == "Bus" else 2.0
		add_child(_engine_audio)
		_engine_audio.play()
	# Motor hızı göre pitch ve volume: 0 hızda duğulü, artışta yükselir.
	var ratio := clampf(_current_speed / maxf(max_speed, 0.1), 0.0, 1.0)
	var is_bus := name == "Bus"
	var is_emergency := is_in_group("emergency_vehicles")
	var pitch_min := 0.62 if is_bus else (0.82 if is_emergency else 0.75)
	var pitch_max := 1.35 if is_bus else (2.1 if is_emergency else 1.9)
	var vol_idle := -20.0 if is_bus else -22.0
	var vol_max := -6.0 if is_bus else (-8.0 if is_emergency else -7.0)
	_engine_audio.pitch_scale = lerpf(pitch_min, pitch_max, ratio)
	var target_db := lerpf(vol_idle, vol_max, ratio)
	if not is_running or fuel <= 0.0:
		target_db = -40.0
	_engine_audio.volume_db = target_db
	# Lastik cıyak sesi: sert frenlemede hız > 1.0'de açılır.
	var decel := (_sound_last_speed - _current_speed) / maxf(delta, 0.001)
	_sound_last_speed = _current_speed
	var squeal_wanted := decel > 2.6 and _current_speed > 1.0
	_skidding = squeal_wanted
	if squeal_wanted:
		if _squeal_audio == null:
			_squeal_audio = AudioStreamPlayer3D.new()
			_squeal_audio.name = "BrakeSqueal"
			_squeal_audio.stream = SFX.make_tire_squeal_loop()
			_squeal_audio.bus = SFX.BUS_SFX
			_squeal_audio.max_distance = 40.0
			_squeal_audio.unit_size = 6.0
			add_child(_squeal_audio)
			_squeal_audio.play()
		_squeal_audio.volume_db = move_toward(_squeal_audio.volume_db, -12.0, 90.0 * delta)
		_squeal_audio.stream_paused = _lod_level == 2
	elif _squeal_audio != null and is_instance_valid(_squeal_audio):
		_squeal_audio.volume_db = move_toward(_squeal_audio.volume_db, -60.0, 90.0 * delta)
		if _squeal_audio.volume_db <= -55.0:
			_squeal_audio.stream_paused = true

## Tehlike anında korna: 3–5 sn bekleme süresi ile sürekli ötmeyi engeller.
func _honk() -> void:
	if _horn_cooldown > 0.0:
		return
	_horn_cooldown = randf_range(3.0, 5.0)
	_show_horn_indicator()
	if _horn_audio == null:
		_horn_audio = AudioStreamPlayer3D.new()
		_horn_audio.name = "HornSound"
		_horn_audio.stream = SFX.make_horn()
		_horn_audio.bus = SFX.BUS_SFX
		_horn_audio.max_distance = 60.0
		_horn_audio.unit_size = 8.0
		add_child(_horn_audio)
	_horn_audio.play()

## Arka tekerleklerin altında hafif toz; sert frenlemede yola fren izi bırakır.
## Yalnızca yakın araçlarda (LOD 0/1) çalışır.
func _update_tire_effects() -> void:
	var rear: Array[Vector3] = []
	if _lod_level != 2:
		for w in _wheels:
			var wn := w as Node3D
			if wn != null and wn.is_inside_tree() and to_local(wn.global_position).z < 0.0:
				rear.append(wn.global_position)
	if rear.is_empty():
		if _dust_particles != null and is_instance_valid(_dust_particles):
			_dust_particles.emitting = false
		_skid_has_last = false
		return
	_ensure_dust_emitter()
	_dust_particles.emitting = _current_speed > 2.5
	var mid := Vector3.ZERO
	for p in rear:
		mid += p
	mid /= rear.size()
	_dust_particles.global_position = Vector3(mid.x, mid.y - _wheel_radius + 0.06, mid.z)
	if _skidding and _current_speed > 1.0:
		if not _skid_has_last or _skid_last_pos.distance_to(mid) >= 0.5:
			_skid_last_pos = mid
			_skid_has_last = true
			for p in rear:
				_spawn_skid_mark(p)
	else:
		_skid_has_last = false

func _ensure_dust_emitter() -> void:
	if _dust_particles != null and is_instance_valid(_dust_particles):
		return
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.1
	dust_mesh.height = 0.2
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.5, 0.45, 0.38, 0.8)
	dust_mat.roughness = 1.0
	dust_mesh.material = dust_mat
	_dust_particles = CPUParticles3D.new()
	_dust_particles.name = "TireDust"
	_dust_particles.mesh = dust_mesh
	_dust_particles.amount = 12
	_dust_particles.lifetime = 1.0
	_dust_particles.local_coords = false
	_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust_particles.emission_sphere_radius = 0.3
	_dust_particles.direction = Vector3.UP
	_dust_particles.spread = 40.0
	_dust_particles.initial_velocity_min = 0.2
	_dust_particles.initial_velocity_max = 0.6
	_dust_particles.gravity = Vector3(0.0, -0.6, 0.0)
	_dust_particles.scale_amount_min = 0.4
	_dust_particles.scale_amount_max = 1.0
	_dust_particles.emitting = false
	add_child(_dust_particles)

## Fren izi: paylaşılan düz quad, yolun hemen üstünde; en fazla SKID_MAX adet tutulur.
func _spawn_skid_mark(p: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	if _skid_quad == null:
		_skid_quad = QuadMesh.new()
		_skid_quad.size = Vector2(0.22, 0.8)
		_skid_mat = StandardMaterial3D.new()
		_skid_mat.albedo_color = Color(0.05, 0.05, 0.05, 0.55)
		_skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_skid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mark := MeshInstance3D.new()
	mark.name = "SkidMark"
	mark.mesh = _skid_quad
	mark.material_override = _skid_mat
	parent.add_child(mark)
	mark.global_transform = Transform3D(global_transform.basis * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(p.x, p.y - _wheel_radius + 0.03, p.z))
	_skid_marks.append(mark)
	while _skid_marks.size() > SKID_MAX:
		var old: Node3D = _skid_marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()

## Her fizik alt-adımı: rotayı izler, çarpışmadan kaçınır, hareket eder.
## Hafif ve güvenilir: ilerideki araca göre fren, kırmızı ışıkta dur,
## swept-box ile birbirine girmeyi engeller.
func _move_step(step: float) -> void:
	if route.size() < 2:
		return
	if _at_dead_end:
		_current_speed = 0.0
		_is_braking = true
		_turn_signal = 0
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

	# Araç asla geri gitmez.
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
			_idx += 1
			if not _maintain_route():
				# _maintain_route yeni düğümler eklemiş olsa bile çıkmazı
				# atlayıp rotanın sonuna sıçrama; son ulaşılan düğümde kal.
				_idx = maxi(_idx - 1, 0)
				_at_dead_end = true
				_current_speed = 0.0
				_is_braking = true
				_turn_signal = 0
				return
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
	_side_step_cooldown = maxf(_side_step_cooldown - step, 0.0)

	# Köşe yakınında yavaşla ve dönüş sinyali.
	var next := route[posmod(_idx + 1, route.size())]
	var turn_dir := (next - target)
	turn_dir.y = 0.0
	var turn_norm := turn_dir.normalized() if turn_dir.length_squared() > 0.001 else dir
	var turn_sharpness := absf(dir.dot(turn_norm))
	var turn_side := dir.cross(turn_norm).y
	_pace_phase += step * _pace_speed
	var pace := 1.0 + 0.05 * sin(_pace_phase) + 0.03 * sin(_pace_phase * 2.63 + 1.7)
	var target_speed := max_speed * pace * (0.8 if city_goal == "careful" else 1.0)
	var max_steer := 0.34 if is_bus else 0.52
	var turn_start_near := 12.0 if is_bus else 8.0
	var turn_start_sharp := 9.0 if is_bus else 6.0
	# Köşe yaklaşımında yanal sapma uygulanmaz: araç şerit ortasında ilerler,
	# dönüşü kavşak içindeki waypoint üzerinden yapar.
	_turn_signal = 0
	var steer_angle := 0.0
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

	# ---------------- Çarpışma kaçınma ----------------
	var speed_limit := max_speed
	var safe_distance := INF
	var blocked_by_vehicle := false
	var blocked_by_ped := false

	# Trafik ışıkları yok sayılır; yalnızca diğer araçlar ve yayalar durdurur.

	# Diğer araçlarla takip mesafesi ve çarpışma önleme.
	var emergency := is_in_group("emergency_vehicles")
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

		# Fiziksel çarpışma (gövdeler üst üste): kesin dur.
		if ahead > -1.0 and ahead < self_half + lead_half and lateral < self_w + other_w:
			speed_limit = 0.0
			blocked_by_vehicle = true
			continue

		# Aynı yönde önde olan araç: sakin takip mesafesi.
		if ahead > 0.0 and v_forward.dot(dir) > 0.7 and lateral < max(self_w, other_w) + 1.0:
			var min_gap := self_half + lead_half + 6.0
			# Zaman aralığı: hızla birlikte artan sakin takip mesafesi (~1 sn).
			var dynamic_gap := min_gap + _current_speed * 1.0
			# Öndeki araç ilerlediği kadar biz de ilerleyebiliriz; takip mesafesi korunur.
			var lead_speed := _vehicle_speed(v)
			var available_gap := maxf(0.0, ahead - dynamic_gap + lead_speed * step)
			safe_distance = minf(safe_distance, available_gap)
			var veh_lim := sqrt(2.0 * _brake * maxf(0.0, ahead - min_gap))
			if veh_lim < speed_limit:
				speed_limit = veh_lim
				if veh_lim < max_speed * 0.35:
					blocked_by_vehicle = true
			continue

		# Çapraz yönde çok yakınsa: hafif yavaşla.
		if ahead > -2.5 and ahead < 3.5 and lateral < 2.3 and v_forward.dot(dir) < 0.7:
			var cross_lim := max_speed * clampf((ahead + 0.5) / 4.0, 0.06, 0.6)
			if cross_lim < speed_limit:
				speed_limit = cross_lim

	# Yayalar/hayvanlar: yalnızca yolda ve aracın şerit koridorunda olanlar
	# trafiği etkiler; kaldırımdakiler veya yan şerittekiler yavaşlatmaz.
	for p in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
		if not is_instance_valid(p):
			continue
		var walker := p as Node3D
		if walker == null or not _body_on_road(walker.global_position, dir):
			continue
		var offset: Vector3 = walker.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(dir)
		if ahead <= 0.0 or ahead > self_half + 14.0:
			continue
		if absf(offset.dot(right)) > self_w + 1.2:
			continue
		var stop_distance := self_half + 0.45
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

	# Oyuncu: kaldırımda veya şerit dışındaysa trafiği etkilemez;
	# yolda ve aracın tam önünde durursa araç yumuşak biçimde durur.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and is_instance_valid(player) and _body_on_road(player.global_position, dir):
		var offset: Vector3 = player.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(dir)
		if ahead > 0.0 and ahead <= self_half + 8.0 and absf(offset.dot(right)) < self_w + 0.9:
			var player_stop := self_half + 0.5
			var player_gap := maxf(0.0, ahead - player_stop)
			safe_distance = minf(safe_distance, player_gap)
			var player_lim := sqrt(2.0 * _brake * player_gap)
			if player_lim < speed_limit:
				speed_limit = player_lim
				if player_gap < 1.0:
					blocked_by_ped = true

	# Kavşak sırası: önce gelen araç geçer, diğerleri durma çizgisinde bekler.
	var junction_dist := _update_junction_queue()
	var junction_lim := _junction_yield_limit(junction_dist, self_half, step)
	var junction_yield := junction_lim < INF
	speed_limit = minf(speed_limit, junction_lim)

	target_speed = minf(target_speed, speed_limit)
	# Ön tamamen açıksa önceki güvenli mesafe hesabından kalan INF/0 değeri
	# aracın yanlışlıkla durmasına izin vermesin.
	if not blocked_by_vehicle and not blocked_by_ped and not junction_yield:
		safe_distance = INF
		target_speed = maxf(target_speed, max_speed * 0.35)
	# Kalan güvenli mesafe, yumuşak fren eğrisiyle hedef hıza yansır.
	if is_finite(safe_distance):
		target_speed = minf(target_speed, sqrt(2.0 * _brake * maxf(0.0, safe_distance)))
	# Hedef hız geçişleri de sınırlı ivmeyle yumuşatılır.
	var target_rate := _accel if target_speed > _smooth_target_speed else _brake
	_smooth_target_speed = move_toward(_smooth_target_speed, target_speed, target_rate * step)
	target_speed = _smooth_target_speed

	# Tıkanıklık: uzun süre duruyorsa basitçe frenle (geri dönüş yok).
	if blocked_by_vehicle and _current_speed < 0.25:
		_traffic_wait_time += step
	else:
		_traffic_wait_time = maxf(_traffic_wait_time - step * 2.0, 0.0)

	# Hızlanma / frenleme: ivme sınırlı, ani sıçrama yok.
	var prev_speed := _current_speed
	_current_speed = move_toward(_current_speed, target_speed, (_accel if target_speed > _current_speed else _brake) * step)
	_is_braking = (_current_speed < prev_speed - 0.04) or (target_speed < 0.35 and (blocked_by_vehicle or blocked_by_ped)) or (_current_speed < 0.2 and target_speed < 0.5)

	# Önde engel varken hızla yaklaşıp fren yapılıyorsa ya da uzun süre sıkışılmışsa korna bas.
	var ahead_hazard := (blocked_by_vehicle or blocked_by_ped) and prev_speed > 1.5 and _is_braking
	if ahead_hazard or (blocked_by_vehicle and _traffic_wait_time > 1.5):
		_honk()

	# Mesafe: hız, hedef mesafe, güvenli araç aralığı ile sınırlı.
	var travel_limit := safe_distance if is_finite(safe_distance) else INF
	var travel := minf(minf(_current_speed * step, dist), travel_limit)
	if step > 0.0 and travel < _current_speed * step:
		_current_speed = move_toward(_current_speed, travel / step, _brake * step)
		_is_braking = true

	# Swept-box çarpışma kontrolü: yeni pozisyon başka bir aracın içinde mi?
	var next_position := global_position + dir * travel
	if not _move_is_safe(next_position, dir):
		next_position = global_position + dir * travel
		if not _move_is_safe(next_position, dir):
			next_position = global_position
			_current_speed = move_toward(_current_speed, 0.0, _brake * step)
			_is_braking = true
			_stuck_time = maxf(_stuck_time + step, 0.0)
			if _stuck_time >= 0.35 and _side_step_cooldown <= 0.0:
				_try_unstick(dir, travel)
			return
	if not _body_on_road(next_position, dir):
		next_position = global_position + dir * travel
		if not _body_on_road(next_position, dir):
			_current_speed = move_toward(_current_speed, 0.0, _brake * step)
			_is_braking = true
			_stuck_time = maxf(_stuck_time + step, 0.0)
			if _stuck_time >= 0.35 and _side_step_cooldown <= 0.0:
				_try_unstick(dir, travel)
			return

	_is_reversing = false
	global_position = next_position
	_stuck_time = maxf(_stuck_time - step, 0.0)

	# Yön ve tekerlekler.
	var target_yaw := atan2(dir.x, dir.z)
	var corner_assist := 1.0 if turn_sharpness >= 0.8 else (1.35 if turn_sharpness >= 0.5 else 1.6)
	var yaw_speed := step * _yaw_rate * corner_assist * (0.55 + 0.45 * turn_sharpness) * (0.7 if is_bus else 1.0)
	var old_yaw := rotation.y
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(yaw_speed, 0.0, 1.0))
	_update_suspension(step, prev_speed, angle_difference(old_yaw, rotation.y) / step)
	for w in _wheels:
		if w.position.z > 0.2:
			w.rotation.y = lerp_angle(w.rotation.y, steer_angle, clampf(step * 6.0, 0.0, 1.0))
		var spin := w.get_node_or_null("Spin") as Node3D
		if spin:
			spin.rotate_object_local(Vector3(0.0, 1.0, 0.0), -step * _current_speed / _wheel_radius)

## Görsel süspansiyon yayı: ivmeye göre burun eğilir (fren = öne yığılma), yanal ivmeye göre gövde yatar.
## Fizik ve konum etkilenmez; yalnızca model düğümünün dönüşü değişir.
func _update_suspension(step: float, prev_speed: float, yaw_rate: float) -> void:
	if _suspension_node == null or step <= 0.0:
		return
	var long_accel := (_current_speed - prev_speed) / step
	var lat_accel := _current_speed * yaw_rate
	var pitch_target := clampf(-long_accel * SUSPENSION_PITCH_PER_ACCEL, -SUSPENSION_MAX_PITCH, SUSPENSION_MAX_PITCH)
	var roll_target := clampf(lat_accel * SUSPENSION_ROLL_PER_LAT_ACCEL, -SUSPENSION_MAX_ROLL, SUSPENSION_MAX_ROLL)
	var k := clampf(step * SUSPENSION_STIFFNESS, 0.0, 1.0)
	_pitch = lerpf(_pitch, pitch_target, k)
	_roll = lerpf(_roll, roll_target, k)
	_suspension_node.rotation = Vector3(_pitch, 0.0, _roll)

## Kavşak kuyruğu: hedef düğüm değiştiğinde ya da araç 14 m dışına çıktığında kuyruktan çıkar.
## Düğüme 14 m kala kuyruğa girilir; varış zamanı ve rastgele öncelik o anda kaydedilir.
## Dönüş: düğüme olan mesafe (INF = düğüm yok veya rota dışı).
func _update_junction_queue() -> float:
	var node_dist := INF
	var node := _target_node
	if _smart_routing and node.x >= 0 and node.y >= 0 and node.x < _grid_coords.size() and node.y < _grid_coords.size():
		var center := Vector2(_grid_coords[node.x], _grid_coords[node.y])
		node_dist = Vector2(global_position.x, global_position.z).distance_to(center)
	var in_range := node_dist <= JUNCTION_APPROACH_RANGE
	if _queued_node == node and in_range:
		return node_dist
	_leave_junction_queue()
	if in_range:
		_queued_node = node
		_arrival_time = Time.get_ticks_msec() / 1000.0
		_yield_rank = randf()
		_intersection_wait_t = 0.0
		var queue: Array = _junction_queues.get(node, [])
		queue.append(self)
		_junction_queues[node] = queue
	return node_dist

func _leave_junction_queue() -> void:
	if _queued_node == NO_NODE:
		return
	var queue: Array = _junction_queues.get(_queued_node, [])
	queue.erase(self)
	if queue.is_empty():
		_junction_queues.erase(_queued_node)
	_queued_node = NO_NODE

## Aynı kavşağa önce gelmiş (ya da aynı anda gelip önceliği olan) bir araç varsa,
## durma çizgisine kadar yavaşlar. Kutu içindeyken durmaz; ROW_MAX_WAIT sonunda geçer.
## Dönüş: hız sınırı (INF = sınır yok).
func _junction_yield_limit(node_dist: float, self_half: float, step: float) -> float:
	if _queued_node == NO_NODE or node_dist <= TrafficBrain.BOX_RADIUS:
		return INF
	if _intersection_wait_t >= TrafficBrain.ROW_MAX_WAIT:
		return INF
	var emergency := is_in_group("emergency_vehicles")
	var must_yield := false
	for other in _junction_queues.get(_queued_node, []):
		if other == self or not is_instance_valid(other) or other._at_dead_end:
			continue
		if TrafficBrain.first_come_yields(_arrival_time, other._arrival_time, _yield_rank, other._yield_rank, emergency, other.is_in_group("emergency_vehicles")):
			must_yield = true
			break
	if not must_yield:
		return INF
	_intersection_wait_t += step
	var gap := TrafficBrain.stop_line_gap(node_dist, self_half)
	return sqrt(2.0 * _brake * maxf(0.0, gap))

func _exit_tree() -> void:
	_leave_junction_queue()

## Önündeki (çarpışma alanında) en yakın araca, rota yönünde itme uygular. İtilen araç kendi
## yolu açıksa devam eder. Başarılı bir itme olursa true döner.
func _nudge_vehicle_ahead(dir: Vector3) -> bool:
	var right := dir.cross(Vector3.UP)
	var self_half := 3.9 if name == "Bus" else 2.3
	var blocker: Node3D = null
	var blocker_ahead := INF
	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v) or not v.has_method("push_from_player"):
			continue
		var offset: Vector3 = v.global_position - global_position
		offset.y = 0.0
		var ahead := offset.dot(dir)
		var other_half := 3.9 if v.name == "Bus" else 2.3
		if ahead > -1.0 and ahead < self_half + other_half + 1.0 and absf(offset.dot(right)) < 2.2 and ahead < blocker_ahead:
			blocker = v
			blocker_ahead = ahead
	if blocker == null:
		return false
	blocker.call("push_from_player", dir, max_speed)
	return true

## Takılan araç geri gitmez: önündeki aracı iter; o da yoksa yana kaçmayı dener.
func _try_unstick(dir: Vector3, travel: float) -> void:
	if _nudge_vehicle_ahead(dir):
		_stuck_time = 0.0
		_side_step_cooldown = 0.3
		return
	var side := dir.cross(Vector3.UP).normalized()
	for sgn: float in [1.0, -1.0]:
		var escape_pos: Vector3 = global_position + side * (sgn * minf(0.45, maxf(travel, 0.3)))
		if _move_is_safe(escape_pos, side * sgn) and _body_on_road(escape_pos, dir):
			global_position = escape_pos
			_stuck_time = 0.0
			_side_step_cooldown = 1.5
			return
	_stuck_time = 0.0
	_side_step_cooldown = 0.6

## Verilen sonraki pozisyonun başka bir aracın gövdesiyle çakışmadığını (swept-box) doğrular.
func _move_is_safe(next_position: Vector3, dir: Vector3) -> bool:
	var right := dir.cross(Vector3.UP)
	var self_half := 3.9 if name == "Bus" else 2.3
	var self_w := 1.3 if name == "Bus" else 1.0
	var sweep := (next_position - global_position)
	sweep.y = 0.0
	var sweep_len := sweep.length()
	var sweep_fwd := sweep.normalized() if sweep_len > 0.001 else dir

	for v in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		if v == self or not is_instance_valid(v):
			continue
		var other_half := 3.9 if v.name == "Bus" else 2.3
		var other_w := 1.3 if v.name == "Bus" else 1.0

		# Hedef pozisyonda çakışma?
		var offset2: Vector3 = v.global_position - next_position
		offset2.y = 0.0
		if offset2.dot(dir) > -self_half and absf(offset2.dot(dir)) < self_half + other_half and absf(offset2.dot(right)) < self_w + other_w:
			return false

		# Swept yol boyunca çakışma.
		if sweep_len > 0.001:
			var proj: float = (v.global_position - global_position).dot(sweep_fwd)
			if proj >= -self_half and proj < sweep_len + self_half + other_half:
				var offset: Vector3 = v.global_position - global_position
				offset.y = 0.0
				var perp: float = (offset - sweep_fwd * proj).length()
				if perp < self_w + other_w + 0.6:
					return false
	return true




func _sync_vehicle_collider() -> void:
	var body := get_node_or_null("VehicleCollider") as AnimatableBody3D
	if body != null:
		body.global_transform = global_transform

func interact_hint() -> String:
	var lang := "tr"
	var lm := get_node_or_null("/root/LanguageManager")
	if lm != null and lm.get("lang") != null:
		lang = str(lm.get("lang"))
	return "Aracı it" if lang == "tr" else "Push car"

func interact_with_player(player: Node) -> void:
	if player == null or not (player is Node3D):
		return
	var p := player as Node3D
	var dir: Vector3 = global_position - p.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = -p.global_transform.basis.z
	else:
		dir = dir.normalized()
	var speed := 2.5
	if p is CharacterBody3D:
		speed = maxf((p as CharacterBody3D).velocity.length(), 2.5)
	push_from_player(dir, speed)
