@tool
class_name ArenaManager
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const StoryManager := preload("res://scripts/story_manager.gd")

var gen

const BOSS_UI_HIDE := [
	"HealthIcon", "HealthBar", "ArmorBar", "BagIcon", "BagBar", "StaminaBar",
	"QuestLabel", "ScoreLabel", "CompassDial", "CompassLabel", "FireLabel", "WatchPanel",
	"BagLabel", "BatteryBar", "WaterBar", "MissionLabel", "GrabLabel",
	"Hotbar", "PortalArrow", "DroneArrow",
]
const DRONE_UI_SHOW := ["BatteryBar", "WaterBar", "MissionLabel"]
const DRONE_UI_HIDE := [
	"HealthIcon", "HealthBar", "ArmorBar", "BagIcon", "BagBar", "StaminaBar",
	"Hotbar", "QuestLabel", "ScoreLabel", "WatchPanel", "CompassDial", "CompassLabel",
]
const HUD_OWNER_CONTROLLED := ["GrabLabel", "PortalArrow", "DroneArrow", "BagLabel"]
var _boss_ui_state := Vector2i(-1, -1) # x: boss bölgesi, y: dron modu

func _init(g) -> void:
	gen = g

func cam_in_boss_zone(cam: Camera3D) -> bool:
	for ap in [gen.ARENA_POS, gen.EAGLE_ARENA_POS]:
		var flat := Vector2(cam.global_position.x - ap.x, cam.global_position.z - ap.z)
		if flat.length() < 55.0:
			return true
	return false

func update_boss_zone_ui(in_arena: bool) -> void:
	var p := gen.get_node_or_null("Player") as Node
	var in_drone: bool = p != null and "in_drone" in p and p.in_drone
	var state := Vector2i(1 if in_arena else 0, 1 if in_drone else 0)
	if state == _boss_ui_state:
		return
	_boss_ui_state = state
	var hud := gen.get_node_or_null("HUD") as Node
	if hud == null:
		return
	var vis := {}
	if in_arena:
		for nm in BOSS_UI_HIDE:
			vis[nm] = false
	else:
		for nm in DRONE_UI_SHOW:
			vis[nm] = in_drone
		for nm in DRONE_UI_HIDE:
			vis[nm] = not in_drone
		for nm in BOSS_UI_HIDE:
			if not vis.has(nm) and not (nm in HUD_OWNER_CONTROLLED):
				vis[nm] = true
	for nm in vis.keys():
		var n := hud.get_node_or_null(str(nm))
		if n is CanvasItem:
			(n as CanvasItem).visible = bool(vis[nm])

func refresh_hud_visibility() -> void:
	_boss_ui_state = Vector2i(-1, -1)
	var cam := gen.get_viewport().get_camera_3d() as Camera3D
	update_boss_zone_ui(cam != null and cam_in_boss_zone(cam))

func _save_arena_checkpoint(spawn_pos: Vector3) -> void:
	var menu = gen.get_node_or_null("Menu")
	if menu and menu.has_method("save_checkpoint"):
		menu.save_checkpoint(spawn_pos)

func _get_fade_rect() -> ColorRect:
	if gen._fade_rect != null and is_instance_valid(gen._fade_rect):
		return gen._fade_rect
	var hud = gen.get_node_or_null("HUD")
	if hud == null:
		return null
	gen._fade_rect = ColorRect.new()
	gen._fade_rect.name = "FadeRect"
	gen._fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	gen._fade_rect.modulate.a = 0.0
	gen._fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gen._fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(gen._fade_rect)
	return gen._fade_rect

func _teleport_player(to: Vector3) -> void:
	var p = gen.get_node_or_null("Player")
	if p == null:
		return
	var fade = _get_fade_rect()
	if fade == null or gen._fade_busy:
		p.global_position = to
		if "velocity" in p:
			p.velocity = Vector3.ZERO
		return
	gen._fade_busy = true
	var tw = gen.create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.global_position = to
			if "velocity" in p:
				p.velocity = Vector3.ZERO
	)
	tw.tween_interval(0.1)
	tw.tween_property(fade, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void:
		gen._fade_busy = false
	)

