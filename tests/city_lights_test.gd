extends SceneTree

const Traffic := preload("res://scripts/city_traffic.gd")
const Vehicle := preload("res://scripts/city_vehicle.gd")
const LightShader := preload("res://scripts/city_car_lights.gdshader")

class City:
	extends Node3D

	func _city_material(color: Color, roughness: float) -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = roughness
		return material

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var city := City.new()
	root.add_child(city)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.0, 6.0)
	city.add_child(camera)
	camera.current = true
	var traffic := Traffic.new(city)
	for filename in Traffic.CAR_MODELS:
		var car: Node3D = traffic._build_car(Vector3.ZERO, 0.0, Color.WHITE, false, filename)
		car.set_script(Vehicle)
		city.add_child(car)
		car.configure([Vector3.ZERO, Vector3.FORWARD], 5.0)
		assert(car.get_node("VehicleLights").get_child_count() == 1, filename)
		assert(car._model_light_mats.size() == 2, filename)
		car._is_braking = true
		car._is_reversing = true
		car._turn_signal = -1
		car._night_factor = 1.0
		car._update_lights(0.01)
		for mat: ShaderMaterial in car._model_light_mats:
			assert(mat.shader == LightShader)
			assert(mat.get_shader_parameter("head_on"))
			assert(mat.get_shader_parameter("braking"))
			assert(mat.get_shader_parameter("reversing"))
			assert(mat.get_shader_parameter("signal_left"))
			assert(not mat.get_shader_parameter("signal_right"))
			assert(mat.get_shader_parameter("inner_x") < mat.get_shader_parameter("outer_x"))
			if filename == "Police.glb" and mat.get_shader_parameter("rear"):
				assert(mat.get_shader_parameter("rear_limit") < -0.5)
		assert(car._head_beam.visible)
		car._turn_signal = 1
		car._is_braking = false
		car._is_reversing = false
		car._night_factor = 0.0
		car._update_lights(0.01)
		for mat: ShaderMaterial in car._model_light_mats:
			assert(not mat.get_shader_parameter("head_on"))
			assert(not mat.get_shader_parameter("braking"))
			assert(not mat.get_shader_parameter("reversing"))
			assert(not mat.get_shader_parameter("signal_left"))
			assert(mat.get_shader_parameter("signal_right"))
		assert(not car._head_beam.visible)
		await process_frame
		await process_frame
		car.free()

	var bus: Node3D = traffic._build_bus(Vector3.ZERO, 0.0, false)
	city.add_child(bus)
	var lower := bus.get_node("LowerBody") as MeshInstance3D
	var lower_front := lower.position.z + (lower.mesh as BoxMesh).size.z * 0.5
	var lower_rear := lower.position.z - (lower.mesh as BoxMesh).size.z * 0.5
	for light_name in ["HeadlightL", "HeadlightR", "SignalFL", "SignalFR"]:
		_assert_contact(bus.get_node("VehicleLights/" + light_name), lower_front, true)
	for light_name in ["BrakeLightL", "BrakeLightR", "ReverseLightL", "ReverseLightR", "SignalRL", "SignalRR"]:
		_assert_contact(bus.get_node("VehicleLights/" + light_name), lower_rear, false)
	var window := bus.get_node("RearWindshield") as MeshInstance3D
	var window_rear := window.position.z - (window.mesh as BoxMesh).size.z * 0.5
	_assert_contact(bus.get_node("VehicleLights/BrakeLightC"), window_rear, false)
	bus.free()
	var fallback := Node3D.new()
	city.add_child(fallback)
	traffic._build_car_fallback(fallback, Color.WHITE)
	for light_name in ["HeadlightL", "HeadlightR", "SignalFL", "SignalFR"]:
		_assert_contact(fallback.get_node("VehicleLights/" + light_name), 2.1, true)
	for light_name in ["BrakeLightL", "BrakeLightR", "ReverseLightL", "ReverseLightR", "SignalRL", "SignalRR"]:
		_assert_contact(fallback.get_node("VehicleLights/" + light_name), -2.1, false)
	fallback.free()
	city.free()
	print("City vehicle light placement and state tests passed.")
	quit()

func _assert_contact(light: MeshInstance3D, surface_z: float, front: bool) -> void:
	var half_depth := (light.mesh as BoxMesh).size.z * 0.5
	var inside_z := light.position.z - half_depth if front else light.position.z + half_depth
	assert(is_equal_approx(absf(inside_z - surface_z), 0.001), String(light.name))
