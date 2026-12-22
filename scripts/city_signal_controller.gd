extends Node3D

const PHASE_DURATION := 8.0
const AMBER_DURATION := 1.2
const WALK_DURATION := 5.0
## Yaya isteği (yaya sinyalde beklerken bastığında) yeşili kısaltıp yaya
## fazına daha hızlı geçmek için kullanılan azami bekleme; trafiği kilitlemeden
## yayaların geçit önünde uzun süre toplanmasını engeller.
const WALK_REQUEST_GRACE := 3.0

var street_axis := "z"
var phasing_offset := 0
var _phase := 0.0
var _walk_requested := false

func _ready() -> void:
	_phase = float(phasing_offset) * 3.75
	_refresh_lamps()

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
	# 0: Z yönü yeşil, 1: Z sarı, 2: yaya geçişi,
	# 3: X yönü yeşil, 4: X sarı, 5: yaya geçişi.
	var t := fmod(phase, _cycle_duration())
	var green_end := PHASE_DURATION
	var z_walk_end := green_end + AMBER_DURATION + WALK_DURATION
	var x_green_end := z_walk_end + PHASE_DURATION
	var x_walk_end := x_green_end + AMBER_DURATION + WALK_DURATION
	if t < green_end:
		return 0
	if t < z_walk_end:
		return 1 if t < green_end + AMBER_DURATION else 2
	if t < x_green_end:
		return 3
	if t < x_walk_end:
		return 4 if t < x_green_end + AMBER_DURATION else 5
	return 0

func vehicle_must_stop(vehicle: Node3D, forward: Vector3, distance: float = 6.0) -> bool:
	var axis := "x" if absf(forward.x) > absf(forward.z) else "z"
	# Bu ışık yalnızca atandığı akış yönünü yönetir. Yakındaki dikey/yatay
	# yoldaki ışıklar bu araca yanlışlıkla kırmızı uygulamamalı.
	if axis != street_axis:
		return false
	var state := _phase_state()
	var axis_is_green := (street_axis == "z" and state == 0) or (street_axis == "x" and state == 3)
	if _walk_requested and state in [0, 3]:
		axis_is_green = false
	if axis_is_green:
		return false
	var delta := global_position - vehicle.global_position
	delta.y = 0.0
	var ahead := delta.dot(forward)
	var lateral := absf(delta.dot(forward.cross(Vector3.UP)))
	return ahead > 0.0 and ahead < distance and lateral < 6.0

func request_walk_phase() -> void:
	_walk_requested = true

func is_crossing_walk_phase() -> bool:
	return _phase_state() in [2, 5]

## Yaya geçişi anı yaklaşıyor mu? Yaya geçide çok yakınken yeşil geçiş
## anında yolun aksama süresini azaltmak için kullanılır.
func is_crossing_soon(lead_time: float = 1.0) -> bool:
	var t := fmod(_phase + lead_time, _cycle_duration())
	var state := _phase_state_for(t)
	return state in [1, 4] and _walk_requested

func _refresh_lamps() -> void:
	var state := _phase_state()
	var z_green := state == 0
	var x_green := state == 3
	var amber := (street_axis == "z" and state == 1) or (street_axis == "x" and state == 4)
	for post in get_children():
		var green := (street_axis == "z" and z_green) or (street_axis == "x" and x_green)
		var red_lamp := post.get_node_or_null("SignalLamp0") as MeshInstance3D
		var amber_lamp := post.get_node_or_null("SignalLamp1") as MeshInstance3D
		var green_lamp := post.get_node_or_null("SignalLamp2") as MeshInstance3D
		if red_lamp:
			red_lamp.visible = not green and not amber
		if amber_lamp:
			amber_lamp.visible = not green and amber
		if green_lamp:
			green_lamp.visible = green