func _build_boss_arena() -> void:
	var arena = Node3D.new()
	arena.name = "BossArena"
	arena.position = gen.ARENA_POS
	gen.add_child(arena)

	var rock_mat = ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock_improved.gdshader")
	var dark_mat = StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.05, 0.05, 0.07)
	dark_mat.roughness = 1.0

	# Zemin
	var ground = StaticBody3D.new()
	ground.name = "ArenaGround"
	var gm = BoxMesh.new()
	gm.size = Vector3(70.0, 1.0, 70.0)
	gm.material = rock_mat
	var gmi = MeshInstance3D.new()
	gmi.mesh = gm
	gmi.position.y = -0.5
	ground.add_child(gmi)
	var gcol = CollisionShape3D.new()
	var gcs = BoxShape3D.new()
	gcs.size = Vector3(70.0, 1.0, 70.0)
	gcol.shape = gcs
	gcol.position.y = -0.5
	ground.add_child(gcol)
	arena.add_child(ground)

	# Cevre duvarlari (gorunmez sinir)
	var walls = StaticBody3D.new()
	walls.name = "ArenaWalls"
	for i in 4:
		var wcol = CollisionShape3D.new()
		var wcs = BoxShape3D.new()
		wcs.size = Vector3(70.0, 6.0, 1.0) if i < 2 else Vector3(1.0, 6.0, 70.0)
		wcol.shape = wcs
		wcol.position = Vector3(0, 3.0, -34.5) if i == 0 else \
			Vector3(0, 3.0, 34.5) if i == 1 else \
			Vector3(-34.5, 3.0, 0) if i == 2 else Vector3(34.5, 3.0, 0)
		walls.add_child(wcol)
	arena.add_child(walls)

	# Kayaliklar (dekor)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1337
	for i in 10:
		var rock = MeshInstance3D.new()
		var rm = SphereMesh.new()
		rm.radius = rng.randf_range(0.8, 2.2)
		rm.height = rm.radius * 1.6
		rm.material = rock_mat
		rock.mesh = rm
		var a = rng.randf_range(0.0, TAU)
		var r = rng.randf_range(12.0, 30.0)
		rock.position = Vector3(cos(a) * r, rm.radius * 0.3, sin(a) * r)
		rock.scale.y = rng.randf_range(0.6, 1.4)
		arena.add_child(rock)

	# Aydinlatma: soguk tepe isigi + kirmizi alarm
	var key = OmniLight3D.new()
	key.light_color = Color(0.6, 0.7, 0.9)
	key.light_energy = 1.6
	key.omni_range = 55.0
	key.position = Vector3(0, 18.0, 0)
	arena.add_child(key)
	gen.register_gated_light(key, 80.0)
	var alarm = OmniLight3D.new()
	alarm.light_color = Color(1.0, 0.2, 0.15)
	alarm.light_energy = 1.2
	alarm.omni_range = 20.0
	alarm.position = Vector3(0, 6.0, -10.0)
	arena.add_child(alarm)
	gen.register_gated_light(alarm, 60.0)

	# Boss ayi
	var bear = CharacterBody3D.new()
	bear.name = "BossBear"
	bear.set_script(load("res://scripts/boss_bear.gd"))
	bear.position = gen.ARENA_POS + Vector3(0.0, 0.0, -8.0)
	gen.add_child(bear)
	gen.boss_bear = bear

	# Arenaya serpilmis sönmüş mangallar: ikinci fazda çevre etkileşimi.
	# Oyuncu ateşli okla (ya da elinde ateşli ok varken E ile) yakıp ayının
	# ateş zayıflığını kullanabilir (bkz. Combat PROFILES "bear").
	_build_arena_braziers(arena)

func _build_arena_braziers(arena: Node3D) -> void:
	var brazier_script := load("res://scripts/brazier.gd")
	var spots := [Vector3(-9.5, 0.0, 4.0), Vector3(9.5, 0.0, 4.0), Vector3(0.0, 0.0, 12.5)]
	for i in spots.size():
		var b := StaticBody3D.new()
		b.name = "ArenaBrazier_%d" % i
		b.set_script(brazier_script)
		arena.add_child(b)
		b.position = spots[i]

