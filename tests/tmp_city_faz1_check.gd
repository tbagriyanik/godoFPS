extends Node
## Faz 1 şehir script'lerinin headless yükleme kontrolü.

func _ready() -> void:
	await get_tree().process_frame
	var fail := 0
	for path in [
		"res://scripts/city_hospital.gd",
		"res://scripts/city_quest_npc.gd",
		"res://scripts/city_world.gd",
		"res://scripts/trade_ui.gd",
		"res://scripts/language_data.gd",
		"res://scripts/ai_npc_dialogue.gd",
	]:
		var s = load(path)
		var ok: bool = s != null
		print(("PASS " if ok else "FAIL ") + path.get_file())
		if not ok:
			fail += 1
	# Yeni dil anahtarları
	for key in ["city.hospital", "hint.city_hospital", "hospital.heal", "hospital.healed",
		"city.quest_npc", "hint.city_quest", "quest.city_done", "map.hospital", "map.quest"]:
		var v: String = LanguageManager.t(key)
		var ok2: bool = not v.is_empty() and v != key
		print(("PASS " if ok2 else "FAIL ") + "lang " + key)
		if not ok2:
			fail += 1
	print("FAILURES: %d" % fail)
	get_tree().quit(1 if fail > 0 else 0)
