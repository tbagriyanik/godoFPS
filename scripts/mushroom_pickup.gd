extends StaticBody3D

func interact() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		player = get_node_or_null("../Player")
	if player != null and player.has_method("apply_mushroom_poison"):
		player.apply_mushroom_poison(60.0)
	queue_free()
