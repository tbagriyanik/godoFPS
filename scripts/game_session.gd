extends Node

var player_state: Dictionary = {}
var has_state := false
var world_state: Dictionary = {}
var has_world_state := false
var resume_main_scene_after_city := false

func request_main_scene_resume_after_city() -> void:
	resume_main_scene_after_city = true

func consume_main_scene_resume_after_city() -> bool:
	var should_resume := resume_main_scene_after_city
	resume_main_scene_after_city = false
	return should_resume

func save_player(player: Node) -> void:
	if player == null:
		return
	for key in ["health", "stamina", "meat_count", "cooked_meat_count", "dried_meat_count", "fruit_count", "apple_count", "wood_count", "arrow_count", "money", "armor_level", "armor_durability", "has_crossbow", "weapon_mode"]:
		if key in player:
			player_state[key] = player.get(key)
	has_state = true

func restore_player(player: Node) -> void:
	if not has_state or player == null:
		return
	for key in player_state:
		if key in player:
			player.set(key, player_state[key])
	if player.has_method("refresh_hud"):
		player.refresh_hud()

func save_world(world: Node) -> void:
	if world == null:
		return
	var state: Dictionary = {}
	for key in ["current_quest", "quest_progress", "last_quest_idx", "npc_quest_day", "npc_quest_done_day"]:
		if key in world:
			var value: Variant = world.get(key)
			if value is Dictionary or value is Array:
				value = value.duplicate(true)
			state[key] = value
	world_state = state
	has_world_state = true

func restore_world(world: Node) -> void:
	if not has_world_state or world == null:
		return
	for key in world_state:
		if key in world:
			world.set(key, world_state[key])
	if world.has_method("_update_quest_label"):
		world._update_quest_label()
