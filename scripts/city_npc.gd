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
		[Vector3(-12.3, 0.0, -12.3), Vector3(-3.7, 0.0, -12.3), Vector3(-3.7, 0.0, -3.7), Vector3(-12.3, 0.0, -3.7)],
		[Vector3(3.7, 0.0, -12.3), Vector3(12.3, 0.0, -12.3), Vector3(12.3, 0.0, -3.7), Vector3(3.7, 0.0, -3.7)],
		[Vector3(-12.3, 0.0, 3.7), Vector3(-3.7, 0.0, 3.7), Vector3(-3.7, 0.0, 12.3), Vector3(-12.3, 0.0, 12.3)],
		[Vector3(3.7, 0.0, 3.7), Vector3(12.3, 0.0, 3.7), Vector3(12.3, 0.0, 12.3), Vector3(3.7, 0.0, 12.3)],
		# Bloklar arası bağlantılar: yol yalnızca kavşak merkezindeki yaya geçidinde kesilir.
		[Vector3(-12.3, 0.0, -3.7), Vector3(-5.58, 0.0, -3.7), Vector3(-5.58, 0.0, 0.0), Vector3(5.58, 0.0, 0.0), Vector3(5.58, 0.0, -3.7), Vector3(12.3, 0.0, -3.7)],
		[Vector3(-3.7, 0.0, -12.3), Vector3(-3.7, 0.0, -5.58), Vector3(0.0, 0.0, -5.58), Vector3(0.0, 0.0, 5.58), Vector3(-3.7, 0.0, 5.58), Vector3(-3.7, 0.0, 12.3)],
	]

func _city_sidewalk_routes() -> Array:
	var routes := sidewalk_routes()
	var offset: float = float(city.CITY_ROAD_WIDTH) * 0.5 + 0.08 + float(city.CITY_SIDEWALK_WIDTH) * 0.5
	for route: Array in routes:
		for point_index in route.size():
			var point: Vector3 = route[point_index]
			route[point_index] = Vector3(
				_sidewalk_coordinate(point.x, offset),
				point.y,
				_sidewalk_coordinate(point.z, offset),
			)
	return routes

func _sidewalk_coordinate(value: float, offset: float) -> float:
	var nearest_street := float(city.CITY_STREET_COORDS[0])
	for street: float in city.CITY_STREET_COORDS:
		if absf(value - street) < absf(value - nearest_street):
			nearest_street = street
	return nearest_street + signf(value - nearest_street) * offset

func _spawn_pedestrians(rng: RandomNumberGenerator) -> void:
	# Döngüler blok kaldırımlarında kalır; bağlantı rotaları yalnız işaretli geçitten geçer.
	var routes := _city_sidewalk_routes()
	var city_consts: Dictionary = city.get_script().get_script_constant_map()
	var session = city.get_node_or_null("/root/GameSession")
	var rest_spots: Array = city.get_tree().get_nodes_in_group("city_rest_spots")
	var saved_pedestrians: Array = []
	if session and session.get("has_world_state") == true:
		saved_pedestrians = session.get("world_state").get("pedestrians", [])
	# Route sayisi 4'ten fazla olabilir; rota indeksiyle ayni uzunlukta sayac tut.
	# Yayaları tüm şehir rotalarına dağıt; park hedefi yalnızca ihtiyaç/errand
	# davranışı için kullanılır, başlangıç noktası olarak kullanılmaz.
	for i in 24:
		var route_id := posmod(i * 5 + int(rng.randi_range(0, routes.size() - 1)), routes.size())
		var route: Array[Vector3] = []
		for point in routes[route_id]:
			route.append(point)
		# Aynı rotadaki yayaları farklı köşelere yay; art arda aynı noktada spawn olmasınlar.
		var start_index: int = rng.randi_range(0, route.size() - 1)
		var segment_t := rng.randf_range(0.15, 0.85)
		var person := Node3D.new()
		person.name = "CityPedestrian_%02d" % i
		person.set_script(load("res://scripts/city_pedestrian.gd"))
		person.call("_ready")
		_build_pedestrian_model(person, i)
		person.scale = Vector3(0.75, 0.75, 0.75)
		city.add_child(person)
		person.add_to_group("city_pedestrians")
		person.set("taxi_service", city.city_taxi)
		person.call("set_errand_points", city_consts["SHOP_POSITION"], city_consts["PARK_CENTERS"], rest_spots)
		person.call("configure_route", route, start_index, rng.randf_range(1.0, 1.45), i * 7919, segment_t)
		if i < saved_pedestrians.size():
			person.call("apply_save_state", saved_pedestrians[i])

