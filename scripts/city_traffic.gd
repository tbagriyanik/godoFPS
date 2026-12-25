@tool
extends RefCounted

## Sehir trafik sistemi: parkli ve hareketli araclar.
## city_world dugumu uzerinden calisir.

var city

## Quaternius modern low-poly araçlar (CC0): assets/models/vehicles/
const VEHICLE_DIR := "res://assets/models/vehicles/"
const CAR_TARGET_LENGTH := 4.4
const CAR_MODELS := ["Sedan.glb", "Compact.glb", "SUV.glb", "Taxi.glb", "Police.glb", "Sports2.glb"]
const CAR_LIGHT_SHADER := preload("res://scripts/city_car_lights.gdshader")

## Aynı isimli kardeşler Godot tarafından yeniden adlandırıldığı için
## her pivot benzersiz isim alır (city_vehicle.gd "WheelPivot*" arar).
var _pivot_serial := 0

func _init(c: Node3D) -> void:
	city = c

func _spawn_city_vehicles(_rng: RandomNumberGenerator) -> void:
	# Park etmiş araçlar (yollara hizalı)
	# Araç modeli burnu +Z yönünde: X yönünde giden caddeye paralel parked
	# araçlar ±90° (±PI/2), Z yönünde giden caddeye paralel olanlar 0/PI döner.
	var car_specs := [
			{"pos": Vector3(18.0, 0.0, -16.0), "rot": -PI * 0.5, "color": Color(0.72, 0.18, 0.16)},
			{"pos": Vector3(-18.0, 0.0, -16.0), "rot": PI * 0.5, "color": Color(0.18, 0.32, 0.72)},
			{"pos": Vector3(18.0, 0.0, 16.0), "rot": PI * 0.5, "color": Color(0.92, 0.92, 0.9)},
			{"pos": Vector3(-18.0, 0.0, 16.0), "rot": -PI * 0.5, "color": Color(0.18, 0.55, 0.28)},
			{"pos": Vector3(16.0, 0.0, 18.0), "rot": 0.0, "color": Color(0.85, 0.62, 0.12)},
			{"pos": Vector3(-16.0, 0.0, 18.0), "rot": PI, "color": Color(0.25, 0.25, 0.28)},
	]
	var placed: Array[Vector3] = []
	var parked_models := ["Sedan.glb", "SUV.glb", "Compact.glb", "Taxi.glb", "Sports2.glb", "Police.glb"]
	# Aynı döngüye fazla araç bindirme; şehirdeki ana trafik filosu
	# aşağıdaki ayrı rotalardan gelir.
	for pi in min(car_specs.size(), 3):
		var spec: Dictionary = car_specs[pi]
		var pts := _road_loop(-24.0, -24.0, 24.0, 24.0, pi % 2 == 0, 2.25)
		var moving_car := _build_car(pts[0], 0.0, spec["color"], false, parked_models[pi % parked_models.size()])
		moving_car.set_script(load("res://scripts/city_vehicle.gd"))
		moving_car.add_to_group("city_vehicles")
		city.add_child(moving_car)
		moving_car.call("configure", pts, 4.4 + float(pi % 3) * 0.5, 700 + pi, (float(pi) + 0.5) / float(car_specs.size()))
		moving_car.call("enable_smart_routing", city.CITY_STREET_COORDS, city.CITY_ROAD_WIDTH * 0.25)
		placed.append(moving_car.global_position)
	# Hareketli trafik: araçlar cadde şeritlerinde tur atar; park etmiş
	# araçlar kenarlarda sabit kalır. Büyük otobüs yerine üç kısa minibüs
	# kullanılır; böylece dönüşlerde ve dar kavşaklarda akış daha rahat kalır.
	var vehicle_script := load("res://scripts/city_vehicle.gd")
	var traffic := [
		{"rect": Rect2(0, -24, 24, 24), "cw": true, "speed": 5.6, "kind": "minibus", "model": "SUV.glb", "color": Color(0.12, 0.38, 0.72), "lane": 1.5},
		{"rect": Rect2(0, 0, 24, 24), "cw": false, "speed": 5.4, "kind": "minibus", "model": "Taxi.glb", "color": Color(0.9, 0.68, 0.12), "lane": 1.5},
		{"rect": Rect2(-24, 0, 24, 24), "cw": true, "speed": 5.8, "kind": "minibus", "model": "SUV.glb", "color": Color(0.85, 0.86, 0.84), "lane": 1.5},
		{"rect": Rect2(-24, -24, 48, 24), "cw": false, "speed": 7.4, "kind": "car", "color": Color(0.55, 0.6, 0.68), "lane": 2.25},
		{"rect": Rect2(-24, 0, 48, 24), "cw": false, "speed": 7.8, "kind": "car", "color": Color(0.75, 0.3, 0.25), "lane": 1.0},
		{"rect": Rect2(-24, -24, 24, 48), "cw": false, "speed": 6.6, "kind": "car", "color": Color(0.3, 0.55, 0.75), "lane": 2.25},
		{"rect": Rect2(0, -24, 24, 48), "cw": false, "speed": 7.0, "kind": "car", "color": Color(0.85, 0.65, 0.2), "lane": 1.0},
		{"rect": Rect2(-24, -24, 24, 24), "cw": false, "speed": 8.0, "kind": "police", "color": Color(0.18, 0.32, 0.72), "model": "Police.glb", "lane": 1.5},
		{"rect": Rect2(0, 0, 24, 24), "cw": true, "speed": 8.2, "kind": "ambulance", "color": Color(0.96, 0.96, 0.96), "model": "SUV.glb", "lane": 1.5},
	]
	for ti in traffic.size():
		var t: Dictionary = traffic[ti]
		var lane_val := float(t.get("lane", 2.25))
		var pts := _road_loop(t.rect.position.x, t.rect.position.y, t.rect.end.x, t.rect.end.y, t.cw, lane_val)
		# Script agaca eklenmeden once baglanir; boylece _process ilk frame'den calisir.
		var veh
		var model_name := str(t.get("model", CAR_MODELS[(ti * 2 + 1) % CAR_MODELS.size()]))
		var vehicle_color: Color = Color.WHITE
		var color_value: Variant = t.get("color")
		if color_value is Color:
			vehicle_color = color_value
		veh = _build_car(pts[0], 0.0, vehicle_color, false, model_name)
		if t.kind == "minibus":
			veh.name = "Minibus"
		if t.kind == "police":
			veh.name = "PoliceCar"
			veh.add_to_group("emergency_vehicles")
			_attach_siren(veh)
		elif t.kind == "ambulance":
			veh.name = "Ambulance"
			veh.add_to_group("emergency_vehicles")
		veh.set_script(vehicle_script)
		veh.add_to_group("city_vehicles")
		city.add_child(veh)
		# Park halindekiler ve önceki araçlarla arayı aç: ilk karede birbirini frenlemesinler.
		var best_t := 0.0
		var best_score := -INF
		for k in 220:
			var frac := float(k) / 220.0
			var pos := _loop_point(pts, frac)
			var clearance := 999.0
			for p in placed:
				clearance = minf(clearance, pos.distance_to(p))
			# Hareketli araçların gövde uzunluğu hesaba katılsın; eşik araçlar
			# arasında tampon bırakır, otobüs için ayrıca genişletilir.
			# Eşiği geçmeyen noktalar yalnızca eşik sağlanamazsa kullanılır;
			# böylece araç rota başına (üst üste) yığılmaz.
			var min_clearance := 10.0
			var score := clearance if clearance >= min_clearance else clearance - 1000.0
			if score > best_score:
				best_score = score
				best_t = frac
		placed.append(_loop_point(pts, best_t))
		veh.configure(pts, float(t.speed) * 1.4, ti * 131, best_t)
		if veh.has_method("enable_smart_routing"):
			veh.call("enable_smart_routing", city.CITY_STREET_COORDS, city.CITY_ROAD_WIDTH * 0.25)
		veh.process_priority = 0
	_spawn_parked_cars(_rng)

