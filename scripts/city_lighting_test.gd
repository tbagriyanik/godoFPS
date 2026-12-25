extends SceneTree

const City := preload("res://scripts/city_world.gd")
const SignalCtrl := preload("res://scripts/city_signal_controller.gd")
const Traffic := preload("res://scripts/city_traffic.gd")
const Vehicle := preload("res://scripts/city_vehicle.gd")
const GroupCache := preload("res://scripts/group_cache.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var city: Node3D = City.new()
	root.add_child(city)
	var asphalt := StandardMaterial3D.new()
	var pavement := StandardMaterial3D.new()
	var marking := StandardMaterial3D.new()
	var crosswalk := StandardMaterial3D.new()
	var curb := StandardMaterial3D.new()
	city._build_roads(asphalt, pavement, marking, crosswalk, curb)
	for z: float in city.CITY_STREET_COORDS:
		var road := city.get_node("StreetZ_%s" % z) as MeshInstance3D
		assert((road.mesh as BoxMesh).size.z == city.CITY_ROAD_WIDTH)
		for side in [-1.0, 1.0]:
			for child in city.get_children():
				var strip_name := String(child.name)
				if not (strip_name.begins_with("SidewalkZ_%s_%s_" % [z, side]) or strip_name.begins_with("CurbZ_%s_%s_" % [z, side])):
					continue
				var strip := child as MeshInstance3D
				var half_x := (strip.mesh as BoxMesh).size.x * 0.5
				for cross: float in city.CITY_STREET_COORDS:
					assert(strip.position.x + half_x <= cross - city.CITY_ROAD_WIDTH * 0.5 or strip.position.x - half_x >= cross + city.CITY_ROAD_WIDTH * 0.5, "Z-street edge must not cross an intersection")
	var sidewalk_builder = load("res://scripts/city_npc.gd").new(city)
	var routes: Array = sidewalk_builder._city_sidewalk_routes()
	var min_offset: float = float(city.CITY_ROAD_WIDTH) * 0.5 + 0.08 + float(city.CITY_SIDEWALK_WIDTH) * 0.5
	for route: Array in routes:
		for point: Vector3 in route:
			assert(not city._is_on_road(point.x, point.z), "Sidewalk walkers must remain outside road")
			if absf(point.x) < 14.0:
				assert(absf(point.z) >= min_offset)
			elif absf(point.z) < 14.0:
				assert(absf(point.x) >= min_offset)

	var signal_node := Node3D.new()
	signal_node.set_script(SignalCtrl)
	signal_node.street_axis = "z"
	city.add_child(signal_node)
	var car := Node3D.new()
	car.set_script(Vehicle)
	car.position = Vector3(0, 0, 6)
	car.rotation.y = PI
	city.add_child(car)
	signal_node._phase = 0.0
	assert(not signal_node.vehicle_must_stop(car, Vector3(0, 0, -1)))
	signal_node._phase = 9.0
	# Karşı yönde araç yoksa kırmızıda (sarı faz) bile boş yolda beklenmez.
	GroupCache.clear()
	assert(not signal_node.vehicle_must_stop(car, Vector3(0, 0, -1)))
	var cross_car := Node3D.new()
	cross_car.set_script(Vehicle)
	cross_car.position = Vector3(-12, 0, 0)
	cross_car.rotation.y = PI * 0.5
	cross_car.add_to_group("city_vehicles")
	city.add_child(cross_car)
	GroupCache.clear()
	assert(signal_node.vehicle_must_stop(car, Vector3(0, 0, -1)))
	signal_node._phase = 10.0
	assert(signal_node.is_crossing_walk_phase())

	var traffic := Traffic.new(city)
	var model_car := traffic._build_car(Vector3.ZERO, 0.0, Color.WHITE, false, "Sedan.glb")
	car.free()
	model_car.set_script(Vehicle)
	city.add_child(model_car)
	model_car.configure([Vector3.ZERO, Vector3(0, 0, 30), Vector3(30, 0, 30)], 5.0)
	model_car._process(0.1)
	var max_steer := 0.0
	for wheel in model_car._wheels:
		max_steer = maxf(max_steer, absf(wheel.rotation.y))
	assert(max_steer > 0.01, "Front wheel pivots should steer into turns")
	print("City road, crosswalk and signal tests passed.")
	quit()
