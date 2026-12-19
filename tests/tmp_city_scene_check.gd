extends Node
## city.tscn duman testi: hastane ve posta NPC'si sahneye ekleniyor mu?

func _ready() -> void:
	await get_tree().process_frame
	var packed: PackedScene = load("res://city.tscn")
	var city = packed.instantiate() if packed else null
	if city == null:
		print("FAIL city.tscn yüklenemedi")
		get_tree().quit(1)
		return
	add_child(city)
	for i in 30:
		await get_tree().process_frame
	var fail := 0
	for node_name in ["CityHospital", "CityQuestNpc", "MerchantShop", "CityReturnNpc"]:
		var n := city.get_node_or_null(node_name)
		var ok: bool = n != null and n.has_method("interact_with_player")
		print(("PASS " if ok else "FAIL ") + node_name)
		if not ok:
			fail += 1
	# Harita işaretleri yeni POI'ları içeriyor mu?
	var markers: Array = city.map_markers()
	var names := []
	for m in markers:
		names.append(str(m.get("text", "")))
	var has_hosp := false
	var has_post := false
	for t in names:
		if str(t).contains("Hastane") or str(t).contains("Hospital"):
			has_hosp = true
		if str(t).contains("Posta") or str(t).contains("Post"):
			has_post = true
	print(("PASS " if has_hosp else "FAIL ") + "map hastane işareti")
	print(("PASS " if has_post else "FAIL ") + "map posta işareti")
	if not has_hosp or not has_post:
		fail += 1
	print("FAILURES: %d" % fail)
	city.queue_free()
	get_tree().quit(1 if fail > 0 else 0)
