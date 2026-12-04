extends StaticBody3D

func interact_with_player(player: CharacterBody3D) -> void:
	if player.has_method("collect_wood"):
		player.collect_wood(1)
	if player.has_method("collect_fruit"):
		player.collect_fruit(1)
