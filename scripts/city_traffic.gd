@tool
extends RefCounted

## Sehir trafik sistemi: parkli ve hareketli araclar.
## city_world dugumu uzerinden calisir.

var city
func _init(c: Node3D) -> void:
	city = c

func _spawn_city_vehicles(_rng: RandomNumberGenerator) -> void:
	# Park etmiş araçlar (yollara hizalı)
	# Araç modeli burnu +Z yönünde: X yönünde giden caddeye paralel parked
	# araçlar ±90° (±PI/2), Z yönünde giden caddeye paralel olanlar 0/PI döner.
	var car_specs := [
		{"pos": Vector3(-10.5, 0.0, -14.8), "rot": PI * 0.5, "color": Color(0.72, 0.18, 0.16)},
		{"pos": Vector3(5.5, 0.0, -17.2), "rot": -PI * 0.5, "color": Color(0.18, 0.32, 0.72)},
		{"pos": Vector3(-18.5, 0.0, 14.8), "rot": PI * 0.5, "color": Color(0.92, 0.92, 0.9)},
		{"pos": Vector3(11.5, 0.0, 17.2), "rot": -PI * 0.5, "color": Color(0.18, 0.55, 0.28)},
		{"pos": Vector3(-14.8, 0.0, 5.5), "rot": 0.0, "color": Color(0.85, 0.62, 0.12)},
		{"pos": Vector3(17.2, 0.0, -10.5), "rot": PI, "color": Color(0.25, 0.25, 0.28)},
	]
	var placed: Array[Vector3] = []
	for spec in car_specs:
		# Park halindeki araçlar da trafik grubunda olsun: hareketli araçlar onlara fren yapsın.
		var parked := _build_car(spec["pos"], float(spec["rot"]), spec["color"])
		parked.add_to_group("city_vehicles")
		placed.append(spec["pos"] as Vector3)

	# Hareketli trafik: araçlar cadde şeritlerinde tur atar; park etmiş
	# araçlar kenarlarda sabit kalır. Dış hat otobüse ait, iç hatlar
	# birbirine ters yönde akar (sağ şerit).
	var vehicle_script := load("res://scripts/city_vehicle.gd")
	var traffic := [
		{"rect": Rect2(-16, -16, 32, 32), "cw": true, "speed": 3.4, "kind": "bus"},
		{"rect": Rect2(-16, -16, 32, 16), "cw": false, "speed": 5.6, "kind": "car", "color": Color(0.55, 0.6, 0.68)},
		{"rect": Rect2(-16, 0, 32, 16), "cw": false, "speed": 6.1, "kind": "car", "color": Color(0.75, 0.3, 0.25)},
		{"rect": Rect2(-16, -16, 16, 32), "cw": false, "speed": 4.8, "kind": "car", "color": Color(0.3, 0.55, 0.75)},
		{"rect": Rect2(0, -16, 16, 32), "cw": false, "speed": 5.2, "kind": "car", "color": Color(0.85, 0.65, 0.2)},
	]
	for ti in traffic.size():
		var t: Dictionary = traffic[ti]
		var pts := _road_loop(t.rect.position.x, t.rect.position.y, t.rect.end.x, t.rect.end.y, t.cw)
		# Script agaca eklenmeden once baglanir; boylece _process ilk frame'den calisir.
		var veh
		if t.kind == "bus":
			veh = _build_bus(pts[0], 0.0, false)
		else:
			veh = _build_car(pts[0], 0.0, t.color, false)
		veh.set_script(vehicle_script)
		veh.add_to_group("city_vehicles")
		city.add_child(veh)
		# Park halindekiler ve önceki araçlarla arayı aç: ilk karede birbirini frenlemesinler.
		var best_t := 0.0
		var best_clearance := -1.0
		for k in 40:
			var frac := float(k) / 40.0
			var pos := _loop_point(pts, frac)
			var clearance := 999.0
			for p in placed:
				clearance = minf(clearance, pos.distance_to(p))
			if clearance > best_clearance:
				best_clearance = clearance
				best_t = frac
		placed.append(_loop_point(pts, best_t))
		veh.configure(pts, float(t.speed), ti * 131, best_t)

