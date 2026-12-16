extends StaticBody3D

const GroupCache := preload("res://scripts/group_cache.gd")

signal extinguished

@export var intensity: float = 1.0

@onready var flame_mesh: MeshInstance3D = $FlameMesh
@onready var fire_light: OmniLight3D = $FireLight
var smoke: GPUParticles3D
var _crackle_audio: AudioStreamPlayer3D
var smoke_pool: Array[GPUParticles3D] = []
var smoke_pool_max := 4
var smoke_active := false
var _player: Node3D = null
var is_extinguished := false
var last_hit_time: float = 0.0
var _light_check_t: float = 0.0
var _burn_check_t: float = 0.0
var _burning_trees: Dictionary = {} # ağaç index -> kalan yanma süresi
const FIRE_LIGHT_RANGE := 30.0
const BURN_NPC_RADIUS := 2.2
const BURN_TREE_RADIUS := 2.9
const BURN_OBJECT_RADIUS := 2.4
const TREE_BURN_TIME := 7.0
# Ateşe değince yanıp yok olan nesne grupları
const BURNABLE_GROUPS := ["pickup_meat", "dropped_item", "storage_chest", "basketball", "lore_note",
	"balloons", "farm_tasks", "stuck_arrow", "arena_reward", "burnable"]

## Ateş "Fires" düğümü altında da kökte de olabilir; oyuncuyu her iki
## yerleşimde de bulabilmek için sahne kökünden arar.
func _find_player() -> Node3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Player") as Node3D

func _ready() -> void:
	add_to_group("fires")
	_player = _find_player()
	_crackle_audio = AudioStreamPlayer3D.new()
	_crackle_audio.name = "FireCrackle"
	_crackle_audio.stream = SFX.make_fire_loop()
	_crackle_audio.bus = SFX.BUS_AMBIENT
	_crackle_audio.max_distance = 18.0
	_crackle_audio.volume_db = -8.0
	add_child(_crackle_audio)
	_crackle_audio.play()
	if flame_mesh:
		var outer := CylinderMesh.new()
		outer.top_radius = 0.0
		outer.bottom_radius = 0.55
		outer.height = 1.4
		var omat := StandardMaterial3D.new()
		omat.albedo_color = Color(1.0, 0.35, 0.05, 0.85)
		omat.emission_enabled = true
		omat.emission = Color(1.0, 0.3, 0.02)
		omat.emission_energy_multiplier = 2.0
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		outer.material = omat
		flame_mesh.mesh = outer
		flame_mesh.scale = Vector3.ONE

		var inner := MeshInstance3D.new()
		var imesh := CylinderMesh.new()
		imesh.top_radius = 0.0
		imesh.bottom_radius = 0.3
		imesh.height = 0.9
		var imat := StandardMaterial3D.new()
		imat.albedo_color = Color(1.0, 0.85, 0.2)
		imat.emission_enabled = true
		imat.emission = Color(1.0, 0.8, 0.15)
		imat.emission_energy_multiplier = 3.0
		imesh.material = imat
		inner.mesh = imesh
		inner.position.y = -0.2
		flame_mesh.add_child(inner)

		var base := MeshInstance3D.new()
		var bmesh := CylinderMesh.new()
		bmesh.top_radius = 0.45
		bmesh.bottom_radius = 0.55
		bmesh.height = 0.15
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.18, 0.12, 0.1)
		bmesh.material = bmat
		base.mesh = bmesh
		base.position.y = -0.65
		add_child(base)

	# Ateşin üstünde yavaşça yükselen, uzun ömürlü gri duman.
# Object pooling: mevcut parçacıkları geri döndürüp tekrar kullan.
	smoke = GPUParticles3D.new()
	smoke.name = "BlackSmoke"
	smoke.amount = 34
	smoke.lifetime = 10.0
	smoke.randomness = 0.35
	smoke.visibility_aabb = AABB(Vector3(-2.0, -0.2, -2.0), Vector3(4.0, 12.0, 4.0))
	smoke.position = Vector3(0.0, 0.75, 0.0)
	var smoke_process := ParticleProcessMaterial.new()
	smoke_process.direction = Vector3(0.0, 1.0, 0.0)
	smoke_process.spread = 22.0
	smoke_process.initial_velocity_min = 0.65
	smoke_process.initial_velocity_max = 1.2
	smoke_process.gravity = Vector3(0.0, 0.24, 0.0)
	smoke_process.scale_min = 0.5
	smoke_process.scale_max = 1.05
	smoke_process.damping_min = 0.2
	smoke_process.damping_max = 0.5
	smoke.process_material = smoke_process
	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.16
	smoke_mesh.height = 0.32
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.25, 0.24, 0.23, 0.58)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mesh.material = smoke_mat
	smoke.draw_pass_1 = smoke_mesh
	add_child(smoke)

