extends Node
## Basit prova: gul_ana.dialogue dosyasını yükler; koşul, atlama, rastgele
## replik, set ve {{değişken}} özelliklerini farklı dallarda dener.

func _check(label: String, condition: bool) -> void:
	print(("PASS " if condition else "FAIL ") + label)

func _ready() -> void:
	await get_tree().process_frame
	var res: Resource = load("res://dialogues/gul_ana.dialogue")
	_check("dialogue yüklendi", res != null)
	if res == null:
		get_tree().quit()
		return

	# Balon sahnesi ayrıştırılabiliyor mu?
	var balloon_scene: PackedScene = load("res://ui/dialogue_balloon.tscn")
	var balloon: Node = balloon_scene.instantiate() if balloon_scene != null else null
	_check("balon sahnesi yüklendi", balloon != null)
	if balloon != null:
		balloon.free()

	var state: Dictionary = {
		"gul_story_seen": false,
		"eagle_unlocked": true,
		"eagle_defeated": false,
		"apple_count": 5,
		"money": 0,
		"venom_count": 0,
		"mushroom_poisoned": false,
		"gul_favor": 0,
	}

	# İlk karşılaşma: replikleri ilerlet, hikâye bayrağı set edilmeli.
	var line = await DialogueManager.get_next_dialogue_line(res, "start", [state])
	_check("ilk replik geldi", line != null and not line.text.is_empty())
	for i in range(8):
		if state.get("gul_story_seen") == true or line == null:
			break
		line = await DialogueManager.get_next_dialogue_line(res, line.next_id, [state])
	_check("set gul_story_seen", state.get("gul_story_seen") == true)

	# Elma dalı: geçit kapalıyken sayaç metne yazılır.
	var apple_state: Dictionary = {"eagle_unlocked": false, "apple_count": 2}
	line = await DialogueManager.get_next_dialogue_line(res, "apples", [apple_state])
	_check("elma dalı", line != null and line.text.contains("2"))

	# Kartal dalı: eagle_unlocked true iken açık geçit repliği.
	line = await DialogueManager.get_next_dialogue_line(res, "eagle", [state])
	_check("kartal dalı", line != null and line.text.contains("Geçit açıldı"))

	# Veda dalı ve bitiş.
	line = await DialogueManager.get_next_dialogue_line(res, "farewell", [state])
	_check("veda repliği", line != null and not line.text.is_empty())
	line = await DialogueManager.get_next_dialogue_line(res, line.next_id, [state])
	_check("diyalog END ile bitti", line == null)

	# Uçtan uca akış: balonu aç, son seçeneği (veda) seç, kapanışı doğrula.
	var started := DialogueFlow.start_dialogue("res://dialogues/gul_ana.dialogue", "start", null, [state])
	_check("DialogueFlow başladı", started)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("oyun duraklatıldı", get_tree().paused)
	var flow_balloon: Node = DialogueFlow._balloon
	_check("balon ağaçta", flow_balloon != null and is_instance_valid(flow_balloon))
	var guard := 0
	while flow_balloon != null and is_instance_valid(flow_balloon) and flow_balloon.dialogue_line != null and guard < 30:
		guard += 1
		var dl = flow_balloon.dialogue_line
		var next_id: String = dl.next_id
		if dl.responses.size() > 0:
			next_id = dl.responses[dl.responses.size() - 1].next_id
		flow_balloon.next(next_id)
		await get_tree().process_frame
		await get_tree().process_frame
	_check("diyalog akışı ilerledi", guard >= 1)
	await get_tree().process_frame
	_check("duraklatma kaldırıldı", not get_tree().paused)
	_check("akış kapandı", not DialogueFlow.is_active())

	get_tree().quit()
