@tool
extends RefCounted

## Sehir NPC sistemi: yaya ve evcil hayvan spawnlama.
## city_world dugumu uzerinden calisir.

const NpcModels := preload("res://scripts/npc_models.gd")
const AnimalScript := preload("res://scripts/animal.gd")

var city
func _init(c: Node3D) -> void:
	city = c

func _spawn_pedestrians(rng: RandomNumberGenerator) -> void:
	# Yayalar ŞİMDİ yol ortasında değil, yol kenarındaki kaldırımlarda yürür.
	# Kaldırım merkezleri: sokak merkezi ± (3.0 yol yarısı + 0.7) = ±3.7.
	var routes: Array = [
		[Vector3(-19.7, 0.0, -19.7), Vector3(19.7, 0.0, -19.7), Vector3(19.7, 0.0, 19.7), Vector3(-19.7, 0.0, 19.7)],
		[Vector3(-12.3, 0.0, -12.3), Vector3(-3.7, 0.0, -12.3), Vector3(-3.7, 0.0, -3.7), Vector3(-12.3, 0.0, -3.7)],
		[Vector3(3.7, 0.0, -12.3), Vector3(12.3, 0.0, -12.3), Vector3(12.3, 0.0, -3.7), Vector3(3.7, 0.0, -3.7)],
		[Vector3(-12.3, 0.0, 3.7), Vector3(-3.7, 0.0, 3.7), Vector3(-3.7, 0.0, 12.3), Vector3(-12.3, 0.0, 12.3)],
		[Vector3(3.7, 0.0, 3.7), Vector3(12.3, 0.0, 3.7), Vector3(12.3, 0.0, 12.3), Vector3(3.7, 0.0, 12.3)],
		[Vector3(-19.7, 0.0, -19.7), Vector3(-12.3, 0.0, -19.7), Vector3(-12.3, 0.0, 19.7), Vector3(-19.7, 0.0, 19.7)],
		[Vector3(12.3, 0.0, -19.7), Vector3(19.7, 0.0, -19.7), Vector3(19.7, 0.0, 19.7), Vector3(12.3, 0.0, 19.7)],
	]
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
		person.call("configure_route", route, start_index, rng.randf_range(1.0, 1.45), i * 7919)


## Ev/dükkân çarpışma kutularının içine spawn olmayan rastgele konum.
func _random_pet_pos(rng: RandomNumberGenerator) -> Vector3:
	for _i in 30:
		var px := rng.randf_range(-30.0, 30.0)
		var pz := rng.randf_range(-30.0, 30.0)
		var blocked := false
		for hz in [-24.0, -7.0, 7.0, 24.0]:
			for hx in [-29.0, -22.0, -8.0, 8.0, 22.0, 29.0]:
				if absf(px - hx) < 3.6 and absf(pz - hz) < 3.1:
					blocked = true
					break
			if blocked:
				break
		if absf(px - 8.0) < 3.4 and absf(pz - 8.0) < 2.9:
			blocked = true
		if not blocked:
			return Vector3(px, 0.1, pz)
	# Tüm adaylar doluysa şehir girişindeki caddeye bırak.
	return Vector3(0.0, 0.1, 5.5)

func _spawn_city_pets(rng: RandomNumberGenerator) -> void:
	# Kediler: sokaklarda ve evlerin önünde dolaşır
	for i in 6:
		var cat := CharacterBody3D.new()
		cat.set_script(AnimalScript)
		cat.animal_type = "cat"
		cat.night_active = false
		cat.position = _random_pet_pos(rng)
		city.add_child(cat)

	# Köpekler: evlerin önünde ve sokaklarda dolaşır
	for i in 4:
		var dog := CharacterBody3D.new()
		dog.set_script(AnimalScript)
		dog.animal_type = "dog"
		dog.night_active = false
		dog.position = _random_pet_pos(rng)
		city.add_child(dog)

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
		seagull.position = seagull.orbit_center + Vector3(cos(seagull.orbit_angle), 0.0, sin(seagull.orbit_angle)) * seagull.orbit_radius
		city.add_child(seagull)


func _build_pedestrian_model(person: Node3D, index: int) -> void:
	# Quaternius modern düşük poli karakterler (CC0): kaldırımda yürüyen yayalar.
	# person.scale = 0.75 çağıran tarafta uygulanır; ~1.9 birimlik model
	# ~1.7 m boyuna iner.
	var files := ["Casual.glb", "Hoodie.glb", "Business.glb", "Punk.glb", "Worker.glb", "Beach.glb", "WomanCasual.glb", "WomanDress.glb"]
	var model := NpcModels.spawn(files[index % files.size()], 2.3, person)
	if model:
		NpcModels.play(model, "Walking_A")

