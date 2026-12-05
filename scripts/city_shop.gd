extends StaticBody3D

func interact_hint() -> String:
	return LanguageManager.t("hint.city_shop")

func _open_trade(player: Node) -> void:
	var tu := get_node_or_null("../TradeUI")
	if tu and tu.has_method("open"):
		tu.open(player)

func _return_home() -> void:
	var world := get_parent()
	if world and world.has_method("_return_home_from_city"):
		world._return_home_from_city()

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var world := get_parent()
	var dlg := get_node_or_null("../NpcDialog")
	if dlg and dlg.has_method("open"):
		var options: Array = [
			{"text": LanguageManager.t("npc.trade"), "after_close": _open_trade.bind(player)},
			{"text": LanguageManager.t("npc.return_home"), "after_close": _return_home},
		]
		dlg.open(player, self, LanguageManager.t("city.shop"), LanguageManager.t("merchant.greet"), options)
		return
	# Diyalog yoksa eski davranış: doğrudan dön
	if world and world.has_method("_return_home_from_city"):
		world._return_home_from_city()
