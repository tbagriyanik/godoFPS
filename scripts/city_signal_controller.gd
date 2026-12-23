extends Node3D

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
## Yaya isteği yeşili kısaltıp daha erken yaya açar.
const WALK_REQUEST_GRACE := 3.0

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
	if _walk_requested and state in [0, 3]:
		axis_is_green = false
	if axis_is_green:
		return false
	var delta := global_position - vehicle.global_position
	delta.y = 0.0
	var ahead := delta.dot(forward)
	var lateral := absf(delta.dot(forward.cross(Vector3.UP)))
	return ahead > 0.0 and ahead <= distance and lateral < 6.0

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
		if amber_lamp:
			amber_lamp.visible = amber_lamp_on
		if green_lamp:
			green_lamp.visible = green
