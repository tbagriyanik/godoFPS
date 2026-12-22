extends Node
## Şehir hareket akışı testi: yayalar, hayvanlar ve araçlar takılmadan ilerlemeli.

const Pedestrian := preload("res://scripts/city_pedestrian.gd")
const Animal := preload("res://scripts/animal.gd")
const Vehicle := preload("res://scripts/city_vehicle.gd")
const GroupCache := preload("res://scripts/group_cache.gd")

class RoadStub extends Node3D:
	func _is_on_road(_x: float, _z: float) -> bool:
		return true

var _fail := 0

func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fail += 1

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	GameSettings.ensure_loaded()
	var original_mode := GameSettings.ai_mode
	GameSettings.ai_mode = 2
	var city := Node3D.new()
	add_child(city)

	# --- 1) Karşılaşan iki yaya: engellemeden birbirinin yanından geçmeli ---
	# Kaldırım rotası: gerçek şehirde kenar 0.65 m, rota genişliği 2.4+; testte
	# iki yayayı geçenin yanına kayabileceği genişlikte bir şeritte tut.
	var route_a: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 20)]
	var route_b: Array[Vector3] = [Vector3(0, 0, 20), Vector3(0, 0, 0)]
	var a := Node3D.new()
	a.set_script(Pedestrian)
	city.add_child(a)
	a.add_to_group("city_pedestrians")
	a.add_to_group("city_walkers")
	a.configure_route(route_a, 0, 1.4, 11)
	a._chat_cooldown = 999.0
	a.global_position = Vector3(0, 0, 1.5)
	a._route[0] = Vector3(0, 0, 0)
	a._route[1] = Vector3(0, 0, 20)
	a._target_index = 1
	a._dest_corner = 1
	var b := Node3D.new()
	b.set_script(Pedestrian)
	city.add_child(b)
	b.add_to_group("city_pedestrians")
	b.add_to_group("city_walkers")
	b.configure_route(route_b, 0, 1.4, 12)
	b._chat_cooldown = 999.0
	b.global_position = Vector3(0, 0, 6.0)
	b._route[0] = Vector3(0, 0, 20)
	b._route[1] = Vector3(0, 0, 0)
	b._target_index = 1
	b._dest_corner = 1
	GroupCache.clear()
	var crossed := false
	var min_gap := INF
	for i in 180:
		a._process(0.05)
		b._process(0.05)
		min_gap = minf(min_gap, a.global_position.distance_to(b.global_position))
		if a.global_position.z > b.global_position.z:
			crossed = true
			break
	print("pass debug: a=%s b=%s crossed=%s min_gap=%.2f" % [str(a.global_position), str(b.global_position), str(crossed), min_gap])
	_check(crossed, "two pedestrians pass each other (min gap %.2f)" % min_gap)
	_check(min_gap > 0.35, "pedestrians do not overlap (min gap %.2f)" % min_gap)

	# --- 2) 6 kişilik kalabalık aynı kaldırımda: tümü ilerlemeli ---
	var crowd: Array = []
	var start_z: Array[float] = []
	for i in 6:
		var p := Node3D.new()
		p.set_script(Pedestrian)
		city.add_child(p)
		p.add_to_group("city_pedestrians")
		p.add_to_group("city_walkers")
		var r: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 40)]
		p.configure_route(r, 0, 1.4, 100 + i)
		p._chat_cooldown = 999.0
		p.global_position = Vector3(0.0, 0.0, 1.0 + float(i) * 1.3)
		p._route[0] = p.global_position
		p._route[1] = Vector3(0, 0, 40)
		p._target_index = 1
		p._dest_corner = 1
		crowd.append(p)
		start_z.append(p.global_position.z)
	GroupCache.clear()
	for i in 120:
		for p in crowd:
			p._process(0.05)
	var stalled := 0
	var min_move := INF
	for i in crowd.size():
		var moved: float = crowd[i].global_position.z - start_z[i]
		min_move = minf(min_move, moved)
		if moved < 0.5:
			stalled += 1
	_check(stalled == 0, "crowd flows without stalling (slowest %.2f m)" % min_move)
	for p in crowd:
		p.queue_free()
	a.queue_free()
	b.queue_free()

	# --- 3) Araç takip: iki araç yan yana ilerler, aralarındaki mesafe korunur ---
	var v_route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 200)]
	var road_stub := RoadStub.new()
	add_child(road_stub)
	var lead := Node3D.new()
	lead.set_script(Vehicle)
	road_stub.add_child(lead)
	lead.add_to_group("city_vehicles")
	lead.configure(v_route, 7.0, 21)
	lead.global_position = Vector3(0, 0, 14.0)
	lead._idx = 1
	lead.rotation.y = 0.0
	var follow := Node3D.new()
	follow.set_script(Vehicle)
	road_stub.add_child(follow)
	follow.add_to_group("city_vehicles")
	follow.configure(v_route, 7.0, 22)
	follow.global_position = Vector3(0, 0, 8.0)
	follow._idx = 1
	follow.rotation.y = 0.0
	# Test: araçları görünür kıl (kamera yok -> LOD 2, ama yine de ilerlemeli).
	lead.set_process(false)
	follow.set_process(false)
	GroupCache.clear()
	var lead_start := lead.global_position.z
	var follow_start := follow.global_position.z
	for i in 160:
		lead._process(0.05)
		follow._process(0.05)
		if i < 6:
			print("  dbg step %d: lead_z=%.3f speed=%.2f target=%.2f vehicles=%d peds=%d" % [i, lead.global_position.z, lead._current_speed, lead.max_speed, lead._city_vehicles.size(), lead._city_pedestrians.size()])
	var lead_moved: float = lead.global_position.z - lead_start
	var follow_moved: float = follow.global_position.z - follow_start
	print("vehicle debug: lead_speed=%.2f follow_speed=%.2f lead_pos=%s follow_pos=%s idx=%d route=%d max_speed=%.2f running=%s braking=%s" % [lead._current_speed, follow._current_speed, str(lead.global_position), str(follow.global_position), lead._idx, lead.route.size(), lead.max_speed, str(lead.is_running), str(lead.is_braking())])
	_check(lead_moved > 6.0, "vehicle accelerates to flow (lead %.2f m in 8s)" % lead_moved)
	_check(follow_moved > 3.0, "following vehicle keeps moving (%.2f m)" % follow_moved)
	_check(lead.global_position.z - follow.global_position.z > 3.5, "vehicles keep safe gap")
	lead.queue_free()
	follow.queue_free()

	# --- 4) Şehir evcil hayvanı: kaldırımda ilerlemeli ---
	var pet := CharacterBody3D.new()
	pet.set_script(Animal)
	pet.animal_type = "cat"
	pet.night_active = false
	var pet_route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 40)]
	pet.set("sidewalk_route", pet_route)
	pet.sidewalk_index = 1
	pet.add_to_group("city_pets")
	pet.add_to_group("city_animals")
	pet.add_to_group("city_walkers")
	city.add_child(pet)
	pet.set_physics_process(false)
	pet.set_process(false)
	pet.global_position = Vector3(0, 0, 2.0)
	# Kedi kaldırımda ilerlesin: sevilmek için değil, yürüyüş hedefiyle bak.
	pet.move_dir = Vector3(0, 0, 1)
	pet.change_timer = 5.0
	var pet_start := pet.global_position.z
	for i in 80:
		pet._physics_process(0.05)
	var pet_moved: float = pet.global_position.z - pet_start
	print("pet debug: moved=%.2f pos=%s dir=%s routesize=%d index=%d vel=%s" % [pet_moved, str(pet.global_position), str(pet.move_dir), pet.sidewalk_route.size(), pet.sidewalk_index, str(pet._planar_vel)])
	_check(pet_moved > 2.0, "city cat moves at a lively pace (%.2f m in 4s)" % pet_moved)

	GameSettings.ai_mode = original_mode
	city.queue_free()
	await get_tree().process_frame
	print("FLOW TEST FAILURES: %d" % _fail)
	get_tree().quit(_fail)
