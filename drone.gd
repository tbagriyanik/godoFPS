extends CharacterBody3D

@export var fly_speed: float = 8.0
@export var vertical_speed: float = 5.0
@export var mouse_sensitivity: float = 0.0025

@onready var camera: Camera3D = $Camera3D
@onready var raycast: RayCast3D = $Camera3D/RayCast3D
@onready var water_beam: MeshInstance3D = $Camera3D/WaterBeam

var is_controlled: bool = false
var is_landing: bool = false
var is_returning: bool = false
var controller_player: CharacterBody3D = null
var audio: AudioStreamPlayer3D
var propellers: Array[MeshInstance3D] = []
var water_particles: GPUParticles3D
var water_interact_cooldown: float = 0.0
var battery: float = 100.0
var battery_bar: ProgressBar
var water: float = 100.0
var water_bar: ProgressBar
var charging_pod_pos := Vector3(-0.75, 0.5, -9.0)

func _ready() -> void:
	audio = AudioStreamPlayer3D.new()
	audio.stream = SFX.make_drone_loop()
	audio.volume_db = -6.0
	add_child(audio)

	if has_node("BodyMesh"):
		var body_mesh := $BodyMesh as MeshInstance3D
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.35
		cm.height = 0.14
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.25, 0.27, 0.32)
		cm.material = bmat
		body_mesh.mesh = cm
		body_mesh.scale = Vector3.ONE

	if has_node("CollisionShape3D"):
		var col := $CollisionShape3D as CollisionShape3D
		var cs := CylinderShape3D.new()
		cs.radius = 0.45
		cs.height = 0.4
		col.shape = cs
		col.scale = Vector3.ONE

	if water_beam:
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.25, 0.7, 1.0, 0.45)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.08, 0.08, 1.0)
		bmesh.material = wmat
		water_beam.mesh = bmesh
		water_beam.rotation = Vector3.ZERO
		water_beam.scale = Vector3.ONE
		water_beam.top_level = true
		var nozzle := MeshInstance3D.new()
		var nmesh := CylinderMesh.new()
		nmesh.top_radius = 0.035
		nmesh.bottom_radius = 0.05
		nmesh.height = 0.16
		var nmat := StandardMaterial3D.new()
		nmat.albedo_color = Color(0.15, 0.35, 0.6)
		nmesh.material = nmat
		nozzle.mesh = nmesh
		nozzle.rotation.x = PI / 2.0
		nozzle.position = Vector3(0.0, -0.05, -0.4)
		add_child(nozzle)

		water_particles = GPUParticles3D.new()
		water_particles.top_level = true
		water_particles.emitting = false
		water_particles.amount = 40
		water_particles.lifetime = 0.45
		var pmat := ParticleProcessMaterial.new()
		pmat.direction = Vector3(0, 1, 0)
		pmat.spread = 55.0
		pmat.initial_velocity_min = 2.0
		pmat.initial_velocity_max = 4.5
		pmat.gravity = Vector3(0, -9.8, 0)
		water_particles.process_material = pmat
		var drop_mesh := SphereMesh.new()
		drop_mesh.radius = 0.035
		drop_mesh.height = 0.07
		drop_mesh.material = wmat
		water_particles.draw_pass_1 = drop_mesh
		add_child(water_particles)

	battery_bar = get_node_or_null("../HUD/BatteryBar") as ProgressBar
	water_bar = get_node_or_null("../HUD/WaterBar") as ProgressBar
	var hud := get_node_or_null("../HUD")
	if hud:
		if battery_bar == null:
			battery_bar = ProgressBar.new()
			battery_bar.name = "BatteryBar"
			battery_bar.max_value = 100.0
			battery_bar.value = battery
			battery_bar.custom_minimum_size = Vector2(200, 20)
			battery_bar.modulate = Color(0.2, 0.9, 0.3)
			battery_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			battery_bar.offset_left = -220
			battery_bar.offset_top = 16
			battery_bar.offset_right = -20
			battery_bar.offset_bottom = 36
			hud.add_child(battery_bar)
		if water_bar == null:
			water_bar = ProgressBar.new()
			water_bar.name = "WaterBar"
			water_bar.max_value = 100.0
			water_bar.value = water
			water_bar.custom_minimum_size = Vector2(200, 20)
			water_bar.modulate = Color(0.2, 0.5, 1.0)
			water_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			water_bar.offset_left = -220
			water_bar.offset_top = 44
			water_bar.offset_right = -20
			water_bar.offset_bottom = 64
			hud.add_child(water_bar)
	_update_battery_ui()
	_update_water_ui()
	if battery_bar:
		battery_bar.visible = false
	if water_bar:
		water_bar.visible = false

func _update_battery_ui() -> void:
	if battery_bar:
		battery_bar.value = battery

func _update_water_ui() -> void:
	if water_bar:
		water_bar.value = water

	var prop_mat := StandardMaterial3D.new()
	prop_mat.albedo_color = Color(0.15, 0.15, 0.18)
	var prop_mesh := BoxMesh.new()
	prop_mesh.size = Vector3(0.45, 0.03, 0.08)
	prop_mesh.material = prop_mat
	var offsets := [
		Vector3(-0.35, 0.14, -0.35),
		Vector3(0.35, 0.14, -0.35),
		Vector3(-0.35, 0.14, 0.35),
		Vector3(0.35, 0.14, 0.35),
	]
	for off in offsets:
		var p := MeshInstance3D.new()
		p.mesh = prop_mesh
		p.position = off
		add_child(p)
		propellers.append(p)

