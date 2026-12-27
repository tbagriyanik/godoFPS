extends RefCounted
class_name PlayerVisuals
## Oyuncunun prosedürel 3B görselleri: silah viewmodel'leri (yay, arbalet, kılıç)
## ve etkileşim hedefi vurgulama çerçevesi. Player._ready bu modülü oluşturup
## kurulumları çağırır; mesh geometrisi host dosyayı şişirmesin diye burada.

const MD := preload("res://scripts/model_detail.gd")

var _player: Node3D
var _camera: Camera3D

func _init(player: Node3D, camera: Camera3D) -> void:
	_player = player
	_camera = camera

# --- Silah viewmodel'leri ---

## Yay modeli: kamera altında tutulur; kiriş PlayerMovement tarafından oynatılır.
func build_bow(weapon_mode: int) -> Node3D:
	var bow := Node3D.new()
	bow.name = "Bow"
	bow.position = Vector3(0.34, -0.30, -0.58)
	bow.rotation_degrees = Vector3(-8.0, -18.0, 6.0)
	bow.visible = (weapon_mode == 2)
	_camera.add_child(bow)

	var bow_mat := MD.wood_material(Color(0.36, 0.16, 0.055), 0.58)
	var bow_dark_mat := MD.wood_material(Color(0.18, 0.075, 0.025), 0.68)
	var wrap_mat := MD.leather_material(Color(0.12, 0.075, 0.045), 0.82)
	var string_mat := MD.fabric_material(Color(0.96, 0.92, 0.78), 0.78)

	var limb_points := [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.14, 0.045), bow_mat],
		[Vector3(0.0, 0.14, 0.045), Vector3(0.026, 0.25, 0.11), bow_dark_mat],
		[Vector3(0.026, 0.25, 0.11), Vector3(0.012, 0.38, 0.15), bow_mat],
		[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.14, 0.045), bow_mat],
		[Vector3(0.0, -0.14, 0.045), Vector3(-0.026, -0.25, 0.11), bow_dark_mat],
		[Vector3(-0.026, -0.25, 0.11), Vector3(-0.012, -0.38, 0.15), bow_mat],
	]
	for i in limb_points.size():
		var pair: Array = limb_points[i]
		var a := pair[0] as Vector3
		var b := pair[1] as Vector3
		var segment := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.012 if i == 2 or i == 5 else 0.018
		sm.bottom_radius = 0.018 if i < 3 else 0.018
		sm.height = a.distance_to(b)
		sm.radial_segments = 10
		sm.material = pair[2] as Material
		segment.mesh = sm
		segment.position = (a + b) * 0.5
		segment.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
		bow.add_child(segment)

	var grip := MeshInstance3D.new()
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.025
	grip_mesh.bottom_radius = 0.025
	grip_mesh.height = 0.16
	grip_mesh.radial_segments = 12
	grip_mesh.material = wrap_mat
	grip.mesh = grip_mesh
	grip.position = Vector3(0.0, 0.0, 0.0)
	bow.add_child(grip)
	for y in [-0.055, -0.018, 0.018, 0.055]:
		var wrap := MeshInstance3D.new()
		var wm := TorusMesh.new()
		wm.inner_radius = 0.020
		wm.outer_radius = 0.029
		wm.rings = 10
		wm.ring_segments = 6
		wm.material = wrap_mat
		wrap.mesh = wm
		wrap.rotation.x = PI / 2.0
		wrap.position = Vector3(0.0, y, 0.0)
		bow.add_child(wrap)

	var bow_string := MeshInstance3D.new()
	var string_mesh := CylinderMesh.new()
	string_mesh.top_radius = 0.003
	string_mesh.bottom_radius = 0.003
	string_mesh.height = 0.78
	string_mesh.material = string_mat
	bow_string.mesh = string_mesh
	bow_string.position = Vector3(0.0, 0.0, 0.12)
	bow.add_child(bow_string)

	_player.set("_bow", bow)
	_player.set("_bow_string", bow_string)
	return bow

