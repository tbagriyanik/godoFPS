extends SceneTree

const Pedestrian := preload("res://scripts/city_pedestrian.gd")
const Animal := preload("res://scripts/animal.gd")
const Vehicle := preload("res://scripts/city_vehicle.gd")
const Director := preload("res://scripts/city_ai_director.gd")
const Cache := preload("res://scripts/group_cache.gd")
const CityNPC := preload("res://scripts/city_npc.gd")

class CityStub extends Node3D:
	const CITY_STREET_COORDS: Array[float] = [-16.0, 0.0, 16.0]
	const CITY_ROAD_WIDTH := 9.0
	const CITY_SIDEWALK_WIDTH := 1.6

	func _is_on_road(x: float, z: float) -> bool:
		for street in CITY_STREET_COORDS:
			if absf(z - street) <= CITY_ROAD_WIDTH * 0.5 and absf(x) <= 41.0:
				return true
			if absf(x - street) <= CITY_ROAD_WIDTH * 0.5 and absf(z) <= 41.0:
				return true
		return false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	const Brain := preload("res://scripts/city_traffic_brain.gd")
	assert(Brain.first_come_yields(10.0, 9.0, 0.1, 0.9, false, false), "Later arrival must yield to earlier one")
	assert(not Brain.first_come_yields(9.0, 10.0, 0.9, 0.1, false, false), "Earlier arrival must not yield")
	assert(Brain.first_come_yields(10.0, 10.1, 0.8, 0.3, false, false), "Simultaneous arrival: lower random rank wins")
	assert(not Brain.first_come_yields(10.0, 10.1, 0.2, 0.7, false, false), "Simultaneous arrival: higher random rank yields")
	assert(Brain.first_come_yields(9.0, 10.0, 0.1, 0.9, false, true), "Siren vehicles always go first")
	assert(not Brain.first_come_yields(10.0, 9.0, 0.1, 0.9, true, false), "Non-siren vehicle never blocks siren")
	GameSettings.ensure_loaded()
	var original_mode := GameSettings.ai_mode
	var original_url := GameSettings.ai_url
	var original_model := GameSettings.ai_model
	GameSettings.ai_mode = 2
	var city_stub := CityStub.new()
	var route_builder := CityNPC.new(city_stub)
	for route: Array in route_builder._city_sidewalk_routes():
		for point: Vector3 in route:
			assert(not city_stub._is_on_road(point.x, point.z), "Pedestrian routes must stay off road surfaces")
	city_stub.free()
	var city := Node3D.new()
	root.add_child(city)
	var route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 10), Vector3(10, 0, 10), Vector3(10, 0, 0)]
	var person := Node3D.new()
	person.set_script(Pedestrian)
	city.add_child(person)
	person.add_to_group("city_pedestrians")
	person.configure_route(route, 0, 1.0, 1)
	person._chat_cooldown = 100.0
	person._home_spot = Marker3D.new()
	city.add_child(person._home_spot)
	person._home_spot.global_position = route[3]
	person._start_errand("home")
	assert(person.destination_name == ("Home" if LanguageManager.lang == "en" else "Ev"))
	assert(person._dest_corner == person._errand_corner, "An errand must target its real route corner")
	var saved_person: Dictionary = person.get_save_state()
	assert(saved_person.get("errand", "") == "home", "Active errands must be persisted")
	var restored_person := Node3D.new()
	restored_person.set_script(Pedestrian)
	city.add_child(restored_person)
	restored_person.configure_route(route, 0, 1.0, 4)
	restored_person._home_spot = person._home_spot
	restored_person.apply_save_state(saved_person)
	assert(restored_person._errand == "home" and restored_person._dest_corner == person._dest_corner,
		"Restoring an active errand must preserve its destination")
	restored_person.free()
	var simulation: Node = load("res://scripts/city_life_simulation.gd").new()
	city.add_child(simulation)
	simulation.exit_city([{
		"name": "Offline",
		"profession": "Doctor",
		"daily_activity": "sleep",
		"hunger": 50.0,
		"fatigue": 40.0,
		"health": 80.0,
		"money": 10,
		"bag": {"apple": 1},
		"errand": "",
	}], 0.9, 1)
	simulation._advance_simulation_second()
	var offline_state: Dictionary = simulation.pedestrian_states[0]
	assert(float(offline_state["fatigue"]) < 40.0, "Offline sleep must recover fatigue")
	assert(int(offline_state["money"]) >= 10, "Offline work must preserve money state")
	simulation.free()
	var collective_script: GDScript = load("res://scripts/city_collective_memory.gd")
	var collective: Node = collective_script.new()
	city.add_child(collective)
	assert(collective.submit_claim("npc_a", "weather", "rain"), "Collective fact should be accepted")
	assert(not collective.submit_claim("npc_b", "weather", "sun"), "Conflicting fact should be rejected")
	assert(collective.get_warning_count("npc_b") == 1, "Conflicting claim should create a warning")
	collective.free()
	var economy_ped := Node3D.new()
	economy_ped.set_script(Pedestrian)
	city.add_child(economy_ped)
	economy_ped.configure_route(route, 0, 1.0, 8)
	economy_ped.profession = "Engineer"
	economy_ped._start_errand("work")
	var economy_before: int = economy_ped.money
	economy_ped._arrive_at_destination()
	assert(economy_ped.money > economy_before, "Completing work must pay a profession-based wage")
	var player_stub := Node.new()
	player_stub.set_script(load("res://scripts/player.gd"))
	city.add_child(player_stub)
	player_stub.apple_count = 2
	player_stub.money = 20
	var trade_result: Dictionary = economy_ped.dialogue_trade(player_stub, "buy", "apple", 1)
	assert(bool(trade_result.get("success", false)), "Chat item transfer must complete a valid purchase")
	assert(int(player_stub.apple_count) == 3, "Chat purchase must update player inventory")
	economy_ped.free()
	var events_script: GDScript = load("res://scripts/city_events.gd")
	var events: Node = events_script.new()
	city.add_child(events)
	events.start_event(5, 10.0)
	assert(events.is_active(5), "Started city event must be active")
	events.stop_all_events()
	assert(not events.is_active(5), "Stopping all events must clear every event")
	events.free()
	var other := Node3D.new()
	other.set_script(Pedestrian)
	city.add_child(other)
	other.add_to_group("city_pedestrians")
	var opposite_route: Array[Vector3] = [route[1], route[0], route[3], route[2]]
	other.configure_route(opposite_route, 0, 1.0, 2)
	other.global_position = Vector3(0, 0, 4.0)
	other._chat_cooldown = 100.0
	Cache.clear()
	var passed := false
	var min_distance := INF
	for i in 100:
		person._process(0.1)
		other._process(0.1)
		min_distance = minf(min_distance, person.global_position.distance_to(other.global_position))
		assert(absf(person.global_position.x) <= 0.651 and absf(other.global_position.x) <= 0.651, "Walkers must remain on the sidewalk")
		if person.global_position.z > other.global_position.z:
			passed = true
			break
	assert(passed and min_distance > 0.4, "Walkers must pass each other without overlapping")
	var old_target: Vector3 = person._route[posmod(person._target_index - 1, person._route.size())]
	person.apply_city_goal("reverse")
	assert(person._route[person._target_index] == old_target)
	person.apply_city_goal("pause")
	assert(not person._sitting and not person._waiting, "Pedestrians must not pause outside a designated rest spot")
	var rest_spot := Marker3D.new()
	city.add_child(rest_spot)
	rest_spot.global_position = person.global_position
	person._rest_spots.append(rest_spot)
	person.apply_city_goal("pause")
	assert(person._sitting and person._speed == 0.0, "Pedestrians may rest at a designated home or park spot")
	person.free()
	other.free()

	var blocked := Node3D.new()
	blocked.set_script(Pedestrian)
	city.add_child(blocked)
	blocked.configure_route(route, 0, 1.0, 3)
	blocked._chat_cooldown = 100.0
	var parked := Node3D.new()
	parked.position = Vector3(0, 0, 3)
	parked.add_to_group("city_vehicles")
	city.add_child(parked)
	Cache.clear()
	blocked._flee_timer = 0.0
	blocked._hazard_flee_cooldown = 0.0
	for i in 150:
		blocked._process(0.1)
	assert(blocked._route[0] == route[3], "A blocked walker must choose another direction")
	blocked.free()
	parked.free()

	var pet := CharacterBody3D.new()
	pet.set_script(Animal)
	pet.animal_type = "cat"
	pet.sidewalk_route = route.duplicate()
	pet.sidewalk_index = 1
	pet.add_to_group("city_pets")
	pet.add_to_group("city_animals")
	pet.add_to_group("city_walkers")
	city.add_child(pet)
	pet.apply_city_goal("reverse")
	assert(pet.sidewalk_route[pet.sidewalk_index] == route[0])
	pet.apply_city_goal("pause")
	assert(pet._city_pause_timer > 0.0)

	var gull := CharacterBody3D.new()
	gull.set_script(Animal)
	gull.animal_type = "seagull"
	gull.orbit_speed = 1.0
	gull.add_to_group("city_flyers")
	city.add_child(gull)
	gull.apply_city_goal("reverse")
	assert(gull.orbit_speed == -1.0)

	pet.global_position = Vector3(0, 0, 3.5)
	var vehicle := Node3D.new()
	vehicle.set_script(Vehicle)
	city.add_child(vehicle)
	vehicle.add_to_group("city_vehicles")
	vehicle.configure([Vector3.ZERO, Vector3(0, 0, 100)], 5.0)
	vehicle._current_speed = 5.0
	Cache.clear()
	vehicle._process(0.1)
	assert(vehicle.global_position.z <= 0.7, "Vehicles must stop before reaching pets")
	assert(vehicle.is_braking())
	pet.global_position = Vector3(0, 0, -3.0)
	assert(not vehicle.is_reversing(), "Vehicles must never reverse, even when a pet is behind them")
	pet.global_position = Vector3(2.3, 0, 5.0)
	vehicle._current_speed = 2.0
	var start_z: float = vehicle.global_position.z
	vehicle._process(0.1)
	assert(vehicle.global_position.z > start_z, "A pet safely on the sidewalk must not block traffic")
	vehicle.apply_city_goal("careful")
	assert(vehicle.city_goal == "careful")

	# Şehir AI direktörü kapalıdır; yayalar ve araçlar yalnızca yerel kural motorunu kullanır.
	var director := Director.new()
	city.add_child(director)
	director._timer = 0.0
	director._process(0.0)
	assert(director._timer == Director.REQUEST_INTERVAL, "Ollama goals must stay disabled")
	director.free()

	GameSettings.ai_mode = original_mode
	GameSettings.ai_url = original_url
	GameSettings.ai_model = original_model
	city.free()
	print("City AI and avoidance tests passed.")
	quit()