func _on_boss_defeated() -> void:
	if gen.boss_defeated:
		return
	gen.boss_defeated = true
	StoryManager.on_boss_defeated(gen)
	var p = gen.get_node_or_null("Player")
	if p and "has_crossbow" in p:
		p.has_crossbow = true
		# Arbalet ganimeti: baslangic bolt destesi
		if p.has_method("collect_bolt_reward"):
			p.collect_bolt_reward(6)
		if p.has_method("_update_bag_ui"):
			p._update_bag_ui()
	gen._show_notice(gen._tr("notice.boss_down"))
	gen._show_notice(gen._tr("notice.story_after_bear"))
	# Kartal zaten öldüyse final seçimi şimdi açılır.
	if gen.secret_ending_unlocked and gen.ending_choice == "":
		gen.call_deferred("show_ending_choices")
	_build_return_portal()
	_spawn_arena_rewards(7)

func _spawn_arena_rewards(count: int, center: Vector3 = gen.ARENA_POS) -> void:
	var defs = [
		{"kind": "money", "color": Color(1.0, 0.85, 0.25), "min": 20, "max": 90, "w": 4.0},
		{"kind": "arrow", "color": Color(0.75, 0.55, 0.3), "min": 5, "max": 15, "w": 3.0},
		{"kind": "bolt", "color": Color(0.45, 0.6, 1.0), "min": 1, "max": 3, "w": 0.7},
		{"kind": "meat", "color": Color(0.8, 0.25, 0.2), "min": 1, "max": 2, "w": 2.0},
		{"kind": "cooked", "color": Color(0.95, 0.55, 0.2), "min": 1, "max": 2, "w": 2.0},
		{"kind": "dried", "color": Color(0.55, 0.3, 0.15), "min": 1, "max": 2, "w": 1.5},
		{"kind": "fruit", "color": Color(0.4, 0.8, 0.3), "min": 2, "max": 4, "w": 2.0},
		{"kind": "heal", "color": Color(0.3, 0.9, 0.9), "min": 30, "max": 60, "w": 2.0},
		{"kind": "upgrade", "color": Color(0.7, 0.4, 1.0), "min": 1, "max": 1, "w": 0.8},
	]
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var total_w = 0.0
	for d in defs:
		total_w += float(d.w)
	for i in count:
		var roll = rng.randf() * total_w
		var def: Dictionary = defs[0]
		for d in defs:
			roll -= float(d.w)
			if roll <= 0.0:
				def = d
				break
		var amount = rng.randi_range(int(def.min), int(def.max))
		var a = rng.randf_range(0.0, TAU)
		var r = rng.randf_range(5.0, 24.0)
		_spawn_reward_pickup(str(def.kind), amount, center + Vector3(cos(a) * r, 0.7, sin(a) * r), def.color)

func _update_reward_lights(player: Node) -> void:
	if gen._reward_lights.is_empty():
		return
	var pp: Vector3 = player.global_position if player else Vector3.INF
	var range_sq = gen.REWARD_LIGHT_RANGE * gen.REWARD_LIGHT_RANGE
	for i in range(gen._reward_lights.size() - 1, -1, -1):
		var l = gen._reward_lights[i]
		if not is_instance_valid(l):
			gen._reward_lights.remove_at(i)
			continue
		l.visible = pp != Vector3.INF and l.global_position.distance_squared_to(pp) < range_sq
	# Diğer kayıtlı ışıklar (arena spotları, geçit ışıkları, boss glow'ları)
	for i in range(gen._gated_lights.size() - 1, -1, -1):
		var e: Dictionary = gen._gated_lights[i]
		var gl: OmniLight3D = e.get("light")
		if not is_instance_valid(gl):
			gen._gated_lights.remove_at(i)
			continue
		gl.visible = pp != Vector3.INF and gl.global_position.distance_squared_to(pp) < float(e.get("range_sq", 900.0))

