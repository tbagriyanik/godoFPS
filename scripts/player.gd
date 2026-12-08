extends CharacterBody3D

const Models := preload("res://scripts/models.gd")
const NPC_INTERACT_GROUPS := ["girl_npc", "gul_npc", "merchant"]

@export var speed: float = 6.0
var move_speed_mult: float = 1.0
var stone_power_mult: float = 1.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.0025
@export var interact_distance: float = 3.5
@export var bag_capacity: int = 30
@export var pickup_radius: float = 1.4
@export var water_damage_depth: float = 1.0
@export var grab_distance: float = 5.0
@export var grab_force: float = 60.0
@export var grab_damping: float = 8.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var raycast: RayCast3D = $Head/Camera3D/RayCast3D
@onready var interact_label: Label = get_node_or_null("../HUD/InteractLabel")

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var in_drone: bool = false
var meat_count: int = 0
const MEAT_SPOIL_HOURS: float = 24.0
var meat_spoil_queue: Array[float] = [] # her çiğ et için bozulma anı (oyun saati)
var wood_count: int = 0
var arrow_count: int = 0
var fruit_count: int = 0
var potato_count: int = 0
var corn_count: int = 0
var meal_count: int = 0
var apple_count: int = 0
var weapon_mode: int = 1 # 1 = Taş, 2 = Ok, 3 = Arbalet
var has_crossbow: bool = false
var money: int = 0
var armor_level: int = 0 # 0=yok, 1=%15, 2=%30, 3=%45 hasar azaltma
var armor_durability: float = 0.0
const ARMOR_MAX_DURABILITY := 100.0
var health: float = 80.0
@export var max_stamina: float = 100.0
var stamina: float = 100.0
var throw_cooldown: float = 0.45
var cooldown_timer: float = 0.0
var is_charging: bool = false
var charge_time: float = 0.0
var cooked_meat_count: int = 0
var dried_meat_count: int = 0
var _step_audio: AudioStreamPlayer
var _step_dist: float = 0.0
var _wet_feet_timer: float = 0.0
var _footprint_timer: float = 0.0
var _last_footprint_pos: Vector3 = Vector3.ZERO
var _eat_audio: AudioStreamPlayer = null
var _water_splash_audio: AudioStreamPlayer = null
var _switch_audio: AudioStreamPlayer = null
var hotbar_assign: Dictionary = {"fruit_count": 4, "apple_count": 5}
var _hotbar_labels: Array = []
var _hotbar_panels: Array = []
var _hotbar_key_labels: Array = []

var health_bar: ProgressBar
var armor_bar: ProgressBar
var stamina_bar: ProgressBar
var bag_bar: ProgressBar
var hunger: float = 100.0
var _survival_warn_cd: float = 0.0
var _damage_vignette: ColorRect = null
var _damage_vignette_alpha: float = 0.0
var _mine_pickaxe: Node3D = null
var _mine_headlamp: SpotLight3D = null
var in_mine_mode: bool = false
var poison_timer: float = 0.0
var _poison_label: Label = null
var _poison_vignette: ColorRect = null
var _poison_effect_time: float = 0.0
var _pickaxe_swing: float = 0.0

func apply_mine_poison(seconds: float = 60.0) -> void:
	if poison_timer <= 0.0:
		poison_timer = seconds
	_show_toast(_tr("player.poison_warning"))

func clear_mine_poison() -> void:
	poison_timer = 0.0
	if _poison_label:
		_poison_label.visible = false
	if _poison_vignette:
		_poison_vignette.visible = false
	_poison_effect_time = 0.0

func set_mine_mode(enabled: bool) -> void:
	in_mine_mode = enabled
	if not enabled:
		clear_mine_poison()
	if camera == null:
		return
	if enabled:
		if _mine_headlamp == null:
			_mine_headlamp = SpotLight3D.new()
			_mine_headlamp.name = "MineHeadlamp"
			_mine_headlamp.light_color = Color(1.0, 0.95, 0.82)
			_mine_headlamp.light_energy = 3.2
			_mine_headlamp.spot_range = 24.0
			_mine_headlamp.spot_angle = 42.0
			_mine_headlamp.position = Vector3(0.0, 0.15, -0.1)
			camera.add_child(_mine_headlamp)
		_mine_headlamp.visible = true
		if _mine_pickaxe == null:
			_mine_pickaxe = Node3D.new()
			_mine_pickaxe.name = "MinePickaxe"
			_mine_pickaxe.position = Vector3(0.38, -0.32, -0.55)
			_mine_pickaxe.rotation_degrees = Vector3(0.0, 15.0, 0.0)
			var h_mat := StandardMaterial3D.new()
			h_mat.albedo_color = Color(0.45, 0.28, 0.14)
			var m_mat := StandardMaterial3D.new()
			m_mat.albedo_color = Color(0.65, 0.68, 0.72)
			m_mat.metallic = 0.85
			m_mat.roughness = 0.3
			var handle := MeshInstance3D.new()
			var hm := BoxMesh.new(); hm.size = Vector3(0.04, 0.48, 0.04); hm.material = h_mat
			handle.mesh = hm
			_mine_pickaxe.add_child(handle)
			var head := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.045
			pm.bottom_radius = 0.005
			pm.height = 0.3
			pm.material = m_mat
			head.mesh = pm; head.position = Vector3(0.12, 0.28, 0.0)
			_mine_pickaxe.add_child(head)
			camera.add_child(_mine_pickaxe)
		_mine_pickaxe.visible = true
	else:
		if _mine_headlamp:
			_mine_headlamp.visible = false
		if _mine_pickaxe:
			_mine_pickaxe.visible = false
	_sync_weapon_view()
	_update_bag_ui()
var thirst: float = 100.0
var hunger_bar: ProgressBar = null
var thirst_bar: ProgressBar = null
const FOOD_HUNGER := {"meat": 20.0, "cooked": 45.0, "dried": 30.0, "fruit": 15.0, "apple": 15.0, "potato": 20.0, "corn": 20.0, "meal": 45.0}

var _footstep_sounds: Array[AudioStreamPlayer] = []
var _toast_label: Label = null
var _toast_timer: float = 0.0
var is_underwater: bool = false
var _underwater_overlay: ColorRect = null
var _bubble_particles: GPUParticles3D = null
var _pickup_area: Area3D = null

var _grabbed: RigidBody3D = null
var _grabbed_drone: Node3D = null
var _grab_target: Vector3 = Vector3.ZERO
var _grab_label: Label = null
var _arrow_pickup_cooldown: float = 0.0
var _drone: Node3D = null
var _bow: Node3D = null
var _crossbow: Node3D = null
var _is_zoomed: bool = false
var _base_fov: float = 75.0
const FALL_SAFE_HEIGHT := 4.5
const FALL_DAMAGE_PER_M := 8.0
var _falling := false
var _fall_peak_y := 0.0

# Dokunmatik kontrol girdisi (touch_controls.gd doldurur)
var touch_move := Vector2.ZERO      # x: sağ +, y: ileri +
var touch_look := Vector2.ZERO      # birikmiş bakış deltası (piksel)
var touch_jump := false

# Renk körü dostu HUD renkleri
const CB_HEALTH := Color(0.25, 0.55, 0.95)
const CB_STAMINA := Color(0.95, 0.7, 0.15)
const CB_BAG := Color(0.65, 0.4, 0.9)
const HUD_HEALTH := Color(0.95, 0.2, 0.2)
const HUD_STAMINA := Color(0.2, 0.85, 0.35)
const HUD_BAG := Color(0.95, 0.55, 0.15)
var colorblind_mode: bool = false

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _refresh_ui_texts() -> void:
	if _grab_label and _grab_label.visible:
		_grab_label.text = _tr("grab.label")
	if interact_label:
		interact_label.text = _tr("hud.interact")
	_update_bag_ui()

func _style_hud_bar(bar: ProgressBar, fill_color: Color, height: int = 20) -> void:
	if bar == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.03, 0.06, 0.72)
	bg.corner_radius_top_left = 5
	bg.corner_radius_top_right = 5
	bg.corner_radius_bottom_left = 5
	bg.corner_radius_bottom_right = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.corner_radius_top_left = 5
	fill.corner_radius_top_right = 5
	fill.corner_radius_bottom_left = 5
	fill.corner_radius_bottom_right = 5
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.custom_minimum_size.y = height

