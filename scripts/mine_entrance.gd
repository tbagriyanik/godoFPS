extends StaticBody3D
## Güneydeki altın madeni girişi: oyuncuyu labirent maden haritasına götürür.

func interact_hint() -> String:
	return "⛏️ Altın Madenine Gir" if LanguageManager.lang == "tr" else "⛏️ Enter Gold Mine"

func interact_with_player(player: Node) -> void:
	var w := get_parent()
	var session := get_node_or_null("/root/GameSession")
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	if w and session and session.has_method("save_world"):
		session.save_world(w)
	if session and session.has_method("transition_to_scene"):
		session.transition_to_scene("res://mine.tscn", "⏳ Altın Madeni yükleniyor...")
	else:
		get_tree().change_scene_to_file("res://mine.tscn")
