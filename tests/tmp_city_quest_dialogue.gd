extends Node
## city_quest.dialogue hızlı doğrulaması: TR+EN kaynaklar yüklenir,
## deliver dalı öğün sayısına göre doğru metni üretir, menü teklif gösterir.

var _fail := 0
var _dm: Node = null

func _check(label: String, condition: bool) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		_fail += 1

func _first_text(res: Resource, cue: String, states: Array) -> String:
	var line = await _dm.get_next_dialogue_line(res, cue, states)
	return "" if line == null else str(line.text)

func _ready() -> void:
	await get_tree().process_frame
	_dm = get_node_or_null("/root/DialogueManager")
	_check("DialogueManager autoload", _dm != null)
	if _dm == null:
		get_tree().quit(1)
		return
	for path in ["res://dialogues/city_quest.dialogue", "res://dialogues/city_quest.en.dialogue"]:
		var res: Resource = load(path)
		_check("yüklendi: " + path.get_file(), res != null)
		if res == null:
			continue
		var f: String = path.get_file()
		var t1 := await _first_text(res, "deliver", [{"meal_count": 4}, {}, {"quest_stage": 1, "quest_completions": 0}])
		_check(f + " deliver>=3", t1.contains("Dur bakalım") or t1.contains("Let's see"))
		var t2 := await _first_text(res, "deliver", [{"meal_count": 1}, {}, {"quest_stage": 1, "quest_completions": 0}])
		_check(f + " deliver<3", t2.contains("Henüz tam değil") or t2.contains("Not quite"))
		var t3 := await _first_text(res, "deliver", [{"meal_count": 0}, {}, {"quest_stage": 1, "quest_completions": 0}])
		_check(f + " deliver0", t3.contains("hiç öğün yok") or t3.contains("no meals"))
		var t4 := await _first_text(res, "menu", [{"meal_count": 0}, {}, {"quest_stage": 0, "quest_completions": 0}])
		_check(f + " menu", not t4.is_empty())
	print("FAILURES: %d" % _fail)
	get_tree().quit(1 if _fail > 0 else 0)