func _ready() -> void:
	_drone = get_node_or_null("../Drone") as Node3D
	var hud := get_node_or_null("../HUD")
	if hud:
		if hud.get_node_or_null("HealthBar") == null:
			var health_icon := Label.new()
			health_icon.name = "HealthIcon"
			health_icon.text = "❤"
			health_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			health_icon.offset_left = -244
			health_icon.offset_top = 14
			health_icon.offset_right = -222
			health_icon.offset_bottom = 38
			health_icon.add_theme_font_size_override("font_size", 16)
			hud.add_child(health_icon)
			health_bar = ProgressBar.new()
			health_bar.name = "HealthBar"
			health_bar.max_value = 100.0
			health_bar.value = health
			health_bar.custom_minimum_size = Vector2(200, 20)
			health_bar.modulate = Color(0.95, 0.2, 0.2)
			health_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			health_bar.offset_left = -220
			health_bar.offset_top = 16
			health_bar.offset_right = -20
			health_bar.offset_bottom = 36
			hud.add_child(health_bar)
			var health_val_lbl := Label.new()
			health_val_lbl.name = "HealthVal"
			health_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			health_val_lbl.offset_left = -220
			health_val_lbl.offset_top = 14
			health_val_lbl.offset_right = -20
			health_val_lbl.offset_bottom = 38
			health_val_lbl.add_theme_font_size_override("font_size", 13)
			health_val_lbl.modulate = Color(1, 1, 1, 0.85)
			hud.add_child(health_val_lbl)
		else:
			health_bar = hud.get_node("HealthBar") as ProgressBar
		if hud.get_node_or_null("ArmorBar") == null:
			armor_bar = ProgressBar.new()
			armor_bar.name = "ArmorBar"
			armor_bar.max_value = ARMOR_MAX_DURABILITY
			armor_bar.value = armor_durability
			armor_bar.show_percentage = false
			armor_bar.custom_minimum_size = Vector2(200, 7)
			armor_bar.modulate = Color(0.18, 0.55, 1.0)
			armor_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			armor_bar.offset_left = -220
			armor_bar.offset_top = 5
			armor_bar.offset_right = -20
			armor_bar.offset_bottom = 12
			hud.add_child(armor_bar)
			var armor_icon := Label.new()
			armor_icon.name = "ArmorIcon"
			armor_icon.text = "🛡"
			armor_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			armor_icon.offset_left = -244
			armor_icon.offset_top = 4
			armor_icon.offset_right = -222
			armor_icon.offset_bottom = 28
			armor_icon.add_theme_font_size_override("font_size", 14)
			armor_icon.modulate = Color(0.18, 0.55, 1.0, 0.9)
			hud.add_child(armor_icon)
			var armor_val_lbl := Label.new()
			armor_val_lbl.name = "ArmorVal"
			armor_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			armor_val_lbl.offset_left = -220
			armor_val_lbl.offset_top = 4
			armor_val_lbl.offset_right = -20
			armor_val_lbl.offset_bottom = 28
			armor_val_lbl.add_theme_font_size_override("font_size", 13)
			armor_val_lbl.modulate = Color(1, 1, 1, 0.85)
			hud.add_child(armor_val_lbl)
		else:
			armor_bar = hud.get_node("ArmorBar") as ProgressBar
		if hud.get_node_or_null("BagBar") == null:
			var bag_icon := Label.new()
			bag_icon.name = "BagIcon"
			bag_icon.text = "🎒"
			bag_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			bag_icon.offset_left = -244
			bag_icon.offset_top = 42
			bag_icon.offset_right = -222
			bag_icon.offset_bottom = 66
			bag_icon.add_theme_font_size_override("font_size", 16)
			hud.add_child(bag_icon)
			bag_bar = ProgressBar.new()
			bag_bar.name = "BagBar"
			bag_bar.max_value = float(bag_capacity)
			bag_bar.value = _bag_load()
			bag_bar.custom_minimum_size = Vector2(200, 20)
			bag_bar.modulate = Color(0.95, 0.55, 0.15)
			bag_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			bag_bar.offset_left = -220
			bag_bar.offset_top = 44
			bag_bar.offset_right = -20
			bag_bar.offset_bottom = 64
			hud.add_child(bag_bar)
			var bag_val_lbl := Label.new()
			bag_val_lbl.name = "BagVal"
			bag_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			bag_val_lbl.offset_left = -220
			bag_val_lbl.offset_top = 42
			bag_val_lbl.offset_right = -20
			bag_val_lbl.offset_bottom = 66
			bag_val_lbl.add_theme_font_size_override("font_size", 13)
			bag_val_lbl.modulate = Color(1, 1, 1, 0.85)
			hud.add_child(bag_val_lbl)
		else:
			bag_bar = hud.get_node("BagBar") as ProgressBar
		if hud.get_node_or_null("StaminaBar") == null:
			stamina_bar = ProgressBar.new()
			stamina_bar.name = "StaminaBar"
			stamina_bar.max_value = max_stamina
			stamina_bar.value = stamina
			stamina_bar.custom_minimum_size = Vector2(200, 5)
			stamina_bar.show_percentage = false
			stamina_bar.modulate = Color(0.2, 0.85, 0.35)
			stamina_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			stamina_bar.offset_left = -220
			stamina_bar.offset_top = 70
			stamina_bar.offset_right = -20
			stamina_bar.offset_bottom = 75
			hud.add_child(stamina_bar)
			var stamina_icon := Label.new()
			stamina_icon.name = "StaminaIcon"
			stamina_icon.text = "⚡"
			stamina_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			stamina_icon.offset_left = -244
			stamina_icon.offset_top = 68
			stamina_icon.offset_right = -222
			stamina_icon.offset_bottom = 92
			stamina_icon.add_theme_font_size_override("font_size", 14)
			stamina_icon.modulate = Color(0.2, 0.85, 0.35, 0.9)
			hud.add_child(stamina_icon)
			var stamina_val_lbl := Label.new()
			stamina_val_lbl.name = "StaminaVal"
			stamina_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			stamina_val_lbl.offset_left = -220
			stamina_val_lbl.offset_top = 68
			stamina_val_lbl.offset_right = -20
			stamina_val_lbl.offset_bottom = 92
			stamina_val_lbl.add_theme_font_size_override("font_size", 13)
			stamina_val_lbl.modulate = Color(1, 1, 1, 0.85)
			hud.add_child(stamina_val_lbl)
		else:
			stamina_bar = hud.get_node("StaminaBar") as ProgressBar
		if hud.get_node_or_null("HungerBar") == null:
			hunger_bar = ProgressBar.new()
			hunger_bar.name = "HungerBar"
			hunger_bar.max_value = 100.0
			hunger_bar.value = hunger
			hunger_bar.custom_minimum_size = Vector2(200, 5)
			hunger_bar.show_percentage = false
			hunger_bar.modulate = Color(0.85, 0.5, 0.15)
			hunger_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			hunger_bar.offset_left = -220
			hunger_bar.offset_top = 78
			hunger_bar.offset_right = -20
			hunger_bar.offset_bottom = 83
			hud.add_child(hunger_bar)
			var hunger_icon := Label.new()
			hunger_icon.name = "HungerIcon"
			hunger_icon.text = "🍗"
			hunger_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			hunger_icon.offset_left = -244
			hunger_icon.offset_top = 76
			hunger_icon.offset_right = -222
			hunger_icon.offset_bottom = 100
			hunger_icon.add_theme_font_size_override("font_size", 14)
			hunger_icon.modulate = Color(0.85, 0.5, 0.15, 0.9)
			hud.add_child(hunger_icon)
			var hunger_val_lbl := Label.new()
			hunger_val_lbl.name = "HungerVal"
			hunger_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			hunger_val_lbl.offset_left = -220
			hunger_val_lbl.offset_top = 76
			hunger_val_lbl.offset_right = -20
			hunger_val_lbl.offset_bottom = 100
			hunger_val_lbl.add_theme_font_size_override("font_size", 13)
			hunger_val_lbl.modulate = Color(1, 1, 1, 0.85)
			hud.add_child(hunger_val_lbl)
		else:
			hunger_bar = hud.get_node("HungerBar") as ProgressBar
		if hud.get_node_or_null("DamageVignette") == null:
			_damage_vignette = ColorRect.new()
			_damage_vignette.name = "DamageVignette"
			_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
			_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_damage_vignette.visible = false
			var vsh := Shader.new()
			vsh.code = """shader_type canvas_item;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv) * 1.4142;
	float edge = smoothstep(0.45, 1.05, d);
	COLOR = vec4(0.85, 0.05, 0.05, edge * 0.85);
}"""
			var vmat := ShaderMaterial.new()
			vmat.shader = vsh
			_damage_vignette.material = vmat
			hud.add_child(_damage_vignette)
		else:
			_damage_vignette = hud.get_node("DamageVignette") as ColorRect
		if hud.get_node_or_null("PoisonVignette") == null:
			_poison_vignette = ColorRect.new()
			_poison_vignette.name = "PoisonVignette"
			_poison_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
			_poison_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_poison_vignette.visible = false
			var poison_shader := Shader.new()
			poison_shader.code = """shader_type canvas_item;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float edge = smoothstep(0.35, 1.0, length(uv) * 1.4142);
	COLOR = vec4(0.02, 0.8, 0.05, 0.16 + edge * 0.36);
}"""
			var poison_material := ShaderMaterial.new()
			poison_material.shader = poison_shader
			_poison_vignette.material = poison_material
			hud.add_child(_poison_vignette)
		else:
			_poison_vignette = hud.get_node("PoisonVignette") as ColorRect
		if hud.get_node_or_null("ThirstBar") == null:
			thirst_bar = ProgressBar.new()
			thirst_bar.name = "ThirstBar"
			thirst_bar.max_value = 100.0
			thirst_bar.value = thirst
			thirst_bar.custom_minimum_size = Vector2(200, 5)
			thirst_bar.show_percentage = false
			thirst_bar.modulate = Color(0.2, 0.55, 0.95)
			thirst_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			thirst_bar.offset_left = -220
			thirst_bar.offset_top = 86
			thirst_bar.offset_right = -20
			thirst_bar.offset_bottom = 91
			hud.add_child(thirst_bar)
			var thirst_icon := Label.new()
			thirst_icon.name = "ThirstIcon"
			thirst_icon.text = "💧"
			thirst_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			thirst_icon.offset_left = -244
			thirst_icon.offset_top = 84
			thirst_icon.offset_right = -222
			thirst_icon.offset_bottom = 108
			thirst_icon.add_theme_font_size_override("font_size", 14)
			thirst_icon.modulate = Color(0.2, 0.55, 0.95, 0.9)
			hud.add_child(thirst_icon)
			var thirst_val_lbl := Label.new()
			thirst_val_lbl.name = "ThirstVal"
			thirst_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			thirst_val_lbl.offset_left = -220
			thirst_val_lbl.offset_top = 84
			thirst_val_lbl.offset_right = -20
			thirst_val_lbl.offset_bottom = 108
			thirst_val_lbl.add_theme_font_size_override("font_size", 13)
			thirst_val_lbl.modulate = Color(1, 1, 1, 0.85)
			hud.add_child(thirst_val_lbl)
		else:
			thirst_bar = hud.get_node("ThirstBar") as ProgressBar
		_style_hud_bar(health_bar, Color(0.9, 0.16, 0.22, 0.95))
		_style_hud_bar(bag_bar, Color(0.95, 0.52, 0.12, 0.95))
		_style_hud_bar(stamina_bar, Color(0.18, 0.82, 0.32, 0.95), 6)
		_style_hud_bar(hunger_bar, Color(0.85, 0.45, 0.10, 0.95), 6)
		_style_hud_bar(thirst_bar, Color(0.16, 0.52, 0.95, 0.95), 6)

	_step_audio = AudioStreamPlayer.new()
	_step_audio.stream = SFX.make_footstep(99)
	_step_audio.volume_db = -10.0
	add_child(_step_audio)

	for s in [100, 101, 102, 200, 201, 202]:
		var fs := AudioStreamPlayer.new()
		fs.stream = SFX.make_footstep_variety(s)
		fs.volume_db = -11.0
		add_child(fs)
		_footstep_sounds.append(fs)

	_pickup_area = Area3D.new()
	_update_armor_ui()
	_pickup_area.name = "PickupArea"
	var pcol := CollisionShape3D.new()
	pcol.shape = SphereShape3D.new()
	pcol.shape.radius = pickup_radius
	_pickup_area.add_child(pcol)
	_pickup_area.body_entered.connect(_on_pickup_body_entered)
	add_child(_pickup_area)

	# Yeme sesi
	_eat_audio = AudioStreamPlayer.new()
	_eat_audio.stream = SFX.make_eat_sound()
	add_child(_eat_audio)

	# Su splash sesi
	_water_splash_audio = AudioStreamPlayer.new()
	_water_splash_audio.stream = SFX.make_water_splash()
	add_child(_water_splash_audio)

	# Silah değiştirme sesi
	_switch_audio = AudioStreamPlayer.new()
	_switch_audio.stream = SFX.make_switch_sound()
	_switch_audio.volume_db = -6.0
	add_child(_switch_audio)

	# Yay (bow) modeli - ok modunda görünür, kameraya bağlı (elde).
	_bow = Node3D.new()
	_bow.name = "Bow"
	_bow.position = Vector3(0.34, -0.30, -0.58)
	_bow.rotation_degrees = Vector3(-8.0, -18.0, 6.0)
	_bow.visible = (weapon_mode == 2)
	camera.add_child(_bow)

	var bow_mat := StandardMaterial3D.new()
	bow_mat.albedo_color = Color(0.42, 0.28, 0.14)
	bow_mat.roughness = 0.85
	var string_mat := StandardMaterial3D.new()
	string_mat.albedo_color = Color(0.92, 0.90, 0.82)
	string_mat.roughness = 0.7

	var upper := MeshInstance3D.new()
	var upper_mesh := CylinderMesh.new()
	upper_mesh.top_radius = 0.012
	upper_mesh.bottom_radius = 0.018
	upper_mesh.height = 0.42
	upper_mesh.material = bow_mat
	upper.mesh = upper_mesh
	upper.position = Vector3(0.0, 0.19, 0.05)
	upper.rotation.x = deg_to_rad(18.0)
	_bow.add_child(upper)

	var lower := MeshInstance3D.new()
	var lower_mesh := CylinderMesh.new()
	lower_mesh.top_radius = 0.018
	lower_mesh.bottom_radius = 0.012
	lower_mesh.height = 0.42
	lower_mesh.material = bow_mat
	lower.mesh = lower_mesh
	lower.position = Vector3(0.0, -0.19, 0.05)
	lower.rotation.x = deg_to_rad(-18.0)
	_bow.add_child(lower)

	var grip := MeshInstance3D.new()
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.02
	grip_mesh.bottom_radius = 0.02
	grip_mesh.height = 0.14
	grip_mesh.material = bow_mat
	grip.mesh = grip_mesh
	grip.position = Vector3(0.0, 0.0, 0.0)
	_bow.add_child(grip)

	var bow_string := MeshInstance3D.new()
	var string_mesh := CylinderMesh.new()
	string_mesh.top_radius = 0.003
	string_mesh.bottom_radius = 0.003
	string_mesh.height = 0.78
	string_mesh.material = string_mat
	bow_string.mesh = string_mesh
	bow_string.position = Vector3(0.0, 0.0, 0.12)
	_bow.add_child(bow_string)

	# Arbalet modeli - sadece boss odulunden sonra, 3. silah modunda gorunur
	_crossbow = Node3D.new()
	_crossbow.name = "Crossbow"
	_crossbow.position = Vector3(0.36, -0.32, -0.6)
	_crossbow.rotation_degrees = Vector3(-5.0, -15.0, 4.0)
	_crossbow.visible = false
	camera.add_child(_crossbow)

	var cb_stock_mat := StandardMaterial3D.new()
	cb_stock_mat.albedo_color = Color(0.3, 0.18, 0.08)
	cb_stock_mat.roughness = 0.8
	var cb_metal_mat := StandardMaterial3D.new()
	cb_metal_mat.albedo_color = Color(0.35, 0.35, 0.38)
	cb_metal_mat.metallic = 0.8
	cb_metal_mat.roughness = 0.4

	var stock := MeshInstance3D.new()
	var stock_mesh := BoxMesh.new()
	stock_mesh.size = Vector3(0.07, 0.09, 0.62)
	stock_mesh.material = cb_stock_mat
	stock.mesh = stock_mesh
	stock.position = Vector3(0.0, 0.0, 0.05)
	_crossbow.add_child(stock)

	var prod := MeshInstance3D.new()
	var prod_mesh := CylinderMesh.new()
	prod_mesh.top_radius = 0.015
	prod_mesh.bottom_radius = 0.015
	prod_mesh.height = 0.55
	prod_mesh.material = cb_metal_mat
	prod.mesh = prod_mesh
	prod.rotation.z = PI / 2.0
	prod.position = Vector3(0.0, 0.03, -0.18)
	_crossbow.add_child(prod)

	var cb_string := MeshInstance3D.new()
	var cb_string_mesh := CylinderMesh.new()
	cb_string_mesh.top_radius = 0.004
	cb_string_mesh.bottom_radius = 0.004
	cb_string_mesh.height = 0.5
	cb_string_mesh.material = string_mat
	cb_string.mesh = cb_string_mesh
	cb_string.rotation.z = PI / 2.0
	cb_string.position = Vector3(0.0, 0.03, -0.42)
	_crossbow.add_child(cb_string)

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
	_crossbow.add_child(stirrup)

	_base_fov = camera.fov
	_sync_weapon_view()

	_toast_label = Label.new()
	_toast_label.name = "ToastLabel"
	_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_label.offset_left = -260
	_toast_label.offset_right = -20
	_toast_label.offset_top = -60
	_toast_label.offset_bottom = -30
	_toast_label.custom_minimum_size = Vector2(240, 30)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_label.visible = false
	hud = get_node_or_null("../HUD")
	if hud:
		hud.add_child(_toast_label)

	_grab_label = Label.new()
	_grab_label.name = "GrabLabel"
	_grab_label.set_anchors_preset(Control.PRESET_CENTER)
	_grab_label.offset_top = 60
	_grab_label.custom_minimum_size = Vector2(200, 30)
	_grab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grab_label.add_theme_font_size_override("font_size", 16)
	_grab_label.modulate = Color(0.9, 0.9, 0.9, 0.0)
	_grab_label.visible = false
	if hud:
		hud.add_child(_grab_label)

	# Hotbar: 1-3 silah, 4-9 hızlı eşya (envanterden atanır), alt merkez
	var hotbar := HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.offset_left = -279
	hotbar.offset_right = 279
	hotbar.offset_top = -118
	hotbar.offset_bottom = -62
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar.add_theme_constant_override("separation", 4)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 9:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(56, 52)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.45)
		sb.set_corner_radius_all(6)
		slot.add_theme_stylebox_override("panel", sb)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(vb)
		var kl := Label.new()
		kl.text = str(i + 1)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 11)
		kl.modulate = Color(1.0, 1.0, 1.0, 0.65)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(kl)
		_hotbar_key_labels.append(kl)
		var cl := Label.new()
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_theme_font_size_override("font_size", 16)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(cl)
		hotbar.add_child(slot)
		_hotbar_labels.append(cl)
		_hotbar_panels.append(slot)
	if hud:
		hud.add_child(hotbar)

	_refresh_ui_texts()

