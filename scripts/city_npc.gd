@tool
extends RefCounted

## Sehir NPC sistemi: yaya ve evcil hayvan spawnlama.
## city_world dugumu uzerinden calisir.

const NpcModels := preload("res://scripts/npc_models.gd")
const AnimalScript := preload("res://scripts/animal.gd")

var city
func _init(c: Node3D) -> void:
	city = c

## Kaldırım rotaları: yayalar ve şehir kedi/köpekleri aynı noktalardan geçer.
static func sidewalk_routes() -> Array:
	return [
		[Vector3(-19.7, 0.0, -19.7), Vector3(19.7, 0.0, -19.7), Vector3(19.7, 0.0, 19.7), Vector3(-19.7, 0.0, 19.7)],
		[Vector3(-12.3, 0.0, -12.3), Vector3(-3.7, 0.0, -12.3), Vector3(-3.7, 0.0, -3.7), Vector3(-12.3, 0.0, -3.7)],
		[Vector3(3.7, 0.0, -12.3), Vector3(12.3, 0.0, -12.3), Vector3(12.3, 0.0, -3.7), Vector3(3.7, 0.0, -3.7)],
		[Vector3(-12.3, 0.0, 3.7), Vector3(-3.7, 0.0, 3.7), Vector3(-3.7, 0.0, 12.3), Vector3(-12.3, 0.0, 12.3)],
		[Vector3(3.7, 0.0, 3.7), Vector3(12.3, 0.0, 3.7), Vector3(12.3, 0.0, 12.3), Vector3(3.7, 0.0, 12.3)],
		[Vector3(-19.7, 0.0, -19.7), Vector3(-12.3, 0.0, -19.7), Vector3(-12.3, 0.0, 19.7), Vector3(-19.7, 0.0, 19.7)],
		[Vector3(12.3, 0.0, -19.7), Vector3(19.7, 0.0, -19.7), Vector3(19.7, 0.0, 19.7), Vector3(12.3, 0.0, 19.7)],
	]

func _city_sidewalk_routes() -> Array:
	var routes := sidewalk_routes()
	var offset: float = float(city.CITY_ROAD_WIDTH) * 0.5 + 0.08 + float(city.CITY_SIDEWALK_WIDTH) * 0.5
	for route_index in routes.size():
		var route: Array = routes[route_index]
		if route_index < 4:
			for point_index in route.size():
				var point: Vector3 = route[point_index]
				route[point_index] = Vector3(point.x + signf(point.x) * (offset - 3.7),
					point.y, point.z + signf(point.z) * (offset - 3.7))
		elif route_index == 5:
			for point_index in route.size():
				var point: Vector3 = route[point_index]
				route[point_index] = Vector3(point.x - offset + 3.7, point.y, point.z)
		elif route_index == 6:
			for point_index in route.size():
				var point: Vector3 = route[point_index]
				route[point_index] = Vector3(point.x + offset - 3.7, point.y, point.z)
	return routes

func _spawn_pedestrians(rng: RandomNumberGenerator) -> void:
	# Yayalar ŞİMDİ yol ortasında değil, yol kenarındaki kaldırımlarda yürür.
	# Kaldırım merkezleri yol sınırından itibaren 0.88 + 0.8 = 1.68 m dışarıda.
	var routes := _city_sidewalk_routes()
	var city_consts: Dictionary = city.get_script().get_script_constant_map()
	var session = city.get_node_or_null("/root/GameSession")
	var saved_pedestrians: Array = []
	if session and session.get("has_world_state") == true:
		saved_pedestrians = session.get("world_state").get("pedestrians", [])
	var route_counts: Array[int] = [0, 0, 0, 0, 0, 0, 0]
	for i in 12:
		var route_id := i % routes.size()
		var route: Array[Vector3] = []
		for point in routes[route_id]:
			route.append(point)
		var start_index: int = (route_counts[route_id] * 2) % route.size()
		route_counts[route_id] += 1
		var person := Node3D.new()
		person.name = "CityPedestrian_%02d" % i
		person.set_script(load("res://scripts/city_pedestrian.gd"))
		_build_pedestrian_model(person, i)
		person.scale = Vector3(0.75, 0.75, 0.75)
		city.add_child(person)
		person.add_to_group("city_pedestrians")
		person.set("taxi_service", city.city_taxi)
		person.call("set_errand_points", city_consts["SHOP_POSITION"], city_consts["PARK_CENTERS"])
		person.call("configure_route", route, start_index, rng.randf_range(1.0, 1.45), i * 7919)
		if i < saved_pedestrians.size():
			person.call("apply_save_state", saved_pedestrians[i])