## Arbalet modeli: nocked bolt ve dipçik detaylarıyla.
func build_crossbow() -> Node3D:
	var crossbow := Node3D.new()
	crossbow.name = "Crossbow"
	crossbow.position = Vector3(0.36, -0.32, -0.6)
	crossbow.rotation_degrees = Vector3(-5.0, -15.0, 4.0)
	crossbow.visible = false
	_camera.add_child(crossbow)

	var cb_stock_mat := MD.wood_material(Color(0.25, 0.105, 0.035), 0.62)
	var cb_dark_mat := MD.wood_material(Color(0.12, 0.055, 0.018), 0.72)
	var cb_metal_mat := MD.metal_material(Color(0.42, 0.44, 0.48), 0.24)
	var cb_worn_mat := MD.metal_material(Color(0.68, 0.70, 0.72), 0.16)

	var stock := MeshInstance3D.new()
	var stock_mesh := BoxMesh.new()
	stock_mesh.size = Vector3(0.07, 0.09, 0.62)
	stock_mesh.material = cb_stock_mat
	stock.mesh = stock_mesh
	stock.position = Vector3(0.0, -0.01, 0.04)
	crossbow.add_child(stock)

	var cheek := MeshInstance3D.new()
	var cheek_mesh := BoxMesh.new()
	cheek_mesh.size = Vector3(0.075, 0.045, 0.34)
	cheek_mesh.material = cb_dark_mat
	cheek.mesh = cheek_mesh
	cheek.position = Vector3(0.0, 0.055, 0.12)
	crossbow.add_child(cheek)

	var rail := MeshInstance3D.new()
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.045, 0.025, 0.62)
	rail_mesh.material = cb_dark_mat
	rail.mesh = rail_mesh
	rail.position = Vector3(0.0, 0.085, -0.19)
	crossbow.add_child(rail)

	var trigger_guard := MeshInstance3D.new()
	var guard_mesh := TorusMesh.new()
	guard_mesh.inner_radius = 0.035
	guard_mesh.outer_radius = 0.052
	guard_mesh.rings = 10
	guard_mesh.ring_segments = 6
	guard_mesh.material = cb_metal_mat
	trigger_guard.mesh = guard_mesh
	trigger_guard.position = Vector3(0.0, -0.075, -0.03)
	trigger_guard.rotation.x = PI / 2.0
	trigger_guard.scale = Vector3(1.0, 0.55, 1.0)
	crossbow.add_child(trigger_guard)

	var trigger := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.018, 0.09, 0.018)
	tm.material = cb_worn_mat
	trigger.mesh = tm
	trigger.position = Vector3(0.0, -0.065, -0.03)
	trigger.rotation.x = deg_to_rad(-12.0)
	crossbow.add_child(trigger)

	for side in [-1.0, 1.0]:
		var crossbow_limb_points := [
			Vector3(0.03 * side, 0.085, -0.32),
			Vector3(0.12 * side, 0.085, -0.42),
			Vector3(0.28 * side, 0.085, -0.49),
		]
		for i in 2:
			var limb := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.018
			lm.bottom_radius = 0.025
			lm.height = crossbow_limb_points[i].distance_to(crossbow_limb_points[i + 1])
			lm.radial_segments = 10
			lm.material = cb_stock_mat
			limb.mesh = lm
			limb.position = (crossbow_limb_points[i] + crossbow_limb_points[i + 1]) * 0.5
			limb.quaternion = Quaternion(Vector3.UP, (crossbow_limb_points[i + 1] - crossbow_limb_points[i]).normalized())
			crossbow.add_child(limb)

	var cb_string := MeshInstance3D.new()
	var cb_string_mesh := CylinderMesh.new()
	cb_string_mesh.top_radius = 0.003
	cb_string_mesh.bottom_radius = 0.003
	cb_string_mesh.height = 0.56
	cb_string_mesh.radial_segments = 6
	cb_string_mesh.material = MD.fabric_material(Color(0.92, 0.89, 0.75), 0.82)
	cb_string.mesh = cb_string_mesh
	cb_string.rotation.z = PI / 2.0
	cb_string.position = Vector3(0.0, 0.085, -0.49)
	crossbow.add_child(cb_string)

	var nocked_bolt := MeshInstance3D.new()
	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.012
	bolt_mesh.bottom_radius = 0.012
	bolt_mesh.height = 0.48
	bolt_mesh.radial_segments = 8
	bolt_mesh.material = cb_worn_mat
	nocked_bolt.mesh = bolt_mesh
	nocked_bolt.rotation.x = PI / 2.0
	nocked_bolt.position = Vector3(0.0, 0.105, -0.15)
	crossbow.add_child(nocked_bolt)

	var sight := MeshInstance3D.new()
	var sight_mesh := BoxMesh.new()
	sight_mesh.size = Vector3(0.018, 0.08, 0.018)
	sight_mesh.material = cb_metal_mat
	sight.mesh = sight_mesh
	sight.position = Vector3(0.0, 0.16, -0.23)
	crossbow.add_child(sight)

	var stirrup := MeshInstance3D.new()
	var stir_mesh := TorusMesh.new()
	stir_mesh.inner_radius = 0.035
	stir_mesh.outer_radius = 0.05
	stir_mesh.rings = 12
	stir_mesh.ring_segments = 6
	stir_mesh.material = cb_metal_mat
	stirrup.mesh = stir_mesh
	stirrup.rotation.x = PI / 2.0
	stirrup.position = Vector3(0.0, -0.02, 0.38)
	crossbow.add_child(stirrup)

	_player.set("_crossbow", crossbow)
	return crossbow

