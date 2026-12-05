extends StaticBody3D

signal extinguished

@export var intensity: float = 1.0

@onready var flame_mesh: MeshInstance3D = $FlameMesh
@onready var fire_light: OmniLight3D = $FireLight

var is_extinguished: bool = false
var last_hit_time: float = -10.0
var audio: AudioStreamPlayer3D
var _player: Node = null

func _ready() -> void:
	add_to_group("fires")
	if get_node_or_null("Crackle") == null:
		audio = AudioStreamPlayer3D.new()
		audio.name = "Crackle"
		audio.stream = SFX.make_fire_loop()
		audio.max_distance = 14.0
		audio.volume_db = -9.0
		audio.autoplay = true
		add_child(audio)
	else:
		audio = get_node("Crackle") as AudioStreamPlayer3D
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

func _process(delta: float) -> void:
	if is_extinguished:
		return
	var now := Time.get_ticks_msec() * 0.001
	if intensity < 1.0 and now - last_hit_time > 1.5:
		intensity = minf(intensity + delta * 0.12, 1.0)
	var flicker := 1.0 + sin(now * 15.0) * 0.12
	if flame_mesh:
		flame_mesh.scale = Vector3.ONE * intensity * flicker
	if fire_light:
		fire_light.light_energy = 2.5 * intensity * flicker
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
		if audio:
			audio.stop()
		extinguished.emit()

func reset_fire(new_pos: Vector3) -> void:
	position = new_pos
	intensity = 1.0
	is_extinguished = false
	last_hit_time = -10.0
	collision_layer = 1
	if audio and not audio.playing:
		audio.play()
	if flame_mesh:
		flame_mesh.visible = true
		flame_mesh.scale = Vector3.ONE
	if fire_light:
		fire_light.visible = true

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