## Kaldırım/curb kenarına paralel park etmiş araçlar. Yol şeritlerinin
## dışında dururlar; city_vehicles grubuna girmedikleri için hareketli
## trafik onları engel saymaz — yalnızca oyuncu için fiziksel gövdeleri
## vardır (AnimatableBody3D). Kesişim ve yaya geçidi bölgesi (~±9.5 m)
## dışında kalan dış segmentlere yerleştirilir.
func _spawn_parked_cars(rng: RandomNumberGenerator) -> void:
	var coords: Array = city.CITY_STREET_COORDS
	var lat := float(city.CITY_ROAD_WIDTH) * 0.5 - 0.1
	var palette := [
		Color(0.62, 0.64, 0.68), Color(0.78, 0.78, 0.8), Color(0.22, 0.24, 0.28),
		Color(0.58, 0.22, 0.2), Color(0.22, 0.38, 0.62), Color(0.88, 0.88, 0.84),
		Color(0.32, 0.48, 0.32), Color(0.72, 0.58, 0.32), Color(0.5, 0.5, 0.52),
	]
	# Dış segmentler: |t| > 33.5, ev sıralarının (±42) önünü de kapsar.
	var spots := [-52.0, -45.0, -38.0, 38.0, 45.0, 52.0]
	for s in coords:
		for side in [-1.0, 1.0]:
			for t in spots:
				if rng.randf() < 0.2:
					continue
				# Yatay cadde (z = s): araçlar X eksenine paralel park eder.
				var car_z := _build_car(
					Vector3(t, 0.0, s + side * lat),
					PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5,
					palette[rng.randi_range(0, palette.size() - 1)],
					true, CAR_MODELS[rng.randi_range(0, CAR_MODELS.size() - 1)])
				car_z.name = "ParkedCar"
				# Dikey cadde (x = s): araçlar Z eksenine paralel park eder.
				var car_x := _build_car(
					Vector3(s + side * lat, 0.0, t),
					0.0 if rng.randf() < 0.5 else PI,
					palette[rng.randi_range(0, palette.size() - 1)],
					true, CAR_MODELS[rng.randi_range(0, CAR_MODELS.size() - 1)])
				car_x.name = "ParkedCar"

