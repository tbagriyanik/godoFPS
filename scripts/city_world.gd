extends Node3D

var _returning_home := false

func _ready() -> void:
	_setup_city_environment()
	_build_city()
	var player := get_node_or_null("Player")
	var session := get_node_or_null("/root/GameSession")
	if player and session and session.has_method("restore_player"):
		session.restore_player(player)
		player.global_position = Vector3(0.0, 1.0, 5.5)
		if player.has_method("refresh_hud"):
			player.refresh_hud()

func _get_height(_x: float, _z: float) -> float:
	return 0.0

func _is_in_water(_x: float, _z: float) -> bool:
	return false

func _return_home_from_city() -> void:
	if _returning_home:
		return
	_returning_home = true
	# Şehir NPC'si ve dükkânı aynı dönüş noktasını kullanır.
	var session := get_node_or_null("/root/GameSession")
	var player := get_node_or_null("Player")
	if player and session and session.has_method("save_player"):
		session.save_player(player)
	if session and session.has_method("request_main_scene_resume_after_city"):
		session.request_main_scene_resume_after_city()
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "ReturnHomeFade"
	fade_layer.layer = 100
	var fade := ColorRect.new()
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)
	add_child(fade_layer)
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade, "color:a", 1.0, 0.65)
	tween.tween_interval(0.12)
	tween.tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://main.tscn")
	)

func _setup_city_environment() -> void:
	# Şehir haritası kendi gökyüzü, güneşi ve zemini olan bağımsız bir dünya.
	var env_node := WorldEnvironment.new()
	env_node.name = "CityEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.68, 0.82, 0.96)
	sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.13)
	sky_mat.ground_horizon_color = Color(0.52, 0.58, 0.62)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.72, 0.78, 0.9)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.72, 0.84)
	env.fog_density = 0.0025
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "CitySun"
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	var ground := StaticBody3D.new()
	ground.name = "CityGround"
	var ground_mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(120.0, 0.25, 120.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.24, 0.34, 0.22)
	ground_mat.roughness = 1.0
	plane.material = ground_mat
	ground_mesh.mesh = plane
	ground_mesh.position.y = -0.14
	ground.add_child(ground_mesh)
	var ground_col := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(120.0, 0.25, 120.0)
	ground_col.shape = ground_shape
	ground_col.position.y = -0.14
	ground.add_child(ground_col)
	add_child(ground)

func _show_notice(_text: String) -> void:
	pass

