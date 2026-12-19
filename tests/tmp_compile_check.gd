extends Node
func _ready() -> void:
	await get_tree().process_frame
	var fail := 0
	for p in ["res://scripts/ai_npc_dialogue.gd", "res://scripts/phone_ui.gd"]:
		var s = load(p)
		print(("PASS " if s != null else "FAIL ") + p.get_file())
		if s == null: fail += 1
	get_tree().quit(fail)
