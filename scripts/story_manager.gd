class_name StoryManager
extends RefCounted

const ENDING_GOOD := "good"
const ENDING_BAD := "bad"
const ENDING_SECRET := "secret"

static func ensure_state(world: Node) -> void:
	if world == null:
		return
	if not ("story_stage" in world):
		world.set("story_stage", 0)
	if not ("ending_choice" in world):
		world.set("ending_choice", "")
	if not ("secret_ending_unlocked" in world):
		world.set("secret_ending_unlocked", false)

static func on_boss_defeated(world: Node) -> void:
	if world == null:
		return
	ensure_state(world)
	world.set("story_stage", maxi(int(world.get("story_stage")), 1))
	# Kartal önce öldüyse secret bayrağı burada da hesaplanmalı.
	world.set("secret_ending_unlocked", bool(world.get("boss_defeated")) and bool(world.get("eagle_defeated")))

static func on_eagle_defeated(world: Node) -> void:
	if world == null:
		return
	ensure_state(world)
	world.set("story_stage", maxi(int(world.get("story_stage")), 2))
	world.set("secret_ending_unlocked", bool(world.get("boss_defeated")) and bool(world.get("eagle_defeated")))

static func choose_ending(world: Node, ending: String) -> bool:
	if world == null or ending not in [ENDING_GOOD, ENDING_BAD, ENDING_SECRET]:
		return false
	ensure_state(world)
	if ending == ENDING_SECRET and not bool(world.get("secret_ending_unlocked")):
		return false
	world.set("ending_choice", ending)
	world.set("story_stage", 3)
	return true
