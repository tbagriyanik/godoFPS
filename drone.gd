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
var charging_pod_pos := Vector3(-1.7, 0.6, -8.6)
var _hit_bodies: Dictionary = {}
var knock_velocity := Vector3.ZERO

@onready var hud_node: Node = get_node_or_null("../HUD")
var warning_label: Label = null

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _refresh_ui_texts() -> void:
	if warning_label:
		warning_label.text = _tr("drone.warning")

func hit_by_stone(dir: Vector3) -> void:
	if is_controlled:
		return
	var spd := dir.length()
	knock_velocity += dir.normalized() * clampf(spd * 0.45, 3.0, 9.0)
	knock_velocity.y += 2.0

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
		pmat.direction = Vector3(0, 0, -1)  # Kamera ileri yönünde sıçrar (dronun üzerini ıslatmaz)
		pmat.spread = 45.0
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

		# Kamera açısını biraz öne (aşağıya) eğ ve görüş alanını daralt
		camera.rotation.x = -0.45
		camera.fov = 90.0

		# Nişan işareti (crosshair) - drone kamera merkezinde görünür
		var crosshair := ColorRect.new()
		crosshair.name = "Crosshair"
		crosshair.set_anchors_preset(Control.PRESET_CENTER)
		crosshair.custom_minimum_size = Vector2(6, 6)
		crosshair.color = Color(1.0, 0.2, 0.2, 0.8)
		crosshair.visible = false
		add_child(crosshair)

	battery_bar = get_node_or_null("../HUD/BatteryBar") as ProgressBar
	water_bar = get_node_or_null("../HUD/WaterBar") as ProgressBar
	if hud_node:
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
			hud_node.add_child(battery_bar)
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
			hud_node.add_child(water_bar)
	_update_battery_ui()
	_update_water_ui()
	if battery_bar:
		battery_bar.visible = false
	if water_bar:
		water_bar.visible = false

func _push_colliders() -> void:
	var now := Time.get_ticks_msec() * 0.001
	for i in get_slide_collision_count():
		var sc := get_slide_collision(i)
		var body: Object = sc.get_collider()
		if body == null or not is_instance_valid(body):
			continue
		var dir := -sc.get_normal()
		dir.y = 0.0
		if dir.length_squared() < 0.01 and body is Node3D:
			dir = (body as Node3D).global_position - global_position
			dir.y = 0.0
		if dir.length_squared() < 0.01:
			continue
		dir = dir.normalized()
		if body is RigidBody3D:
			var id := body.get_instance_id()
			if now - float(_hit_bodies.get(id, -10.0)) < 0.12:
				continue
			_hit_bodies[id] = now
			var rb := body as RigidBody3D
			var imp := dir * (rb.mass * 5.0 + 3.0)
			imp.y += 1.2
			rb.apply_impulse(imp, sc.get_position() - rb.global_position)
		elif body is Node and (body as Node).is_in_group("animals") and body.has_method("hit_by_drone"):
			body.hit_by_drone(global_position, velocity)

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
	var crosshair := get_node_or_null("Crosshair")
	if crosshair:
		crosshair.visible = true

