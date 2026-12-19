extends StaticBody3D
## Savunma kulesi: gece saldırılarında yakındaki düşmanlara ok yollar.

const GroupCache := preload("res://scripts/group_cache.gd")

const SHOOT_INTERVAL := 2.0
const SHOOT_RANGE := 14.0
const DAMAGE := 25.0

var _shoot_timer: float = 0.0
var _head: Node3D = null
var _barrel: Node3D = null

func _ready() -> void:
	add_to_group("base_structure")
	add_to_group("defense_tower")
	_build_visuals()

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.2
	shape.height = 3.0
	col.shape = shape
	col.position.y = 1.5
	add_child(col)

func _build_visuals() -> void:
	# Taban
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.35, 0.35, 0.4)
	base_mat.metallic = 0.6
	base_mat.roughness = 0.4

	var base_mi := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.radius = 0.9
	base_mesh.height = 0.4
	base_mesh.material = base_mat
	base_mi.mesh = base_mesh
	base_mi.position.y = 0.2
	add_child(base_mi)

	# Gövde
	var body_mi := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.radius = 0.5
	body_mesh.height = 2.6
	body_mesh.material = base_mat
	body_mi.mesh = body_mesh
	body_mi.position.y = 1.5
	add_child(body_mi)

	# Kule başı (dönüşlü kısım)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 2.8, 0)
	add_child(_head)

	var head_mi := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.9, 0.5, 0.9)
	head_mi.mesh = head_mesh
	head_mi.material_override = base_mat
	_head.add_child(head_mi)

	# Namlu
	_barrel = Node3D.new()
	_barrel.name = "Barrel"
	_barrel.position = Vector3(0, 0, 0.55)
	_head.add_child(_barrel)

	var barrel_mi := MeshInstance3D.new()
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.radius = 0.08
	barrel_mesh.height = 1.1
	var barrel_mat := StandardMaterial3D.new()
	barrel_mat.albedo_color = Color(0.5, 0.5, 0.55)
	barrel_mat.metallic = 0.8
	barrel_mi.mesh = barrel_mesh
	barrel_mi.material_override = barrel_mat
	barrel_mi.rotation_degrees = Vector3(90, 0, 0)
	barrel_mi.position.z = 0.55
	_barrel.add_child(barrel_mi)

	# Ateş ışığı
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.2)
	light.light_energy = 1.5
	light.omni_range = 6.0
	light.position = Vector3(0, 2.8, 0.55)
	add_child(light)

func _process(delta: float) -> void:
	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		var target := _find_target()
		if target:
			_shoot(target)
			_shoot_timer = SHOOT_INTERVAL
	# Kule başını hedefe dön
	var target := _find_target()
	if target and _head:
		var dir := (target.global_position - _head.global_position).normalized()
		var angle := atan2(dir.x, dir.z)
		_head.rotation_degrees = Vector3(0, rad_to_deg(angle), 0)

func _find_target() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	var best: Node3D = null
	var best_d := SHOOT_RANGE
	for n in GroupCache.nodes_in_group(tree, "night_enemy", 0.2):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best

func _shoot(target: Node3D) -> void:
	# Ok parçacığı: basit bir ışık çizgisi + hasar
	if target.has_method("take_damage"):
		target.take_damage(DAMAGE)
	elif target.has_method("hit_by_projectile"):
		target.hit_by_projectile(global_position)
	SFX.play_2d(SFX.make_ding())
	var muzzle := Vector3(0, 2.8, 0.55)
	var to := target.global_position
	var dir := (to - muzzle).normalized()
	var start := global_position + muzzle
	var end := start + dir * SHOOT_RANGE
	_draw_shot_line(start, end)

func _draw_shot_line(from: Vector3, to: Vector3) -> void:
	var line := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.radius = 0.03
	lm.height = from.distance_to(to)
	lm.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.2)
	mat.emission_energy_multiplier = 3.0
	lm.material = mat
	line.mesh = lm
	line.position = (from + to) * 0.5
	line.look_at(to, Vector3.UP)
	add_child(line)
	# 0.1 sn sonra yok et
	var tw := create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.1)
	tw.tween_callback(line.queue_free)

func interact_hint() -> String:
	return ""

func interact_with_player(player: Node) -> void:
	pass
