extends StaticBody3D

@export var target_light: Light3D
var audio: AudioStreamPlayer3D
var _original_energy: float = 2.0

func _ready() -> void:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	if target_light:
		_original_energy = target_light.energy
	audio = AudioStreamPlayer3D.new()
	audio.stream = SFX.make_switch_sound()
	add_child(audio)

func interact() -> void:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	if target_light:
		if target_light.energy > 0.0:
			target_light.energy = 0.0
		else:
			target_light.energy = _original_energy
	if audio:
		audio.play()