## Yakın dövüş kılıcı: kamera altında tutulan görünüm modeli.
## Hafif saldırı kesme, ağır saldırı ezme hasarı verir (bkz. WeaponSystem._melee_attack).
func build_sword() -> Node3D:
	var sword := Node3D.new()
	sword.name = "Sword"
	sword.position = Vector3(0.40, -0.34, -0.62)
	sword.rotation_degrees = Vector3(-14.0, -26.0, 22.0)
	sword.visible = false
	_camera.add_child(sword)
	var blade_mat := MD.metal_material(Color(0.74, 0.77, 0.82), 0.22)
	blade_mat.metallic_specular = 0.75
	var edge_mat := MD.metal_material(Color(0.92, 0.94, 0.98), 0.12)
	var guard_mat := MD.metal_material(Color(0.45, 0.40, 0.18), 0.35)
	var grip_mat := MD.leather_material(Color(0.18, 0.10, 0.06), 0.85)

	# Bıçak: hafif daralan uzun kutu + ucunda sivri piramit
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.055, 0.62, 0.012)
	bm.material = blade_mat
	blade.mesh = bm
	blade.position = Vector3(0.0, 0.34, 0.0)
	sword.add_child(blade)

	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.030
	tm.height = 0.12
	tm.radial_segments = 4
	tm.material = edge_mat
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.71, 0.0)
	sword.add_child(tip)

	# Kan oluğu: bıçağın ortasında ince çıkıntı
	var fuller := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.016, 0.48, 0.016)
	fm.material = edge_mat
	fuller.mesh = fm
	fuller.position = Vector3(0.0, 0.32, 0.0)
	sword.add_child(fuller)

	# Balçak (guard)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.20, 0.028, 0.038)
	gm.material = guard_mat
	guard.mesh = gm
	guard.position = Vector3(0.0, 0.02, 0.0)
	sword.add_child(guard)

	# Kabza + topuz
	var grip := MeshInstance3D.new()
	var grm := CylinderMesh.new()
	grm.top_radius = 0.021
	grm.bottom_radius = 0.023
	grm.height = 0.15
	grm.radial_segments = 10
	grm.material = grip_mat
	grip.mesh = grm
	grip.position = Vector3(0.0, -0.07, 0.0)
	sword.add_child(grip)

	var pommel := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.028
	pm.height = 0.048
	pm.material = guard_mat
	pommel.mesh = pm
	pommel.position = Vector3(0.0, -0.155, 0.0)
	sword.add_child(pommel)

	_player.set("_sword", sword)
	return sword

