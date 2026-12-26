extends CharacterBody3D

const UIIcons := preload("res://scripts/ui_icons.gd")

@export var fly_speed: float = 7.0
@export var vertical_speed: float = 4.0
@export var mouse_sensitivity: float = 0.0014
@export var turn_smoothing: float = 10.0
@export var water_use_per_second: float = 3.0
@export var fire_extinguish_per_second: float = 0.85
@export var fire_hit_radius: float = 1.15

@onready var camera: Camera3D = get_node_or_null("Camera3D") as Camera3D
@onready var raycast: RayCast3D = get_node_or_null("Camera3D/RayCast3D") as RayCast3D
@onready var water_beam: MeshInstance3D = get_node_or_null("Camera3D/WaterBeam") as MeshInstance3D

var is_controlled: bool = false
var is_landing: bool = false
var is_returning: bool = false
var controller_player: CharacterBody3D = null
var audio: AudioStreamPlayer3D
var propellers: Array[MeshInstance3D] = []
var water_particles: GPUParticles3D
var water_interact_cooldown: float = 0.0
var fires_extinguished_count: int = 0
var _fire_counter_label: Label = null
var _wet_timer: float = 0.0
var _last_wet_pos := Vector3(99999.0, 99999.0, 99999.0)
var battery: float = 100.0
var battery_bar: ProgressBar
var water: float = 100.0
var water_bar: ProgressBar
var charging_pod_pos := Vector3(-1.7, 0.6, -8.6)
var _hit_bodies: Dictionary = {}
var knock_velocity := Vector3.ZERO
var is_free_falling: bool = false
var is_being_pulled: bool = false
const WET_SHADER := preload("res://shaders/wet_patch.gdshader")
var _wet_patches: Array[Node3D] = []
var _wet_mesh: PlaneMesh = null
const GroupCache := preload("res://scripts/group_cache.gd")

@onready var hud_node: Node = get_node_or_null("../HUD")
var warning_label: RichTextLabel = null

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _refresh_ui_texts() -> void:
	if warning_label:
		UIIcons.set_rich_text(warning_label, _tr("drone.warning"), 18)

func hit_by_stone(dir: Vector3) -> void:
	if is_controlled:
		# Tas isabeti: kontrolu birak ve serbest dususe gec
		is_returning = false
		_exit_drone()
		is_landing = false
	var spd := dir.length()
	if spd < 0.1:
		spd = 3.0
	var dir_n := dir.normalized() if dir.length_squared() > 0.0001 else Vector3(1, 0, 0)
	knock_velocity += dir_n * clampf(spd * 0.45, 3.0, 9.0)
	knock_velocity.y = maxf(knock_velocity.y, 2.5)
	is_free_falling = true
	if audio and audio.playing:
		audio.stop()

func _ready() -> void:
	add_to_group("water_ripple_objects")
	audio = AudioStreamPlayer3D.new()
	audio.stream = SFX.make_drone_loop()
	audio.bus = SFX.BUS_SFX
	audio.volume_db = -16.0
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
		water_particles.amount = 90
		water_particles.lifetime = 2.6
		water_particles.fixed_fps = 30
		water_particles.interpolate = true
		# Akis ~10 m uzanir; varsayilan (+-4 m) gorunurluk kutusu disindaki
		# parcaciklar kirpiliyordu (aci/mesafeye gore akis kayboluyordu).
		water_particles.visibility_aabb = AABB(Vector3(-12.0, -12.0, -12.0), Vector3(24.0, 24.0, 24.0))
		var pmat := ParticleProcessMaterial.new()
		pmat.direction = Vector3(0, 0, -1)
		pmat.spread = 0.12
		pmat.initial_velocity_min = 8.0
		pmat.initial_velocity_max = 10.0
		pmat.gravity = Vector3(0, -9.8, 0)
		pmat.scale_min = 0.7
		pmat.scale_max = 1.2
		water_particles.process_material = pmat
		var drop_mesh := SphereMesh.new()
		drop_mesh.radius = 0.035
		drop_mesh.height = 0.07
		drop_mesh.material = wmat
		water_particles.draw_pass_1 = drop_mesh
		add_child(water_particles)

		# Kamera açısını biraz öne (aşağıya) eğ, konumunu öne al ve görüş alanını daralt
		if camera:
			camera.position = Vector3(0.0, 0.5038215, -0.144)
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
			battery_bar.custom_minimum_size = Vector2(180, 20)
			battery_bar.modulate = Color(0.2, 0.9, 0.3)
			battery_bar.position = Vector2(28, 168)
			var bicon := UIIcons.make_texture_rect("stamina", Vector2(18, 18))
			bicon.position = Vector2(-24, -2)
			battery_bar.add_child(bicon)
			hud_node.add_child(battery_bar)
		if water_bar == null:
			water_bar = ProgressBar.new()
			water_bar.name = "WaterBar"
			water_bar.max_value = 100.0
			water_bar.value = water
			water_bar.custom_minimum_size = Vector2(180, 20)
			water_bar.modulate = Color(0.2, 0.5, 1.0)
			water_bar.position = Vector2(28, 194)
			var wicon := UIIcons.make_texture_rect("thirst", Vector2(18, 18))
			wicon.position = Vector2(-24, -2)
			water_bar.add_child(wicon)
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

	# Pervaneler yalnızca bir kez kurulur; bu fonksiyon her karede
	# çağrılabildiği için korumasız bırakılırsa sahneye yüzlerce
	# kopya mesh eklenirdi.
	if not propellers.is_empty():
		return
	var prop_mat := StandardMaterial3D.new()
	prop_mat.albedo_color = Color(0.1, 0.1, 0.14, 0.45)
	prop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	prop_mat.roughness = 0.4
	# İnce kutu yerine yarı saydam disk: hızlı dönüşte titremeyen pervane bulanıklığı
	var prop_mesh := CylinderMesh.new()
	prop_mesh.top_radius = 0.24
	prop_mesh.bottom_radius = 0.24
	prop_mesh.height = 0.015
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