## Sokak ağı üzerinde sağ şeritli dikdörtgen tur noktaları üretir.
## xa..xb dikey sokaklar, za..zb yatay sokaklar; lane kadar sağa sapar.

func _loop_point(pts: Array, t: float) -> Vector3:
	var scaled := clampf(t, 0.0, 0.9999) * float(pts.size())
	var seg := int(scaled)
	var f := scaled - float(seg)
	var a: Vector3 = pts[seg]
	var b: Vector3 = pts[(seg + 1) % pts.size()]
	return a.lerp(b, f)

func _road_loop(xa: float, za: float, xb: float, zb: float, clockwise: bool, lane: float = 2.25) -> Array:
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


## Taksi servisi için sarı taksi: verilen yol boyunca gider, yolcuyu bırakıp kaldırılır.
func spawn_taxi(points: Array, seed: int) -> Node3D:
	var veh := _build_car(points[0], 0.0, Color(0.95, 0.78, 0.12), false, "Taxi.glb")
	veh.set_script(load("res://scripts/city_vehicle.gd"))
	veh.add_to_group("city_vehicles")
	city.add_child(veh)
	veh.call("configure_one_shot", points, 8.0, seed)
	return veh

func _build_car(at: Vector3, yaw: float, body_color: Color, auto_add: bool = true, model_file: String = "") -> Node3D:
	var car := Node3D.new()
	car.name = "Car"
	car.position = at
	car.rotation.y = yaw
	if auto_add:
		city.add_child(car)

	if model_file == "":
		model_file = CAR_MODELS[posmod(int(at.x * 13.0 + at.z * 7.0), CAR_MODELS.size())]
	_spawn_car_model(car, model_file, body_color)

	# Basit çarpışma: görsel gövdenin AABB'ine göre boyutlanır (varsa),
	# yoksa varsayılan kutu. Oyuncu arabanın içine/camına giremez.
	var body := AnimatableBody3D.new()
	body.name = "VehicleCollider"
	body.sync_to_physics = true
	body.collision_layer = 8
	body.collision_mask = 8
	body.add_to_group("city_vehicle_colliders")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var col_size := Vector3(1.9, 1.4, 4.4)
	var col_pos := Vector3(0.0, 0.7, 0.0)
	if car.has_meta("vehicle_body_aabb"):
		var ba: AABB = car.get_meta("vehicle_body_aabb")
		var c := ba.get_center()
		var swap := ba.size.x > ba.size.z
		var w := ba.size.z if swap else ba.size.x
		var l := ba.size.x if swap else ba.size.z
		col_size = Vector3(clampf(w, 1.7, 2.6), clampf(ba.size.y, 1.2, 2.4), clampf(l, 3.8, 5.2))
		col_pos = Vector3(c.z if swap else c.x, clampf(c.y, col_size.y * 0.5, 3.0), c.x if swap else c.z)
	shape.size = col_size
	col.shape = shape; col.position = col_pos
	body.add_child(col); car.add_child(body)
	return car

