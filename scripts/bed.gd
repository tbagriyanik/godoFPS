extends StaticBody3D
## Evdeki yatak: E ile uyunur, sabaha atlanır ve can dolar.

var _sleeping := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Ev duvarlarına göre biraz alçakta kalmaması için yatağı dikeyde yükselt.
	call_deferred("_raise_to_wall_level")

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.28, 0.14)
	wood.roughness = 0.85
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.75, 0.72, 0.85)
	cloth.roughness = 1.0
	var pillow_mat := StandardMaterial3D.new()
	pillow_mat.albedo_color = Color(0.9, 0.88, 0.82)
	pillow_mat.roughness = 1.0

	# Oyuncu kapsülü 1.8 m, kamera yaklaşık 1.6 m yüksekliğinde;
	# yatak da FPS perspektifinde alçak görünmeyecek şekilde büyütüldü.
	_add_box(Vector3(1.2, 0.38, 2.2), Vector3(0.0, 0.19, 0.0), wood)
	_add_box(Vector3(1.12, 0.18, 2.08), Vector3(0.0, 0.47, 0.0), cloth)
	_add_box(Vector3(0.72, 0.12, 0.42), Vector3(0.0, 0.57, -0.78), pillow_mat)
	_add_box(Vector3(1.2, 0.78, 0.1), Vector3(0.0, 0.39, -1.08), wood)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.65, 2.2)
	col.shape = shape
	col.position.y = 0.32
	add_child(col)

func _raise_to_wall_level() -> void:
	position.y += 0.12

func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

func interact_hint() -> String:
	return LanguageManager.t("hint.bed")

func interact_with_player(player: Node) -> void:
	if _sleeping or player == null or player.get("in_drone") == true:
		return
	var world := get_parent()
	if world and world.has_method("can_sleep") and not world.can_sleep():
		if world.has_method("_show_notice"):
			world._show_notice(LanguageManager.t("notice.sleep_limit"))
		return
	_sleep(player)

func _sleep(player: Node) -> void:
	_sleeping = true
	var world := get_parent()
	var fade: ColorRect = null
	if world:
		fade = world.get_node_or_null("SleepFade/SleepFadeRect") as ColorRect
	if fade == null:
		_sleeping = false
		return
	fade.color.a = 0.0
	fade.visible = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.7)
	tw.tween_callback(func() -> void:
		get_tree().paused = true
		if world and world.has_method("sleep_night"):
			world.sleep_night()
		player.health = 100.0
		if "stamina" in player:
			var max_s := float(player.get("max_stamina")) if "max_stamina" in player else 100.0
			player.set("stamina", max_s)
		if player.has_method("refresh_hud"):
			player.refresh_hud()
	)
	tw.tween_property(fade, "color:a", 0.0, 0.7)
	tw.tween_callback(func() -> void:
		get_tree().paused = false
		fade.visible = false
		_sleeping = false
	)