func interact_hint() -> String:
	if is_controlled or battery <= 1.0:
		return ""
	return LanguageManager.t("hint.drone")

func interact_with_player(player: CharacterBody3D) -> void:
	if is_controlled or battery <= 1.0:
		return
	controller_player = player
	is_controlled = true
	is_landing = false
	player.set_drone_mode(true)
	if camera:
		camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if audio and not audio.playing:
		audio.play()
	var crosshair := get_node_or_null("Crosshair")
	if crosshair:
		crosshair.visible = false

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
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if controller_player:
		controller_player.set_drone_mode(false)
		controller_player.camera.current = true
		controller_player = null

func _get_aim_point() -> Vector3:
	# Mouse ile kamera hareketi aynı karede değiştiğinde eski ray sonucunu
	# kullanmamak için fizik ray'ini hemen yenile.
	if raycast:
		raycast.force_raycast_update()
	if raycast and raycast.is_colliding():
		return raycast.get_collision_point()
	if camera:
		return camera.global_position - camera.global_transform.basis.z * 30.0
	return global_position - global_transform.basis.z * 30.0

func _get_fire_target(aim_point: Vector3, nozzle_pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	if not camera:
		return null
	var aim_dir := (aim_point - camera.global_position).normalized()
	for n in GroupCache.nodes_in_group(get_tree(), "fires", 0.15):
		if not (n is Node3D) or not n.has_method("extinguish"):
			continue
		var fire := n as Node3D
		if not fire.visible:
			continue
		var to_fire := fire.global_position - camera.global_position
		var depth := to_fire.dot(aim_dir)
		if depth <= 0.0 or depth > 20.0:
			continue
		var closest := camera.global_position + aim_dir * depth
		var miss := fire.global_position.distance_to(closest)
		if miss <= 1.6 and nozzle_pos.distance_to(fire.global_position) <= 12.0:
			if miss < best_score:
				best_score = miss
				best = fire
	return best

func _unhandled_input(event: InputEvent) -> void:
	if not is_controlled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mx: float = clampf(event.relative.x, -35.0, 35.0)
		var my: float = clampf(event.relative.y, -35.0, 35.0)
		rotate_y(-mx * mouse_sensitivity)
		camera.rotate_x(-my * mouse_sensitivity * 0.9)
		camera.rotation.x = clampf(camera.rotation.x, deg_to_rad(-70.0), deg_to_rad(45.0))
	if InputBindings.event_is("interact", event):
		_exit_drone()
		get_viewport().set_input_as_handled()

func _water_flight_time(from_pos: Vector3, to_pos: Vector3, speed: float) -> float:
	var dist := from_pos.distance_to(to_pos)
	var t := dist / maxf(speed, 0.1)
	# Yakin hedeflerde de okunur bir ark icin biraz sure ekle
	if dist < 4.0:
		t = maxf(t, 0.35)
	return clampf(t, 0.2, 2.2)

func _water_launch_velocity(from_pos: Vector3, to_pos: Vector3, speed: float = 10.0) -> Vector3:
	var diff := to_pos - from_pos
	var horiz := Vector3(diff.x, 0.0, diff.z)
	var dist := horiz.length()
	var t := _water_flight_time(from_pos, to_pos, speed)
	# Hedef noktaya tam dusmesi icin balistik hiz (yercekimi = -9.8)
	var vy := (diff.y + 0.5 * 9.8 * t * t) / t
	if dist < 0.05:
		var fwd := camera.global_transform.basis.z if camera else global_transform.basis.z
		var forward := -fwd
		return forward.normalized() * speed * 0.5 + Vector3.UP * maxf(vy, 2.0)
	var horiz_dir := horiz.normalized()
	var horiz_speed := dist / t
	return horiz_dir * horiz_speed + Vector3.UP * vy

## Su jeti en fazla ~10 m ileri gider, sonra egimli bir yayla zemine duser.
func _get_water_landing_point(nozzle_pos: Vector3, aim_override: Variant = null) -> Vector3:
	var aim: Vector3 = _get_aim_point() if aim_override == null else aim_override
	var to_aim := aim - nozzle_pos
	var flat := Vector3(to_aim.x, 0.0, to_aim.z)
	var aim_dist := flat.length()
	if aim_dist < 0.01:
		var fwd := camera.global_transform.basis.z if camera else global_transform.basis.z
		var fwd_neg := -fwd
		flat = Vector3(fwd_neg.x, 0.0, fwd_neg.z)
		aim_dist = 10.0
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	else:
		flat = flat.normalized()
	var reach := clampf(aim_dist, 1.0, 10.0)
	var land := nozzle_pos + flat * reach
	# Suyun dustugu noktayi zemine indir (varsa arazi yuksekligi, yoksa raycast)
	var world := get_parent()
	if world and world.has_method("_get_height"):
		land.y = world._get_height(land.x, land.z)
	else:
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(land + Vector3.UP * 30.0, land + Vector3.DOWN * 30.0)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if hit:
			land = hit.position
		else:
			land.y = nozzle_pos.y - 0.5
	return land

## Suyun değdiği zeminde bir süre kalan ıslak leke oluşturur.
func _spawn_wet_patch(pos: Vector3) -> void:
	if _wet_mesh == null:
		_wet_mesh = PlaneMesh.new()
		_wet_mesh.size = Vector2(1.0, 1.0)
	# Ayni anda en fazla 10 islak leke tut (performans)
	while _wet_patches.size() >= 8:
		var old = _wet_patches.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var patch := MeshInstance3D.new()
	patch.mesh = _wet_mesh
	var s := randf_range(1.0, 1.7)
	patch.scale = Vector3(s, 1.0, s)
	var mat := ShaderMaterial.new()
	mat.shader = WET_SHADER
	patch.material_override = mat
	var parent := get_parent()
	if parent:
		parent.add_child(patch)
	else:
		get_tree().current_scene.add_child(patch)
	patch.global_position = pos + Vector3(0.0, 0.03, 0.0)
	patch.rotation.y = randf_range(0.0, TAU)
	_wet_patches.append(patch)
	var tw := patch.create_tween()
	tw.tween_interval(3.0)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("wet_alpha", v), 1.0, 0.0, 2.0)
	tw.tween_callback(func() -> void:
		_wet_patches.erase(patch)
		if is_instance_valid(patch):
			patch.queue_free()
	)

