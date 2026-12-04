extends StaticBody3D

@export var open_angle_deg: float = 90.0
@export var speed: float = 6.0

var is_open: bool = false
var target_y: float = 0.0

@onready var pivot: Node3D = get_parent()
var audio: AudioStreamPlayer3D

func _ready() -> void:
	audio = AudioStreamPlayer3D.new()
	add_child(audio)

func interact() -> void:
	is_open = not is_open
	target_y = -deg_to_rad(open_angle_deg) if is_open else 0.0
	if audio:
		audio.stream = SFX.make_door_sound(is_open)
		audio.play()

func _process(delta: float) -> void:
	if pivot and absf(angle_difference(pivot.rotation.y, target_y)) > 0.001:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, target_y, speed * delta)