## Sokak ağı üzerinde sağ şeritli dikdörtgen tur noktaları üretir.
## xa..xb dikey sokaklar, za..zb yatay sokaklar; lane kadar sağa sapar.

func _loop_point(pts: Array, t: float) -> Vector3:
	var scaled := clampf(t, 0.0, 0.9999) * float(pts.size())
	var seg := int(scaled)
	var f := scaled - float(seg)
	var a: Vector3 = pts[seg]
	var b: Vector3 = pts[(seg + 1) % pts.size()]
	return a.lerp(b, f)

func _road_loop(xa: float, za: float, xb: float, zb: float, clockwise: bool, lane: float = 1.4) -> Array:
	var cs := [Vector3(xa, 0, za), Vector3(xb, 0, za), Vector3(xb, 0, zb), Vector3(xa, 0, zb)]
	if not clockwise:
		cs.reverse()
	var pts: Array[Vector3] = []
	for i in 4:
		var d_in: Vector3 = cs[i] - cs[(i + 3) % 4]
		var d_out: Vector3 = cs[(i + 1) % 4] - cs[i]
		d_in.y = 0.0; d_out.y = 0.0
		var r_in := d_in.normalized().cross(Vector3.UP)
		var r_out := d_out.normalized().cross(Vector3.UP)
		pts.append(cs[i] + (r_in + r_out) * lane)
	return pts


func _build_car(at: Vector3, yaw: float, body_color: Color, auto_add: bool = true) -> Node3D:
	var car := Node3D.new()
	car.name = "Car"
	car.position = at
	car.rotation.y = yaw
	if auto_add:
		city.add_child(car)

	var body_mat: StandardMaterial3D = city._city_material(body_color, 0.45)
	var dark_mat: StandardMaterial3D = city._city_material(Color(0.08, 0.08, 0.1), 0.7)
	var glass_mat: StandardMaterial3D = city._city_material(Color(0.55, 0.78, 0.9, 0.7), 0.15)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var light_mat: StandardMaterial3D = city._city_material(Color(1.0, 0.95, 0.7), 0.3)
	light_mat.emission_enabled = true
	light_mat.emission = Color(1.0, 0.95, 0.7)
	light_mat.emission_energy_multiplier = 0.8

	# Gövde parçaları ölçekli bir alt düğümde tutulur; tekerlekler ölçeksiz kalır,
	# böylece dönerken eğilip bozulmazlar.
	var body_scale := Vector3(1.25, 1.35, 1.25)
	var body_root := Node3D.new()
	body_root.name = "Body"
	body_root.scale = body_scale
	car.add_child(body_root)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.8, 0.45, 3.6); bm.material = body_mat
	base.mesh = bm; base.position = Vector3(0.0, 0.55, 0.0); body_root.add_child(base)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new(); tm.size = Vector3(1.5, 0.45, 1.8); tm.material = body_mat
	top.mesh = tm; top.position = Vector3(0.0, 0.98, -0.15); body_root.add_child(top)
	var windshield := MeshInstance3D.new()
	var wm := BoxMesh.new(); wm.size = Vector3(1.35, 0.38, 0.06); wm.material = glass_mat
	windshield.mesh = wm; windshield.position = Vector3(0.0, 0.98, 0.72); body_root.add_child(windshield)
	var rear_glass := MeshInstance3D.new()
	rear_glass.mesh = wm.duplicate(); rear_glass.position = Vector3(0.0, 0.98, -1.02); body_root.add_child(rear_glass)
	for sx in [-1.0, 1.0]:
		var side_glass := MeshInstance3D.new()
		var sgm := BoxMesh.new(); sgm.size = Vector3(0.04, 0.32, 1.2); sgm.material = glass_mat
		side_glass.mesh = sgm; side_glass.position = Vector3(0.73 * sx, 0.98, -0.15); body_root.add_child(side_glass)
		for zz in [-1.1, 1.1]:
			var wp := Node3D.new()
			wp.name = "WheelPivot"
			wp.position = Vector3(0.86 * sx, 0.28, zz) * body_scale
			wp.rotation.z = PI * 0.5
			car.add_child(wp)
			var wheel := MeshInstance3D.new()
			var wheel_m := CylinderMesh.new(); wheel_m.top_radius = 0.28; wheel_m.bottom_radius = 0.28; wheel_m.height = 0.22; wheel_m.material = dark_mat
			wheel.mesh = wheel_m; wp.add_child(wheel)
			var rim := MeshInstance3D.new()
			var rim_m := CylinderMesh.new(); rim_m.top_radius = 0.14; rim_m.bottom_radius = 0.14; rim_m.height = 0.24
			var rim_mat: StandardMaterial3D = city._city_material(Color(0.8, 0.8, 0.82), 0.35)
			rim_m.material = rim_mat
			rim.mesh = rim_m; wp.add_child(rim)
		var headlight := MeshInstance3D.new()
		var hlm := BoxMesh.new(); hlm.size = Vector3(0.32, 0.14, 0.05); hlm.material = light_mat
		headlight.mesh = hlm; headlight.position = Vector3(0.55 * sx, 0.55, 1.8); body_root.add_child(headlight)
		var taillight := MeshInstance3D.new()
		var tlm := BoxMesh.new(); tlm.size = Vector3(0.3, 0.12, 0.05)
		var tl_mat: StandardMaterial3D = city._city_material(Color(0.9, 0.15, 0.12), 0.4)
		tl_mat.emission_enabled = true; tl_mat.emission = Color(0.9, 0.15, 0.12); tl_mat.emission_energy_multiplier = 0.5
		tlm.material = tl_mat
		taillight.mesh = tlm; taillight.position = Vector3(0.55 * sx, 0.55, -1.8); body_root.add_child(taillight)

	# Basit çarpışma
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = Vector3(1.9, 1.2, 3.8)
	col.shape = shape; col.position = Vector3(0.0, 0.6, 0.0)
	body.add_child(col); car.add_child(body)
	return car