func _process(delta: float) -> void:
	# Tutuşturulmuş ağaçlar ateş sönse bile yanmaya devam eder
	_tick_burning_trees(delta)
	if is_extinguished:
		if smoke:
			smoke.emitting = false
		return
	if smoke:
		smoke.emitting = true
	var now := Time.get_ticks_msec() * 0.001
	if intensity < 1.0 and now - last_hit_time > 1.5:
		intensity = minf(intensity + delta * 0.12, 1.0)
	var flicker := 1.0 + sin(now * 15.0) * 0.12
	if flame_mesh:
		flame_mesh.scale = Vector3.ONE * intensity * flicker
	if fire_light:
		fire_light.light_energy = 2.5 * intensity * flicker
	# Işık yalnızca oyuncu yakındayken aktif (Forward+ maliyeti)
	_light_check_t -= delta
	if _light_check_t <= 0.0:
		_light_check_t = 0.3
		if fire_light:
			var near := _player != null and is_instance_valid(_player) \
				and global_position.distance_squared_to(_player.global_position) < FIRE_LIGHT_RANGE * FIRE_LIGHT_RANGE
			fire_light.visible = near and not is_extinguished
	if _player == null or not is_instance_valid(_player):
		_player = _find_player()
	if _player and _player.has_method("take_damage") and global_position.distance_to(_player.global_position) < 1.6:
		_player.take_damage(delta * 15.0)
	# NPC'ler ve ağaçlar da yanar
	_burn_check_t -= delta
	if _burn_check_t <= 0.0:
		_burn_check_t = 0.4
		_burn_nearby_npcs()
		_burn_nearby_objects()
		_ignite_nearby_tree()

func extinguish(amount: float) -> void:
	if is_extinguished:
		return
	last_hit_time = Time.get_ticks_msec() * 0.001
	intensity = maxf(intensity - amount, 0.0)
	if intensity <= 0.0:
		is_extinguished = true
		if flame_mesh:
			flame_mesh.visible = false
		if fire_light:
			fire_light.visible = false
		collision_layer = 0
		if _crackle_audio:
			_crackle_audio.stop()
		extinguished.emit()

func reset_fire(new_pos: Vector3) -> void:
	position = new_pos
	intensity = 1.0
	is_extinguished = false
	last_hit_time = -10.0
	collision_layer = 1
	if _crackle_audio and not _crackle_audio.playing:
		_crackle_audio.play()
	if flame_mesh:
		flame_mesh.visible = true
		flame_mesh.scale = Vector3.ONE
	if fire_light:
		fire_light.visible = true
	if smoke:
		smoke.emitting = true

func interact_hint() -> String:
	if is_extinguished:
		return ""
	var p := _player if is_instance_valid(_player) else _find_player()
	if p and int(p.get("meat_count")) <= 0:
		return ""
	return LanguageManager.t("hint.fire_heal")

func interact_with_player(player: CharacterBody3D) -> void:
	if is_extinguished:
		return
	if player.has_method("heal_with_meat"):
		player.heal_with_meat()

func _world() -> Node:
	return get_tree().current_scene

## Ateşe değen NPC'ler yanar: hayvanlar ölür (et düşer), dost NPC'ler
## hasar tepkisi verir ("!" uyarısı). Koruyucu köpek/içerideki dostlar
## kendi hit_by_projectile kurallarıyla korunur.
func _burn_nearby_npcs() -> void:
	var groups := ["animals", "girl_npc", "gul_npc", "merchant", "arena_npc"]
	var seen := {}
	var tree := get_tree()
	for gname in groups:
		for n in GroupCache.nodes_in_group(tree, gname, 0.3):
			if seen.has(n) or not is_instance_valid(n) or not (n is Node3D):
				continue
			seen[n] = true
			if global_position.distance_to(n.global_position) > BURN_NPC_RADIUS:
				continue
			if n.has_method("hit_by_projectile"):
				n.hit_by_projectile(global_position)