## Quaternius araç GLB'sini örnekler; tekerlek mesh'lerini gizleyip
## city_vehicle.gd'nin döndürdüğü WheelPivot'ları aynı konumlara ekler.
func _spawn_car_model(car: Node3D, model_file: String, body_color: Color) -> void:
	var ps: PackedScene = load(VEHICLE_DIR + model_file)
	if ps == null:
		_build_car_fallback(car, body_color)
		return
	var inst := ps.instantiate() as Node3D
	if inst == null:
		_build_car_fallback(car, body_color)
		return
	inst.name = "VehicleModel"
	car.add_child(inst)
	# Modeller ham birimde gelebilir; çarpışma kutusuyla (4.4 m) aynı boyda olsun diye ölçekle.
	var raw_size := _compute_body_aabb(inst).size
	var raw_length := maxf(raw_size.x, raw_size.z)
	if raw_length > 0.01:
		inst.scale = Vector3.ONE * (CAR_TARGET_LENGTH / raw_length)
	car.set_meta("model_scale", inst.scale.x)
	var wheels: Array[MeshInstance3D] = []
	_collect_wheel_meshes(inst, wheels)
	var dark_mat: StandardMaterial3D = city._city_material(Color(0.08, 0.08, 0.1), 0.7)
	var rim_mat: StandardMaterial3D = city._city_material(Color(0.8, 0.8, 0.82), 0.35)
	for w in wheels:
		w.visible = false
		var aabb := _mesh_transform(w, car) * w.mesh.get_aabb()
		var center := aabb.get_center()
		var radius := maxf(aabb.size.y, aabb.size.z) * 0.5
		if aabb.size.x > 0.6:
			# Tek mesh iki arka tekerleği birden içeriyor: iki pivot üret.
			for sx in [-1.0, 1.0]:
				var px: float = center.x + sx * (aabb.size.x * 0.5 - 0.12)
				_add_wheel_pivot(car, Vector3(px, center.y, center.z), radius, dark_mat, rim_mat)
		else:
			_add_wheel_pivot(car, center, radius, dark_mat, rim_mat)
	# Hazır modelin kendi far yüzeyleri kullanılır; gövde dışında kutu eklenmez.
	var body_aabb := _compute_body_aabb(inst)
	# Çarpışma kutusu bu AABB'e göre boyutlanacak; inst.scale araç uzayına
	# taşırken AABB inst'in yerel uzayındadır, ölçeği elle uygula.
	var ba_scale := inst.scale.x
	car.set_meta("vehicle_body_aabb", AABB(body_aabb.position * ba_scale, body_aabb.size * ba_scale))
	_attach_car_model_lights(car, inst, body_aabb)

func _attach_car_model_lights(car: Node3D, model: Node3D, body_aabb: AABB) -> void:
	var lights := Node3D.new()
	lights.name = "VehicleLights"
	car.add_child(lights)
	var found_head := false
	var found_tail := false
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or String(mi.name).to_lower().contains("wheel"):
			continue
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null or source.resource_name not in ["Headlights", "TailLights"]:
				continue
			var rear := source.resource_name == "TailLights"
			var vertices: PackedVector3Array = mi.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var rear_limit := (_mesh_transform(mi, model).affine_inverse() * Vector3(0.0, 0.0, body_aabb.position.z + body_aabb.size.z * 0.3)).z
			var min_x := INF
			var max_x := 0.0
			for vertex in vertices:
				if not rear or vertex.z < rear_limit:
					min_x = minf(min_x, absf(vertex.x))
					max_x = maxf(max_x, absf(vertex.x))
			var mat := ShaderMaterial.new()
			mat.shader = CAR_LIGHT_SHADER
			mat.set_shader_parameter("base_color", source.albedo_color)
			mat.set_shader_parameter("rear", rear)
			mat.set_shader_parameter("rear_limit", rear_limit)
			mat.set_shader_parameter("outer_x", lerpf(min_x, max_x, 0.65))
			mat.set_shader_parameter("inner_x", lerpf(min_x, max_x, 0.4))
			mi.set_surface_override_material(surface, mat)
			if rear:
				found_tail = true
			else:
				found_head = true
	if not found_head or not found_tail:
		push_warning("Vehicle model is missing headlight or taillight surfaces: %s" % model.scene_file_path)
	_add_headlight_beam(lights, Vector3(0.0, body_aabb.position.y + body_aabb.size.y * 0.36, body_aabb.end.z), false)

func _compute_body_aabb(root: Node3D) -> AABB:
	var has_aabb := false
	var combined := AABB()
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh and not String(mi.name).to_lower().contains("wheel"):
				var box := _mesh_transform(mi, root) * mi.mesh.get_aabb()
				if not has_aabb:
					combined = box
					has_aabb = true
				else:
					combined = combined.merge(box)
		for ch in cur.get_children():
			stack.append(ch)
	return combined

