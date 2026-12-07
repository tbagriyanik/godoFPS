extends StaticBody3D
## Güneydeki altın madeni girişi: oyuncuyu labirent maden haritasına götürür.

func interact_hint() -> String:
	return "[E] ⛏️ Altın Madenine Gir"

func interact_with_player(player: Node) -> void:
	var w := get_parent()
	var session := get_node_or_null("/root/GameSession")
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	if w and session and session.has_method("save_world"):
		session.save_world(w)
	if session and session.has_method("show_loading"):
		session.show_loading("⏳ Altın Madeni yükleniyor...")
	get_tree().change_scene_to_file("res://mine.tscn")
