extends StaticBody3D
## Maden çıkışı: oyuncuyu ana haritaya geri döndürür.

func interact_hint() -> String:
	return "🚪 Ana Haritaya Dön" if LanguageManager.lang == "tr" else "🚪 Return to Main Map"

func interact_with_player(player: Node) -> void:
	var session := get_node_or_null("/root/GameSession")
	if player and player.has_method("clear_mine_poison"):
		player.clear_mine_poison()
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	# Mine exit is a return to the active main-world session, not a fresh start.
	var world := get_tree().current_scene
	if session and world and session.has_method("save_world"):
		session.save_world(world)
	if session and session.has_method("request_main_scene_resume_after_city"):
		session.request_main_scene_resume_after_city()
	if session and session.has_method("transition_to_scene"):
		session.transition_to_scene("res://main.tscn", "⏳ Ana Harita yükleniyor...")
	else:
		get_tree().change_scene_to_file("res://main.tscn")
