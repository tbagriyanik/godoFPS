class_name PlayerSurvival
extends RefCounted

## Oyuncu hayatta kalma: can, zırh, açlık, susuzluk, zehir, mayın zehiri,
## oyun sonu, mayın modu, dron modu, iyileştirme.

var player: Player

const ARMOR_MAX_DURABILITY := 100.0
const MEAT_SPOIL_HOURS := 24.0
const FOOD_HUNGER := {"meat": 20.0, "cooked": 45.0, "dried": 30.0, "fruit": 15.0, "apple": 15.0, "potato": 20.0, "corn": 20.0, "milk": 8.0, "meal": 45.0}
const MD := preload("res://scripts/model_detail.gd")

## Zırh takımları: türe göre savunma profili, dayanıklılık katsayısı ve
## hareket hızı etkisi. armor_level (0-3) ise kalite kademesini belirler;
## ikisi birlikte çalışır: kademe toplam azaltma, takım ise tür dağılımı.
##   mult: hasar türü -> çarpan (1.0 nötr, <1 savunma, >1 zayıflık)
const ARMOR_SETS := {
	0: {"name_key": "armor.set.none", "mult": {}, "durability": 1.0, "speed": 1.0, "color": Color(0.6, 0.6, 0.6)},
	1: {
		# Deri: hafif ve çevik; kesiciye iyi, ateşte tutuşur, zehri süzer.
		"name_key": "armor.set.leather",
		"mult": {
			Combat.DamageType.SLASH: 0.80, Combat.DamageType.PIERCE: 0.85,
			Combat.DamageType.BLUNT: 0.95, Combat.DamageType.FIRE: 1.25,
			Combat.DamageType.POISON: 0.80, Combat.DamageType.EXPLOSIVE: 1.0,
			Combat.DamageType.SHADOW: 0.90,
		},
		"durability": 0.75, "speed": 1.0, "color": Color(0.55, 0.35, 0.18),
	},
	2: {
		# Demir: ağır plaka; kesici/deliciyi ezer ama yavaşlatır ve zehri tutmaz.
		"name_key": "armor.set.iron",
		"mult": {
			Combat.DamageType.SLASH: 0.55, Combat.DamageType.PIERCE: 0.50,
			Combat.DamageType.BLUNT: 0.80, Combat.DamageType.FIRE: 0.90,
			Combat.DamageType.POISON: 1.15, Combat.DamageType.EXPLOSIVE: 0.95,
			Combat.DamageType.SHADOW: 0.85,
		},
		"durability": 1.3, "speed": 0.92, "color": Color(0.62, 0.66, 0.72),
	},
}
const ARMOR_FEEDBACK_COOLDOWN := 6.0
var _armor_feedback_at: float = -99.0

func _init(p: Node3D) -> void:
	player = p

## Mayın zehirini uygular.
func apply_mine_poison(seconds: float = 90.0) -> void:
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

## Aktif zehri (mantar veya mayın) temizler; bir şey temizlendiyse true döndürür.
## İksir gibi tedavi edici kullanımda çağrılır.
func cure_poison() -> bool:
	if player.mushroom_poisoned:
		clear_mushroom_poison()
		return true
	if player.poison_timer > 0.0:
		clear_mine_poison()
		return true
	return false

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
				tip.rotation.x = deg_to_rad(-90.0 * side)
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

## Hasar uygular. Zırh azaltmasını ve hasar türüne göre savunmayı dikkate alır.
## source_pos: hasarın geldiği dünya konumu (HUD yön yayı için, opsiyonel).
## kind: Combat.DamageType (Combat.gd). -1 = türsüz (eski çağrılar).
func take_damage(amount: float, source_pos: Vector3 = Vector3.INF, kind: int = -1) -> void:
	if player.health <= 0.0:
		return
	var reduction: float = [0.0, 0.15, 0.30, 0.45][clampi(player.armor_level, 0, 3)]
	var type_mult := 1.0
	if kind >= 0:
		type_mult = armor_type_mult(kind)
	var final_damage := amount * type_mult
	if player.armor_level > 0 and player.armor_durability > 0.0:
		final_damage *= (1.0 - reduction)
		var wear := amount * (0.55 + reduction) * float(ARMOR_SETS[player.armor_set]["durability"])
		player.armor_durability = maxf(player.armor_durability - wear, 0.0)
	else:
		final_damage *= 1.35 if player.armor_level > 0 else 1.0
	player.health = maxf(player.health - final_damage, 0.0)
	_armor_type_feedback(type_mult, kind)
	if final_damage > 0.0:
		player._damage_vignette_alpha = clampf(maxf(player._damage_vignette_alpha, 0.35 + final_damage * 0.025), 0.0, 0.85)
		player._damage_shake = clampf(maxf(player._damage_shake, minf(1.0, final_damage * 0.05)), 0.0, 1.0)
		if source_pos.is_finite():
			player._damage_source_pos = source_pos
			player._damage_dir_timer = 0.8
	if final_damage > 0.0 and player.hud:
		# Can barı kısa süre kızarıp titrer: hasar "hissedilir" olur.
		player.hud.health_flash()
	if player.health_bar:
		player.health_bar.value = player.health
	player._update_armor_ui()
	if player.health <= 0.0:
		player._show_game_over()

