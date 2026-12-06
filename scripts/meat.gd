extends RigidBody3D

func interact_hint() -> String:
	return LanguageManager.t("hint.meat")

func interact_with_player(player: CharacterBody3D) -> void:
	if player.has_method("collect_meat") and not player.collect_meat(1):
		return
	queue_free()
