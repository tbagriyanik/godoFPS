extends SceneTree

const Pedestrian := preload("res://scripts/city_pedestrian.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var city := Node3D.new()
	root.add_child(city)
	var route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 10)]
	var ped := Node3D.new()
	ped.set_script(Pedestrian)
	city.add_child(ped)
	ped.add_to_group("city_pedestrians")
	ped.add_to_group("city_walkers")
	ped.configure_route(route, 0, 1.0, 7)
	ped._chat_cooldown = 0.0
	assert(not ped.is_npc_alerted(), "pedestrian starts calm")
	assert(ped.can_chat(), "calm pedestrian can chat")

	ped.anger_at_player()
	assert(ped.is_npc_alerted(), "pedestrian is alerted after stone")
	assert(not ped.can_chat(), "angry pedestrian cannot chat")
	assert(ped._goap.emotion == 3, "emotion should be ANGRY") # NpcGOAP.Emotion.ANGRY
	assert(ped.player_trust <= -25.0, "trust drops")
	assert(ped._anger_mark != null and ped._anger_mark.visible, "red ! mark visible")

	# Tekrarlanan vuruş süreyi yeniler ama güven cezasını tekrarlamaz.
	var trust_before: float = ped.player_trust
	ped.anger_at_player()
	assert(is_equal_approx(ped.player_trust, trust_before), "repeat hit does not stack trust penalty")

	# Süre dolunca normale döner.
	for i in 950:
		ped._update_anger(0.05)
	assert(not ped.is_npc_alerted(), "alert clears after anger time")
	ped._chat_cooldown = 0.0
	assert(ped.can_chat(), "pedestrian can chat again")
	assert(ped._anger_mark == null or not ped._anger_mark.visible, "mark hidden")

	ped.free()
	city.free()
	print("pedestrian anger tests passed.")
	quit()