const ITEM_WEIGHT_WOOD: float = 3.0
const ITEM_WEIGHT_ARROW: float = 0.25
const ITEM_WEIGHT_COOKED_MEAT: float = 0.5
const ITEM_WEIGHT_APPLE: float = 0.4

# Hızlı kullanım (hotbar 4-9) yalnızca yenebilir eşyalara açık
const HOTBAR_EDIBLE := {
	"meat_count": "meat",
	"cooked_meat_count": "cooked",
	"dried_meat_count": "dried",
	"fruit_count": "fruit",
	"apple_count": "apple",
	"potato_count": "potato",
	"corn_count": "corn",
	"meal_count": "meal",
}
const HOTBAR_ICONS := {
	"meat_count": "🍖",
	"cooked_meat_count": "🍗",
	"dried_meat_count": "🥩",
	"fruit_count": "🍎",
	"apple_count": "🍏",
	"potato_count": "🥔",
	"corn_count": "🌽",
	"meal_count": "🍲",
}
const HOTBAR_FOOD_ORDER: Array = ["meat_count", "cooked_meat_count", "dried_meat_count", "fruit_count", "apple_count", "potato_count", "corn_count", "meal_count"]

func _bag_load() -> float:
	return float(meat_count + dried_meat_count + fruit_count + potato_count + corn_count + meal_count) \
		+ float(cooked_meat_count) * ITEM_WEIGHT_COOKED_MEAT \
		+ float(wood_count) * ITEM_WEIGHT_WOOD \
		+ float(arrow_count) * ITEM_WEIGHT_ARROW \
		+ float(apple_count) * ITEM_WEIGHT_APPLE

