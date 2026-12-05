extends StaticBody3D
## Gul Ana: kulubede oturan nine NPC. E ile elma gorevini yonetir.

var _alert_timer := 0.0
var _alert_label: Label3D = null

const NPC_ALERT_TIME := 20.0

func _ready() -> void:
	add_to_group("gul_npc")
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.5
	col.shape = cs
	col.position.y = 0.75
	add_child(col)
	_build_visual()
	_setup_npc_alert()

func _process(delta: float) -> void:
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

func _build_visual() -> void:
	var dress_mat := StandardMaterial3D.new()
	dress_mat.albedo_color = Color(0.45, 0.3, 0.55)
	dress_mat.roughness = 0.9
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.85, 0.72, 0.58)
	skin_mat.roughness = 0.8
	var scarf_mat := StandardMaterial3D.new()
	scarf_mat.albedo_color = Color(0.92, 0.9, 0.85)
	scarf_mat.roughness = 0.95
	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.15, 0.12, 0.1)

	# Uzun elbise
	var dress := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.22
	dm.bottom_radius = 0.38
	dm.height = 1.1
	dm.material = dress_mat
	dress.mesh = dm
	dress.position.y = 0.55
	add_child(dress)

	# Kollar
	for sx in [-0.28, 0.28]:
		var arm := MeshInstance3D.new()
		var am := CapsuleMesh.new()
		am.radius = 0.06
		am.height = 0.5
		am.material = dress_mat
		arm.mesh = am
		arm.position = Vector3(sx, 0.85, 0.05)
		arm.rotation.z = deg_to_rad(12.0 * signf(-sx))
		add_child(arm)

	# Bas + yuz
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.18
	hm.height = 0.36
	hm.material = skin_mat
	head.mesh = hm
	head.position.y = 1.32
	add_child(head)

	# Bas ortusu (yasli nine)
	var bun := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.08
	bm.height = 0.16
	bm.material = scarf_mat
	bun.mesh = bm
	bun.position = Vector3(0, 1.5, -0.05)
	add_child(bun)

	# Bas ortusu ortusu
	var scarf := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.21
	sm.height = 0.3
	sm.material = scarf_mat
	scarf.mesh = sm
	scarf.position = Vector3(0, 1.42, -0.02)
	scarf.scale = Vector3(1.05, 0.9, 1.05)
	add_child(scarf)

	# Materyal (gozler)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.1, 0.08, 0.08)
	for sx in [-0.06, 0.06]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.02
		em.height = 0.04
		em.material = eye_mat
		eye.mesh = em
		eye.position = Vector3(sx, 1.34, 0.16)
		add_child(eye)

	# Burun
	var nose := MeshInstance3D.new()
	var nm := SphereMesh.new()
	nm.radius = 0.03
	nm.height = 0.06
	nm.material = skin_mat
	nose.mesh = nm
	nose.position = Vector3(0, 1.3, 0.18)
	add_child(nose)

	# Bastan asagi ortu (omuz)
	var shawl := MeshInstance3D.new()
	var shwm := BoxMesh.new()
	shwm.size = Vector3(0.5, 0.08, 0.35)
	shwm.material = scarf_mat
	shawl.mesh = shwm
	shawl.position = Vector3(0, 1.16, 0.02)
	add_child(shawl)

	# Bastan asagi ortu (omuz)
	for sx in [-0.09, 0.09]:
		var shoe := MeshInstance3D.new()
		var shm := BoxMesh.new()
		shm.size = Vector3(0.12, 0.08, 0.22)
		shm.material = shoe_mat
		shoe.mesh = shm
		shoe.position = Vector3(sx, 0.04, 0.05)
		add_child(shoe)

	# Bastan asagi ortu (omuz)
	var label := Label3D.new()
	label.text = "Gül Ana"
	label.position = Vector3(0, 1.75, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 30
	label.modulate = Color(1.0, 0.9, 0.85)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(label)

func _setup_npc_alert() -> void:
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 64
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 14
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 2.15, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func is_npc_alerted() -> bool:
	return _alert_timer > 0.0

func _trigger_npc_alert() -> void:
	_alert_timer = NPC_ALERT_TIME
	if _alert_label:
		_alert_label.visible = true

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> void:
	_trigger_npc_alert()

func hit_by_stone(_vel: Vector3) -> void:
	_trigger_npc_alert()

func _npc_alert_notice() -> void:
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(LanguageManager.t("notice.npc_angry"))

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return LanguageManager.t("hint.gul")

func interact_with_player(player: Node) -> void:
	if is_npc_alerted():
		_npc_alert_notice()
		return
	var w := get_parent()
	if w and w.has_method("_gul_interact"):
		w._gul_interact(player)