## Et, sandık, top, not, balon gibi yanıcı nesneler ateşe değince yok olur.
func _burn_nearby_objects() -> void:
	var seen := {}
	var tree := get_tree()
	for gname in BURNABLE_GROUPS:
		for n in GroupCache.nodes_in_group(tree, gname, 0.3):
			if seen.has(n) or not is_instance_valid(n) or not (n is Node3D):
				continue
			seen[n] = true
			# Yatay mesafe: ağaç tepelerindeki elmalar da gövde yakınında yanar
			var d := Vector2(n.global_position.x - global_position.x,
				n.global_position.z - global_position.z).length()
			if d <= BURN_OBJECT_RADIUS:
				n.queue_free()

## Ateşe yakın ağaç tutuşturulur: kısa süre sonra yanıp kül olur.
func _ignite_nearby_tree() -> void:
	var world := _world()
	if world == null:
		return
	var tree_positions = world.get("tree_positions")
	var tree_nodes = world.get("tree_nodes")
	if not (tree_positions is Array) or not (tree_nodes is Array) or tree_positions.is_empty():
		return
	var best := -1
	var best_d := BURN_TREE_RADIUS
	for i in mini(tree_positions.size(), tree_nodes.size()):
		var candidate = tree_nodes[i]
		if candidate != null and is_instance_valid(candidate) and candidate.get_meta("burnt", false):
			continue
		var tp: Vector3 = tree_positions[i]
		var d := Vector2(global_position.x - tp.x, global_position.z - tp.z).length()
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return
	var body = tree_nodes[best]
	if body == null or not is_instance_valid(body) or body.get_meta("burning", false):
		return
	body.set_meta("burning", true)
	_burning_trees[best] = TREE_BURN_TIME
	var flame := MeshInstance3D.new()
	flame.name = "TreeFlame"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.42
	cm.height = 1.7
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.4, 0.05, 0.85)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.35, 0.02)
	fmat.emission_energy_multiplier = 2.2
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = fmat
	flame.mesh = cm
	flame.position = Vector3(0.0, 1.7, 0.0)
	body.add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 1.8
	light.omni_range = 8.0
	light.position = Vector3(0.0, 2.3, 0.0)
	body.add_child(light)

func _tick_burning_trees(delta: float) -> void:
	if _burning_trees.is_empty():
		return
	for idx in _burning_trees.keys():
		_burning_trees[idx] = float(_burning_trees[idx]) - delta
		if float(_burning_trees[idx]) > 0.0:
			continue
		_burning_trees.erase(idx)
		_consume_tree(int(idx))

func _consume_tree(idx: int) -> void:
	var world := _world()
	if world == null:
		return
	var tree_nodes = world.get("tree_nodes")
	var tree_positions = world.get("tree_positions")
	if not (tree_nodes is Array) or not (tree_positions is Array) or idx >= tree_nodes.size():
		return
	var body = tree_nodes[idx]
	if body != null and is_instance_valid(body):
		body.set_meta("burnt", true)
		body.queue_free()
	# Çoklu mesh örneklerini sıfırla: ağaç gövdesi ve yapraklar kaybolur.
	# tree_visuals her ağaç için [mesh_adı, örnek_index] çiftleri tutar
	# (normal ağaçlar TreeTrunks/TreeLeaves, iğne yapraklılar Pine*).
	var visuals = world.get("tree_visuals")
	var zero_t := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	if visuals is Array and idx < visuals.size():
		for pair in visuals[idx]:
			var mmi := world.get_node_or_null(str(pair[0])) as MultiMeshInstance3D
			var inst_idx := int(pair[1])
			if mmi and mmi.multimesh and inst_idx < mmi.multimesh.instance_count:
				mmi.multimesh.set_instance_transform(inst_idx, zero_t)
	else:
		for mname in ["TreeTrunks", "TreeLeaves"]:
			var mmi := world.get_node_or_null(mname) as MultiMeshInstance3D
			if mmi and mmi.multimesh and idx < mmi.multimesh.instance_count:
				mmi.multimesh.set_instance_transform(idx, zero_t)
