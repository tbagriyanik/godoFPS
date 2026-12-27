extends StaticBody3D

@export var open_angle_deg: float = 90.0
@export var speed: float = 6.0

var is_open: bool = false
var target_y: float = 0.0

@onready var pivot: Node3D = get_parent()
var audio: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("npc_doors")
	audio = AudioStreamPlayer3D.new()
	audio.bus = SFX.BUS_SFX
	add_child(audio)

	# Kapı kulpu - kapı yüzeyine yapışık
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.72, 0.62, 0.25)
	hmat.metallic = 0.8
	hmat.roughness = 0.25

	var handle_base := MeshInstance3D.new()
	handle_base.name = "DoorHandleBase"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.16, 0.015)
	bm.material = hmat
	handle_base.mesh = bm
	handle_base.position = Vector3(0.38, 0.0, 0.055)
	add_child(handle_base)

	var handle_grip := MeshInstance3D.new()
	handle_grip.name = "DoorHandleGrip"
	var gm := BoxMesh.new()
	gm.size = Vector3(0.12, 0.035, 0.03)
	gm.material = hmat
	handle_grip.mesh = gm
	handle_grip.position = Vector3(0.34, 0.0, 0.085)
	add_child(handle_grip)

func toggle() -> void:
	interact_with_player(null)

func interact() -> void:
	interact_with_player(null)

func interact_hint() -> String:
	return LanguageManager.t("hint.door_close" if is_open else "hint.door_open")

func interact_with_player(player: Node = null) -> void:
	is_open = not is_open
	if is_open:
		var away_sign := -1.0
		if player is Node3D:
			away_sign = _away_sign_for(player.global_position)
		else:
			var p := get_tree().get_first_node_in_group("player") as Node3D
			if p == null:
				p = get_viewport().get_camera_3d()
			if p:
				away_sign = _away_sign_for(p.global_position)
		target_y = deg_to_rad(open_angle_deg) * away_sign
	else:
		target_y = 0.0
	if audio:
		audio.stream = SFX.make_door_sound(is_open)
		audio.play()

func _away_sign_for(player_pos: Vector3) -> float:
	if pivot == null:
		return -1.0
	var local := pivot.to_local(player_pos)
	# Oyuncu kapının hangi tarafındaysa kapı ters yöne açılsın.
	return -1.0 if local.z < 0.0 else 1.0

func _process(delta: float) -> void:
	if pivot and absf(angle_difference(pivot.rotation.y, target_y)) > 0.001:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, target_y, speed * delta)