# --- Etkileşim vurgusu ---

var _highlighted_target: Node = null
var _highlighted_meshes: Array[MeshInstance3D] = []
var _previous_highlight_overlays: Array[Material] = []
var _highlight_mat: StandardMaterial3D = null
var _highlight_pulse: float = 0.0
var _highlight_marker: Label3D = null

func clear_highlight() -> void:
	if is_instance_valid(_highlighted_target) and _highlighted_target.has_method("set_highlighted"):
		_highlighted_target.set_highlighted(false)
	for i in _highlighted_meshes.size():
		var mesh := _highlighted_meshes[i]
		if is_instance_valid(mesh):
			mesh.material_overlay = _previous_highlight_overlays[i]
	_highlighted_meshes.clear()
	_previous_highlight_overlays.clear()
	_highlight_mat = null
	if _highlight_marker != null and is_instance_valid(_highlight_marker):
		_highlight_marker.queue_free()
	_highlight_marker = null
	_highlighted_target = null

## Hedefin mesh'lerine hafif bir renk katmanı uygular.
func _highlight_target_meshes(target: Node3D) -> void:
	var meshes: Array = []
	if target is MeshInstance3D:
		meshes.append(target)
	for child in target.find_children("*", "MeshInstance3D", true, false):
		meshes.append(child)
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		_highlighted_meshes.append(mi)
		_previous_highlight_overlays.append(mi.material_overlay)
		mi.material_overlay = _highlight_mat

## Ayarlarda seçili tema vurgu rengini hafif bir katman olarak döndürür.
func _highlight_tint(alpha: float) -> Color:
	var c := UITheme.accent_color().lightened(0.12)
	return Color(c.r, c.g, c.b, alpha)

## Etkileşim hedefinin rengini hafifçe değiştirir.
func apply_highlight(target: Node) -> void:
	if target == _highlighted_target:
		return
	clear_highlight()
	if target == null or not (target is Node3D):
		return
	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_mat.albedo_color = _highlight_tint(0.10)
	_highlight_target_meshes(target as Node3D)
	if _highlighted_meshes.is_empty():
		if target.has_method("set_highlighted"):
			target.set_highlighted(true)
			_highlighted_target = target
			_spawn_highlight_marker(target as Node3D)
			_highlight_pulse = 0.0
			return
		_highlight_mat = null
		return
	_highlighted_target = target
	if target.has_method("set_highlighted"):
		target.set_highlighted(true)
	_spawn_highlight_marker(target as Node3D)
	_highlight_pulse = 0.0

func highlighted_target() -> Node:
	return _highlighted_target

func _spawn_highlight_marker(target: Node3D) -> void:
	if _highlight_marker != null and is_instance_valid(_highlight_marker):
		_highlight_marker.queue_free()
		_highlight_marker = null
	if target == null or not is_instance_valid(target):
		return
	_highlight_marker = Label3D.new()
	_highlight_marker.name = "HighlightMarker"
	var keys: Array[String] = []
	var can_interact := target.has_method("interact_with_player") or target.has_method("interact")
	if can_interact and target.has_method("interact_hint"):
		can_interact = str(target.interact_hint()) != ""
	if can_interact:
		keys.append(InputBindings.label_for("interact"))
	if target.is_in_group("base_structure"):
		keys.append("B")
	if keys.is_empty():
		_highlight_marker.queue_free()
		_highlight_marker = null
		return
	_highlight_marker.text = "◆  " + " / ".join(keys)
	_highlight_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_highlight_marker.no_depth_test = true
	_highlight_marker.modulate = Color(1.0, 0.95, 0.75, 0.95)
	_highlight_marker.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	_highlight_marker.outline_size = 8
	_highlight_marker.font_size = 42
	_highlight_marker.pixel_size = 0.0035
	# Place marker above target bounds when possible.
	var y_offset := 0.9
	if target.has_method("get_aabb"):
		var aabb: AABB = target.get_aabb()
		y_offset = maxf(0.9, aabb.size.y + 0.35)
	_highlight_marker.position = Vector3(0.0, y_offset, 0.0)
	target.add_child(_highlight_marker)