func _spawn_reward_pickup(kind: String, amount: int, pos: Vector3, color: Color) -> void:
	var body = StaticBody3D.new()
	body.name = "ArenaReward"
	body.add_to_group("arena_reward")
	body.set_meta("reward_kind", kind)
	body.set_meta("reward_amount", amount)
	var col = CollisionShape3D.new()
	var cs = SphereShape3D.new()
	cs.radius = 0.55
	col.shape = cs
	body.add_child(col)
	var mi = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.2
	sm.material = mat
	mi.mesh = sm
	body.add_child(mi)
	var light = OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.6
	light.omni_range = 3.0
	body.add_child(light)
	gen._reward_lights.append(light)
	body.position = pos
	gen.add_child(body)

func _npc_send_to_arena(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	if gen.cave_npc and gen.cave_npc.has_method("is_npc_alerted") and gen.cave_npc.is_npc_alerted():
		gen._show_notice(gen._tr("notice.npc_angry"))
		return
	var dlg = gen.get_node_or_null("NpcDialog")
	if dlg == null or not dlg.has_method("open") or gen.cave_npc == null:
		_npc_send_to_arena_fallback(player)
		return
	var options: Array = [
		{"text": gen._tr("sirin.opt.arena"), "action": func() -> Variant: return _sirin_arena_result(player)},
		{"text": gen._tr("sirin.opt.chat"), "action": func() -> String: return _sirin_chat_line()},
	]
	dlg.open(player, gen.cave_npc, gen._tr("sirin.title"), _sirin_greet_line(), options)

func _npc_send_to_arena_fallback(player: Node) -> void:
	if gen.boss_defeated:
		gen._show_notice(gen._tr("notice.npc_done"))
		return
	if not gen.boss_unlocked:
		gen._show_notice(gen._tr("notice.cave_closed"))
		return
	_save_arena_checkpoint(gen.cave_front_pos + Vector3(0.0, 0.3, 3.0))
	_teleport_player(gen.ARENA_POS + Vector3(0.0, 1.2, 8.0))
	gen._show_notice(gen._tr("notice.arena_enter"))
	if player.has_method("_apply_heal"):
		player._apply_heal(40.0)
	_build_return_portal()

func _sirin_greet_line() -> String:
	if gen.boss_defeated:
		return gen._tr("sirin.greet_done")
	if gen.eagle_defeated:
		return gen._tr("sirin.greet_final")
	if gen.boss_unlocked:
		return gen._tr("sirin.greet_ready")
	if gen.spider_quest_done_day == gen.day_count or gen.spider_quest_day == gen.day_count:
		return gen._tr("notice.npc_hello")
	return gen._tr("sirin.greet_first")

func _sirin_arena_result(player: Node) -> Variant:
	if gen.boss_defeated:
		return gen._tr("sirin.done")
	if not gen.boss_unlocked:
		if gen.spider_quest_done_day == gen.day_count or gen.spider_quest_day == gen.day_count:
			return gen._tr("sirin.need_spiders") % [mini(gen.spider_kills, 3), 3]
		# Ilk konusmada gorevi dogrudan ver (alan trigger'i de verir ama
		# oyuncu diyalogdan cikmadan gorevi almis olur).
		gen.current_quest = {"id": "npc_spider", "name_key": "quest.npc_spider", "event": "spider_kill", "target": 3, "reward": 80}
		gen.quest_progress = 0
		gen.spider_quest_day = gen.day_count
		gen._update_quest_label()
		return gen._tr("notice.npc_spider_quest")
	_save_arena_checkpoint(gen.cave_front_pos + Vector3(0.0, 0.3, 3.0))
	_teleport_player(gen.ARENA_POS + Vector3(0.0, 1.2, 8.0))
	gen._show_notice(gen._tr("notice.arena_enter"))
	if player.has_method("_apply_heal"):
		player._apply_heal(40.0)
	_build_return_portal()
	return {"line": gen._tr("notice.arena_enter"), "close": true}

func _sirin_chat_line() -> String:
	gen._sirin_chat_idx += 1
	var keys = ["sirin.chat1", "sirin.chat2", "sirin.chat3", "sirin.chat4", "sirin.chat5"]
	return gen._tr(keys[gen._sirin_chat_idx % keys.size()])

func _build_return_portal() -> void:
	if gen.return_portal_visual:
		return
	var portal = Node3D.new()
	portal.name = "ReturnPortal"
	portal.position = gen.ARENA_POS + Vector3(0.0, 1.4, 20.0)
	gen.add_child(portal)

	var glow_mat = StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.3, 0.8, 1.0, 0.5)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.3, 0.8, 1.0)
	glow_mat.emission_energy_multiplier = 2.5
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring = MeshInstance3D.new()
	var rm = TorusMesh.new()
	rm.inner_radius = 0.7
	rm.outer_radius = 1.0
	rm.rings = 24
	rm.ring_segments = 8
	rm.material = glow_mat
	ring.mesh = rm
	portal.add_child(ring)
	gen.return_portal_visual = ring
	gen.return_portal_pos = portal.global_position

	var area = Area3D.new()
	area.name = "ReturnPortalArea"
	area.position = portal.position
	gen.add_child(area)
	var acol = CollisionShape3D.new()
	var ash = SphereShape3D.new()
	ash.radius = 2.0
	acol.shape = ash
	area.add_child(acol)
	area.body_entered.connect(func(body: Node) -> void:
		var p = gen.get_node_or_null("Player")
		if p == null or body != p:
			return
		# Mağaraya dönmeden önce tarla ve diğer durumu kaydet ki
		# tarla ürünleri silinmesin.
		var menu = gen.get_node_or_null("Menu")
		if menu and menu.has_method("_save_all"):
			menu._save_all()
		_teleport_player(gen.cave_front_pos + Vector3(0.0, 0.0, 1.8))
		gen._show_notice(gen._tr("notice.back_home"))
	)