func _update_bag_ui() -> void:
	var bag_label := get_node_or_null("../HUD/BagLabel") as Label
	if bag_label:
		var mode_str := _weapon_name()
		bag_label.text = _tr("hud.bag") % [int(_bag_load()), bag_capacity, mode_str]
	if bag_bar:
		bag_bar.max_value = float(bag_capacity)
		bag_bar.value = _bag_load()
	var bag_val := get_node_or_null("../HUD/BagVal") as Label
	if bag_val:
		bag_val.text = "%d/%d" % [int(_bag_load()), bag_capacity]
	var health_val := get_node_or_null("../HUD/HealthVal") as Label
	if health_val:
		health_val.text = "%d" % int(health)
	var armor_val := get_node_or_null("../HUD/ArmorVal") as Label
	if armor_val:
		armor_val.text = "%d" % int(armor_durability)
	var stamina_val := get_node_or_null("../HUD/StaminaVal") as Label
	if stamina_val:
		stamina_val.text = "%d" % int(stamina)
	var hunger_val := get_node_or_null("../HUD/HungerVal") as Label
	if hunger_val:
		hunger_val.text = "%d" % int(hunger)
	var thirst_val := get_node_or_null("../HUD/ThirstVal") as Label
	if thirst_val:
		thirst_val.text = "%d" % int(thirst)
	_update_hotbar()

func _weapon_name() -> String:
	if weapon_mode == 3:
		return _tr("item.crossbow")
	return _tr("item.stone") if weapon_mode == 1 else _tr("item.arrow")

func _can_carry(weight: float) -> bool:
	return _bag_load() + weight <= float(bag_capacity) + 0.0001

# --- Hotbar (hızlı kullanım) ---

func hotbar_slot_for(var_name: String) -> int:
	return int(hotbar_assign.get(var_name, 0))

func assign_hotbar(var_name: String, slot: int) -> void:
	# Aynı yuvayı kullanan eski atamayı ve bu eşyanın eski atamasını kaldır
	for k in hotbar_assign.keys():
		if int(hotbar_assign[k]) == slot or str(k) == var_name:
			hotbar_assign.erase(k)
	if slot >= 4 and slot <= 9:
		hotbar_assign[var_name] = slot
	_update_hotbar()

func _hotbar_var_for_slot(slot: int) -> String:
	for k in hotbar_assign.keys():
		if int(hotbar_assign[k]) == slot:
			return str(k)
	return ""

func _use_item_var(var_name: String) -> void:
	var kind: String = HOTBAR_EDIBLE.get(var_name, "")
	if kind == "":
		_show_toast(_tr("hotbar.unusable"))
		return
	if int(get(var_name)) <= 0:
		return
	eat_food(kind)
	_update_bag_ui()

func _use_hotbar_slot(slot: int) -> void:
	var v := _hotbar_var_for_slot(slot)
	if v != "":
		_use_item_var(v)

func _quick_use_food() -> void:
	for s in range(4, 10):
		var v := _hotbar_var_for_slot(s)
		if v != "" and int(get(v)) > 0:
			_use_item_var(v)
			return
	for v in HOTBAR_FOOD_ORDER:
		if int(get(v)) > 0:
			_use_item_var(v)
			return
	_show_toast(_tr("hotbar.none"))

func _update_hotbar() -> void:
	if _hotbar_labels.is_empty():
		return
	for i in 9:
		var key := i + 1
		var lbl: Label = _hotbar_labels[i]
		var panel: PanelContainer = _hotbar_panels[i]
		var key_lbl: Label = _hotbar_key_labels[i] if i < _hotbar_key_labels.size() else null
		var txt := ""
		var dim := false
		var gold := false
		var show_slot := true
		if key <= 3:
			# Silah slotlari: kucuk etiket tusu gosterir, icerikte rakam tekrari yok
			var action: String = ["weapon_stone", "weapon_arrow", "weapon_crossbow"][key - 1]
			if key_lbl:
				key_lbl.text = InputBindings.label_for(action)
			match key:
				1:
					txt = "🪨"
					gold = weapon_mode == 1
				2:
					txt = "🏹×%d" % arrow_count
					gold = weapon_mode == 2
				3:
					if has_crossbow:
						txt = "🏹"
						gold = weapon_mode == 3
					else:
						txt = "🔒"
						dim = true
		else:
			# Hizli esya slotlari: yalnizca dolu (atanmis ve adedi olan) olanlar gorunur
			if key_lbl:
				key_lbl.text = str(key)
			var v := _hotbar_var_for_slot(key)
			if v != "" and int(get(v)) > 0:
				txt = "%s×%d" % [HOTBAR_ICONS.get(v, "❓"), int(get(v))]
			else:
				show_slot = false
		lbl.text = txt
		if gold:
			lbl.modulate = Color(1.0, 0.85, 0.3)
		elif dim:
			lbl.modulate = Color(1.0, 1.0, 1.0, 0.35)
		else:
			lbl.modulate = Color(1.0, 1.0, 1.0)
		if panel:
			panel.visible = show_slot
			var sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
			if sb:
				sb.bg_color = Color(0.35, 0.28, 0.1, 0.6) if gold else Color(0.0, 0.0, 0.0, 0.45)

func _update_underwater_fx(_delta: float) -> void:
	var hud_node := get_node_or_null("../HUD")
	if _underwater_overlay == null and hud_node:
		_underwater_overlay = ColorRect.new()
		_underwater_overlay.name = "UnderwaterOverlay"
		_underwater_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_underwater_overlay.color = Color(0.05, 0.25, 0.45, 0.35)
		_underwater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_underwater_overlay.visible = false
		hud_node.add_child(_underwater_overlay)
	if _underwater_overlay:
		_underwater_overlay.visible = is_underwater

	if _bubble_particles == null and camera:
		_bubble_particles = GPUParticles3D.new()
		_bubble_particles.name = "UnderwaterBubbles"
		_bubble_particles.amount = 24
		_bubble_particles.lifetime = 1.6
		_bubble_particles.emitting = false
		_bubble_particles.local_coords = true
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.45, 0.25, 0.45)
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 20.0
		pm.initial_velocity_min = 0.25
		pm.initial_velocity_max = 0.8
		pm.gravity = Vector3(0, 0.9, 0)
		pm.scale_min = 0.4
		pm.scale_max = 1.0
		_bubble_particles.process_material = pm
		var bm := SphereMesh.new()
		bm.radius = 0.03
		bm.height = 0.06
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.8, 0.92, 1.0, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.material = mat
		_bubble_particles.draw_pass_1 = bm
		_bubble_particles.position = Vector3(0.0, -0.15, -0.6)
		camera.add_child(_bubble_particles)
	if _bubble_particles:
		_bubble_particles.emitting = is_underwater

	var bag_label := get_node_or_null("../HUD/BagLabel") as Label
	if bag_label:
		bag_label.text = _tr("hud.bag") % [int(_bag_load()), bag_capacity, _weapon_name()]
	if bag_bar:
		bag_bar.value = _bag_load()
	_update_hotbar()

func _spawn_wet_footprint(pos: Vector3) -> void:
	# Ayni noktaya ust uste iz birakma
	var flat := Vector2(pos.x - _last_footprint_pos.x, pos.z - _last_footprint_pos.z)
	if flat.length() < 0.4:
		return
	_last_footprint_pos = pos
	var world := get_parent()
	var y := pos.y
	if world and world.has_method("_get_height"):
		y = float(world._get_height(pos.x, pos.z))
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.18, 0.01, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.16, 0.22, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.2
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scene := get_tree().current_scene
	if scene == null:
		mi.queue_free()
		return
	scene.add_child(mi)
	# Sağ/sol ayak izi
	var side := 0.12 if (int(Time.get_ticks_msec() / 450) % 2 == 0) else -0.12
	var right := global_transform.basis.x.normalized()
	mi.global_position = Vector3(pos.x, y + 0.015, pos.z) + right * side
	mi.rotation.y = rotation.y
	var tw := mi.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(mi.queue_free)

func refresh_hud() -> void:
	_update_bag_ui()
	if health_bar:
		health_bar.value = health
	_update_armor_ui()
	if stamina_bar:
		stamina_bar.max_value = max_stamina
		stamina_bar.value = stamina

func _update_armor_ui() -> void:
	if armor_bar:
		armor_bar.max_value = ARMOR_MAX_DURABILITY
		armor_bar.value = armor_durability if armor_level > 0 else 0.0
		armor_bar.visible = armor_level > 0

func _report_event(kind: String) -> void:
	var w := get_parent()
	if w and w.has_method("report_event"):
		w.report_event(kind)

func _bag_full() -> bool:
	return _bag_load() >= bag_capacity

func _show_toast(text: String) -> void:
	if not _toast_label:
		return
	_toast_label.text = text
	_toast_label.visible = true
	_toast_label.modulate.a = 1.0
	_toast_timer = 3.0

func _on_pickup_body_entered(body: Node) -> void:
	if not is_instance_valid(body):
		return
	if body.is_in_group("pickup_meat"):
		if collect_meat(1):
			body.queue_free()
		return
	if body.is_in_group("arena_reward"):
		_collect_arena_reward(body)
		return

func _collect_arena_reward(body: Node) -> void:
	var kind := str(body.get_meta("reward_kind", ""))
	var amount := int(body.get_meta("reward_amount", 1))
	var weight: float = {"arrow": ITEM_WEIGHT_ARROW, "meat": 1.0, "cooked": ITEM_WEIGHT_COOKED_MEAT, "dried": 1.0, "fruit": 1.0}.get(kind, 0.0)
	if weight > 0.0 and not _can_carry(weight * float(amount)):
		_show_toast(_tr("toast.bag_full"))
		return
	match kind:
		"money":
			money += amount
			_show_toast(_tr("player.coin_toast") % amount)
		"heal":
			_apply_heal(float(amount))
			_show_toast(_tr("loot.heal") % amount)
		"arrow":
			collect_arrow_reward(amount)
			_show_toast(_tr("loot.got") % [amount, _tr("item.arrow")])
		"meat":
			collect_meat(amount)
			_show_toast(_tr("loot.got") % [amount, _tr("item.meat")])
		"cooked":
			collect_cooked_meat(amount)
			_show_toast(_tr("loot.got") % [amount, _tr("item.cooked")])
		"dried":
			collect_dried_meat(amount)
			_show_toast(_tr("loot.got") % [amount, _tr("item.dried")])
		"fruit":
			collect_fruit(amount)
			_show_toast(_tr("loot.got") % [amount, _tr("item.fruit")])
		_:
			return
	body.queue_free()