func _exit_drone() -> void:
	is_controlled = false
	is_landing = true
	if water_beam:
		water_beam.visible = false
	if water_particles:
		water_particles.emitting = false
	var crosshair := get_node_or_null("Crosshair")
	if crosshair:
		crosshair.visible = false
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
		# Dönüş sırasında daha az harcar: pad'e yetişebilsin
		var drain := 0.25 if is_returning else 0.8
		battery = maxf(battery - delta * drain, 0.0)
		if not is_returning and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			battery = maxf(battery - delta * 0.6, 0.0)
		_update_battery_ui()
		if battery <= 10.0 and not is_returning:
			is_returning = true
			if hud_node and warning_label == null:
				warning_label = hud_node.get_node_or_null("WarningLabel")
			if warning_label == null and hud_node:
				var wl := Label.new()
				wl.name = "WarningLabel"
				wl.text = _tr("drone.warning")
				wl.modulate = Color(1, 0.3, 0.3)
				wl.set_anchors_preset(Control.PRESET_CENTER_TOP)
				hud_node.add_child(wl)
				warning_label = wl
			if warning_label:
				warning_label.visible = true
		if is_returning:
			var to_pad := charging_pod_pos - global_position
			var flat := Vector2(to_pad.x, to_pad.z)
			# Seyir irtifası tüm engellerin (ev ~7m, ağaç ~5m) üstünde
			var cruise_y := charging_pod_pos.y + 12.0
			var horiz_dir := Vector3(flat.x, 0.0, flat.y)
			if horiz_dir.length_squared() > 0.0001:
				horiz_dir = horiz_dir.normalized()
			if global_position.y < cruise_y - 0.3 and flat.length() > 1.5:
				# Aşama 1: önce hızla tırman (yatay hız düşük -> engellere takılmaz),
				# seyir irtifasına ulaşınca yatay ilerlemeye geçer
				velocity = horiz_dir * fly_speed * 0.3 + Vector3(0.0, vertical_speed * 1.4, 0.0)
			elif flat.length() > 1.5:
				# Aşama 2: güvenli irtifada düz uç, gerekirse hafif alçal
				var vy := clampf((cruise_y - global_position.y) * 1.5, -vertical_speed, vertical_speed)
				velocity = horiz_dir * fly_speed + Vector3(0.0, vy, 0.0)
			else:
				# Aşama 3: pad üstünde dikey iniş
				velocity = Vector3(0.0, -3.5, 0.0)
				if is_on_floor() or get_slide_collision_count() > 0:
					velocity = Vector3.ZERO
					is_returning = false
					_exit_drone()
			move_and_slide()
			if get_slide_collision_count() > 0:
				_push_colliders()
			return
		if battery <= 0.0:
			# Pil bitti: yine de pad'e dönmeye devam etsin (rezerv güç)
			is_returning = true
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
		if get_slide_collision_count() > 0:
			_push_colliders()

		var spraying := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and water > 0.0
		if spraying:
			water = maxf(water - delta * 3.0, 0.0)
			_update_water_ui()
		var hit := spraying and raycast.is_colliding()
		var collider := raycast.get_collider() if hit else null
		# Drondan su sıkmaması için kendi kendine çarpışmayı engelle
		if collider and (collider == self or (collider is Node and self.is_ancestor_of(collider))):
			hit = false
			collider = null
		var target_pt := raycast.get_collision_point() if hit else (camera.global_position - camera.global_transform.basis.z * 15.0)
		if water_beam:
			water_beam.visible = spraying and hit
			if spraying and hit:
				var start_pt := to_global(Vector3(0.0, -0.05, -0.48))
				var dist := start_pt.distance_to(target_pt)
				water_beam.global_position = (start_pt + target_pt) * 0.5
				water_beam.look_at(target_pt, Vector3.UP)
				water_beam.scale = Vector3(1.0, 1.0, maxf(dist, 0.1))
		if water_particles:
			water_particles.emitting = hit
			if hit:
				var nozzle_pos := to_global(Vector3(0.0, -0.05, -0.48))
				water_particles.global_position = nozzle_pos
				water_particles.global_transform.basis = camera.global_transform.basis
		if water_interact_cooldown > 0.0:
			water_interact_cooldown -= delta

		if hit and collider:
			if collider.has_method("extinguish"):
				collider.extinguish(delta * 0.7)
			elif collider.has_method("hit_by_projectile"):
				collider.hit_by_projectile(raycast.get_collision_point())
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
		if get_slide_collision_count() > 0:
			_push_colliders()
		if is_on_floor() or get_slide_collision_count() > 0:
			velocity = Vector3.ZERO
			is_landing = false
			if audio and audio.playing:
				audio.stop()
	elif knock_velocity.length_squared() > 0.05:
		knock_velocity.y -= 9.8 * delta
		velocity = knock_velocity
		knock_velocity = knock_velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		move_and_slide()
		if is_on_floor() and Vector2(velocity.x, velocity.z).length() < 0.5:
			knock_velocity = Vector3.ZERO
			velocity = Vector3.ZERO
	if not is_controlled and global_position.distance_to(charging_pod_pos) < 1.8 and battery < 100.0:
		battery = minf(battery + delta * 25.0, 100.0)
		_update_battery_ui()
	if warning_label:
		warning_label.visible = is_controlled and battery <= 10.0
	var world := get_parent()
	if world and world.has_method("_is_in_water") and world._is_in_water(global_position.x, global_position.z) and global_position.y < 2.0 and water < 100.0:
		water = minf(water + delta * 35.0, 100.0)
		_update_water_ui()