func _build_city() -> void:
	var road_mat := StandardMaterial3D.new(); road_mat.albedo_color = Color(0.18, 0.17, 0.16)
	var house_mat := StandardMaterial3D.new(); house_mat.albedo_color = Color(0.55, 0.38, 0.25)
	var roof_mat := StandardMaterial3D.new(); roof_mat.albedo_color = Color(0.28, 0.12, 0.1)
	var road := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(82.0, 0.04, 2.3); rm.material = road_mat; road.mesh = rm; road.position.y = 0.03; add_child(road)
	var cross := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(2.3, 0.045, 82.0); cm.material = road_mat; cross.mesh = cm; cross.position.y = 0.035; add_child(cross)
	# Yan sokaklar.
	for street_x in [-16.0, 16.0]:
		var side_road := MeshInstance3D.new(); var srm := BoxMesh.new(); srm.size = Vector3(1.8, 0.04, 82.0); srm.material = road_mat; side_road.mesh = srm; side_road.position = Vector3(street_x, 0.04, 0.0); add_child(side_road)
	for street_z in [-16.0, 16.0]:
		var side_cross := MeshInstance3D.new(); var scm := BoxMesh.new(); scm.size = Vector3(82.0, 0.04, 1.8); scm.material = road_mat; side_cross.mesh = scm; side_cross.position = Vector3(0.0, 0.045, street_z); add_child(side_cross)
	for i in 18:
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := float(i % 9) - 4.0
		var p := Vector3(row * 7.0, 0.0, side * 7.0)
		var body := MeshInstance3D.new(); var bm := BoxMesh.new(); var house_w := 3.6 + float(i % 3) * 0.7; var house_h := 3.0 + float(i % 3) * 0.6; bm.size = Vector3(house_w, house_h, 3.4); var varied_mat := house_mat.duplicate() as StandardMaterial3D; varied_mat.albedo_color = [Color(0.55, 0.38, 0.25), Color(0.38, 0.46, 0.58), Color(0.62, 0.42, 0.3), Color(0.48, 0.52, 0.38)][i % 4]; bm.material = varied_mat; body.mesh = bm; body.position = p + Vector3(0.0, house_h * 0.5, 0.0); add_child(body)
		var roof := MeshInstance3D.new(); var prm := PrismMesh.new(); prm.size = Vector3(house_w + 0.5, 1.0, 3.8); var varied_roof := roof_mat.duplicate() as StandardMaterial3D; varied_roof.albedo_color = [Color(0.28, 0.12, 0.1), Color(0.12, 0.18, 0.25), Color(0.34, 0.2, 0.12)][i % 3]; prm.material = varied_roof; roof.mesh = prm; roof.position = p + Vector3(0.0, house_h + 0.45, 0.0); add_child(roof)
		# Bina cephe detayları: kapı, iki pencere ve pencere pervazı.
		var door := MeshInstance3D.new(); var dm := BoxMesh.new(); dm.size = Vector3(0.65, 1.15, 0.08); var door_mat := StandardMaterial3D.new(); door_mat.albedo_color = Color(0.16, 0.08, 0.04); dm.material = door_mat; door.mesh = dm; door.position = p + Vector3(0.0, 0.58, 1.29); add_child(door)
		for wx in [-0.95, 0.95]:
			var window := MeshInstance3D.new(); var wm := BoxMesh.new(); wm.size = Vector3(0.62, 0.55, 0.07); var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.28, 0.62, 0.78); glass.metallic = 0.15; wm.material = glass; window.mesh = wm; window.position = p + Vector3(wx, 1.25, 1.3); add_child(window)
			var sill := MeshInstance3D.new(); var sm2 := BoxMesh.new(); sm2.size = Vector3(0.78, 0.08, 0.16); sm2.material = door_mat; sill.mesh = sm2; sill.position = p + Vector3(wx, 0.94, 1.34); add_child(sill)
	_build_city_park(Vector3(14.0, 0.0, 14.0), 7.0)
	_build_city_park(Vector3(-14.0, 0.0, -14.0), 6.0)
	var shop := StaticBody3D.new(); shop.name = "MerchantShop"; shop.set_script(load("res://scripts/city_shop.gd")); shop.position = Vector3(0.0, 0.0, 7.0)
	var shop_body := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(3.6, 2.2, 2.8); sm.material = house_mat; shop_body.mesh = sm; shop_body.position.y = 1.1; shop.add_child(shop_body)
	var shop_col := CollisionShape3D.new(); var ss := BoxShape3D.new(); ss.size = Vector3(3.6, 2.2, 2.8); shop_col.shape = ss; shop_col.position.y = 1.1; shop.add_child(shop_col)
	var sign := Label3D.new(); sign.text = LanguageManager.t("city.shop"); sign.position = Vector3(0.0, 2.5, -1.45); sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sign.font_size = 28; sign.modulate = Color(1.0, 0.85, 0.45); shop.add_child(sign); add_child(shop)
	var return_npc := StaticBody3D.new()
	return_npc.name = "CityReturnNpc"
	return_npc.set_script(load("res://scripts/city_return_npc.gd"))
	return_npc.position = Vector3(-4.0, 0.0, 1.8)
	var npc_body := MeshInstance3D.new()
	var npc_mesh := CapsuleMesh.new(); npc_mesh.radius = 0.28; npc_mesh.height = 1.2
	var npc_mat := StandardMaterial3D.new(); npc_mat.albedo_color = Color(0.25, 0.42, 0.65); npc_mesh.material = npc_mat
	npc_body.mesh = npc_mesh; npc_body.position.y = 0.6; return_npc.add_child(npc_body)
	var npc_head := MeshInstance3D.new(); var head_mesh := SphereMesh.new(); head_mesh.radius = 0.22; head_mesh.height = 0.44; head_mesh.material = npc_mat
	npc_head.mesh = head_mesh; npc_head.position.y = 1.38; return_npc.add_child(npc_head)
	var npc_col := CollisionShape3D.new(); var npc_shape := CapsuleShape3D.new(); npc_shape.radius = 0.32; npc_shape.height = 1.7
	npc_col.shape = npc_shape; npc_col.position.y = 0.85; return_npc.add_child(npc_col)
	var npc_label := Label3D.new(); npc_label.text = LanguageManager.t("city.return_npc_title"); npc_label.position = Vector3(0.0, 1.9, 0.0); npc_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; npc_label.font_size = 18; return_npc.add_child(npc_label)
	add_child(return_npc)
	var rng := RandomNumberGenerator.new(); rng.seed = 12345
	for i in 10:
		var person := Node3D.new(); var p := Vector3(rng.randf_range(-30.0, 30.0), 0.0, rng.randf_range(-30.0, 30.0)); person.position = p
		var mat := StandardMaterial3D.new(); mat.albedo_color = [Color(0.2,0.35,0.65), Color(0.65,0.25,0.25), Color(0.3,0.55,0.3)][i % 3]
		var shoe_mat := StandardMaterial3D.new(); shoe_mat.albedo_color = Color(0.16, 0.08, 0.04)
		var pm := CapsuleMesh.new(); pm.radius = 0.22; pm.height = 1.15; pm.material = mat; var pmi := MeshInstance3D.new(); pmi.mesh = pm; pmi.position.y = 0.68; person.add_child(pmi)
		var hm := SphereMesh.new(); hm.radius = 0.19; hm.height = 0.38; var hmi := MeshInstance3D.new(); hmi.mesh = hm; hmi.position.y = 1.48; person.add_child(hmi)
		# Şehir sakinlerinin göz, kol ve ayak detayları.
		var skin := StandardMaterial3D.new(); skin.albedo_color = Color(0.78, 0.56, 0.42)
		for eye_x in [-0.055, 0.055]:
			var eye := MeshInstance3D.new(); var em := SphereMesh.new(); em.radius = 0.028; em.height = 0.056; var eye_mat := StandardMaterial3D.new(); eye_mat.albedo_color = Color(0.015, 0.01, 0.008); em.material = eye_mat; eye.mesh = em; eye.position = Vector3(eye_x, 1.53, -0.17); person.add_child(eye)
		for arm_x in [-0.25, 0.25]:
			var arm := MeshInstance3D.new(); var arm_mesh := CapsuleMesh.new(); arm_mesh.radius = 0.075; arm_mesh.height = 0.9; arm_mesh.material = skin; arm.mesh = arm_mesh; arm.position = Vector3(arm_x, 0.7, 0.0); arm.rotation.z = -0.12 if arm_x < 0.0 else 0.12; person.add_child(arm)
		for foot_x in [-0.1, 0.1]:
			var foot := MeshInstance3D.new(); var foot_mesh := BoxMesh.new(); foot_mesh.size = Vector3(0.2, 0.65, 0.2); foot_mesh.material = shoe_mat; foot.mesh = foot_mesh; foot.position = Vector3(foot_x, 0.22, 0.0); person.add_child(foot)
		add_child(person)
	for i in 4:
		var animal := Node3D.new(); animal.name = "CityCat%d" % i if i < 2 else "CityDog%d" % i; animal.position = Vector3(rng.randf_range(-7.0, 7.0), 0.15, rng.randf_range(-7.0, 7.0))
		var am := StandardMaterial3D.new(); am.albedo_color = Color(0.5, 0.3, 0.18) if i < 2 else Color(0.25, 0.18, 0.12); var mesh := SphereMesh.new(); mesh.radius = 0.22 if i < 2 else 0.3; mesh.height = 0.28 if i < 2 else 0.4; mesh.material = am; var mi := MeshInstance3D.new(); mi.mesh = mesh; animal.add_child(mi); add_child(animal)
	var label := Label3D.new(); label.text = LanguageManager.t("city.name"); label.position = Vector3(0.0, 3.5, 0.0); label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.font_size = 32; label.modulate = Color(1.0, 0.85, 0.45); add_child(label)

