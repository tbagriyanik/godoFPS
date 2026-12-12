@tool
extends RefCounted

## Sehir NPC sistemi: yaya ve evcil hayvan spawnlama.
## city_world dugumu uzerinden calisir.

const MD := preload("res://scripts/model_detail.gd")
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
	var outfits := [
		Color(0.2, 0.35, 0.65), Color(0.65, 0.25, 0.25),
		Color(0.3, 0.55, 0.3), Color(0.68, 0.5, 0.2),
		Color(0.45, 0.3, 0.55), Color(0.18, 0.48, 0.5),
	]
	var jacket := MD.fabric_material(outfits[index % outfits.size()], 0.9)
	var trousers := MD.fabric_material(Color(0.16, 0.2, 0.28), 0.95)
	var skin := MD.skin_material(Color(0.78, 0.56, 0.42), 0.72)
	var hair := MD.hair_material([Color(0.16, 0.09, 0.055), Color(0.55, 0.32, 0.16), Color(0.82, 0.72, 0.5)][index % 3])
	var shoes := MD.leather_material(Color(0.12, 0.09, 0.07), 0.45)

	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.25
	torso_mesh.height = 0.82
	torso_mesh.material = jacket
	torso.mesh = torso_mesh
	torso.position.y = 1.12
	person.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.19
	head_mesh.height = 0.38
	head_mesh.material = skin
	head.mesh = head_mesh
	head.position.y = 1.72
	person.add_child(head)
	var hair_cap := MeshInstance3D.new()
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.195
	hair_mesh.height = 0.16
	hair_mesh.material = hair
	hair_cap.mesh = hair_mesh
	hair_cap.position = Vector3(0.0, 1.84, -0.015)
	person.add_child(hair_cap)
	for eye_x: float in [-0.055, 0.055]:
		MD.add_eye(person, "Eye%s" % ("L" if eye_x < 0.0 else "R"), Vector3(eye_x, 1.73, 0.17), 0.022)

	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "ArmLeft" if side < 0.0 else "ArmRight"
		arm.position = Vector3(side * 0.29, 1.36, 0.0)
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.075
		arm_mesh.height = 0.68
		arm_mesh.material = jacket
		var arm_part := MeshInstance3D.new()
		arm_part.mesh = arm_mesh
		arm_part.position.y = -0.32
		arm.add_child(arm_part)
		person.add_child(arm)

		var leg := Node3D.new()
		leg.name = "LegLeft" if side < 0.0 else "LegRight"
		leg.position = Vector3(side * 0.12, 0.55, 0.0)
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.085
		leg_mesh.height = 0.56
		leg_mesh.material = trousers
		var leg_part := MeshInstance3D.new()
		leg_part.mesh = leg_mesh
		leg_part.position.y = -0.25
		leg.add_child(leg_part)
		var shoe_mesh := BoxMesh.new()
		shoe_mesh.size = Vector3(0.16, 0.12, 0.28)
		shoe_mesh.material = shoes
		var shoe := MeshInstance3D.new()
		shoe.mesh = shoe_mesh
		shoe.position = Vector3(0.0, -0.5, 0.07)
		leg.add_child(shoe)
		person.add_child(leg)

	var bag_mat: StandardMaterial3D = city._city_material(Color(0.42, 0.27, 0.15))
	city._add_city_box(person, "ShoulderBag", Vector3(0.22, 0.3, 0.16), Vector3(-0.2, 1.1, -0.22), bag_mat)

