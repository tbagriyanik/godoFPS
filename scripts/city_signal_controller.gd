extends Node3D

const PHASE_DURATION := 8.0
const AMBER_DURATION := 1.2
const WALK_DURATION := 5.0

var street_axis := "z"
var phasing_offset := 0
var _phase := 0.0
var _walk_requested := false

func _ready() -> void:
	_phase = float(phasing_offset) * 3.75
	_refresh_lamps()

func _process(delta: float) -> void:
	_phase = fmod(_phase + delta, PHASE_DURATION * 2.0 + WALK_DURATION * 2.0)
	if _walk_requested and _phase >= PHASE_DURATION * 2.0 + WALK_DURATION:
		_walk_requested = false
	_refresh_lamps()

func vehicle_must_stop(vehicle: Node3D, forward: Vector3, distance: float = 6.0) -> bool:
	var axis := "x" if absf(forward.x) > absf(forward.z) else "z"
	var axis_is_green := street_axis == axis and (_phase < PHASE_DURATION if street_axis == "z" else _phase >= PHASE_DURATION * 2.0 + WALK_DURATION)
	if _walk_requested:
		axis_is_green = false
	if axis_is_green:
		return false
	var delta := global_position - vehicle.global_position
	delta.y = 0.0
	return delta.dot(forward) > 0.0 and delta.length() < distance

func request_walk_phase() -> void:
	_walk_requested = true

func is_crossing_walk_phase() -> bool:
	return (_phase >= PHASE_DURATION + AMBER_DURATION and _phase < PHASE_DURATION * 2.0 + WALK_DURATION) \
		or _phase >= PHASE_DURATION * 2.0 + WALK_DURATION + PHASE_DURATION + AMBER_DURATION

func _refresh_lamps() -> void:
	var phase_time := fmod(_phase, PHASE_DURATION)
	var amber := phase_time >= PHASE_DURATION - AMBER_DURATION
	var z_green := _phase < PHASE_DURATION or _phase >= PHASE_DURATION * 2.0 + WALK_DURATION
	var x_green := _phase >= PHASE_DURATION + WALK_DURATION or _phase < PHASE_DURATION * 2.0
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