func interact_with_player(player: CharacterBody3D) -> void:
	if is_controlled or battery <= 1.0:
		return
	controller_player = player
	is_controlled = true
	is_landing = false
	player.set_drone_mode(true)
	camera.current = true
	if audio and not audio.playing:
		audio.play()

func _exit_drone() -> void:
	is_controlled = false
	is_landing = true
	if water_beam:
		water_beam.visible = false
	if water_particles:
		water_particles.emitting = false
	if controller_player:
		controller_player.set_drone_mode(false)
		controller_player.camera.current = true
		controller_player = null

func _unhandled_input(event: InputEvent) -> void:
	if not is_controlled:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotate_x(-event.relative.y * mouse_sensitivity)
		camera.rotation.x = clamp(camera.rotation.x, -PI / 2.2, PI / 2.2)

	if event is InputEventKey and event.keycode == KEY_E and event.pressed and not event.echo:
		_exit_drone()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if is_controlled or is_landing:
		for p in propellers:
			p.rotate_y(delta * 28.0)

	if is_controlled:
		battery = maxf(battery - delta * 0.8, 0.0)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			battery = maxf(battery - delta * 0.6, 0.0)
		_update_battery_ui()
		if battery <= 10.0 and not is_returning:
			is_returning = true
			var hud := get_node_or_null("../HUD")
			if hud and hud.get_node_or_null("WarningLabel") == null:
				var wl := Label.new()
				wl.name = "WarningLabel"
				wl.text = "Pil düşük! Şarj pad'ine dönülüyor..."
				wl.modulate = Color(1, 0.3, 0.3)
				wl.set_anchors_preset(Control.PRESET_CENTER_TOP)
				hud.add_child(wl)
			elif hud:
				var wl := hud.get_node_or_null("WarningLabel") as Label
				if wl:
					wl.visible = true
		if is_returning:
			var to_pad := charging_pod_pos - global_position
			var horiz := to_pad
			horiz.y = 0.0
			if horiz.length() > 0.5:
				velocity = horiz.normalized() * fly_speed
			else:
				velocity = Vector3(0.0, -4.5, 0.0)
				if is_on_floor():
					velocity = Vector3.ZERO
					is_returning = false
					_exit_drone()
			move_and_slide()
			if battery <= 0.0:
				_exit_drone()
			return
		if battery <= 0.0:
			_exit_drone()
			return
		var input_dir := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			input_dir.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			input_dir.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			input_dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			input_dir.x += 1.0

		var horiz := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized() * fly_speed
		var vert := 0.0
		if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_Q):
			vert += vertical_speed
		if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_Z):
			vert -= vertical_speed

		velocity = Vector3(horiz.x, vert, horiz.z)
		move_and_slide()

		var spraying := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and water > 0.0
		if spraying:
			water = maxf(water - delta * 3.0, 0.0)
			_update_water_ui()
		var hit := spraying and raycast.is_colliding()
		var target_pt := raycast.get_collision_point() if hit else (camera.global_position - camera.global_transform.basis.z * 15.0)
		if water_beam:
			water_beam.visible = spraying
			if spraying:
				var start_pt := to_global(Vector3(0.0, -0.05, -0.48))
				var dist := start_pt.distance_to(target_pt)
				water_beam.global_position = (start_pt + target_pt) * 0.5
				water_beam.look_at(target_pt, Vector3.UP)
				water_beam.scale = Vector3(1.0, 1.0, maxf(dist, 0.1))
		if water_particles:
			water_particles.emitting = hit
			if hit:
				water_particles.global_position = target_pt
		if water_interact_cooldown > 0.0:
			water_interact_cooldown -= delta

		if hit:
			var collider := raycast.get_collider()
			if collider:
				if collider.has_method("extinguish"):
					collider.extinguish(delta * 0.7)
				elif collider.has_method("hit_by_projectile"):
					collider.hit_by_projectile()
				elif collider.has_method("interact") and water_interact_cooldown <= 0.0:
					collider.interact()
					water_interact_cooldown = 0.6
				elif collider is RigidBody3D:
					var hit_point := raycast.get_collision_point()
					var dir := -camera.global_transform.basis.z.normalized()
					collider.apply_impulse(dir * 18.0 * delta, hit_point - collider.global_position)
	elif is_landing:
		velocity = Vector3(0.0, -4.5, 0.0)
		move_and_slide()
		if is_on_floor() or get_slide_collision_count() > 0:
			velocity = Vector3.ZERO
			is_landing = false
			if audio and audio.playing:
				audio.stop()
	if not is_controlled and global_position.distance_to(charging_pod_pos) < 1.8 and battery < 100.0:
		battery = minf(battery + delta * 25.0, 100.0)
		_update_battery_ui()
	var world := get_parent()
	if world and world.has_method("_is_in_water") and world._is_in_water(global_position.x, global_position.z) and global_position.y < 2.0 and water < 100.0:
		water = minf(water + delta * 35.0, 100.0)
		_update_water_ui()
