extends StaticBody3D
## Maden çıkışı: oyuncuyu ana haritaya geri döndürür.

func interact_hint() -> String:
	return "[E] 🚪 Ana Haritaya Dön"

func interact_with_player(player: Node) -> void:
	var session := get_node_or_null("/root/GameSession")
	if player and player.has_method("clear_mine_poison"):
		player.clear_mine_poison()
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	if session and session.has_method("show_loading"):
		session.show_loading("⏳ Ana Harita yükleniyor...")
	get_tree().change_scene_to_file("res://main.tscn")
