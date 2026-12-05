extends StaticBody3D

@export var target_light: Light3D
var audio: AudioStreamPlayer3D
var _original_energy: float = 2.0

func _ready() -> void:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	if target_light:
		_original_energy = target_light.light_energy
	audio = AudioStreamPlayer3D.new()
	audio.stream = SFX.make_switch_sound()
	add_child(audio)

func interact_hint() -> String:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	var on := target_light != null and target_light.light_energy > 0.0
	return LanguageManager.t("hint.light_off" if on else "hint.light_on")

func interact() -> void:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	if target_light:
		if target_light.light_energy > 0.0:
			target_light.light_energy = 0.0
		else:
			target_light.light_energy = _original_energy
	if audio:
		audio.play()