func _physics_process(delta: float) -> void:
	if is_controlled or is_landing:
		for p in propellers:
			p.rotate_y(delta * 28.0)

	var world := get_parent()
	var underwater := false
	if world and world.has_method("_is_in_lake"):
		underwater = world._is_in_lake(global_position.x, global_position.z) and global_position.y < -0.35
	if underwater and is_controlled:
		_exit_drone()
	if underwater:
		# Su altında çalışamaz, tabana düşer
		velocity = velocity.lerp(Vector3(0.0, -2.0, 0.0), clampf(delta * 2.0, 0.0, 1.0))
		move_and_slide()
		return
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
				var wl := RichTextLabel.new()
				wl.name = "WarningLabel"
				wl.fit_content = true
				wl.scroll_active = false
				UIIcons.set_rich_text(wl, _tr("drone.warning"), 18)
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
		if InputBindings.move_pressed("move_forward"):
			input_dir.y -= 1.0
		if InputBindings.move_pressed("move_back"):
			input_dir.y += 1.0
		# A/D: sola-saga donus
		if InputBindings.move_pressed("move_left"):
			rotate_y(deg_to_rad(75.0) * delta)
		if InputBindings.move_pressed("move_right"):
			rotate_y(-deg_to_rad(75.0) * delta)

		var horiz := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized() * fly_speed
		var vert := 0.0
		if InputBindings.is_pressed("drone_up") or Input.is_key_pressed(KEY_SPACE):
			vert += vertical_speed
		if InputBindings.is_pressed("drone_down") or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_C):
			vert -= vertical_speed

		var target_vel := Vector3(horiz.x, vert, horiz.z)
		velocity = velocity.lerp(target_vel, clampf(delta * 4.5, 0.0, 1.0))
		move_and_slide()
		if get_slide_collision_count() > 0:
			_push_colliders()

		var spraying := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and water > 0.0
		var nozzle_pos := to_global(Vector3(0.0, -0.05, -0.48))
		var aim_point := _get_aim_point()
		var land_point := Vector3.ZERO
		var launch_vel := Vector3.ZERO
		if spraying:
			var fire_target := _get_fire_target(aim_point, nozzle_pos)
			if fire_target:
				# Ateş collider'ı ray tarafından kaçırılırsa bile imlecin hedeflediği
				# ateşin merkezine suyu yönlendir.
				aim_point = fire_target.global_position + Vector3.UP * 0.35
			water = maxf(water - delta * water_use_per_second, 0.0)
			_update_water_ui()
			land_point = _get_water_landing_point(nozzle_pos, aim_point)
			launch_vel = _water_launch_velocity(nozzle_pos, land_point, 12.0)
			_wet_timer -= delta
			if _wet_timer <= 0.0 and land_point.distance_to(_last_wet_pos) > 0.7:
				_wet_timer = 0.5
				_last_wet_pos = land_point
				_spawn_wet_patch(land_point)

		if water_particles:
			water_particles.emitting = spraying
			if spraying:
				water_particles.global_position = nozzle_pos
				if launch_vel.length_squared() > 0.001:
					var dir := launch_vel.normalized()
					var up := Vector3.UP
					if absf(dir.dot(up)) > 0.98:
						up = Vector3.FORWARD
					water_particles.basis = Basis.looking_at(dir, up)
				var pmat := water_particles.process_material as ParticleProcessMaterial
				if pmat:
					pmat.direction = Vector3(0, 0, -1)
					pmat.spread = 0.12
					var spd := maxf(launch_vel.length(), 1.0)
					pmat.initial_velocity_min = spd * 0.98
					pmat.initial_velocity_max = spd * 1.04
					pmat.gravity = Vector3(0, -9.8, 0)

		# Duz beam yerine hedefe dogru kisa bir baslangic gostergesi
		if water_beam:
			water_beam.visible = spraying
			if spraying:
				var cam_fwd := camera.global_transform.basis.z if camera else global_transform.basis.z
				var beam_dir := launch_vel.normalized() if launch_vel.length_squared() > 0.001 else -cam_fwd
				var beam_len: float = minf(nozzle_pos.distance_to(land_point), 1.2)
				var beam_end := nozzle_pos + beam_dir * beam_len
				water_beam.global_position = (nozzle_pos + beam_end) * 0.5
				var bup := Vector3.UP
				if absf(beam_dir.dot(bup)) > 0.98:
					bup = Vector3.FORWARD
				water_beam.basis = Basis.looking_at(beam_dir, bup)
				water_beam.scale = Vector3(0.7, 0.7, maxf(beam_len, 0.1))

		var hit := spraying and raycast.is_colliding()
		var collider := raycast.get_collider() if hit else null
		# Su menzili ~10 m: daha uzaktaki hedeflere su yetismez (yatay mesafe)
		if hit:
			var hp := raycast.get_collision_point()
			if Vector2(hp.x - nozzle_pos.x, hp.z - nozzle_pos.z).length() > 10.0:
				hit = false
				collider = null
		# Drondan su sikmamasi icin kendi kendine carpmayi engelle
		if collider and (collider == self or (collider is Node and self.is_ancestor_of(collider))):
			hit = false
			collider = null

		if water_interact_cooldown > 0.0:
			water_interact_cooldown -= delta

		var hit_point := land_point
		var extinguished_any := false
		if spraying:
			# Once gercek carpisma noktasini, yoksa suyun balistik inis noktasini kullan.
			hit_point = raycast.get_collision_point() if hit else land_point
			for n in GroupCache.nodes_in_group(get_tree(), "fires", 0.15):
				if n is Node3D and n.has_method("extinguish"):
					var hd := Vector2(n.global_position.x - hit_point.x, n.global_position.z - hit_point.z).length()
					var vd := absf(n.global_position.y - hit_point.y)
					if hd <= fire_hit_radius and vd <= 2.0:
						var was_ext := bool(n.get("is_extinguished"))
						n.extinguish(delta * fire_extinguish_per_second)
						extinguished_any = true
						if not was_ext and bool(n.get("is_extinguished")) and not n.has_meta("drone_rewarded"):
							n.set_meta("drone_rewarded", true)
							_on_fire_extinguished_reward()

		if hit and collider:
			if not extinguished_any and collider.has_method("extinguish"):
				collider.extinguish(delta * fire_extinguish_per_second)
				extinguished_any = true

			if not extinguished_any:
				if collider.has_method("hit_by_projectile"):
					collider.hit_by_projectile(hit_point)
				elif collider.has_method("interact") and water_interact_cooldown <= 0.0:
					collider.interact()
					water_interact_cooldown = 0.6
				elif collider is RigidBody3D:
					var fwd := camera.global_transform.basis.z if camera else global_transform.basis.z
					var dir := launch_vel.normalized() if launch_vel.length_squared() > 0.001 else -fwd.normalized()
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
	elif is_free_falling or knock_velocity.length_squared() > 0.05:
		knock_velocity.y -= 9.8 * delta
		knock_velocity.x = move_toward(knock_velocity.x, 0.0, 8.0 * delta)
		knock_velocity.z = move_toward(knock_velocity.z, 0.0, 8.0 * delta)
		velocity = knock_velocity
		move_and_slide()
		if get_slide_collision_count() > 0:
			_push_colliders()
		if is_on_floor():
			knock_velocity = Vector3.ZERO
			velocity = Vector3.ZERO
			is_free_falling = false
	if not is_controlled and global_position.distance_to(charging_pod_pos) < 1.8 and battery < 100.0:
		battery = minf(battery + delta * 25.0, 100.0)
		_update_battery_ui()
	if warning_label:
		warning_label.visible = is_controlled and battery <= 10.0
	if is_controlled:
		_update_fire_counter_ui()
	elif _fire_counter_label != null and is_instance_valid(_fire_counter_label):
		_fire_counter_label.visible = false
	if world and world.has_method("_is_in_water") and world._is_in_water(global_position.x, global_position.z) and global_position.y < 2.0 and water < 100.0:
		water = minf(water + delta * 35.0, 100.0)
		_update_water_ui()


