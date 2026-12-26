extends Node3D

const GroupCache := preload("res://scripts/group_cache.gd")

## Sinyal fazları (tek düğüm her iki ekseni de yönetir):
## 0: Z yeşil / X kırmızı
## 1: Z sarı
## 2: yaya geçişi (her iki eksen kırmızı)
## 3: X yeşil / Z kırmızı
## 4: X sarı
## 5: yaya geçişi (her iki eksen kırmızı)
const PHASE_DURATION := 8.0
const AMBER_DURATION := 1.2
const WALK_DURATION := 5.0
## Yaya isteği yalnızca yaklaşan yaya geçişi ipucunu işaretler; araç akışını kesmez.
const WALK_REQUEST_GRACE := 3.0
## Kırmızıda durmaya neden olan dik yöndeki araç kavşağa gerçekten yakın olmalı.
const CROSS_TRAFFIC_RANGE := 13.0

## street_axis: API uyumluluğu için tutulur (daha önce tek ekseni yönetirdi).
## Şimdi her düğüm ikisi de yönetir; bu alan sadece testler ve rologlamada kullanılır.
var street_axis := "z"
var phasing_offset := 0
## Kapalıysa (elektrik kesintisi vb.) sinyal araçları durdurmaz; kavşakta sağdan gelene yol verme kuralı geçerli olur.
var powered := true
var _phase := 0.0
var _walk_requested := false

func _ready() -> void:
	_phase = fmod(float(phasing_offset) * 3.75, _cycle_duration())
	_ensure_unique_lamp_materials()
	_refresh_lamps()

func _ensure_unique_lamp_materials() -> void:
	# Shared materials cause all signals to glow together; give each lamp its own copy.
	for post in get_children():
		for i in 3:
			var lamp := post.get_node_or_null("SignalLamp%d" % i) as MeshInstance3D
			if lamp == null or lamp.mesh == null:
				continue
			var base_mat: Material = lamp.get_surface_override_material(0)
			if base_mat == null and lamp.mesh is BoxMesh:
				base_mat = (lamp.mesh as BoxMesh).material
			if base_mat == null:
				continue
			var unique_mat := base_mat.duplicate() as Material
			lamp.set_surface_override_material(0, unique_mat)

func _process(delta: float) -> void:
	_phase = fmod(_phase + delta, _cycle_duration())
	if _walk_requested and _phase >= PHASE_DURATION + AMBER_DURATION + WALK_DURATION + PHASE_DURATION:
		_walk_requested = false
	_refresh_lamps()

func _cycle_duration() -> float:
	return 2.0 * (PHASE_DURATION + AMBER_DURATION + WALK_DURATION)

func _phase_state() -> int:
	return _phase_state_for(_phase)

func _phase_state_for(phase: float) -> int:
	var t := fmod(phase, _cycle_duration())
	var green_end := PHASE_DURATION
	var z_walk_end := green_end + AMBER_DURATION + WALK_DURATION
	var x_green_end := z_walk_end + PHASE_DURATION
	var x_walk_end := x_green_end + AMBER_DURATION + WALK_DURATION
	if t < green_end:
		return 0  # Z yeşil
	if t < z_walk_end:
		return 1 if t < green_end + AMBER_DURATION else 2  # Z sarı / yaya
	if t < x_green_end:
		return 3  # X yeşil
	if t < x_walk_end:
		return 4 if t < x_green_end + AMBER_DURATION else 5  # X sarı / yaya
	return 0

