class_name PlayerSurvival
extends RefCounted

## Oyuncu hayatta kalma: can, zırh, açlık, susuzluk, zehir, mayın zehiri,
## oyun sonu, mayın modu, dron modu, iyileştirme.

var player: Player

const ARMOR_MAX_DURABILITY := 100.0
const MEAT_SPOIL_HOURS := 24.0
const FOOD_HUNGER := {"meat": 20.0, "cooked": 45.0, "dried": 30.0, "fruit": 15.0, "apple": 15.0, "potato": 20.0, "corn": 20.0, "milk": 8.0, "meal": 45.0}
const MD := preload("res://scripts/model_detail.gd")

func _init(p: Node3D) -> void:
	player = p

## Mayın zehirini uygular.
func apply_mine_poison(seconds: float = 60.0) -> void:
	if player.poison_timer <= 0.0:
		player.poison_timer = seconds
		player._show_toast(player._tr("player.poison_warning"))

## Mayın zehirini temizler. Mantar zehri etkilenmez.
func clear_mine_poison() -> void:
	if not player.mushroom_poisoned:
		player.poison_timer = 0.0
	if player._poison_label:
		player._poison_label.visible = false
	if player._poison_vignette:
		player._poison_vignette.visible = false
	player._poison_effect_time = 0.0

func apply_mushroom_poison(seconds: float = 60.0) -> void:
	player.mushroom_poisoned = true
	player.poison_timer = seconds
	player._show_toast(player._tr("player.mushroom_poison_warning"))

## Mantar zehri temizler. Mayın zehri etkilenmez.
func clear_mushroom_poison() -> void:
	var was_mushroom := player.mushroom_poisoned
	player.mushroom_poisoned = false
	if was_mushroom and player.poison_timer > 0.0:
		player.poison_timer = 0.0
	if player._poison_label:
		player._poison_label.visible = false
	if player._poison_vignette:
		player._poison_vignette.visible = false
	player._poison_effect_time = 0.0

## Mayın modunu açar/kapatır.
func set_mine_mode(enabled: bool) -> void:
	player.in_mine_mode = enabled
	if not enabled:
		clear_mine_poison()
	if player.camera == null:
		return
	if enabled:
		if player._mine_headlamp == null:
			player._mine_headlamp = SpotLight3D.new()
			player._mine_headlamp.name = "MineHeadlamp"
			player._mine_headlamp.light_color = Color(1.0, 0.95, 0.82)
			player._mine_headlamp.light_energy = 3.2
			player._mine_headlamp.spot_range = 24.0
			player._mine_headlamp.spot_angle = 42.0
			player._mine_headlamp.position = Vector3(0.0, 0.15, -0.1)
			player.camera.add_child(player._mine_headlamp)
		player._mine_headlamp.visible = true
		if player._mine_pickaxe == null:
			player._mine_pickaxe = Node3D.new()
			player._mine_pickaxe.name = "MinePickaxe"
			player._mine_pickaxe.position = Vector3(0.38, -0.32, -0.55)
			player._mine_pickaxe.rotation_degrees = Vector3(0.0, 15.0, 0.0)
			var h_mat := MD.wood_material(Color(0.38, 0.20, 0.09), 0.72)
			var m_mat := MD.metal_material(Color(0.58, 0.61, 0.66), 0.22)
			var worn_mat := MD.metal_material(Color(0.78, 0.80, 0.82), 0.18)
			var grip_mat := MD.leather_material(Color(0.24, 0.13, 0.07), 0.82)
			var handle := MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(0.045, 0.54, 0.045)
			hm.material = h_mat
			handle.mesh = hm
			player._mine_pickaxe.add_child(handle)

			for y in [-0.23, 0.22]:
				var band := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.052, 0.025, 0.052)
				bm.material = grip_mat
				band.mesh = bm
				band.position = Vector3(0.0, y, 0.0)
				band.rotation.y = deg_to_rad(45.0)
				player._mine_pickaxe.add_child(band)

			var ferrule := MeshInstance3D.new()
			var fm := CylinderMesh.new()
			fm.top_radius = 0.038
			fm.bottom_radius = 0.038
			fm.height = 0.075
			fm.radial_segments = 12
			fm.material = worn_mat
			ferrule.mesh = fm
			ferrule.position = Vector3(0.0, 0.285, 0.0)
			player._mine_pickaxe.add_child(ferrule)

			var pick_head := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.42, 0.055, 0.075)
			pm.material = m_mat
			pick_head.mesh = pm
			pick_head.position = Vector3(0.0, 0.34, 0.0)
			player._mine_pickaxe.add_child(pick_head)

			for side in [-1.0, 1.0]:
				var tip := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.006
				tm.bottom_radius = 0.032
				tm.height = 0.16
				tm.radial_segments = 10
				tm.material = worn_mat
				tip.mesh = tm
				tip.position = Vector3(0.205 * side, 0.34, 0.0)
				tip.rotation.z = deg_to_rad(90.0 * side)
				player._mine_pickaxe.add_child(tip)

			player.camera.add_child(player._mine_pickaxe)
		player._mine_pickaxe.visible = true
	else:
		if player._mine_headlamp:
			player._mine_headlamp.visible = false
		if player._mine_pickaxe:
			player._mine_pickaxe.visible = false
	player._sync_weapon_view()
	player._update_bag_ui()

