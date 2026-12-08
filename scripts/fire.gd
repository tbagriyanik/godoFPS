extends StaticBody3D

signal extinguished

@export var intensity: float = 1.0

@onready var flame_mesh: MeshInstance3D = $FlameMesh
@onready var fire_light: OmniLight3D = $FireLight
var smoke: GPUParticles3D
var smoke_pool: Array[GPUParticles3D] = []
var smoke_pool_max := 4
var smoke_active := false
var _player: Node3D = null
var is_extinguished := false
var last_hit_time: float = 0.0
var _light_check_t: float = 0.0
const FIRE_LIGHT_RANGE := 30.0

func _ready() -> void:
	add_to_group("fires")
	_player = get_node_or_null("../Player")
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
		_player = get_node_or_null("../Player")
	if _player and _player.has_method("take_damage") and global_position.distance_to(_player.global_position) < 1.6:
		_player.take_damage(delta * 15.0)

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
		extinguished.emit()

func reset_fire(new_pos: Vector3) -> void:
	position = new_pos
	intensity = 1.0
	is_extinguished = false
	last_hit_time = -10.0
	collision_layer = 1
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
	var p := _player if is_instance_valid(_player) else get_node_or_null("../Player")
	if p and int(p.get("meat_count")) <= 0:
		return ""
	return LanguageManager.t("hint.fire_heal")

func interact_with_player(player: CharacterBody3D) -> void:
	if is_extinguished:
		return
	if player.has_method("heal_with_meat"):
		player.heal_with_meat()