func _build_eagle_arena() -> void:
	var arena = Node3D.new()
	arena.name = "EagleArena"
	arena.position = gen.EAGLE_ARENA_POS
	gen.add_child(arena)

	var rock_mat = ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock_improved.gdshader")
	var grass_mat = StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.35, 0.55, 0.25)
	grass_mat.roughness = 0.95
	var snow_mat = StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.9, 0.92, 0.95)
	snow_mat.roughness = 0.9

	# Platosu: üst disk (çimen) + alt konik kaya
	var top = StaticBody3D.new()
	top.name = "EagleGround"
	var tm = CylinderMesh.new()
	tm.top_radius = 30.0
	tm.bottom_radius = 30.0
	tm.height = 1.5
	tm.material = grass_mat
	var tmi = MeshInstance3D.new()
	tmi.mesh = tm
	tmi.position.y = -0.75
	top.add_child(tmi)
	var tcol = CollisionShape3D.new()
	var tcs = CylinderShape3D.new()
	tcs.radius = 30.0
	tcs.height = 1.5
	tcol.shape = tcs
	tcol.position.y = -0.75
	top.add_child(tcol)
	arena.add_child(top)

	var under = MeshInstance3D.new()
	var um = CylinderMesh.new()
	um.top_radius = 30.0
	um.bottom_radius = 3.0
	um.height = 34.0
	um.material = rock_mat
	under.mesh = um
	under.position.y = -18.0
	arena.add_child(under)

	# Kar zirvesi (platonun üstünde küçük tümsek)
	var peak = MeshInstance3D.new()
	var pm = SphereMesh.new()
	pm.radius = 6.0
	pm.height = 4.0
	pm.material = snow_mat
	peak.mesh = pm
	peak.position = Vector3(0, 0.4, -12)
	peak.scale = Vector3(1, 0.55, 1)
	arena.add_child(peak)

	# Kenar kayalıkları
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 12:
		var rock = MeshInstance3D.new()
		var rm = SphereMesh.new()
		rm.radius = rng.randf_range(0.8, 1.8)
		rm.height = rm.radius * 1.5
		rm.material = rock_mat
		rock.mesh = rm
		var a = TAU * float(i) / 12.0 + rng.randf_range(-0.15, 0.15)
		var r = rng.randf_range(26.0, 29.5)
		rock.position = Vector3(cos(a) * r, 0.3, sin(a) * r)
		rock.scale.y = rng.randf_range(0.7, 1.3)
		arena.add_child(rock)

	# Görünmez kenar duvarı: oyuncu platodan düşmesin
	var rim = StaticBody3D.new()
	rim.name = "EagleRim"
	for i in 16:
		var seg = CollisionShape3D.new()
		var segs = BoxShape3D.new()
		segs.size = Vector3(13.0, 5.0, 1.0)
		seg.shape = segs
		var a = TAU * float(i) / 16.0
		seg.position = Vector3(cos(a) * 30.5, 2.5, sin(a) * 30.5)
		seg.rotation.y = -a + PI / 2.0
		rim.add_child(seg)
	arena.add_child(rim)

	# Aydınlatma: dağ havası + altın alarm
	var key = OmniLight3D.new()
	key.light_color = Color(0.75, 0.85, 1.0)
	key.light_energy = 1.8
	key.omni_range = 60.0
	key.position = Vector3(0, 20.0, 0)
	arena.add_child(key)
	gen.register_gated_light(key, 80.0)
	var alarm = OmniLight3D.new()
	alarm.light_color = Color(1.0, 0.6, 0.2)
	alarm.light_energy = 1.0
	alarm.omni_range = 18.0
	alarm.position = Vector3(0, 5.0, 8.0)
	arena.add_child(alarm)
	gen.register_gated_light(alarm, 60.0)

	# Kartal boss
	var eagle = CharacterBody3D.new()
	eagle.name = "EagleBoss"
	eagle.set_script(load("res://scripts/eagle_boss.gd"))
	eagle.position = gen.EAGLE_ARENA_POS + Vector3(0.0, 8.0, -6.0)
	eagle.set("ground_y", gen.EAGLE_ARENA_POS.y)
	eagle.set("arena_center", gen.EAGLE_ARENA_POS)
	gen.add_child(eagle)
	gen.eagle_boss = eagle