func update_highlight_pulse(delta: float) -> void:
	_highlight_pulse += delta
	if _highlight_mat != null and not _highlighted_meshes.is_empty():
		var k := 0.5 + 0.5 * sin(_highlight_pulse * 5.0)
		_highlight_mat.albedo_color = _highlight_tint(0.08 + 0.06 * k)
	if _highlight_marker != null and is_instance_valid(_highlight_marker):
		var bob := 0.05 * sin(_highlight_pulse * 4.0)
		var base_y: float = _highlight_marker.get_meta("base_y", _highlight_marker.position.y)
		if not _highlight_marker.has_meta("base_y"):
			_highlight_marker.set_meta("base_y", _highlight_marker.position.y)
			base_y = _highlight_marker.position.y
		_highlight_marker.position.y = float(base_y) + bob
		# Subtle scale pulse (shape/size cue, not only color)
		var s := 1.0 + 0.06 * sin(_highlight_pulse * 4.0)
		_highlight_marker.scale = Vector3(s, s, s)

## Kazma modeli: kamera altında tutulur; mağara modunda kazma savurmasıyla kullanılır.
func build_pickaxe() -> Node3D:
	var pickaxe := Node3D.new()
	pickaxe.name = "Pickaxe"
	pickaxe.position = Vector3(0.42, -0.36, -0.64)
	pickaxe.rotation_degrees = Vector3(-10.0, -28.0, 20.0)
	pickaxe.visible = false
	_camera.add_child(pickaxe)
	# Kazma başı: dar nokta + çelik malzeme
	var blade_mat := MD.metal_material(Color(0.68, 0.72, 0.80), 0.45)
	blade_mat.metallic_specular = 0.8
	var tip_mat := MD.metal_material(Color(0.85, 0.88, 0.92), 0.6)
	var edge_mat := MD.metal_material(Color(0.90, 0.92, 0.96), 0.2)

	# Kazma çubuk: dar uzun kutu + ucunda sivri piramit
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.55, 0.025)
	bm.material = blade_mat
	blade.mesh = bm
	blade.position = Vector3(0.0, 0.28, 0.0)
	pickaxe.add_child(blade)

	# Kazma ucundaki sivri piramit
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.040
	tm.height = 0.10
	tm.radial_segments = 4
	tm.material = tip_mat
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.68, 0.0)
	pickaxe.add_child(tip)

	# Kazma kenarları: ince çelik kenar replikleri
	for pos in [Vector3(0.015, 0.20, 0.20), Vector3(-0.015, 0.20, -0.20), Vector3(0.015, 0.20, -0.20), Vector3(-0.015, 0.20, 0.20)]:
		var edge := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.012, 0.50, 0.012)
		em.material = edge_mat
		edge.mesh = em
		edge.position = pos
		pickaxe.add_child(edge)

	# Kabza (handle): ahşap/metal karışık tutam
	var grip_mat := MD.leather_material(Color(0.25, 0.12, 0.06), 0.7)
	var grip := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.025
	gm.bottom_radius = 0.028
	gm.height = 0.22
	gm.radial_segments = 8
	gm.material = grip_mat
	grip.mesh = gm
	grip.position = Vector3(0.0, -0.10, 0.0)
	pickaxe.add_child(grip)

	# Kabın altı (son): metal kancası
	var pommel := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.030
	pm.height = 0.040
	pm.material = edge_mat
	pommel.mesh = pm
	pommel.position = Vector3(0.0, -0.22, 0.0)
	pickaxe.add_child(pommel)

	_player.set("_pickaxe", pickaxe)
	return pickaxe