## Kedi ve köpekler: yayalarla aynı kaldırım rotasında, rota noktasından başlar.
func _spawn_sidewalk_pet(pet_type: String, route: Array[Vector3], start: int, rng: RandomNumberGenerator) -> void:
	var pet := CharacterBody3D.new()
	pet.set_script(AnimalScript)
	pet.animal_type = pet_type
	pet.night_active = false
	pet.sidewalk_route = route
	pet.sidewalk_index = (start + 1) % route.size()
	pet.city_personality = ["curious", "calm", "playful"][rng.randi() % 3]
	pet.add_to_group("city_pets")
	pet.add_to_group("city_animals")
	pet.add_to_group("city_walkers")
	pet.position = route[start] + Vector3(0.0, 0.1, 0.0)
	city.add_child(pet)

func _spawn_city_pets(rng: RandomNumberGenerator) -> void:
	var routes := _city_sidewalk_routes()
	# Kediler ve köpekler kaldırımlarda, yayalarla aynı rotalarda dolaşır; yola çıkmaz.
	for i in 6:
		var points: Array = routes[i % routes.size()]
		var route: Array[Vector3] = []
		for point in points:
			route.append(point)
		_spawn_sidewalk_pet("cat", route, rng.randi() % route.size(), rng)

	for i in 4:
		var points: Array = routes[(i + 3) % routes.size()]
		var route: Array[Vector3] = []
		for point in points:
			route.append(point)
		_spawn_sidewalk_pet("dog", route, rng.randi() % route.size(), rng)
	# Martılar: şehrin üstünde uçuşur
	for i in 6:
		var seagull := CharacterBody3D.new()
		seagull.set_script(AnimalScript)
		seagull.animal_type = "seagull"
		seagull.night_active = false
		var cx := rng.randf_range(-24.0, 24.0)
		var cz := rng.randf_range(-24.0, 24.0)
		var flight_y := rng.randf_range(8.0, 14.0)
		seagull.orbit_center = Vector3(cx, flight_y, cz)
		seagull.orbit_radius = rng.randf_range(6.0, 14.0)
		seagull.orbit_speed = rng.randf_range(0.7, 1.3) * (1.0 if rng.randf() < 0.5 else -1.0)
		seagull.orbit_angle = rng.randf_range(0.0, TAU)
		seagull.city_personality = ["curious", "calm", "playful"][i % 3]
		seagull.add_to_group("city_animals")
		seagull.add_to_group("city_flyers")
		seagull.position = seagull.orbit_center + Vector3(cos(seagull.orbit_angle), 0.0, sin(seagull.orbit_angle)) * seagull.orbit_radius
		city.add_child(seagull)


func _build_pedestrian_model(person: Node3D, index: int) -> void:
	# Quaternius modern düşük poli karakterler (CC0): kaldırımda yürüyen yayalar.
	# person.scale = 0.75 çağıran tarafta uygulanır; ~1.9 birimlik model
	# ~1.7 m boyuna iner.
	var files := ["Casual.glb", "Hoodie.glb", "Business.glb", "Punk.glb", "Worker.glb", "Beach.glb", "WomanCasual.glb", "WomanDress.glb"]
	var file: String = files[index % files.size()]
	person.set("is_female", file.begins_with("Woman"))
	var model := NpcModels.spawn(file, 2.3, person)
	if model:
		NpcModels.play(model, "Walking_A")

