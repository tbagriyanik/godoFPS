extends StaticBody3D

@export var target_light: Light3D
var audio: AudioStreamPlayer3D
var _original_energy: float = 2.0
var _controlled_lights: Array[Light3D] = []
var _original_energies: Dictionary = {}

func _ready() -> void:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	if target_light:
		_original_energy = target_light.light_energy
		_controlled_lights.append(target_light)
		_original_energies[target_light.get_instance_id()] = target_light.light_energy
	# Evin diğer lambası açık kalırsa ışık kapatılmış hissi oluşmuyor.
	# Ana oda ve üst kat lambasını aynı anahtara bağla.
	var lights_root := get_node_or_null("../Lights")
	if lights_root:
		for child in lights_root.get_children():
			if child is Light3D and not _controlled_lights.has(child):
				_controlled_lights.append(child)
				_original_energies[child.get_instance_id()] = child.light_energy
	audio = AudioStreamPlayer3D.new()
	audio.stream = SFX.make_switch_sound()
	add_child(audio)

func interact_hint() -> String:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	var on := false
	for light in _controlled_lights:
		if is_instance_valid(light) and light.light_energy > 0.0:
			on = true
			break
	return LanguageManager.t("hint.light_off" if on else "hint.light_on")

func interact() -> void:
	if target_light == null:
		target_light = get_node_or_null("../Lights/RoomLight") as Light3D
	var turn_on := false
	for light in _controlled_lights:
		if is_instance_valid(light) and light.light_energy > 0.0:
			turn_on = false
			break
		turn_on = true
	for light in _controlled_lights:
		if not is_instance_valid(light):
			continue
		if turn_on:
			light.light_energy = float(_original_energies.get(light.get_instance_id(), _original_energy))
		else:
			light.light_energy = 0.0
	if audio:
		audio.play()