func _make_light_mat(base_color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base_color
	m.roughness = 0.2
	m.metallic = 0.05
	m.emission_enabled = false
	m.emission = base_color
	m.emission_energy_multiplier = 0.0
	return m

func _add_light_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi

func _attach_siren(veh: Node3D) -> void:
	var lights := veh.get_node_or_null("VehicleLights")
	if lights == null:
		return
	# Model uzayındaki çatı lambası çubuğu (Police.glb): BlueLights x[-0.376,-0.098], WhiteLights x[-0.098,0.098], y≈1.17, z≈-0.41.
	var s: float = veh.get_meta("model_scale", 1.0)
	var red_color := Color(1.0, 0.12, 0.08)
	var blue_color := Color(0.2, 0.4, 1.0)
	var bar_y := 1.17 * s
	var bar_z := -0.41 * s
	_add_light_box(lights, "SirenRed", Vector3(0.22, 0.12, 0.26) * s, Vector3(0.0, bar_y, bar_z), _make_light_mat(red_color))
	_add_light_box(lights, "SirenBlue", Vector3(0.3, 0.12, 0.26) * s, Vector3(-0.237 * s, bar_y, bar_z), _make_light_mat(blue_color))
	_make_siren_light(lights, "SirenRedLight", Vector3(0.0, bar_y + 0.1 * s, bar_z), red_color)
	_make_siren_light(lights, "SirenBlueLight", Vector3(-0.237 * s, bar_y + 0.1 * s, bar_z), blue_color)

func _make_siren_light(parent: Node3D, node_name: String, pos: Vector3, color: Color) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = color
	l.light_energy = 0.0
	l.omni_range = 9.0
	l.shadow_enabled = false
	parent.add_child(l)
	return l

func _attach_vehicle_lights(veh: Node3D, half_w: float, front_z: float, rear_z: float, front_y: float, rear_y: float, is_bus: bool) -> void:
	var lights := Node3D.new()
	lights.name = "VehicleLights"
	veh.add_child(lights)

	var head_mat := _make_light_mat(Color(1.0, 0.96, 0.82))
	var brake_mat := _make_light_mat(Color(0.55, 0.06, 0.06))
	var rev_mat := _make_light_mat(Color(0.82, 0.86, 0.9))
	var sig_l_mat := _make_light_mat(Color(0.75, 0.45, 0.05))
	var sig_r_mat := _make_light_mat(Color(0.75, 0.45, 0.05))

	var hl_size := Vector3(0.36, 0.2, 0.08) if is_bus else Vector3(0.28, 0.14, 0.07)
	var br_size := Vector3(0.38, 0.2, 0.08) if is_bus else Vector3(0.3, 0.13, 0.07)
	var rv_size := Vector3(0.24, 0.14, 0.08) if is_bus else Vector3(0.18, 0.1, 0.07)
	var sg_size := Vector3(0.18, 0.14, 0.08) if is_bus else Vector3(0.14, 0.1, 0.07)
	# front_z/rear_z gövdenin dış yüzeyidir. Mesh kalınlığının yarısı kadar
	# dışarı alıp 1 mm bindirerek ışıkları yüzeye yapıştırırız; arada boşluk
	# veya gövdeye gömülmüş görünüm oluşmaz.
	var front_light_z := front_z + hl_size.z * 0.5 - 0.001
	var rear_brake_z := rear_z - br_size.z * 0.5 + 0.001
	var rear_reverse_z := rear_z - rv_size.z * 0.5 + 0.001
	var front_signal_z := front_z + sg_size.z * 0.5 - 0.001
	var rear_signal_z := rear_z - sg_size.z * 0.5 + 0.001

	# Ön farlar (+Z yönü)
	_add_light_box(lights, "HeadlightL", hl_size, Vector3(-half_w, front_y, front_light_z), head_mat)
	_add_light_box(lights, "HeadlightR", hl_size, Vector3(half_w, front_y, front_light_z), head_mat)

	# Arka fren/stop lambaları (-Z yönü)
	_add_light_box(lights, "BrakeLightL", br_size, Vector3(-half_w, rear_y, rear_brake_z), brake_mat)
	_add_light_box(lights, "BrakeLightR", br_size, Vector3(half_w, rear_y, rear_brake_z), brake_mat)
	if is_bus:
		var center_brake_z := rear_z - 0.02 - 0.08 * 0.5 + 0.001
		_add_light_box(lights, "BrakeLightC", Vector3(0.55, 0.1, 0.08), Vector3(0.0, rear_y + 1.55, center_brake_z), brake_mat)

	# Geri vites lambaları (-Z yönü, iç kısım)
	var rev_x := half_w * (0.62 if is_bus else 0.58)
	var rev_y := rear_y - (0.04 if is_bus else 0.02)
	_add_light_box(lights, "ReverseLightL", rv_size, Vector3(-rev_x, rev_y, rear_reverse_z), rev_mat)
	_add_light_box(lights, "ReverseLightR", rv_size, Vector3(rev_x, rev_y, rear_reverse_z), rev_mat)

	# Sinyal lambaları (dış köşeler, ön ve arka)
	var sig_x := half_w + (0.14 if is_bus else 0.09)
	# Araç +Z'ye bakar: sol taraf +X. Sol sinyaller (SignalL*) x>0 tarafına konur.
	_add_light_box(lights, "SignalFL", sg_size, Vector3(sig_x, front_y, front_signal_z), sig_l_mat)
	_add_light_box(lights, "SignalFR", sg_size, Vector3(-sig_x, front_y, front_signal_z), sig_r_mat)
	_add_light_box(lights, "SignalRL", sg_size, Vector3(sig_x, rear_y, rear_signal_z), sig_l_mat)
	_add_light_box(lights, "SignalRR", sg_size, Vector3(-sig_x, rear_y, rear_signal_z), sig_r_mat)

	_add_headlight_beam(lights, Vector3(0.0, front_y + 0.05, front_z + 0.035), is_bus)

func _add_headlight_beam(lights: Node3D, pos: Vector3, is_bus: bool) -> void:
	var beam := SpotLight3D.new()
	beam.name = "HeadlightBeam"
	beam.position = pos
	# Godot SpotLight3D -Z yönüne bakar; araç +Z'ye döndüğü için 180 derece çevir.
	beam.rotation_degrees = Vector3(-10.0, 180.0, 0.0)
	beam.light_color = Color(1.0, 0.94, 0.78)
	beam.light_energy = 0.0
	beam.spot_range = 12.0 if is_bus else 9.5
	beam.spot_angle = 34.0
	beam.shadow_enabled = false
	beam.visible = false
	lights.add_child(beam)

func _collect_wheel_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and String(n.name).to_lower().contains("wheel"):
		out.append(n)
	for c in n.get_children():
		_collect_wheel_meshes(c, out)

## w'nin inst köküne göre transformunu hesaplar.
func _mesh_transform(n: Node, stop: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := n
	while cur != null and cur != stop:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _add_wheel_pivot(car: Node3D, pos: Vector3, radius: float, dark_mat: Material, rim_mat: Material, wheel_width: float = 0.24) -> void:
	# Dış pivot sadece direksiyon (Y) açısını taşır; iç "Spin" düğümü aks etrafındaki dönüşü taşır.
	# Böylece direksiyon ve dönme birbirinin dönüşünü bozmaz, tekerlek gövdeden kopmaz.
	var wp := Node3D.new()
	_pivot_serial += 1
	wp.name = "WheelPivot%d" % _pivot_serial
	wp.position = pos
	car.add_child(wp)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.rotation.z = PI * 0.5
	wp.add_child(spin)
	var wheel := MeshInstance3D.new()
	var wheel_m := CylinderMesh.new()
	wheel_m.top_radius = radius; wheel_m.bottom_radius = radius; wheel_m.height = wheel_width
	wheel_m.material = dark_mat
	wheel.mesh = wheel_m
	spin.add_child(wheel)
	var rim := MeshInstance3D.new()
	var rim_m := CylinderMesh.new()
	rim_m.top_radius = radius * 0.5; rim_m.bottom_radius = radius * 0.5; rim_m.height = wheel_width + 0.02
	rim_m.material = rim_mat
	rim.mesh = rim_m
	spin.add_child(rim)

## GLB yüklenemezse basit kutu araba (görsel yedek).
func _build_car_fallback(car: Node3D, body_color: Color) -> void:
	var body_mat: StandardMaterial3D = city._city_material(body_color, 0.45)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.8, 0.45, 4.2); bm.material = body_mat
	base.mesh = bm; base.position = Vector3(0.0, 0.55, 0.0)
	car.add_child(base)
	_attach_vehicle_lights(car, 0.68, 2.1, -2.1, 0.62, 0.65, false)


func _build_bus_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_bus(at: Vector3, yaw: float, auto_add: bool = true) -> Node3D:
	var bus := Node3D.new()
	bus.name = "Bus"
	bus.position = at
	bus.rotation.y = yaw
	if auto_add:
		city.add_child(bus)

	# Modern şehir otobüsü (+Z burun yönü): alt lacivert-mavi, orta krem şerit,
	# üst beyaz tavan, koyu cam çerçeveleri, yolcu kapıları, klima üniteleri,
	# yan aynalar ve LED hat tabelası.
	var body_blue: StandardMaterial3D = city._city_material(Color(0.11, 0.34, 0.62), 0.38)
	var stripe_gold: StandardMaterial3D = city._city_material(Color(0.95, 0.72, 0.16), 0.35)
	var roof_white: StandardMaterial3D = city._city_material(Color(0.92, 0.94, 0.95), 0.42)
	var dark_trim: StandardMaterial3D = city._city_material(Color(0.12, 0.13, 0.15), 0.68)
	var metal_mat: StandardMaterial3D = city._city_material(Color(0.55, 0.58, 0.62), 0.35)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.12, 0.24, 0.32, 0.86)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.2
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var led_bg: StandardMaterial3D = city._city_material(Color(0.05, 0.05, 0.06), 0.5)
	var plate_mat: StandardMaterial3D = city._city_material(Color(0.93, 0.93, 0.9), 0.45)

	var bus_w := 2.48
	var bus_l := 7.8
	var half_l := bus_l * 0.5

	# Alt şasi ve etek paneli
	_build_bus_box(bus, "Chassis", Vector3(bus_w - 0.1, 0.34, bus_l - 0.15), Vector3(0.0, 0.52, 0.0), dark_trim)
	# Ana alt gövde (pencere altı)
	_build_bus_box(bus, "LowerBody", Vector3(bus_w, 0.95, bus_l), Vector3(0.0, 1.08, 0.0), body_blue)
	# Yan ve ön/arka altın transit şerit
	_build_bus_box(bus, "TransitStripe", Vector3(bus_w + 0.03, 0.16, bus_l + 0.02), Vector3(0.0, 1.24, 0.0), stripe_gold)

	# Pencere kuşağı (iç çekirdek koyu, camlar ve sütunlar etrafında)
	_build_bus_box(bus, "UpperCore", Vector3(bus_w - 0.06, 1.06, bus_l - 0.1), Vector3(0.0, 2.08, 0.0), dark_trim)
	# Tavan katmanı ve hafif eğimli taç
	_build_bus_box(bus, "RoofMain", Vector3(bus_w + 0.02, 0.28, bus_l - 0.02), Vector3(0.0, 2.74, 0.0), roof_white)
	_build_bus_box(bus, "RoofCrown", Vector3(bus_w - 0.28, 0.12, bus_l - 0.45), Vector3(0.0, 2.93, -0.05), roof_white)
	# Ön ve arka tamponlar
	_build_bus_box(bus, "FrontBumper", Vector3(bus_w + 0.08, 0.3, 0.22), Vector3(0.0, 0.56, half_l + 0.05), dark_trim)
	_build_bus_box(bus, "RearBumper", Vector3(bus_w + 0.08, 0.3, 0.22), Vector3(0.0, 0.56, -half_l - 0.05), dark_trim)
	# Plakalar
	_build_bus_box(bus, "FrontPlate", Vector3(0.56, 0.14, 0.04), Vector3(0.0, 0.58, half_l + 0.16), plate_mat)
	_build_bus_box(bus, "RearPlate", Vector3(0.56, 0.14, 0.04), Vector3(0.0, 0.62, -half_l - 0.16), plate_mat)

	# Ön panoramik cam + silecekler + LED hat tabelası
	_build_bus_box(bus, "FrontWindshield", Vector3(bus_w - 0.24, 1.02, 0.06), Vector3(0.0, 2.05, half_l - 0.01), glass_mat)
	for sx in [-0.45, 0.45]:
		var wiper := _build_bus_box(bus, "Wiper", Vector3(0.58, 0.04, 0.05), Vector3(sx, 1.6, half_l + 0.04), dark_trim)
		wiper.rotation.z = 0.22 if sx < 0.0 else -0.18
	_build_bus_box(bus, "FrontHeader", Vector3(bus_w - 0.1, 0.32, 0.12), Vector3(0.0, 2.72, half_l + 0.01), body_blue)
	_build_bus_box(bus, "DestBoardBg", Vector3(1.42, 0.22, 0.06), Vector3(0.0, 2.72, half_l + 0.06), led_bg)
	var dest_label := Label3D.new()
	dest_label.name = "DestinationLabel"
	dest_label.text = "01 SEHIR"
	dest_label.font_size = 28
	dest_label.pixel_size = 0.0048
	dest_label.modulate = Color(1.0, 0.72, 0.18)
	dest_label.position = Vector3(0.0, 2.72, half_l + 0.1)
	bus.add_child(dest_label)

	# Ön köşe sütunları ve yan dikiz aynaları
	for sx in [-1.0, 1.0]:
		_build_bus_box(bus, "FrontPillar", Vector3(0.14, 1.15, 0.16), Vector3(sx * (bus_w * 0.5 - 0.07), 2.1, half_l - 0.06), body_blue)
		_build_bus_box(bus, "RearPillar", Vector3(0.16, 1.15, 0.18), Vector3(sx * (bus_w * 0.5 - 0.08), 2.1, -half_l + 0.07), body_blue)
		# Ayna kolu ve gövdesi
		_build_bus_box(bus, "MirrorArm", Vector3(0.28, 0.05, 0.05), Vector3(sx * (bus_w * 0.5 + 0.12), 2.18, half_l - 0.32), dark_trim)
		_build_bus_box(bus, "MirrorHead", Vector3(0.09, 0.3, 0.14), Vector3(sx * (bus_w * 0.5 + 0.26), 2.1, half_l - 0.34), dark_trim)

	# Arka cam ve motor havalandırma ızgarası
	_build_bus_box(bus, "RearWindshield", Vector3(bus_w - 0.38, 0.76, 0.06), Vector3(0.0, 2.16, -half_l + 0.01), glass_mat)
	for g in 4:
		_build_bus_box(bus, "RearGrille_%d" % g, Vector3(1.15, 0.05, 0.05), Vector3(0.0, 0.88 + float(g) * 0.12, -half_l - 0.01), dark_trim)
	# Ön radyatör ızgarası
	for g in 3:
		_build_bus_box(bus, "FrontGrille_%d" % g, Vector3(0.95, 0.05, 0.05), Vector3(0.0, 0.88 + float(g) * 0.11, half_l + 0.02), dark_trim)

	# Yan yolcu camları ve bölmeli sütunlar
	var win_positions := [-2.85, -1.55, -0.25, 1.05, 2.35]
	for sx: float in [-1.0, 1.0]:
		var wx: float = sx * (bus_w * 0.5 - 0.01)
		for wi in win_positions.size():
			var wz: float = win_positions[wi]
			# Sağ tarafta ön ve orta yolcu kapısı olduğu için cam yerine kapı ekle
			if sx > 0.0 and (wi == 1 or wi == 4):
				_build_bus_box(bus, "DoorFrame_%d" % wi, Vector3(0.08, 2.02, 1.12), Vector3(wx, 1.48, wz), dark_trim)
				_build_bus_box(bus, "DoorGlassL_%d" % wi, Vector3(0.09, 1.55, 0.44), Vector3(wx + 0.005, 1.55, wz - 0.25), glass_mat)
				_build_bus_box(bus, "DoorGlassR_%d" % wi, Vector3(0.09, 1.55, 0.44), Vector3(wx + 0.005, 1.55, wz + 0.25), glass_mat)
			else:
				_build_bus_box(bus, "SideWin_%d_%d" % [int(sx), wi], Vector3(0.07, 0.94, 1.12), Vector3(wx, 2.08, wz), glass_mat)
		# Pencere arası gövde sütunları
		for pz: float in [-3.5, -2.2, -0.9, 0.4, 1.7, 3.0]:
			_build_bus_box(bus, "SidePillar", Vector3(0.08, 1.08, 0.14), Vector3(sx * (bus_w * 0.5 - 0.02), 2.08, pz), roof_white)

	# Tavan klima üniteleri ve havalandırma kapakları
	_build_bus_box(bus, "RoofAC_Front", Vector3(1.25, 0.26, 1.55), Vector3(0.0, 3.05, 1.4), metal_mat)
	_build_bus_box(bus, "RoofAC_Rear", Vector3(1.1, 0.22, 1.25), Vector3(0.0, 3.03, -1.65), roof_white)
	_build_bus_box(bus, "RoofHatch", Vector3(0.7, 0.08, 0.7), Vector3(0.0, 3.01, -0.1), dark_trim)

	# Tekerlekler ve çamurluk çıkıntıları
	var wheel_mat: StandardMaterial3D = city._city_material(Color(0.08, 0.08, 0.1), 0.75)
	var rim_mat: StandardMaterial3D = city._city_material(Color(0.82, 0.84, 0.86), 0.3)
	for sx in [-1.0, 1.0]:
		for zz in [-2.35, 2.35]:
			_build_bus_box(bus, "WheelArch", Vector3(0.28, 0.14, 1.05), Vector3(sx * (bus_w * 0.5 - 0.08), 0.94, zz), dark_trim)
			_add_wheel_pivot(bus, Vector3(sx * (bus_w * 0.5 - 0.14), 0.42, zz), 0.42, wheel_mat, rim_mat, 0.3)

	# Otobüs ışıkları (ön far, arka stop + üst stop, geri vites, sinyaller)
	_attach_vehicle_lights(bus, 0.88, half_l, -half_l, 0.86, 0.92, true)

	var body := AnimatableBody3D.new()
	body.name = "VehicleCollider"
	body.sync_to_physics = true
	body.collision_layer = 8
	body.collision_mask = 8
	body.add_to_group("city_vehicle_colliders")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = Vector3(2.55, 2.95, 7.9)
	col.shape = shape; col.position = Vector3(0.0, 1.48, 0.0)
	body.add_child(col); bus.add_child(body)
	return bus
