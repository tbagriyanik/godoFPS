extends Node3D
## Uçan böcekler: kelebek ve arı. Bir merkez nokta etrafında süzülür.

@export var bug_kind: String = "butterfly" # "butterfly" veya "bee"

var rng := RandomNumberGenerator.new()
var anchor := Vector3.ZERO
var target := Vector3.ZERO
var retarget_timer := 0.0
var anim_time := 0.0
var wings: Array[Node3D] = []
var flap_speed := 16.0
var move_speed := 1.4
var base_speed := 1.4
var _player: Node3D = null
var night_active := false
var _activity_hidden := false

const FLEE_DIST := 4.5
const FLEE_SPEED_MULT := 2.4

func _ready() -> void:
	add_to_group("animals")
	rng.randomize()
	if anchor == Vector3.ZERO:
		anchor = global_position
	_build_visual()
	_pick_target()
	var audio := AudioStreamPlayer3D.new()
	audio.name = "BuzzAudio"
	audio.stream = SFX.make_buzz_loop(bug_kind)
	audio.bus = SFX.BUS_AMBIENT
	audio.volume_db = -9.0 if bug_kind == "bee" else -13.0
	audio.max_distance = 20.0
	audio.unit_size = 2.0
	add_child(audio)
	audio.play()
	var w := get_parent()
	if w:
		_player = w.get_node_or_null("Player") as Node3D

func _build_visual() -> void:
	var is_bee := bug_kind == "bee"
	var body_col: Color
	var wing_col: Color
	if is_bee:
		body_col = Color(0.9, 0.7, 0.1)
		wing_col = Color(0.95, 0.92, 0.7, 0.55)
		flap_speed = 34.0
		move_speed = 2.0
		base_speed = 2.0
	else:
		var hues := [
			Color(0.95, 0.6, 0.7),
			Color(0.6, 0.8, 0.95),
			Color(0.95, 0.85, 0.5),
			Color(0.8, 0.6, 0.95),
		]
		body_col = hues[rng.randi() % hues.size()]
		wing_col = Color(1.0, 0.95, 1.0, 0.5)
		base_speed = move_speed

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = body_col
	bmat.roughness = 0.8

	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.035 if is_bee else 0.022
	bm.height = bm.radius * 2.0
	bm.radial_segments = 8
	bm.rings = 5
	bm.material = bmat
	body.mesh = bm
	body.scale = Vector3(1.0, 0.8, 1.6)
	body.visibility_range_end = 90.0
	add_child(body)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.012
	hm.height = 0.024
	hm.radial_segments = 6
	hm.rings = 4
	hm.material = bmat
	head.mesh = hm
	head.position = Vector3(0.0, 0.005, 0.045)
	head.scale = Vector3(1.0, 0.8, 1.0)
	add_child(head)

	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = wing_col
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wmat.roughness = 0.4

	for side in [1.0, -1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.02 * side, 0.015, 0.0)
		add_child(pivot)
		var wing := MeshInstance3D.new()
		var wm := SphereMesh.new()
		wm.radius = 0.06
		wm.height = 0.014
		wm.radial_segments = 12
		wm.rings = 5
		wm.material = wmat
		wing.mesh = wm
		wing.scale = Vector3(1.0, 1.0, 0.85)
		wing.position = Vector3(0.062 * side, 0.0, -0.005)
		wing.visibility_range_end = 90.0
		pivot.add_child(wing)
		wings.append(pivot)

func set_night_hidden(hidden: bool) -> void:
	if _activity_hidden == hidden:
		return
	_activity_hidden = hidden
	visible = not hidden
	process_mode = Node.PROCESS_MODE_DISABLED if hidden else Node.PROCESS_MODE_INHERIT
	var audio := get_node_or_null("BuzzAudio") as AudioStreamPlayer3D
	if audio:
		if hidden and audio.playing:
			audio.stop()
		elif not hidden and not audio.playing:
			audio.play()

func _pick_target() -> void:
	retarget_timer = rng.randf_range(1.2, 3.5)
	var a := rng.randf_range(0.0, TAU)
	var r := rng.randf_range(0.8, 4.5)
	target = anchor + Vector3(cos(a) * r, rng.randf_range(-0.5, 0.9), sin(a) * r)
	var min_y := anchor.y - 0.9
	if target.y < min_y:
		target.y = min_y

func _process(delta: float) -> void:
	anim_time += delta
	retarget_timer -= delta
	# Oyuncu yaklaşınca kaç: hedefi oyuncunun tersine seç, hızlan
	var fleeing := false
	if _player and is_instance_valid(_player):
		var pd := global_position.distance_to(_player.global_position)
		if pd < FLEE_DIST:
			fleeing = true
			var away := global_position - _player.global_position
			away.y = 0.0
			if away.length() > 0.05:
				target = global_position + away.normalized() * 5.5 \
					+ Vector3(0.0, rng.randf_range(0.4, 1.1), 0.0)
				retarget_timer = maxf(retarget_timer, 0.35)
	move_speed = base_speed * (FLEE_SPEED_MULT if fleeing else 1.0)
	if retarget_timer <= 0.0:
		_pick_target()
	var to := target - global_position
	var dist := to.length()
	if dist > 0.08:
		var dir := to / dist
		global_position += dir * minf(move_speed * delta, dist)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0.0, 1.0))
	global_position.y += sin(anim_time * 2.6) * 0.35 * delta
	var flap := sin(anim_time * flap_speed)
	for i in wings.size():
		wings[i].rotation.z = flap * (0.9 if i == 0 else -0.9)
