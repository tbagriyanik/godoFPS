extends StaticBody3D

@export var target_light: Light3D
var audio: AudioStreamPlayer3D

func _ready() -> void:
	if target_light == null:
		target_light = get_node_or_null("../RoomLight") as Light3D
	audio = AudioStreamPlayer3D.new()
	audio.stream = SFX.make_switch_sound()
	add_child(audio)

func interact() -> void:
	if target_light == null:
		target_light = get_node_or_null("../RoomLight") as Light3D
	if target_light:
		target_light.visible = not target_light.visible
	if audio:
		audio.play()