func _build_bus(at: Vector3, yaw: float, auto_add: bool = true) -> Node3D:
	var bus := Node3D.new()
	bus.name = "Bus"
	bus.position = at
	bus.rotation.y = yaw
	if auto_add:
		city.add_child(bus)
	var body_mat: StandardMaterial3D = city._city_material(Color(0.18, 0.45, 0.72), 0.5)
	var glass_mat: StandardMaterial3D = city._city_material(Color(0.6, 0.82, 0.92, 0.7), 0.15)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dark_mat: StandardMaterial3D = city._city_material(Color(0.08, 0.08, 0.1), 0.7)
	var base := MeshInstance3D.new()
	base.scale = Vector3(1.25, 1.35, 1.25)
	var bm := BoxMesh.new(); bm.size = Vector3(2.2, 1.4, 6.2); bm.material = body_mat
	base.mesh = bm; base.position = Vector3(0.0, 1.1, 0.0); bus.add_child(base)
	for i in 4:
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = Vector3(2.24, 0.45, 0.7); wm.material = glass_mat
		win.mesh = wm; win.position = Vector3(0.0, 1.35, -2.1 + float(i) * 1.4); bus.add_child(win)
	for sx in [-1.0, 1.0]:
		for zz in [-2.2, 2.2]:
			var wp := Node3D.new()
			wp.name = "WheelPivot"
			wp.position = Vector3(1.05 * sx, 0.34, zz)
			wp.rotation.z = PI * 0.5
			bus.add_child(wp)
			var wheel := MeshInstance3D.new()
			var wheel_m := CylinderMesh.new(); wheel_m.top_radius = 0.34; wheel_m.bottom_radius = 0.34; wheel_m.height = 0.26; wheel_m.material = dark_mat
			wheel.mesh = wheel_m; wp.add_child(wheel)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = Vector3(2.3, 1.8, 6.4)
	col.shape = shape; col.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(col); bus.add_child(body)
	return bus