func _ensure_fire_counter_label() -> void:
	if _fire_counter_label != null and is_instance_valid(_fire_counter_label):
		return
	if hud_node == null:
		return
	_fire_counter_label = Label.new()
	_fire_counter_label.name = "FireCounterLabel"
	_fire_counter_label.position = Vector2(28, 225)
	_fire_counter_label.add_theme_font_size_override("font_size", 14)
	_fire_counter_label.modulate = Color(1.0, 0.85, 0.55, 0.95)
	hud_node.add_child(_fire_counter_label)
	_update_fire_counter_ui()

func _update_fire_counter_ui() -> void:
	_ensure_fire_counter_label()
	if _fire_counter_label == null:
		return
	var active := 0
	for n in GroupCache.nodes_in_group(get_tree(), "fires", 0.3):
		if is_instance_valid(n) and not bool(n.get("is_extinguished")):
			active += 1
	_fire_counter_label.text = "Yangın: %d | Söndürülen: %d" % [active, fires_extinguished_count]
	_fire_counter_label.visible = is_controlled

func _on_fire_extinguished_reward() -> void:
	fires_extinguished_count += 1
	_update_fire_counter_ui()
	# Kısa ödül: odun/kaynak yerine küçük bir geri bildirim + para ödülü (varsa)
	var player = controller_player
	var world := get_parent()
	if player and player.has_method("add_money"):
		player.add_money(5)
	elif world and world.has_method("add_money"):
		world.add_money(5)
	if player and player.has_method("_show_toast"):
		player._show_toast("Yangın söndürüldü! +5")
