@tool
class_name NpcManager
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")

var gen

func _init(g) -> void:
	gen = g
func _spawn_girl() -> void:
	# Seren: Gül Ana'nın külübesi içinde, Gül Ana'nın yanında durur
	var pos = gen.gul_pos + Vector3(-0.7, 0.0, -0.7)
	pos.y = gen._get_height(pos.x, pos.z)
	var girl: CharacterBody3D = load("res://scripts/girl_npc.gd").new()
	girl.name = "GirlNPC"
	girl.position = pos
	gen.add_child(girl)
	gen.girl_npc = girl

func _spawn_girl_ui() -> void:
	var ui: CanvasLayer = load("res://scripts/girl_ui.gd").new()
	ui.name = "GirlUI"
	gen.add_child(ui)

func _spawn_npc_dialog() -> void:
	var ui: CanvasLayer = load("res://scripts/npc_dialog.gd").new()
	ui.name = "NpcDialog"
	gen.add_child(ui)

func _spawn_merchant() -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var pos = gen._random_pos(rng)
	var merchant: CharacterBody3D = load("res://scripts/merchant.gd").new()
	merchant.name = "Merchant"
	merchant.position = pos
	gen.add_child(merchant)

func _build_cave_npc() -> void:
	var base_x = -52.0
	var base_z = -48.0
	var base_y = gen._get_height(base_x, base_z)
	var pos = Vector3(base_x, base_y, base_z)

	# Magara girisi
	var rock_mat = ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock_improved.gdshader")
	var dark_mat = StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.03, 0.03, 0.04)
	dark_mat.roughness = 1.0

	var cave = Node3D.new()
	cave.name = "CaveEntrance"
	cave.position = pos
	gen.add_child(cave)

	var hole = MeshInstance3D.new()
	var hm = BoxMesh.new()
	hm.size = Vector3(2.2, 2.0, 0.4)
	hm.material = dark_mat
	hole.mesh = hm
	hole.position = Vector3(0.0, 1.0, -0.4)
	cave.add_child(hole)

	var top = MeshInstance3D.new()
	var tm = BoxMesh.new()
	tm.size = Vector3(3.0, 0.8, 1.8)
	tm.material = rock_mat
	top.mesh = tm
	top.position = Vector3(0.0, 2.2, 0.2)
	top.rotation.z = deg_to_rad(-4.0)
	cave.add_child(top)

	for sx in [-1.5, 1.5]:
		var side = MeshInstance3D.new()
		var sm = BoxMesh.new()
		sm.size = Vector3(1.0, 2.4, 1.8)
		sm.material = rock_mat
		side.mesh = sm
		side.position = Vector3(sx, 1.1, 0.2)
		side.rotation.z = deg_to_rad(8.0 * signf(sx))
		cave.add_child(side)
		# Yan kayalara çarpışma: hayvanlar/NPC'ler mağara cephesinden geçemez
		var rock_col = StaticBody3D.new()
		var rcs = CollisionShape3D.new()
		var rbox = BoxShape3D.new()
		rbox.size = Vector3(1.0, 2.4, 1.8)
		rcs.shape = rbox
		rcs.position = Vector3(sx, 1.1, 0.2)
		rock_col.add_child(rcs)
		cave.add_child(rock_col)

	var floor_stone = MeshInstance3D.new()
	var fm = BoxMesh.new()
	fm.size = Vector3(2.8, 0.2, 1.8)
	fm.material = rock_mat
	floor_stone.mesh = fm
	floor_stone.position = Vector3(0.0, 0.05, 0.2)
	cave.add_child(floor_stone)

	# NPC (oturan figür)
	var npc = StaticBody3D.new()
	npc.name = "CaveNPC"
	npc.set_script(load("res://scripts/cave_npc.gd"))
	gen.cave_npc_day_pos = pos + Vector3(2.3, 0.0, 1.2)
	gen.cave_npc_home_pos = pos + Vector3(0.0, 0.15, -0.55)
	npc.position = gen.cave_npc_day_pos
	npc.rotation.y = deg_to_rad(-35.0)
	gen.add_child(npc)
	gen.cave_npc = npc
	npc.add_to_group("arena_npc")
	var sirin_chest: StaticBody3D = load("res://scripts/chest.gd").new()
	sirin_chest.name = "SirinChest"
	# Sandığı mağara duvarından ve NPC'nin çarpışma alanından açıkta tut.
	sirin_chest.position = pos + Vector3(4.1, 0.0, 1.9)
	gen.add_child(sirin_chest)

	var body_mat = MD.fabric_material(Color(0.25, 0.35, 0.55), 0.9)
	var skin_mat = MD.skin_material(Color(0.85, 0.72, 0.58), 0.72)
	var pants_mat = MD.fabric_material(Color(0.25, 0.22, 0.2), 0.95)

	var leg_l = MeshInstance3D.new()
	var llm = BoxMesh.new(); llm.size = Vector3(0.18, 0.35, 0.45); llm.material = pants_mat
	leg_l.mesh = llm; leg_l.position = Vector3(-0.12, 0.25, 0.15); npc.add_child(leg_l)
	var leg_r = MeshInstance3D.new()
	var lrm = BoxMesh.new(); lrm.size = Vector3(0.18, 0.35, 0.45); lrm.material = pants_mat
	leg_r.mesh = lrm; leg_r.position = Vector3(0.12, 0.25, 0.15); npc.add_child(leg_r)
	var torso = MeshInstance3D.new()
	var tm2 = BoxMesh.new(); tm2.size = Vector3(0.42, 0.5, 0.22); tm2.material = body_mat
	torso.mesh = tm2; torso.position = Vector3(0.0, 0.62, 0.0); torso.rotation.x = deg_to_rad(-10.0); npc.add_child(torso)
	# Şirin Dayı'nın kolları ve ayakları; script bunları hafifçe animasyonlar.
	for sx in [-1.0, 1.0]:
		var arm = MeshInstance3D.new()
		var arm_mesh = CapsuleMesh.new(); arm_mesh.radius = 0.055; arm_mesh.height = 0.42; arm_mesh.material = body_mat
		arm.mesh = arm_mesh; arm.name = "ArmLeft" if sx < 0.0 else "ArmRight"
		arm.position = Vector3(0.28 * sx, 0.68, 0.0); npc.add_child(arm)
		var foot = MeshInstance3D.new()
		var foot_mesh = BoxMesh.new(); foot_mesh.size = Vector3(0.16, 0.12, 0.34); foot_mesh.material = pants_mat
		foot.mesh = foot_mesh; foot.name = "FootLeft" if sx < 0.0 else "FootRight"
		foot.position = Vector3(0.13 * sx, 0.08, 0.15); npc.add_child(foot)
	var head = MeshInstance3D.new()
	var hmesh = SphereMesh.new(); hmesh.radius = 0.16; hmesh.height = 0.32; hmesh.material = skin_mat
	head.mesh = hmesh; head.position = Vector3(0.0, 1.02, -0.02); npc.add_child(head)

	# Gözler (katmanlı)
	for sx in [-0.05, 0.05]:
		MD.add_eye(npc, "Eye%s" % ("L" if sx < 0.0 else "R"), Vector3(sx, 1.05, 0.13), 0.028)

	var name_label = Label3D.new()
	name_label.text = gen._tr("sirin.name")
	name_label.position = Vector3(0.0, 1.35, 0.0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.font_size = 28
	name_label.modulate = Color(1.0, 0.95, 0.8)
	npc.add_child(name_label)

	# Sakal
	var beard_mat = StandardMaterial3D.new()
	beard_mat.albedo_color = Color(0.18, 0.14, 0.12)
	beard_mat.roughness = 1.0
	var beard = MeshInstance3D.new()
	var bmesh = BoxMesh.new()
	bmesh.size = Vector3(0.14, 0.14, 0.08)
	bmesh.material = beard_mat
	beard.mesh = bmesh
	beard.position = Vector3(0.0, 0.93, 0.12)
	npc.add_child(beard)
	# Burun, kaş, kulak, saç ve kemer detayları
	var nose = MeshInstance3D.new()
	var nmesh = SphereMesh.new(); nmesh.radius = 0.028; nmesh.height = 0.056; nmesh.material = skin_mat
	nose.mesh = nmesh; nose.position = Vector3(0.0, 1.0, 0.16); npc.add_child(nose)
	var brow_mat = StandardMaterial3D.new()
	brow_mat.albedo_color = Color(0.2, 0.16, 0.12)
	for sx in [-0.055, 0.055]:
		var brow = MeshInstance3D.new()
		var brm = BoxMesh.new(); brm.size = Vector3(0.06, 0.012, 0.02); brm.material = brow_mat
		brow.mesh = brm; brow.position = Vector3(sx, 1.09, 0.145); npc.add_child(brow)
		var ear = MeshInstance3D.new()
		var eam = SphereMesh.new(); eam.radius = 0.03; eam.height = 0.06; eam.material = skin_mat
		ear.mesh = eam; ear.position = Vector3(0.17 * signf(sx), 1.02, -0.01); npc.add_child(ear)
	var hair = MeshInstance3D.new()
	var hairm = SphereMesh.new(); hairm.radius = 0.165; hairm.height = 0.2; hairm.material = beard_mat
	hair.mesh = hairm; hair.position = Vector3(0.0, 1.13, -0.02); hair.scale = Vector3(1.0, 0.55, 1.0); npc.add_child(hair)
	var belt = MeshInstance3D.new()
	var belt_m = BoxMesh.new(); belt_m.size = Vector3(0.44, 0.06, 0.24); belt_m.material = StandardMaterial3D.new()
	(belt_m.material as StandardMaterial3D).albedo_color = Color(0.2, 0.14, 0.1)
	belt.mesh = belt_m; belt.position = Vector3(0.0, 0.45, 0.0); npc.add_child(belt)
	for sx in [-1.0, 1.0]:
		var hand = MeshInstance3D.new()
		var hand_m = SphereMesh.new(); hand_m.radius = 0.045; hand_m.height = 0.09; hand_m.material = skin_mat
		hand.mesh = hand_m; hand.position = Vector3(0.33 * sx, 0.48, 0.1); npc.add_child(hand)

	var seat = MeshInstance3D.new()
	var sm2 = BoxMesh.new(); sm2.size = Vector3(0.5, 0.35, 0.45); sm2.material = rock_mat
	seat.mesh = sm2; seat.position = Vector3(0.0, 0.17, -0.05); npc.add_child(seat)

	var area = Area3D.new()
	area.name = "CaveNPCQuestArea"
	area.position = pos + Vector3(1.5, 0.0, 1.5)
	gen.add_child(area)
	gen.cave_npc_area = area
	var acol = CollisionShape3D.new()
	var ash = SphereShape3D.new()
	ash.radius = 3.2
	acol.shape = ash
	acol.position = Vector3(0, 1.0, 0)
	area.add_child(acol)
	area.body_entered.connect(func(body: Node) -> void:
		if body == null or not body.has_method("collect_meat"):
			return
		gen._give_npc_rabbit_quest()
	)

	# Magara gecidi: 3 tavsan avlandiktan sonra boss arenasina goturur
	gen.cave_front_pos = pos + Vector3(0.0, 0.0, 2.6)
	gen.cave_passage_area = Area3D.new()
	gen.cave_passage_area.name = "CavePassage"
	gen.cave_passage_area.position = pos + Vector3(0.0, 1.1, 1.2)
	gen.add_child(gen.cave_passage_area)
	var pcol = CollisionShape3D.new()
	var ps = SphereShape3D.new()
	ps.radius = 1.8
	pcol.shape = ps
	gen.cave_passage_area.add_child(pcol)
	gen.cave_passage_area.body_entered.connect(_on_cave_passage_entered)

	# Gecit acilinca gorunen mor isik
	gen.cave_gate_light = OmniLight3D.new()
	gen.cave_gate_light.name = "CaveGateLight"
	gen.cave_gate_light.light_color = Color(0.55, 0.35, 0.95)
	gen.cave_gate_light.light_energy = 0.0
	gen.cave_gate_light.omni_range = 7.0
	gen.cave_gate_light.position = pos + Vector3(0.0, 1.4, -0.2)
	gen.add_child(gen.cave_gate_light)
	gen.register_gated_light(gen.cave_gate_light, 30.0)

func _on_cave_passage_entered(body: Node) -> void:
	var p = gen.get_node_or_null("Player")
	if p == null or body != p:
		return
	if gen.boss_defeated:
		gen._show_notice(gen._tr("notice.cave_done"))
		return
	if not gen.boss_unlocked:
		gen._show_notice(gen._tr("notice.cave_closed"))
		return
	gen._save_arena_checkpoint(gen.cave_front_pos + Vector3(0.0, 0.3, 3.0))
	gen._teleport_player(gen.ARENA_POS + Vector3(0.0, 1.2, 8.0))
	gen._show_notice(gen._tr("notice.arena_enter"))
	# Giris aninda oyuncuyu iyilestir
	if p.has_method("_apply_heal"):
		p._apply_heal(40.0)
	# Donus portali bastan var: oyuncu istedigi an ana haritaya donebilir
	gen._build_return_portal()
	# Boss yenildiyse her girisde kucuk rastgele odul birak
	if gen.boss_defeated:
		gen._spawn_arena_rewards(3)

func _npc_ray_clear(origin: Vector3, dir: Vector3, exclude: RID) -> bool:
	var space = gen.get_world_3d().direct_space_state
	if space == null:
		return true
	var q = PhysicsRayQueryParameters3D.create(origin, origin + dir * 1.6, 1)
	q.exclude = [exclude]
	return space.intersect_ray(q).is_empty()

## Gövde hacmini temsil eden küre sorgusu: ince ışının aksine NPC'nin gerçek
## genişliğini de kapsar; duvar/ağaç kenarından tıraş geçişi engeller.
func _npc_sphere_hits(center: Vector3, radius: float, exclude: RID) -> bool:
	var space = gen.get_world_3d().direct_space_state
	if space == null:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	q.shape = sphere
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = 1
	q.exclude = [exclude]
	return not space.intersect_shape(q, 1).is_empty()

## İleri yönde gövdeyi kaplayacak kadar yer var mı? İki derinlikte test
## edilir (yakın köşe + orta mesafe) böylece dar açıklıklarda sıkışma azalır.
func _npc_body_blocked(origin: Vector3, dir: Vector3, exclude: RID, radius: float) -> bool:
	for d in [0.7, 1.5]:
		if _npc_sphere_hits(origin + dir * d, radius, exclude):
			return true
	return false

## Ayak seviyesi verilen bir noktanın NPC gövdesi için engelli olup olmadığını
## döndürür (hedef seçimi doğrulamasında kullanılır).
func _npc_point_blocked(pos: Vector3, radius: float, exclude: RID) -> bool:
	return _npc_sphere_hits(pos + Vector3(0.0, 0.9, 0.0), radius, exclude)

func _npc_steer_dir(from_pos: Vector3, dir: Vector3, exclude: RID, ray_h: float = 0.9, body_radius: float = 0.0) -> Vector3:
	if dir.length_squared() < 0.0001:
		return dir
	dir = Vector3(dir.x, 0.0, dir.z).normalized()
	var origin = from_pos + Vector3(0.0, ray_h, 0.0)
	var blocked := func(d: Vector3) -> bool:
		if body_radius > 0.0:
			return _npc_body_blocked(origin, d, exclude, body_radius)
		return not _npc_ray_clear(origin, d, exclude)
	if not blocked.call(dir):
		return dir
	for ang in [0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]:
		var d = dir.rotated(Vector3.UP, ang)
		if not blocked.call(d):
			return d
	return -dir

func _refresh_gul_portal() -> void:
	if gen.gul_portal == null:
		return
	gen.gul_portal.visible = gen.eagle_unlocked
	if gen.gul_portal_area:
		gen.gul_portal_area.monitoring = gen.eagle_unlocked

func _on_hut_passage_entered(body: Node) -> void:
	var p = gen.get_node_or_null("Player")
	if p == null or body != p:
		return
	if gen.eagle_defeated:
		gen._show_notice(gen._tr("notice.eagle_done"))
		return
	if not gen.eagle_unlocked:
		gen._show_notice(gen._tr("notice.gul_locked"))
		return
	if gen.gul_portal:
		gen._save_arena_checkpoint(gen.gul_portal.global_position + gen.gul_portal.global_transform.basis * Vector3(0.0, 0.3, -3.0))
	else:
		gen._save_arena_checkpoint(gen.gul_front_pos + Vector3(0.0, 0.3, -4.5))
	gen._teleport_player(gen.EAGLE_ARENA_POS + Vector3(0.0, 1.2, 10.0))
	gen._show_notice(gen._tr("notice.arena_enter"))
	if p.has_method("_apply_heal"):
		p._apply_heal(40.0)
	gen._build_eagle_return_portal()
	if gen.eagle_defeated:
		gen._spawn_arena_rewards(4, gen.EAGLE_ARENA_POS)

func _gul_chat_line() -> String:
	gen._gul_chat_idx += 1
	var keys = ["gul.chat1", "gul.chat2", "gul.chat3", "gul.chat4", "gul.chat5", "gul.chat6"]
	return gen._tr(keys[gen._gul_chat_idx % keys.size()])

func _gul_quest_result(player: Node) -> Variant:
	if gen.eagle_defeated:
		return {"line": gen._tr("notice.gul_greet"), "options": []}
	var apples = 0
	if player != null:
		apples = int(player.get("apple_count")) if player.get("apple_count") != null else 0
	if not gen.gul_quest_given:
		gen.gul_quest_given = true
		# Oyuncu zaten 3 elma toplamışsa görevi anında tamamla.
		if apples >= 3:
			player.set("apple_count", apples - 3)
			if player.has_method("_update_bag_ui"):
				player._update_bag_ui()
			gen.eagle_unlocked = true
			_refresh_gul_portal()
			if gen.gul_gate_light:
				gen.gul_gate_light.light_energy = 1.6
			if player.has_method("_apply_heal"):
				player._apply_heal(50.0)
			return {"line": gen._tr("notice.gul_done"), "options": []}
		return {"line": gen._tr("notice.gul_quest") + "\n(" + str(apples) + "/3 elma)"}
	if apples >= 3:
		player.set("apple_count", apples - 3)
		if player.has_method("_update_bag_ui"):
			player._update_bag_ui()
		gen.eagle_unlocked = true
		_refresh_gul_portal()
		if gen.gul_gate_light:
			gen.gul_gate_light.light_energy = 1.6
		if player.has_method("_apply_heal"):
			player._apply_heal(50.0)
		return {"line": gen._tr("notice.gul_done"), "options": []}
	return gen._tr("notice.gul_need") % apples

func _gul_interact(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var dlg = gen.get_node_or_null("NpcDialog")
	if dlg == null or gen.gul_npc == null or not dlg.has_method("open"):
		# Diyalog yoksa eski notice davranışına düş
		if gen.eagle_defeated:
			gen._show_notice(gen._tr("notice.gul_greet"))
		elif not gen.gul_quest_given:
			gen.gul_quest_given = true
			gen._show_notice(gen._tr("notice.gul_quest"))
		else:
			var apples = int(player.get("apple_count"))
			if apples >= 3:
				player.set("apple_count", apples - 3)
				if player.has_method("_update_bag_ui"):
					player._update_bag_ui()
				gen.eagle_unlocked = true
				_refresh_gul_portal()
				if gen.gul_gate_light:
					gen.gul_gate_light.light_energy = 1.6
				if player.has_method("_apply_heal"):
					player._apply_heal(50.0)
				gen._show_notice(gen._tr("notice.gul_done"))
			else:
				gen._show_notice(gen._tr("notice.gul_need") % apples)
		return
	if gen.gul_npc.has_method("is_npc_alerted") and gen.gul_npc.is_npc_alerted():
		dlg.open(player, gen.gul_npc, gen._tr("gul.title"), gen._tr("notice.npc_angry"), [])
		return
	var options: Array = [
		{"text": gen._tr("gul.opt.quest"), "action": func() -> Variant: return _gul_quest_result(player)},
		{"text": gen._tr("npc.ask_eagle"), "action": func() -> String: return gen._tr("gul.chat3")},
		{"text": gen._tr("npc.chat"), "action": func() -> String: return _gul_chat_line()},
	]
	dlg.open(player, gen.gul_npc, gen._tr("gul.title"), _gul_chat_line(), options)