func _build_city_park(center: Vector3, radius: float) -> void:
	var grass := MeshInstance3D.new(); var gm := CylinderMesh.new(); gm.top_radius = radius; gm.bottom_radius = radius; gm.height = 0.08
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color(0.18, 0.42, 0.2); gm.material = gmat; grass.mesh = gm; grass.position = center + Vector3(0.0, 0.04, 0.0); add_child(grass)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var tree := MeshInstance3D.new(); var trunk := CylinderMesh.new(); trunk.top_radius = 0.12; trunk.bottom_radius = 0.16; trunk.height = 1.1
		var trunk_mat := StandardMaterial3D.new(); trunk_mat.albedo_color = Color(0.28, 0.15, 0.07); trunk.material = trunk_mat; tree.mesh = trunk; tree.position = center + Vector3(cos(a) * radius * 0.72, 0.55, sin(a) * radius * 0.72); add_child(tree)
		var crown := MeshInstance3D.new(); var crown_mesh := SphereMesh.new(); crown_mesh.radius = 0.65; crown_mesh.height = 1.3; var leaf_mat := StandardMaterial3D.new(); leaf_mat.albedo_color = Color(0.15, 0.38, 0.16); crown_mesh.material = leaf_mat; crown.mesh = crown_mesh; crown.position = tree.position + Vector3(0.0, 0.7, 0.0); add_child(crown)
	var bench_mat := StandardMaterial3D.new(); bench_mat.albedo_color = Color(0.36, 0.2, 0.09)
	for zoff in [-1.2, 1.2]:
		var bench := MeshInstance3D.new(); var bench_mesh := BoxMesh.new(); bench_mesh.size = Vector3(2.0, 0.18, 0.45); bench_mesh.material = bench_mat; bench.mesh = bench_mesh; bench.position = center + Vector3(0.0, 0.45, zoff); add_child(bench)