func collect_fruit(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry(float(amount)):
		_show_toast(_tr("toast.bag_full"))
		return false
	fruit_count += amount
	if amount > 0:
		_report_event("fruit")
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()
	return true

func collect_apple(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry(float(amount) * ITEM_WEIGHT_APPLE):
		_show_toast(_tr("toast.bag_full"))
		return false
	apple_count = maxi(apple_count + amount, 0)
	if amount > 0:
		_show_toast(_tr("loot.got") % [amount, _tr("item.apple")])
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()
	return true

func eat_fruit() -> void:
	if fruit_count <= 0 or health <= 0.0:
		return
	collect_fruit(-1)
	_apply_heal(10.0, Color(0.95, 0.7, 0.2))
	_add_hunger(FOOD_HUNGER["fruit"])
	if _eat_audio:
		_eat_audio.stream = SFX.make_eat_sound()
		_eat_audio.play()

func eat_food(kind: String) -> void:
	match kind:
		"meat":
			if meat_count <= 0:
				return
			collect_meat(-1)
			_apply_heal(10.0, Color(0.95, 0.6, 0.4))
			_add_hunger(FOOD_HUNGER["meat"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()
		"cooked":
			if cooked_meat_count <= 0:
				return
			cooked_meat_count -= 1
			_update_bag_ui()
			_apply_heal(40.0, Color(0.95, 0.5, 0.2))
			_add_hunger(FOOD_HUNGER["cooked"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()
		"dried":
			if dried_meat_count <= 0:
				return
			dried_meat_count -= 1
			_update_bag_ui()
			_apply_heal(25.0, Color(0.9, 0.65, 0.3))
			_add_hunger(FOOD_HUNGER["dried"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()
		"fruit":
			eat_fruit()
		"apple":
			if apple_count <= 0 or health <= 0.0:
				return
			collect_apple(-1)
			_apply_heal(10.0, Color(0.9, 0.25, 0.2))
			_add_hunger(FOOD_HUNGER["apple"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()
		"potato":
			if potato_count <= 0 or health <= 0.0:
				return
			potato_count -= 1
			_update_bag_ui()
			_apply_heal(12.0, Color(0.85, 0.75, 0.35))
			_add_hunger(FOOD_HUNGER["potato"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()
		"corn":
			if corn_count <= 0 or health <= 0.0:
				return
			corn_count -= 1
			_update_bag_ui()
			_apply_heal(12.0, Color(0.95, 0.85, 0.25))
			_add_hunger(FOOD_HUNGER["corn"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()
		"meal":
			if meal_count <= 0 or health <= 0.0:
				return
			meal_count -= 1
			_update_bag_ui()
			_apply_heal(35.0, Color(0.95, 0.7, 0.3))
			_add_hunger(FOOD_HUNGER["meal"])
			if _eat_audio:
				_eat_audio.stream = SFX.make_eat_sound()
				_eat_audio.play()

func _add_hunger(v: float) -> void:
	hunger = minf(hunger + v, 100.0)
	if hunger_bar:
		hunger_bar.value = hunger

func _apply_heal(amount: float, flash_color: Color = Color(0.2, 0.9, 0.35)) -> void:
	health = minf(health + amount, 100.0)
	refresh_hud()
	var hud := get_node_or_null("../HUD")
	if hud:
		var flash := ColorRect.new()
		flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash.color = Color(flash_color.r, flash_color.g, flash_color.b, 0.3)
		hud.add_child(flash)
		var tw := create_tween()
		tw.tween_property(flash, "color:a", 0.0, 0.5)
		tw.tween_callback(flash.queue_free)

func collect_meat(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry(float(amount)):
		_show_toast(_tr("toast.bag_full"))
		return false
	meat_count += amount
	if amount > 0:
		var gh := _game_hours()
		for i in amount:
			meat_spoil_queue.append(gh + MEAT_SPOIL_HOURS)
		_report_event("meat")
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()
	return true

func _game_hours() -> float:
	var w := get_parent()
	if w and "time_of_day" in w and "day_count" in w:
		return (float(w.day_count) - 1.0) * 24.0 + float(w.time_of_day) * 24.0
	return -1.0

func tick_meat_spoil(hours: float) -> void:
	if hours < 0.0:
		return
	# Tüketim/satış sonrası fazladan kalan kayıtları at (en eski önce gider)
	while meat_spoil_queue.size() > meat_count:
		meat_spoil_queue.pop_front()
	while meat_spoil_queue.size() < meat_count:
		meat_spoil_queue.append(hours + MEAT_SPOIL_HOURS)
	var spoiled := 0
	while not meat_spoil_queue.is_empty() and meat_spoil_queue[0] <= hours:
		meat_spoil_queue.pop_front()
		meat_count -= 1
		spoiled += 1
	if spoiled > 0:
		_show_toast(_tr("notice.meat_spoiled") % spoiled)
		_update_bag_ui()

func collect_wood(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry(float(amount) * ITEM_WEIGHT_WOOD):
		_show_toast(_tr("toast.bag_full"))
		return false
	wood_count += amount
	if amount > 0:
		_report_event("wood")
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()
	return true

func collect_cooked_meat(amount: int = 1) -> void:
	if amount > 0 and not _can_carry(float(amount) * ITEM_WEIGHT_COOKED_MEAT):
		_show_toast(_tr("toast.bag_full"))
		return
	cooked_meat_count += amount
	if amount > 0:
		_report_event("cooked")
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()

func collect_dried_meat(amount: int = 1) -> void:
	if amount > 0 and not _can_carry(float(amount)):
		_show_toast(_tr("toast.bag_full"))
		return
	dried_meat_count += amount
	if amount > 0:
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()

func craft_arrows() -> void:
	if wood_count >= 1:
		wood_count -= 1
		arrow_count += 3
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())

func collect_arrow_reward(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry(float(amount) * ITEM_WEIGHT_ARROW):
		_show_toast(_tr("toast.bag_full"))
		return false
	arrow_count += amount
	if amount > 0:
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()
	return true

func craft_dried_meat() -> void:
	if meat_count >= 2:
		meat_count -= 2
		dried_meat_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())

func cook_potato_meal() -> void:
	# Patates + mısır = sıcak yemek
	if potato_count >= 1 and corn_count >= 1:
		potato_count -= 1
		corn_count -= 1
		meal_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())

func cook_corn_meal() -> void:
	# Sadece mısırdan yemek
	if corn_count >= 2:
		corn_count -= 2
		meal_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	var reduction: float = [0.0, 0.15, 0.30, 0.45][clampi(armor_level, 0, 3)]
	var final_damage := amount
	if armor_level > 0 and armor_durability > 0.0:
		final_damage = amount * (1.0 - reduction)
		armor_durability = maxf(armor_durability - amount * (0.55 + reduction), 0.0)
	else:
		# Zırh kırıldıktan sonra alınan hasar normale göre daha ağır olur.
		final_damage = amount * 1.35 if armor_level > 0 else amount
	health = maxf(health - final_damage, 0.0)
	if final_damage > 0.0:
		_damage_vignette_alpha = clampf(maxf(_damage_vignette_alpha, 0.35 + final_damage * 0.025), 0.0, 0.85)
	if health_bar:
		health_bar.value = health
	_update_armor_ui()
	if health <= 0.0:
		_show_game_over()

func _show_game_over() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hud := get_node_or_null("../HUD")
	if not hud:
		return
	var panel := PanelContainer.new()
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(320, 0)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = _tr("gameover.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)

	var world := get_parent()
	var days: int = world.day_count if world and "day_count" in world else 1
	var stats := Label.new()
	stats.text = _tr("gameover.stats") % [days, meat_count, wood_count, fruit_count, arrow_count]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(stats)

	var menu := get_node_or_null("../Menu")
	var has_checkpoint: bool = menu != null and menu.has_method("checkpoint_exists") and menu.checkpoint_exists()

	var btn := Button.new()
	if has_checkpoint:
		btn.text = _tr("gameover.checkpoint")
		btn.pressed.connect(func() -> void:
			menu.load_checkpoint()
		)
	else:
		btn.text = _tr("gameover.btn")
		btn.pressed.connect(func() -> void:
			get_tree().paused = false
			get_tree().reload_current_scene()
		)
	vbox.add_child(btn)

	var last_btn := Button.new()
	last_btn.text = _tr("gameover.lastsave")
	last_btn.custom_minimum_size = Vector2(140, 0)
	last_btn.add_theme_font_size_override("font_size", 16)
	last_btn.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	vbox.add_child(last_btn)
	hud.add_child(panel)
	btn.grab_focus()

func heal_with_meat() -> void:
	if meat_count <= 0:
		return
	collect_meat(-1)
	_apply_heal(25.0)
	SFX.play_2d(SFX.make_eat_sound())

func set_drone_mode(enabled: bool) -> void:
	in_drone = enabled
	_is_zoomed = false
	if enabled:
		_release_grab()
		is_underwater = false
		_update_underwater_fx(0.0)
	else:
		# Dron çıkışında oyuncu gölün altındaysa yüzeye al
		var w := get_parent()
		if w and w.has_method("_is_in_lake") and w._is_in_lake(global_position.x, global_position.z):
			if global_position.y < -0.35:
				global_position.y = -0.15
				velocity.y = 0.0
	if _bow:
		_bow.visible = (not enabled) and weapon_mode == 2
	if _crossbow:
		_crossbow.visible = (not enabled) and weapon_mode == 3
	if interact_label:
		interact_label.visible = not enabled
	var world := get_parent()
	if world and world.has_method("refresh_hud_visibility"):
		world.refresh_hud_visibility()

func _unhandled_input(event: InputEvent) -> void:
	if in_drone:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := mouse_sensitivity * (0.5 if _is_zoomed else 1.0)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-event.relative.y * sens)
		head.rotation.x = clamp(head.rotation.x, -PI / 2.0, PI / 2.0)

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if in_mine_mode and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_pickaxe_swing = 0.25
			if raycast and raycast.is_colliding():
				var hit := raycast.get_collider()
				if hit and hit.has_method("hit_by_pickaxe"):
					hit.hit_by_pickaxe()
				elif hit and hit.has_method("interact_with_player") and hit.name.begins_with("GoldOre"):
					hit.interact_with_player(self)
			return
		if event.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif _holding_ball() or cooldown_timer <= 0.0:
				is_charging = true
				charge_time = 0.0
		elif is_charging:
			is_charging = false
			if _holding_ball():
				_throw_ball(charge_time)
			else:
				_shoot(charge_time)
				cooldown_timer = throw_cooldown

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_virtual_secondary(event.pressed)

	# Dokunmatik ekranlardaki sanal etkileşim düğmesi InputEventAction gönderir
	if event is InputEventAction and event.pressed and event.action == "interact":
		_try_interact()

	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var modes := [1, 2, 3] if has_crossbow else [1, 2]
			var idx := modes.find(weapon_mode)
			idx = (idx + 1) % modes.size()
			_set_weapon_mode(modes[idx])

	if event is InputEventKey and event.pressed and not event.echo:
		if InputBindings.event_is("interact", event):
			_try_interact()
		elif InputBindings.event_is("weapon_stone", event):
			_set_weapon_mode(1)
		elif InputBindings.event_is("weapon_arrow", event):
			_set_weapon_mode(2)
		elif InputBindings.event_is("weapon_crossbow", event):
			_set_weapon_mode(3)
		elif event.keycode >= KEY_4 and event.keycode <= KEY_9:
			_use_hotbar_slot(event.keycode - KEY_4 + 4)
		elif InputBindings.event_is("quick_eat", event):
			_quick_use_food()

func _sync_weapon_view() -> void:
	if _bow:
		_bow.visible = (weapon_mode == 2)
	if _crossbow:
		_crossbow.visible = (weapon_mode == 3)

func _set_weapon_mode(mode: int) -> void:
	if mode == 3 and not has_crossbow:
		return
	if weapon_mode == mode:
		return
	weapon_mode = mode
	_sync_weapon_view()
	_is_zoomed = false
	if _switch_audio:
		_switch_audio.play()
	_update_bag_ui()

func _npc_aim_score(n: Node) -> float:
	if not (n is Node3D) or not n.visible:
		return -1.0
	var to := (n as Node3D).global_position + Vector3(0.0, 1.0, 0.0) - camera.global_position
	var d := to.length()
	if d > interact_distance or d < 0.05:
		return -1.0
	var fwd := -camera.global_transform.basis.z
	return fwd.normalized().dot(to / d)

func _pick_aimed_npc() -> Node:
	var best: Node = null
	var best_score := 0.45
	for g in NPC_INTERACT_GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			var s := _npc_aim_score(n)
			if s > best_score:
				best_score = s
				best = n
	return best

func _is_npc_node(n: Node) -> bool:
	for g in NPC_INTERACT_GROUPS:
		if n.is_in_group(g):
			return true
	return false

# [E] ipucunun yanında ne yapılacağını yazar.
# interact_hint() boş string döndürürse prompt gizlenir (ör. sönmüş ateş).
func _interact_hint_text(target: Node) -> String:
	var key := InputBindings.label_for("interact")
	if target and target.has_method("interact_hint"):
		var hint := str(target.interact_hint())
		if hint == "":
			return ""
		return "[%s] %s" % [key, hint]
	return "[%s] %s" % [key, _tr("hud.interact_action")]

func set_base_fov(f: float) -> void:
	_base_fov = f
	if camera and not _is_zoomed:
		camera.fov = f

func apply_colorblind(on: bool) -> void:
	colorblind_mode = on
	if health_bar:
		health_bar.modulate = CB_HEALTH if on else HUD_HEALTH
	if stamina_bar:
		stamina_bar.modulate = CB_STAMINA if on else HUD_STAMINA
	if bag_bar:
		bag_bar.modulate = CB_BAG if on else HUD_BAG

# _try_interact ile aynı öncelik sırasıyla prompt için hedef nesneyi bulur.
func _find_prompt_target() -> Node:
	if raycast.is_colliding():
		var dist := camera.global_position.distance_to(raycast.get_collision_point())
		if dist <= interact_distance:
			var collider := raycast.get_collider()
			if collider and (collider.has_method("interact") or collider.has_method("interact_with_player")) and not (collider.has_method("is_npc_alerted") and collider.is_npc_alerted()):
				if collider.has_method("interact_with_player") and _is_npc_node(collider):
					var aimed := _pick_aimed_npc()
					if aimed != null and aimed != collider:
						return aimed
				return collider
	if _drone == null or not is_instance_valid(_drone):
		_drone = get_node_or_null("../Drone") as Node3D
	if _drone and global_position.distance_to(_drone.global_position) <= interact_distance:
		return _drone
	for n in get_tree().get_nodes_in_group("arena_npc"):
		if n is Node3D and global_position.distance_to(n.global_position) <= interact_distance and not (n.has_method("is_npc_alerted") and n.is_npc_alerted()):
			return n
	for n in get_tree().get_nodes_in_group("girl_npc"):
		if n is Node3D and n.visible and global_position.distance_to(n.global_position) <= interact_distance and not (n.has_method("is_npc_alerted") and n.is_npc_alerted()):
			return n
	for n in get_tree().get_nodes_in_group("merchant"):
		if n is Node3D and n.visible and global_position.distance_to(n.global_position) <= interact_distance and not (n.has_method("is_npc_alerted") and n.is_npc_alerted()):
			return n
	return null

func _try_interact() -> void:
	if raycast.is_colliding():
		var dist := camera.global_position.distance_to(raycast.get_collision_point())
		if dist <= interact_distance:
			var collider := raycast.get_collider()
			if collider:
				if collider.has_method("interact_with_player"):
					# Yakındaki NPC'ler üst üste binebilir: nişangaha en yakın olana öncelik ver
					var target := collider
					if _is_npc_node(collider):
						var aimed := _pick_aimed_npc()
						if aimed != null and aimed != collider:
							target = aimed
					target.interact_with_player(self)
					return
				elif collider.has_method("interact"):
					collider.interact()
					return
	if _drone == null or not is_instance_valid(_drone):
		_drone = get_node_or_null("../Drone") as Node3D
	if _drone and global_position.distance_to(_drone.global_position) <= interact_distance:
		if _drone.has_method("interact_with_player"):
			_drone.interact_with_player(self)
		return
	for n in get_tree().get_nodes_in_group("arena_npc"):
		if n is Node3D and global_position.distance_to(n.global_position) <= interact_distance:
			var w := get_parent()
			if w and w.has_method("_npc_send_to_arena"):
				w._npc_send_to_arena(self)
			return
	for n in get_tree().get_nodes_in_group("girl_npc"):
		if n is Node3D and global_position.distance_to(n.global_position) <= interact_distance:
			if n.has_method("interact_with_player"):
				n.interact_with_player(self)
			return
	for n in get_tree().get_nodes_in_group("merchant"):
		if n is Node3D and n.visible and global_position.distance_to(n.global_position) <= interact_distance:
			if n.has_method("interact_with_player"):
				n.interact_with_player(self)
			return
	# Hiçbir hedef yoksa: su kenarındaysak iç
	if _near_drinkable_water():
		drink()

func _near_drinkable_water() -> bool:
	var world := get_parent()
	if world == null or not world.has_method("_is_in_water"):
		return false
	if world._is_in_water(global_position.x, global_position.z):
		return true
	for i in 8:
		var a := TAU * float(i) / 8.0
		var px := global_position.x + cos(a) * 2.0
		var pz := global_position.z + sin(a) * 2.0
		if world._is_in_water(px, pz):
			return true
	return false

func drink() -> void:
	if thirst >= 99.0:
		return
	thirst = minf(thirst + 45.0, 100.0)
	if thirst_bar:
		thirst_bar.value = thirst
	if _water_splash_audio:
		_water_splash_audio.stream = SFX.make_water_splash()
		_water_splash_audio.play()
	_show_toast(_tr("notice.drink"))

func _try_grab_drone() -> void:
	if _drone == null or not is_instance_valid(_drone):
		_drone = get_node_or_null("../Drone") as Node3D
	if _drone == null or not is_instance_valid(_drone):
		return
	if global_position.distance_to(_drone.global_position) > grab_distance + 1.5:
		return
	_grabbed_drone = _drone
	if _grab_label:
		_grab_label.text = _tr("grab.label")
		_grab_label.visible = true
		_grab_label.modulate.a = 1.0

func _try_grab() -> void:
	if _grabbed or _grabbed_drone:
		return
	if not raycast.is_colliding():
		_try_grab_drone()
		return
	var hit_point := raycast.get_collision_point()
	var dist := camera.global_position.distance_to(hit_point)
	if dist > grab_distance:
		_try_grab_drone()
		return
	var collider := raycast.get_collider()
	if collider and collider is RigidBody3D:
		var body := collider as RigidBody3D
		if body.freeze:
			return
		_grabbed = body
		_grabbed.freeze = false
		_grab_target = hit_point
		_grabbed.linear_velocity = Vector3.ZERO
		_grabbed.angular_velocity = Vector3.ZERO
		if _grab_label:
			_grab_label.text = _tr("grab.label")
			_grab_label.visible = true
			_grab_label.modulate.a = 1.0
		return
	if collider and (collider.name == "Drone" or collider.has_method("_exit_drone")):
		_grabbed_drone = collider as Node3D
		if _grab_label:
			_grab_label.text = _tr("grab.label")
			_grab_label.visible = true
			_grab_label.modulate.a = 1.0
		return
	_try_grab_drone()

func _release_grab() -> void:
	if _grabbed == null and _grabbed_drone == null:
		return
	if _grab_label:
		_grab_label.visible = false
	_grabbed = null
	_grabbed_drone = null

func _holding_ball() -> bool:
	return _grabbed != null and is_instance_valid(_grabbed) and _grabbed.is_in_group("basketball")

# Fare imleci / ekran ortasındaki nişanın işaret ettiği dünyadaki noktayı döndürür.
# Mermi / taş spawn noktasından bu hedef üzerinden yön hesaplanır, böylece
# el offset'i nedeniyle yakın hedefler kaçmaz.
func _get_aim_target(_spawn_pos: Vector3) -> Vector3:
	var viewport_size := get_viewport().get_visible_rect().size
	var center := viewport_size / 2.0
	var ray_origin := camera.project_ray_origin(center)
	var ray_dir := camera.project_ray_normal(center).normalized()
	var far_pos := ray_origin + ray_dir * 60.0

	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, far_pos)
	query.exclude = [self]
	var result := space_state.intersect_ray(query)
	if result:
		return result.position
	return far_pos

func _throw_ball(charge: float) -> void:
	if not _holding_ball():
		return
	var ball := _grabbed
	_release_grab()
	if ball == null:
		return
	var forward := -camera.global_transform.basis.z.normalized()
	var power := 9.0 + charge * 16.0
	ball.linear_velocity = forward * power + Vector3(0.0, 2.2 + charge * 3.5, 0.0)
	ball.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	SFX.play_2d(SFX.make_throw_sound())

func _update_grab(delta: float) -> void:
	if _grabbed_drone and is_instance_valid(_grabbed_drone):
		var drone_cam_forward := -camera.global_transform.basis.z.normalized()
		var drone_hold_point := camera.global_position + drone_cam_forward * 3.0 + Vector3.UP * 0.5
		var drone_to_target := drone_hold_point - _grabbed_drone.global_position
		var drone_dist := drone_to_target.length()
		if drone_dist > grab_distance * 2.5:
			_release_grab()
			return
		# Dronu sudan çek
		if _grabbed_drone is CharacterBody3D:
			var d := _grabbed_drone as CharacterBody3D
			d.velocity = drone_to_target * 3.5
			d.move_and_slide()
		else:
			_grabbed_drone.global_position = _grabbed_drone.global_position.lerp(drone_hold_point, clampf(delta * 4.0, 0.0, 1.0))
		if _grab_label:
			_grab_label.modulate.a = clampf(1.0 - drone_dist / (grab_distance * 2.0), 0.3, 1.0)
		return

	if not _grabbed or not is_instance_valid(_grabbed):
		_grabbed = null
		if _grab_label and _grabbed_drone == null:
			_grab_label.visible = false
		return
	var cam_forward := -camera.global_transform.basis.z.normalized()
	var hold_point := camera.global_position + cam_forward * 2.5
	var to_target := hold_point - _grabbed.global_position
	var dist := to_target.length()
	if dist > grab_distance * 1.5:
		_release_grab()
		return
	var desired_velocity := to_target * grab_force
	var current_vel := _grabbed.linear_velocity
	var force := (desired_velocity - current_vel) * grab_damping
	_grabbed.apply_central_force(force)
	var ang_diff := -_grabbed.angular_velocity * grab_damping * 0.5
	_grabbed.apply_torque(ang_diff)
	if _grab_label:
		_grab_label.modulate.a = clampf(1.0 - dist / grab_distance, 0.3, 1.0)

func virtual_fire_down() -> void:
	if _holding_ball() or cooldown_timer <= 0.0:
		is_charging = true
		charge_time = 0.0

func virtual_fire_up() -> void:
	if is_charging:
		is_charging = false
		if _holding_ball():
			_throw_ball(charge_time)
		else:
			_shoot(charge_time)
			cooldown_timer = throw_cooldown

# Sağ tık eşdeğeri (dokunmatik "Nişan/Tut" düğmesi): bırakma, arbalet zoom veya tutma
func _virtual_secondary(down: bool) -> void:
	if not down:
		_is_zoomed = false
		if _grabbed or _grabbed_drone:
			_release_grab()
	elif weapon_mode == 3:
		_is_zoomed = not is_charging
	elif not is_charging and not _grabbed and not _grabbed_drone:
		_try_grab()

func _process(delta: float) -> void:
	# Dokunmatik bakış: sürükleme deltası fare hareketi gibi uygulanır
	if touch_look != Vector2.ZERO and not in_drone:
		var lsens := mouse_sensitivity * (0.5 if _is_zoomed else 1.0)
		rotate_y(-touch_look.x * lsens)
		head.rotate_x(-touch_look.y * lsens)
		head.rotation.x = clamp(head.rotation.x, -PI / 2.0, PI / 2.0)
		touch_look = Vector2.ZERO
	if cooldown_timer > 0.0:
		cooldown_timer = maxf(cooldown_timer - delta, 0.0)
	if is_charging:
		charge_time = minf(charge_time + delta, 1.2)
	# Arbalet zoom: FOV yumusatma
	if camera:
		var target_fov := 45.0 if _is_zoomed else _base_fov
		if absf(camera.fov - target_fov) > 0.1:
			camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 12.0, 0.0, 1.0))
	if not interact_label or in_drone:
		return
	var prompt_target := _find_prompt_target()
	var hint_text := ""
	if prompt_target != null:
		hint_text = _interact_hint_text(prompt_target)
	elif _near_drinkable_water() and thirst < 99.0:
		hint_text = "[%s] %s" % [InputBindings.label_for("interact"), _tr("hud.drink")]
	interact_label.visible = hint_text != ""
	if hint_text != "":
		interact_label.text = hint_text

func _shoot(charge: float = 0.0) -> void:
	if is_underwater:
		return
	if weapon_mode == 2 or weapon_mode == 3:
		if arrow_count <= 0:
			return
		arrow_count -= 1
		_update_bag_ui()
		var is_crossbow := weapon_mode == 3
		var arrow := RigidBody3D.new()
		arrow.name = "StuckArrow"
		arrow.mass = 0.3 if is_crossbow else 0.25
		# Arbalet oklari neredeyse duz ucar (daha kararli)
		arrow.gravity_scale = 0.06 if is_crossbow else 0.35
		arrow.contact_monitor = true
		arrow.max_contacts_reported = 2
		arrow.add_collision_exception_with(self)
		var stuck := {"v": false}
		arrow.body_entered.connect(func(body: Node) -> void:
			if stuck.v:
				return
			if body == self:
				return
			if body.has_method("hit_by_projectile"):
				body.hit_by_projectile(arrow.global_position)
			# Ok saplanan nesneye yapışık kalır; çantaya geri alınmaz.
			stuck.v = true
			arrow.set_deferred("contact_monitor", false)
			arrow.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			arrow.freeze = true
			arrow.linear_velocity = Vector3.ZERO
			arrow.angular_velocity = Vector3.ZERO
			arrow.add_to_group("stuck_arrow")
			var gtf := arrow.global_transform
			var hit_body := body
			if is_instance_valid(hit_body) and hit_body is Node3D:
				call_deferred("_stick_arrow_to_body", arrow, hit_body, gtf)
		)
		var mi := MeshInstance3D.new()
		var amesh := CylinderMesh.new()
		amesh.top_radius = 0.02
		amesh.bottom_radius = 0.025
		amesh.height = 0.7
		var amat := StandardMaterial3D.new()
		amat.albedo_color = Color(0.55, 0.35, 0.18)
		amesh.material = amat
		mi.mesh = amesh
		mi.rotation.x = PI / 2.0
		arrow.add_child(mi)

		# Ok kuyruğu: konik siyah kuyruk (geriye doğru işaret eder)
		var tail := MeshInstance3D.new()
		var tmesh := CylinderMesh.new()
		tmesh.top_radius = 0.0
		tmesh.bottom_radius = 0.05
		tmesh.height = 0.18
		tmesh.material = StandardMaterial3D.new()
		tmesh.material.albedo_color = Color(0.05, 0.05, 0.05)
		tail.mesh = tmesh
		tail.rotation.x = -PI / 2.0
		tail.position = Vector3(0.0, 0.0, -0.45)
		arrow.add_child(tail)

		var arrow_col := CollisionShape3D.new()
		var arrow_shape := SphereShape3D.new()
		arrow_shape.radius = 0.05
		arrow_col.shape = arrow_shape
		arrow.add_child(arrow_col)
		get_tree().current_scene.add_child(arrow)
		var arrow_forward := -camera.global_transform.basis.z.normalized()
		var arrow_hand_offset := camera.global_transform.basis.x * 0.35 - camera.global_transform.basis.y * 0.2 + arrow_forward * 0.6
		arrow.global_position = camera.global_position + arrow_hand_offset
		var arrow_spawn_pos := arrow.global_position
		var arrow_target_pos := _get_aim_target(arrow_spawn_pos)
		var arrow_aim_dir := (arrow_target_pos - arrow_spawn_pos).normalized()
		arrow.look_at(arrow_target_pos, Vector3.UP)
		var arrow_power := (58.0 if is_crossbow else 32.0) + charge * (6.0 if is_crossbow else 12.0)
		var arrow_lift := 0.0 if is_crossbow else 0.5
		arrow.linear_velocity = arrow_aim_dir * arrow_power + Vector3(0.0, arrow_lift, 0.0)
		SFX.play_2d(SFX.make_throw_sound())
		return

	var stone := RigidBody3D.new()
	stone.mass = 0.6
	stone.contact_monitor = true
	stone.max_contacts_reported = 2
	stone.body_entered.connect(func(body: Node) -> void:
		if body.has_method("hit_by_stone"):
			body.hit_by_stone(stone.linear_velocity)
		elif body.has_method("hit_by_projectile"):
			body.hit_by_projectile()
		# Taş yere çarptığında duman efekti
		SFX.spawn_dust_particles(stone.global_position)
	)

	var stone_rng := RandomNumberGenerator.new()
	stone_rng.randomize()
	stone.add_child(Models.build_stone(stone_rng))

	var stone_col := CollisionShape3D.new()
	var stone_shape := SphereShape3D.new()
	stone_shape.radius = 0.08
	stone_col.shape = stone_shape
	stone.add_child(stone_col)

	get_tree().current_scene.add_child(stone)
	var stone_forward := -camera.global_transform.basis.z.normalized()
	var stone_hand_offset := camera.global_transform.basis.x * 0.35 - camera.global_transform.basis.y * 0.25 + stone_forward * 0.5
	stone.global_position = camera.global_position + stone_hand_offset
	var stone_spawn_pos := stone.global_position
	var stone_target_pos := _get_aim_target(stone_spawn_pos)
	var stone_aim_dir := (stone_target_pos - stone_spawn_pos).normalized()
	var stone_power := (14.0 + charge * 10.0) * stone_power_mult
	stone.linear_velocity = stone_aim_dir * stone_power + Vector3(0.0, 3.2, 0.0)
	SFX.play_2d(SFX.make_throw_sound())
	get_tree().create_timer(6.0).timeout.connect(stone.queue_free)

func _pickup_stuck_arrows() -> void:
	if _arrow_pickup_cooldown > 0.0 or not _can_carry(ITEM_WEIGHT_ARROW):
		return
	for a in get_tree().get_nodes_in_group("stuck_arrow"):
		if not is_instance_valid(a) or not (a is Node3D):
			continue
		var an := a as Node3D
		if global_position.distance_to(an.global_position) <= 1.8:
			collect_arrow_reward(1)
			_arrow_pickup_cooldown = 0.2
			an.queue_free()
			return

func _stick_arrow_to_body(arrow: RigidBody3D, hit_body: Node3D, gtf: Transform3D) -> void:
	if not is_instance_valid(arrow) or not is_instance_valid(hit_body):
		return
	if arrow.get_parent():
		arrow.get_parent().remove_child(arrow)
	hit_body.add_child(arrow)
	arrow.global_transform = gtf
	arrow.collision_layer = 0
	arrow.collision_mask = 0

func _is_on_ladder() -> bool:
	for n in get_tree().get_nodes_in_group("ladder"):
		if n is Area3D and n.overlaps_body(self):
			return true
	return false

func _physics_process(delta: float) -> void:
	if in_drone:
		if is_underwater:
			is_underwater = false
		_update_underwater_fx(delta)
		return
	var on_ladder := _is_on_ladder()
	if on_ladder:
		velocity.y = 0.0
		if InputBindings.move_pressed("move_forward") or InputBindings.is_pressed("jump"):
			velocity.y = 3.2
		elif InputBindings.move_pressed("move_back"):
			velocity.y = -2.8
	elif not is_on_floor():
		velocity.y -= gravity * delta

	if (InputBindings.is_pressed("jump") or touch_jump) and is_on_floor() and not on_ladder:
		velocity.y = jump_velocity

	var input_dir := Vector2.ZERO
	if InputBindings.move_pressed("move_forward"):
		input_dir.y -= 1.0
	if InputBindings.move_pressed("move_back"):
		input_dir.y += 1.0
	if InputBindings.move_pressed("move_left"):
		input_dir.x -= 1.0
	if InputBindings.move_pressed("move_right"):
		input_dir.x += 1.0
	# Dokunmatik joystick girdisi (y: ileri +, x: sağ +)
	input_dir += Vector2(touch_move.x, -touch_move.y)

	input_dir = input_dir.limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var wants_sprint := (InputBindings.is_pressed("sprint") or touch_move.length() > 0.85) and not on_ladder and stamina > 1.0
	var is_sprinting := wants_sprint and direction != Vector3.ZERO
	var current_speed := speed * move_speed_mult
	if is_sprinting:
		current_speed = speed * 1.8 * move_speed_mult

	if direction != Vector3.ZERO:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed)
		velocity.z = move_toward(velocity.z, 0.0, current_speed)

	move_and_slide()
	# Düşme hasarı: havada ulaşılan en yüksek noktadan iniş mesafesi eşik aşarsa
	if is_on_floor():
		if _falling:
			_falling = false
			var drop := _fall_peak_y - global_position.y
			if drop > FALL_SAFE_HEIGHT:
				var dmg := (drop - FALL_SAFE_HEIGHT) * FALL_DAMAGE_PER_M
				take_damage(dmg)
				_show_toast(_tr("notice.fall_damage") % int(round(dmg)))
	else:
		if _falling:
			_fall_peak_y = maxf(_fall_peak_y, global_position.y)
		else:
			_falling = true
			_fall_peak_y = global_position.y
	# Stamina: koşarken azalır, yavaş yürürken/dururken dolar
	if is_sprinting:
		stamina = maxf(0.0, stamina - 22.0 * delta)
	else:
		stamina = minf(max_stamina, stamina + 12.0 * delta)
	if stamina_bar:
		stamina_bar.value = stamina
	# Açlık/susuzluk: koşarken daha hızlı azalır; sıfırda can kaybı
	var drain_mult := 1.6 if is_sprinting else 1.0
	hunger = maxf(0.0, hunger - 0.18 * drain_mult * delta)
	thirst = maxf(0.0, thirst - 0.32 * drain_mult * delta)
	_survival_warn_cd = maxf(0.0, _survival_warn_cd - delta)
	if _damage_vignette:
		_damage_vignette_alpha = maxf(0.0, _damage_vignette_alpha - delta * 1.4)
		_damage_vignette.modulate.a = _damage_vignette_alpha
		_damage_vignette.visible = _damage_vignette_alpha > 0.01
	if _pickaxe_swing > 0.0:
		_pickaxe_swing = maxf(0.0, _pickaxe_swing - delta)
		if _mine_pickaxe:
			var t := sin((_pickaxe_swing / 0.25) * PI)
			_mine_pickaxe.rotation_degrees.x = -t * 55.0
	elif _mine_pickaxe:
		_mine_pickaxe.rotation_degrees.x = 0.0
	if poison_timer > 0.0:
		poison_timer = maxf(0.0, poison_timer - delta)
		if _poison_vignette:
			_poison_effect_time += delta
			_poison_vignette.visible = true
			_poison_vignette.modulate.a = 0.85 + 0.15 * sin(_poison_effect_time * 3.5)
		if _poison_label == null:
			var hud := get_node_or_null("../HUD")
			if hud:
				_poison_label = Label.new()
				_poison_label.name = "PoisonLabel"
				_poison_label.add_theme_font_size_override("font_size", 20)
				_poison_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.3))
				_poison_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
				_poison_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_poison_label.offset_top = 48.0
				hud.add_child(_poison_label)
		if _poison_label:
			_poison_label.visible = true
			_poison_label.text = _tr("player.poison_label") % int(ceil(poison_timer))
		if poison_timer <= 0.0:
			clear_mine_poison()
			take_damage(9999.0)
	if hunger <= 0.0:
		take_damage(1.2 * delta)
		if _survival_warn_cd <= 0.0:
			_show_toast(_tr("player.hunger_warning"))
			_survival_warn_cd = 5.0
	if thirst <= 0.0:
		take_damage(3.0 * delta)
		if _survival_warn_cd <= 0.0:
			_show_toast(_tr("player.thirst_warning"))
			_survival_warn_cd = 5.0
	if hunger_bar:
		hunger_bar.value = hunger
	if thirst_bar:
		thirst_bar.value = thirst
	_update_grab(delta)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 1.0:
		_step_dist += hspeed * delta
		if _step_dist >= 2.4:
			_step_dist = 0.0
			var fs := _step_audio
			if _footstep_sounds.size() > 0 and randf() < 0.7:
				fs = _footstep_sounds[randi() % _footstep_sounds.size()]
			if fs and not fs.playing:
				fs.pitch_scale = randf_range(0.85, 1.15)
				fs.play()
	else:
		_step_dist = 0.0

	# Göl su altı: efekt + can azalır
	var world := get_parent()
	is_underwater = false
	if world and world.has_method("_is_in_lake"):
		var in_lake: bool = world._is_in_lake(global_position.x, global_position.z)
		var water_surface_y := -0.35
		var head_y := camera.global_position.y
		if in_lake and head_y < water_surface_y:
			is_underwater = true
			take_damage(delta * 12.0)
			if _survival_warn_cd <= 0.0:
				_show_toast(_tr("player.underwater_warning"))
				_survival_warn_cd = 5.0
	# Su yüzeyi splash (nehir/göl sığ temas)
	if world and world.has_method("_is_in_water") and world.has_method("_get_height"):
		var in_water: bool = world._is_in_water(global_position.x, global_position.z)
		var water_y: float = world._get_height(global_position.x, global_position.z)
		var water_depth := water_y - global_position.y
		if in_water and water_depth > 0.0 and water_depth <= water_damage_depth and not is_underwater:
			if _step_dist >= 2.4 and _water_splash_audio:
				_water_splash_audio.stream = SFX.make_water_splash()
				_water_splash_audio.play()

	# Islak ayak izleri
	if _wet_feet_timer > 0.0:
		_wet_feet_timer = maxf(_wet_feet_timer - delta, 0.0)
		_footprint_timer -= delta
		if is_on_floor() and hspeed > 0.6 and not is_underwater and _footprint_timer <= 0.0:
			_footprint_timer = 0.45
			_spawn_wet_footprint(global_position)

	_update_underwater_fx(delta)

	# Toast zamanlayıcısı
	if _toast_timer > 0.0:
		_toast_timer = maxf(_toast_timer - delta, 0.0)
		if _toast_label:
			_toast_label.modulate.a = _toast_timer / 3.0
			if _toast_timer <= 0.0:
				_toast_label.visible = false

	# Ok alma bekleme süresi
	if _arrow_pickup_cooldown > 0.0:
		_arrow_pickup_cooldown = maxf(_arrow_pickup_cooldown - delta, 0.0)

	_pickup_stuck_arrows()
