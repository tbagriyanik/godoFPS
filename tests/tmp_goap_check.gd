extends SceneTree

const Pedestrian := preload("res://scripts/city_pedestrian.gd")
const NpcGOAP := preload("res://scripts/npc_goap.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	GameSettings.ensure_loaded()

	# --- 1) Planlayıcı birim kontrolleri ---
	var goal := {"name": "eat", "desired": {"fed": true}}
	var actions := [
		{"name": "eat", "cost": 0.5, "preconditions": {"hungry": true, "has_food": true}, "effects": {"fed": true}},
		{"name": "buy_food", "cost": 3.0, "preconditions": {"hungry": true, "has_food": false, "has_money": true}, "effects": {"has_food": true}},
	]
	# hungry + food yok + para yok: hiçbir eylem fed üretemez -> boş plan
	var plan := NpcGOAP.plan(goal, actions, {"hungry": true, "has_food": false, "has_money": false})
	assert(plan.is_empty(), "Planner must return empty when no action chain reaches the goal")
	# İki adımlı zincir: buy_food -> eat
	plan = NpcGOAP.plan(goal, actions, {"hungry": true, "has_food": false, "has_money": true})
	assert(plan.size() == 2 and plan[0].name == "buy_food" and plan[1].name == "eat", "Planner must chain buy_food -> eat, got %s" % str(plan))

	# --- 2) Yaya entegrasyonu: yaralı + güvenli oyuncu -> help errand -> bekleme -> yardım ---
	var city := Node3D.new()
	root.add_child(city)
	var route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 10), Vector3(10, 0, 10), Vector3(10, 0, 0)]
	var person := Node3D.new()
	person.set_script(Pedestrian)
	city.add_child(person)
	person.configure_route(route, 0, 1.0, 7)

	var player := Node3D.new()
	player.add_to_group("player")
	city.add_child(player)
	player.global_position = Vector3(2.0, 0.0, 2.0)
	person.global_position = Vector3(0.0, 0.0, 1.0)

	person.health = 20.0       # < GOAP_HURT_LIMIT (35) -> hurt
	person.player_trust = 60.0 # >= 25 -> trusted
	person.hunger = 100.0
	person._goap_replan_t = 0.0
	for i in 10:
		person._process(0.1)
	assert(person._errand == "help", "Hurt+trusted pedestrian must start help errand, got '%s'" % person._errand)
	# Baş üstü "!" işareti yaklaşırken görünmeli
	assert(person._help_mark != null and person._help_mark.visible and person._help_mark.text == "!",
		"Approaching help request must show '!' mark")

	# Varış simülasyonu: oyuncunun 3m yakınına ışınla ve varışı tetikle
	person.global_position = Vector3(2.0, 0.0, 4.5)
	person._arrive_at_destination()
	assert(person._help_asking, "Arrival near player must start help-ask wait")
	person._process(0.1)
	assert(person._help_mark.visible and person._help_mark.text == "?",
		"Waiting for help must show '?' mark, got '%s' visible=%s" % [person._help_mark.text, person._help_mark.visible])

	# Oyuncu yiyecek verir: can toparlanınca işaret söner, bekleyiş biter
	for i in 4:
		person.receive_help("apple")
	assert(not person.needs_help(), "Health should recover above GOAP_HURT_LIMIT")
	person._process(0.1)
	assert(not person._help_asking and not person._help_mark.visible,
		"Help mark must hide after recovery")

	# --- 3) Güvenilmeyen oyuncu: help errand başlamamalı ---
	var stranger := Node3D.new()
	stranger.set_script(Pedestrian)
	city.add_child(stranger)
	stranger.configure_route(route, 0, 1.0, 9)
	stranger.global_position = Vector3(0.0, 0.0, 1.0)
	stranger.health = 10.0
	stranger.player_trust = -50.0
	stranger.hunger = 100.0
	stranger._goap_replan_t = 0.0
	for i in 10:
		stranger._process(0.1)
	assert(stranger._errand != "help", "Distrusted player must not trigger help errand")

	print("GOAP help-request integration tests passed.")
	quit()
