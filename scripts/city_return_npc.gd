extends StaticBody3D

func interact_hint() -> String:
	return LanguageManager.t("hint.city_return_npc")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var world := get_parent()
	var dialog := world.get_node_or_null("NpcDialog") if world else null
	if dialog and dialog.has_method("open"):
		var options: Array = [
			{"text": LanguageManager.t("npc.return_home"), "after_close": func() -> void:
				if world and world.has_method("_return_home_from_city"):
					world._return_home_from_city()},
			{"text": LanguageManager.t("npc.chat"), "action": func() -> String:
				return LanguageManager.t("city.return_npc_chat")}
		]
		dialog.open(player, self, LanguageManager.t("city.return_npc_title"),
			LanguageManager.t("city.return_npc_line"), options)
		return
	if world and world.has_method("_return_home_from_city"):
		world._return_home_from_city()