## Verilen araç yönünün ekseni için bu ışıkta durup durmadığını döner.
## Tek düğüm her iki ekseni de denetler: z-yönlü araç state 0'da, x-yönlü araç
## state 3'da yeşildir; diğer fazlarda (veya yaya isteğiyle) mesafe içinde durur.
func vehicle_must_stop(vehicle: Node3D, forward: Vector3, distance: float = 6.0) -> bool:
	if not powered:
		return false
	var axis := "x" if absf(forward.x) > absf(forward.z) else "z"
	var state := _phase_state()
	var axis_is_green := (axis == "z" and state == 0) or (axis == "x" and state == 3)
	if axis_is_green:
		return false
	# Boş yolda kırmızıda bekleme yok: kavşağa dik yönden yaklaşan araç yoksa geç.
	# Yalnızca gerçek yaya geçişi fazında (veya çapraz araç çok yakındaysa) dur.
	var pedestrian_hold := state in [2, 5]
	if not pedestrian_hold and not _cross_traffic_approaching(vehicle, forward):
		return false
	var delta := global_position - vehicle.global_position
	delta.y = 0.0
	var ahead := delta.dot(forward)
	var lateral := absf(delta.dot(forward.cross(Vector3.UP)))
	return ahead > 0.0 and ahead <= distance and lateral < 6.0

## Kavşağa dik yönden, menzil içinde ve kavşağa doğru giden bir araç var mı?
func _cross_traffic_approaching(vehicle: Node3D, forward: Vector3) -> bool:
	for entry in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
		var other := entry as Node3D
		if other == null or other == vehicle:
			continue
		var other_forward := Vector3(sin(other.rotation.y), 0.0, cos(other.rotation.y))
		if absf(other_forward.dot(forward)) > 0.7:
			continue
		var to_node := global_position - other.global_position
		to_node.y = 0.0
		if to_node.length() > CROSS_TRAFFIC_RANGE:
			continue
		if to_node.dot(other_forward) > 0.0:
			return true
	return false

func request_walk_phase() -> void:
	_walk_requested = true

func is_crossing_walk_phase() -> bool:
	return _phase_state() in [2, 5]

## Yaya geçişi anı yaklaşıyor mu? Yeşil -> sarı -> yaya penceresini işaret eder.
func is_crossing_soon(lead_time: float = 1.0) -> bool:
	var t := fmod(_phase + lead_time, _cycle_duration())
	var state := _phase_state_for(t)
	return state in [1, 4] and _walk_requested

func _refresh_lamps() -> void:
	var state := _phase_state()
	var z_green := state == 0
	var x_green := state == 3
	var amber := (street_axis == "z" and state == 1) or (street_axis == "x" and state == 4)
	var any_green := z_green or x_green
	for post in get_children():
		var red_lamp := post.get_node_or_null("SignalLamp0") as MeshInstance3D
		var amber_lamp := post.get_node_or_null("SignalLamp1") as MeshInstance3D
		var green_lamp := post.get_node_or_null("SignalLamp2") as MeshInstance3D
		var green := any_green
		var red_lamp_on := not green and not amber
		var amber_lamp_on := not green and amber
		if red_lamp:
			red_lamp.visible = red_lamp_on
			# Kırmızı ışığında halo glow ekle
			var red_mat := _lamp_material(red_lamp)
			if red_mat:
				red_mat.emission_enabled = red_lamp_on
				red_mat.emission = Color(1.0, 0.1, 0.1)
				red_mat.emission_energy_multiplier = 5.0 if red_lamp_on else 0.0
		if amber_lamp:
			amber_lamp.visible = amber_lamp_on
			# Sarı ışığında halo glow ekle
			var amber_mat := _lamp_material(amber_lamp)
			if amber_mat:
				amber_mat.emission_enabled = amber_lamp_on
				amber_mat.emission = Color(1.0, 0.8, 0.1)
				amber_mat.emission_energy_multiplier = 5.0 if amber_lamp_on else 0.0
		if green_lamp:
			green_lamp.visible = green
			# Yeşil ışığında halo glow ekle
			var green_mat := _lamp_material(green_lamp)
			if green_mat:
				green_mat.emission_enabled = green
				green_mat.emission = Color(0.1, 0.8, 0.2)
				green_mat.emission_energy_multiplier = 5.0 if green else 0.0

func _lamp_material(lamp: MeshInstance3D) -> StandardMaterial3D:
	var mat := lamp.get_surface_override_material(0) as StandardMaterial3D
	if mat == null and lamp.mesh is BoxMesh:
		mat = (lamp.mesh as BoxMesh).material as StandardMaterial3D
	return mat