## Dron modunu açar/kapatır.
func set_drone_mode(enabled: bool) -> void:
	player.in_drone = enabled
	player._is_zoomed = false
	if enabled:
		player._release_grab()
		player.is_underwater = false
		player._update_underwater_fx(0.0)
	else:
		var w := player.get_parent()
		if w and w.has_method("_is_in_lake") and w._is_in_lake(player.global_position.x, player.global_position.z):
			if player.global_position.y < -0.35:
				player.global_position.y = -0.15
				player.velocity.y = 0.0
	if player._bow:
		player._bow.visible = (not enabled) and player.weapon_mode == 2
	if player._crossbow:
		player._crossbow.visible = (not enabled) and player.weapon_mode == 3
	if player.interact_label:
		player.interact_label.visible = not enabled
	var world := player.get_parent()
	if world and world.has_method("refresh_hud_visibility"):
		world.refresh_hud_visibility()

## Hasar uygular. Zırh azaltmasını dikkate alır.
## source_pos: hasarın geldiği dünya konumu (HUD yön yayı için, opsiyonel).
func take_damage(amount: float, source_pos: Vector3 = Vector3.INF) -> void:
	if player.health <= 0.0:
		return
	var reduction: float = [0.0, 0.15, 0.30, 0.45][clampi(player.armor_level, 0, 3)]
	var final_damage := amount
	if player.armor_level > 0 and player.armor_durability > 0.0:
		final_damage = amount * (1.0 - reduction)
		player.armor_durability = maxf(player.armor_durability - amount * (0.55 + reduction), 0.0)
	else:
		final_damage = amount * 1.35 if player.armor_level > 0 else amount
	player.health = maxf(player.health - final_damage, 0.0)
	if final_damage > 0.0:
		player._damage_vignette_alpha = clampf(maxf(player._damage_vignette_alpha, 0.35 + final_damage * 0.025), 0.0, 0.85)
		player._damage_shake = clampf(maxf(player._damage_shake, minf(1.0, final_damage * 0.05)), 0.0, 1.0)
		if source_pos.is_finite():
			player._damage_source_pos = source_pos
			player._damage_dir_timer = 0.8
	if player.health_bar:
		player.health_bar.value = player.health
	player._update_armor_ui()
	if player.health <= 0.0:
		player._show_game_over()

## Can iyileştirir.
func _apply_heal(amount: float, flash_color: Color = Color(0.2, 0.9, 0.35)) -> void:
	player.health = minf(player.health + amount, 100.0)
	player.refresh_hud()
	var hud := player.get_node_or_null("../HUD")
	if hud:
		var flash := ColorRect.new()
		flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash.color = Color(flash_color.r, flash_color.g, flash_color.b, 0.3)
		hud.add_child(flash)
		var tw := player.create_tween()
		tw.tween_property(flash, "color:a", 0.0, 0.5)
		tw.tween_callback(flash.queue_free)

## Oyun sonu ekranını gösterir.
func _show_game_over() -> void:
	player.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hud := player.get_node_or_null("../HUD")
	if not hud:
		return
	var panel := PanelContainer.new()
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(320, 0)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = player._tr("gameover.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)

	var world := player.get_parent()
	var days: int = world.day_count if world and "day_count" in world else 1
	var stats := Label.new()
	stats.text = player._tr("gameover.stats") % [days, player.meat_count, player.wood_count, player.fruit_count, player.arrow_count]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(stats)

	var penalty := int(player.money * 0.10)
	var session := player.get_node_or_null("/root/GameSession")
	if session:
		session.pending_death_penalty = penalty
	if penalty > 0:
		var pen_lbl := Label.new()
		pen_lbl.text = player._tr("gameover.penalty") % penalty
		pen_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pen_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		vbox.add_child(pen_lbl)

	var menu := player.get_node_or_null("../Menu")
	var has_checkpoint: bool = menu != null and menu.has_method("checkpoint_exists") and menu.checkpoint_exists()

	var btn := Button.new()
	if has_checkpoint:
		btn.text = player._tr("gameover.checkpoint")
		btn.pressed.connect(func() -> void:
			menu.load_checkpoint()
		)
	else:
		btn.text = player._tr("gameover.btn")
		btn.pressed.connect(func() -> void:
			player.get_tree().paused = false
			player.get_tree().reload_current_scene()
		)
	vbox.add_child(btn)

	var last_btn := Button.new()
	last_btn.text = player._tr("gameover.lastsave")
	last_btn.custom_minimum_size = Vector2(140, 0)
	last_btn.add_theme_font_size_override("font_size", 16)
	last_btn.pressed.connect(func() -> void:
		player.get_tree().paused = false
		player.get_tree().reload_current_scene()
	)
	vbox.add_child(last_btn)
	hud.add_child(panel)
	btn.grab_focus()