## Zırhın bu hasar türüne karşı çarpanı (1.0 = nötr).
func armor_type_mult(kind: int) -> float:
	if kind < 0:
		return 1.0
	return float(ARMOR_SETS[clampi(player.armor_set, 0, 2)]["mult"].get(kind, 1.0))

## Zırh türü belirgin fark yarattığında kısa bir bilgi gösterir (throttle'lı).
func _armor_type_feedback(type_mult: float, kind: int) -> void:
	if kind < 0 or player.armor_set <= 0:
		return
	if type_mult < 1.15 and type_mult > 0.7:
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - _armor_feedback_at < ARMOR_FEEDBACK_COOLDOWN:
		return
	_armor_feedback_at = now
	var set_name := player._tr(str(ARMOR_SETS[player.armor_set]["name_key"]))
	var dmg_name := Combat.type_name(kind)
	if type_mult > 1.15:
		player._show_toast(player._tr("armor.weak_to") % [set_name, dmg_name], Color(1.0, 0.6, 0.35))
	else:
		player._show_toast(player._tr("armor.resists") % [set_name, dmg_name], Color(0.6, 0.85, 1.0))

## Geçici durum etkisi: yanma/zehirlenme süreli hasar, soğuk yavaşlatır.
func apply_status(kind: int, duration: float = 5.0, dps: float = 0.0) -> void:
	if kind < 0 or duration <= 0.0:
		return
	if kind == Combat.DamageType.FIRE and player.armor_set == 1:
		duration *= 1.35 # deri tutuşur
	if player.status_kind == kind:
		player.status_timer = maxf(player.status_timer, duration)
	else:
		player.status_kind = kind
		player.status_timer = duration
		player.status_dps = 0.0
		if player.hud:
			player.hud.flash_screen(Combat.type_color(kind), 0.18, 0.35)
		player._show_toast(player._tr("status.on") % Combat.type_name(kind),
			Combat.type_color(kind))
	player.status_dps = maxf(player.status_dps, dps)
	player.status_speed_mult = 0.6 if kind == Combat.DamageType.SHADOW else 1.0
	if player.hud:
		player.hud.set_status_overlay(kind, true)

## Zırh takımını uygular (0=yok, 1=deri, 2=demir). Kademe (armor_level)
## ayrı kalır; takım tür bazlı savunmayı ve ağırlığı belirler.
func apply_armor_set(set_id: int, minimum_level: int = 0) -> void:
	player.armor_set = clampi(set_id, 0, 2)
	var info: Dictionary = ARMOR_SETS[player.armor_set]
	if player.armor_set > 0:
		player.armor_level = maxi(player.armor_level, clampi(minimum_level, 1, 3))
		if player.armor_durability <= 0.0:
			player.armor_durability = ARMOR_MAX_DURABILITY
	player.armor_speed_mult = float(info["speed"])
	player._update_armor_ui()
	if player.hud:
		player.hud.flash_screen(info["color"], 0.16, 0.4)

func armor_set_name() -> String:
	return player._tr(str(ARMOR_SETS[clampi(player.armor_set, 0, 2)]["name_key"]))

func clear_status() -> void:
	player.status_kind = -1
	player.status_timer = 0.0
	player.status_dps = 0.0
	player.status_speed_mult = 1.0
	player._status_tick = 0.0
	if player.hud:
		player.hud.set_status_overlay(-1, false)

## Durum etkilerini ilerletir (Player._process'ten her kare çağrılır).
func tick_status(delta: float) -> void:
	if player.status_kind < 0:
		return
	if player.status_timer <= 0.0:
		clear_status()
		return
	player.status_timer = maxf(player.status_timer - delta, 0.0)
	player._status_tick += delta
	if player._status_tick >= 0.5:
		player._status_tick = 0.0
		if player.status_dps > 0.0:
			# Durum hasarı da zırh savunmasından geçer (demir zırh zehri azaltır).
			take_damage(player.status_dps * 0.5, Vector3.INF, player.status_kind)
	if player.status_timer <= 0.0:
		clear_status()

## Can iyileştirir.
func _apply_heal(amount: float, flash_color: Color = Color(0.2, 0.9, 0.35)) -> void:
	player.health = minf(player.health + amount, 100.0)
	player.refresh_hud()
	# Yeşil parlama ortak HUD yardımcısından gelir (tek yerde yönetilir).
	if player.hud:
		player.hud.flash_screen(flash_color, 0.3, 0.5)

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