func ensure_phone_contact(contact: Dictionary, contact_index: int) -> Node3D:
	var contact_id := str(contact.get("id", ""))
	if contact_id.is_empty():
		push_error("Cannot spawn a phone contact without an id.")
		return null
	for existing in city.get_tree().get_nodes_in_group("city_pedestrians"):
		if existing is Node3D and str(existing.get_meta("phone_contact_id", "")) == contact_id:
			return existing

	var routes := _city_sidewalk_routes()
	if routes.is_empty():
		push_error("Cannot spawn phone contact '%s': no city sidewalk routes." % contact_id)
		return null
	var route_index := posmod(contact_index, routes.size())
	var route: Array[Vector3] = []
	for point in routes[route_index]:
		route.append(point)
	# Rehber kişileri oyuncuya yakın bir blokta görünür başlasın; aynı noktaya
	# yığılmamaları için rota segmentleri ve segment içi konumları ayrılır.
	var start_index := posmod(contact_index * 2, route.size())
	var segment_t := 0.28 if contact_index % 2 == 0 else 0.72

	var person := Node3D.new()
	person.name = contact_id
	person.set_script(load("res://scripts/city_pedestrian.gd"))
	person.call("_ready")
	var female := str(contact.get("npc_gender", "male")) == "female"
	person.set("is_female", female)
	_build_pedestrian_model(person, 6 + posmod(contact_index, 2) if female else posmod(contact_index, 6))
	person.scale = Vector3(0.75, 0.75, 0.75)
	person.set_meta("phone_contact_id", contact_id)
	person.set_meta("phone_contact_personality", contact.get("personality", {}))
	city.add_child(person)
	person.add_to_group("city_pedestrians")
	person.set("taxi_service", city.city_taxi)

	var city_consts: Dictionary = city.get_script().get_script_constant_map()
	var rest_spots: Array = city.get_tree().get_nodes_in_group("city_rest_spots")
	person.call("set_errand_points", city_consts["SHOP_POSITION"], city_consts["PARK_CENTERS"], rest_spots)
	person.call("configure_route", route, start_index, 1.2, 62003 + contact_index * 7919, segment_t)
	person.set("display_name", str(contact.get("name", contact_id)))
	var profession: Variant = contact.get("profession", {})
	if profession is Dictionary:
		person.set("profession", str(profession.get("en" if LanguageManager.lang == "en" else "tr", "")))
	else:
		person.set("profession", str(profession))
	person.call("_update_tag")
	return person


## Kedi ve köpekler: yayalarla aynı kaldırım rotasında, rota noktasından başlar.
func _spawn_sidewalk_pet(pet_type: String, route: Array[Vector3], start: int, rng: RandomNumberGenerator, segment_t: float = 0.5) -> void:
	var pet := CharacterBody3D.new()
	pet.set_script(AnimalScript)
	pet.animal_type = pet_type
	pet.night_active = false
	pet.sidewalk_route = route
	var next_idx := (start + 1) % route.size()
	pet.sidewalk_index = next_idx
	pet.city_personality = ["curious", "calm", "playful"][rng.randi() % 3]
	pet.add_to_group("city_pets")
	pet.add_to_group("city_animals")
	pet.add_to_group("city_walkers")
	# Kısa hayvan modellerini kaldırımın tam orta hattında tut; yol ya da bina
	# tarafındaki rotaya yakın uç noktaları spawn için kullanma.
	var safe_t := clampf(segment_t, 0.2, 0.8)
	pet.position = route[start].lerp(route[next_idx], safe_t) + Vector3(0.0, 0.1, 0.0)
	city.add_child(pet)

func _spawn_city_pets(rng: RandomNumberGenerator) -> void:
	var routes := _city_sidewalk_routes()
	# Kediler ve köpekler kaldırımlarda, yayalarla aynı rotalarda dolaşır; yola çıkmaz.
	for i in 12:
		var points: Array = routes[i % routes.size()]
		var route: Array[Vector3] = []
		for point in points:
			route.append(point)
		_spawn_sidewalk_pet("cat", route, (i * 2 + 1) % route.size(), rng, (float(int(i / routes.size()) % 4) + 0.5) / 4.0)

	for i in 12:
		var points: Array = routes[(i + 3) % routes.size()]
		var route: Array[Vector3] = []
		for point in points:
			route.append(point)
		_spawn_sidewalk_pet("dog", route, (i * 3) % route.size(), rng, (float(int(i / routes.size()) % 4) + 0.5) / 4.0)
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