func _on_eagle_defeated() -> void:
	if gen.eagle_defeated:
		return
	gen.eagle_defeated = true
	StoryManager.on_eagle_defeated(gen)
	gen._show_notice(gen._tr("notice.eagle_down"))
	# Final: hikâye kapanışı + bonus puan
	gen.score += 200
	gen._update_score_label()
	gen._show_notice(gen._tr("notice.story_final"))
	gen.call_deferred("show_ending_choices")
	_build_eagle_return_portal()
	# Final boss odulu: nadir bolt destesi
	var p = gen.get_node_or_null("Player")
	if p and p.has_method("collect_bolt_reward"):
		p.collect_bolt_reward(4)
	_spawn_arena_rewards(7, gen.EAGLE_ARENA_POS)

func _build_eagle_return_portal() -> void:
	if gen.eagle_return_portal_visual:
		return
	var portal = Node3D.new()
	portal.name = "EagleReturnPortal"
	portal.position = gen.EAGLE_ARENA_POS + Vector3(0.0, 1.4, 20.0)
	gen.add_child(portal)

	var glow_mat = StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.6, 0.85, 0.5)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.6, 0.85)
	glow_mat.emission_energy_multiplier = 2.5
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring = MeshInstance3D.new()
	var rm = TorusMesh.new()
	rm.inner_radius = 0.7
	rm.outer_radius = 1.0
	rm.rings = 24
	rm.ring_segments = 8
	rm.material = glow_mat
	ring.mesh = rm
	portal.add_child(ring)
	gen.eagle_return_portal_visual = ring
	gen.eagle_return_portal_pos = portal.global_position

	var area = Area3D.new()
	area.name = "EagleReturnPortalArea"
	area.position = portal.position
	gen.add_child(area)
	var acol = CollisionShape3D.new()
	var ash = SphereShape3D.new()
	ash.radius = 2.0
	acol.shape = ash
	area.add_child(acol)
	area.body_entered.connect(func(body: Node) -> void:
		var p = gen.get_node_or_null("Player")
		if p == null or body != p:
			return
		# Mağaraya dönmeden önce tarla ve diğer durumu kaydet ki
		# tarla ürünleri silinmesin.
		var menu = gen.get_node_or_null("Menu")
		if menu and menu.has_method("_save_all"):
			menu._save_all()
		_teleport_player(gen.gul_front_pos + Vector3(0.0, 0.0, 1.8))
		gen._show_notice(gen._tr("notice.back_home"))
	)
