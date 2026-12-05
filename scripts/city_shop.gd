extends StaticBody3D

func interact_hint() -> String:
	return LanguageManager.t("hint.city_shop")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var world := get_parent()
	if world and world.has_method("_return_home_from_city"):
		world._return_home_from_city()
