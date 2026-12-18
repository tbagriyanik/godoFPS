extends StaticBody3D
var _dialogue_action: String = ""

func _ready() -> void:
	add_to_group("water_ripple_objects")

func interact_hint() -> String:
	return LanguageManager.t("hint.city_return_npc")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var world := get_parent()
	if world == null:
		return
	_dialogue_action = ""
	DialogueManager.passed_cue.connect(_on_city_return_passed_cue)
	var started := DialogueFlow.start_dialogue("res://dialogues/city_return.dialogue", "start", player, [world, self], func() -> void:
		DialogueManager.passed_cue.disconnect(_on_city_return_passed_cue)
		if _dialogue_action == "return_home" and world.has_method("_return_home_from_city"):
			world._return_home_from_city()
		_dialogue_action = ""
	)
	# Diyalog başlamadıysa callback asla çağrılmaz; bağlantıyı hemen kopardık
	# ki sonraki etkileşimlerde tekrar bağlanma hatası/stale callback olmasın.
	if not started:
		DialogueManager.passed_cue.disconnect(_on_city_return_passed_cue)
		_dialogue_action = ""

func _on_city_return_passed_cue(cue: String) -> void:
	if cue == "return_home":
		_dialogue_action = cue
