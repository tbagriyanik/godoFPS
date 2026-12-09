extends CharacterBody3D

const Models := preload("res://scripts/models.gd")
const MD := preload("res://scripts/model_detail.gd")
const NPC_INTERACT_GROUPS := ["girl_npc", "gul_npc", "merchant"]

@export var speed: float = 6.0
@export var acceleration: float = 28.0
@export var deceleration: float = 34.0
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
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D

# Çömelme (crouch)
const STAND_CAPSULE_HEIGHT := 1.8
const CROUCH_CAPSULE_HEIGHT := 1.05
const STAND_HEAD_Y := 1.6
const CROUCH_HEAD_Y := 0.9
const CROUCH_SPEED_MULT := 0.55
var _crouch_amount: float = 0.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var in_drone: bool = false
var meat_count: int = 0
const MEAT_SPOIL_HOURS: float = 24.0
var meat_spoil_queue: Array[float] = [] # her çiğ et için bozulma anı (oyun saati)
var wood_count: int = 0
var arrow_count: int = 0
var bolt_count: int = 0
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
var _was_feet_wet: bool = false
var _feet_wet: bool = false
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
			var h_mat := MD.wood_material(Color(0.38, 0.20, 0.09), 0.72)
			var m_mat := MD.metal_material(Color(0.58, 0.61, 0.66), 0.22)
			var worn_mat := MD.metal_material(Color(0.78, 0.80, 0.82), 0.18)
			var grip_mat := MD.leather_material(Color(0.24, 0.13, 0.07), 0.82)
			var handle := MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(0.045, 0.54, 0.045)
			hm.material = h_mat
			handle.mesh = hm
			_mine_pickaxe.add_child(handle)

			# Sert sap uclari ve deri tutma kayisi.
			for y in [-0.23, 0.22]:
				var band := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.052, 0.025, 0.052)
				bm.material = grip_mat
				band.mesh = bm
				band.position = Vector3(0.0, y, 0.0)
				band.rotation.y = deg_to_rad(45.0)
				_mine_pickaxe.add_child(band)

			var ferrule := MeshInstance3D.new()
			var fm := CylinderMesh.new()
			fm.top_radius = 0.038
			fm.bottom_radius = 0.038
			fm.height = 0.075
			fm.radial_segments = 12
			fm.material = worn_mat
			ferrule.mesh = fm
			ferrule.position = Vector3(0.0, 0.285, 0.0)
			_mine_pickaxe.add_child(ferrule)

			var pick_head := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.42, 0.055, 0.075)
			pm.material = m_mat
			pick_head.mesh = pm
			pick_head.position = Vector3(0.0, 0.34, 0.0)
			_mine_pickaxe.add_child(pick_head)

			# Kazmanin sivri iki ucunu daha okunur kilmak icin konik bilezikler.
			for side in [-1.0, 1.0]:
				var tip := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.006
				tm.bottom_radius = 0.032
				tm.height = 0.16
				tm.radial_segments = 10
				tm.material = worn_mat
				tip.mesh = tm
				tip.position = Vector3(0.205 * side, 0.34, 0.0)
				tip.rotation.z = deg_to_rad(90.0 * side)
				_mine_pickaxe.add_child(tip)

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

@warning_ignore("unused_private_class_variable")
var _grabbed: RigidBody3D = null
@warning_ignore("unused_private_class_variable")
var _grabbed_drone: Node3D = null
var _grab_label: Label = null
var _arrow_pickup_cooldown: float = 0.0
var _drone: Node3D = null
var _bow: Node3D = null
var _crossbow: Node3D = null
var _bow_string: MeshInstance3D = null
var _bow_draw: float = 0.0
var _draw_bar: ColorRect = null
var _is_zoomed: bool = false
var _base_fov: float = 75.0
const FALL_SAFE_HEIGHT := 4.5
const FALL_DAMAGE_PER_M := 8.0
var _falling := false
var _fall_peak_y := 0.0
var _offmap_check_timer := 0.0

# --- Görsel iyileştirmeler (baş sallanma, geri tepme, vurma işareti, çapraz işaret) ---
var _head_bob_timer: float = 0.0
var _head_bob_amount: float = 0.0
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _crosshair: Control = null
var _muzzle_flash: ColorRect = null
var _muzzle_timer: float = 0.0
const HEAD_BOB_WALK_SPEED := 8.0
const HEAD_BOB_SPRINT_SPEED := 14.0
const HEAD_BOB_WALK_AMOUNT := 0.015
const HEAD_BOB_SPRINT_AMOUNT := 0.03
const RECOIL_DECAY_SPEED := 6.0
const MUZZLE_FLASH_DURATION := 0.06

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
	bg.corner_radius_top_left = 8
	bg.corner_radius_top_right = 8
	bg.corner_radius_bottom_left = 8
	bg.corner_radius_bottom_right = 8
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.corner_radius_top_left = 8
	fill.corner_radius_top_right = 8
	fill.corner_radius_bottom_left = 8
	fill.corner_radius_bottom_right = 8
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.custom_minimum_size.y = height

var weapons: WeaponSystem
var inventory: PlayerInventory
var interaction: PlayerInteraction

func _ready() -> void:
	weapons = WeaponSystem.new(self)
	inventory = PlayerInventory.new(self)
	interaction = PlayerInteraction.new(self)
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
		# Çapraz işaret (crosshair) - ekran ortasında sabit, her zeminde görünen işaretçi
		if hud.get_node_or_null("Crosshair") == null:
			_crosshair = HudCrosshair.new()
			_crosshair.name = "Crosshair"
			hud.add_child(_crosshair)
			# Muzzle flash efekti (ates etme anında kısa parlaklık)
			_muzzle_flash = ColorRect.new()
			_muzzle_flash.name = "MuzzleFlash"
			_muzzle_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
			_muzzle_flash.color = Color(1.0, 0.9, 0.7, 0.0)
			_muzzle_flash.visible = false
			_muzzle_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud.add_child(_muzzle_flash)
			# Yay gerilim cubugu (crosshair altinda)
			_draw_bar = ColorRect.new()
			_draw_bar.name = "DrawBar"
			_draw_bar.set_anchors_preset(Control.PRESET_CENTER)
			_draw_bar.offset_left = -24
			_draw_bar.offset_top = 20
			_draw_bar.offset_right = -24
			_draw_bar.offset_bottom = 24
			_draw_bar.color = Color(0.4, 1.0, 0.5, 0.85)
			_draw_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_draw_bar.visible = false
			hud.add_child(_draw_bar)
		else:
			_crosshair = hud.get_node("Crosshair")
			_muzzle_flash = hud.get_node_or_null("MuzzleFlash") as ColorRect
			_draw_bar = hud.get_node_or_null("DrawBar") as ColorRect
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
	_step_audio.bus = SFX.BUS_SFX
	add_child(_step_audio)

	for s in [100, 101, 102, 200, 201, 202]:
		var fs := AudioStreamPlayer.new()
		fs.stream = SFX.make_footstep_variety(s)
		fs.volume_db = -11.0
		fs.bus = SFX.BUS_SFX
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
	_eat_audio.bus = SFX.BUS_SFX
	add_child(_eat_audio)

	# Su splash sesi
	_water_splash_audio = AudioStreamPlayer.new()
	_water_splash_audio.stream = SFX.make_water_splash()
	_water_splash_audio.bus = SFX.BUS_SFX
	add_child(_water_splash_audio)

	# Silah değiştirme sesi
	_switch_audio = AudioStreamPlayer.new()
	_switch_audio.stream = SFX.make_switch_sound()
	_switch_audio.volume_db = -6.0
	_switch_audio.bus = SFX.BUS_SFX
	add_child(_switch_audio)

	# Yay (bow) modeli - ok modunda görünür, kameraya bağlı (elde).
	_bow = Node3D.new()
	_bow.name = "Bow"
	_bow.position = Vector3(0.34, -0.30, -0.58)
	_bow.rotation_degrees = Vector3(-8.0, -18.0, 6.0)
	_bow.visible = (weapon_mode == 2)
	camera.add_child(_bow)

	var bow_mat := MD.wood_material(Color(0.36, 0.16, 0.055), 0.58)
	var bow_dark_mat := MD.wood_material(Color(0.18, 0.075, 0.025), 0.68)
	var wrap_mat := MD.leather_material(Color(0.12, 0.075, 0.045), 0.82)
	var string_mat := MD.fabric_material(Color(0.96, 0.92, 0.78), 0.78)

	# Yay kirislari bircok segmentli hafif recurve yay gibi profil alir.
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
		_bow.add_child(segment)

	var grip := MeshInstance3D.new()
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.025
	grip_mesh.bottom_radius = 0.025
	grip_mesh.height = 0.16
	grip_mesh.radial_segments = 12
	grip_mesh.material = wrap_mat
	grip.mesh = grip_mesh
	grip.position = Vector3(0.0, 0.0, 0.0)
	_bow.add_child(grip)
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
		_bow.add_child(wrap)

	_bow_string = MeshInstance3D.new()
	var string_mesh := CylinderMesh.new()
	string_mesh.top_radius = 0.003
	string_mesh.bottom_radius = 0.003
	string_mesh.height = 0.78
	string_mesh.material = string_mat
	_bow_string.mesh = string_mesh
	_bow_string.position = Vector3(0.0, 0.0, 0.12)
	_bow.add_child(_bow_string)

	# Arbalet modeli - sadece boss odulunden sonra, 3. silah modunda gorunur
	_crossbow = Node3D.new()
	_crossbow.name = "Crossbow"
	_crossbow.position = Vector3(0.36, -0.32, -0.6)
	_crossbow.rotation_degrees = Vector3(-5.0, -15.0, 4.0)
	_crossbow.visible = false
	camera.add_child(_crossbow)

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
	_crossbow.add_child(stock)

	# Balchek ve tetik mekanizmasi.
	var cheek := MeshInstance3D.new()
	var cheek_mesh := BoxMesh.new()
	cheek_mesh.size = Vector3(0.075, 0.045, 0.34)
	cheek_mesh.material = cb_dark_mat
	cheek.mesh = cheek_mesh
	cheek.position = Vector3(0.0, 0.055, 0.12)
	_crossbow.add_child(cheek)

	var rail := MeshInstance3D.new()
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.045, 0.025, 0.62)
	rail_mesh.material = cb_dark_mat
	rail.mesh = rail_mesh
	rail.position = Vector3(0.0, 0.085, -0.19)
	_crossbow.add_child(rail)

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
	_crossbow.add_child(trigger_guard)

	var trigger := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.018, 0.09, 0.018)
	tm.material = cb_worn_mat
	trigger.mesh = tm
	trigger.position = Vector3(0.0, -0.065, -0.03)
	trigger.rotation.x = deg_to_rad(-12.0)
	_crossbow.add_child(trigger)

	# Arbalet basligin capraz yaylarini segmentlerle olustur.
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
			_crossbow.add_child(limb)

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
	_crossbow.add_child(cb_string)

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
	_crossbow.add_child(nocked_bolt)

	var sight := MeshInstance3D.new()
	var sight_mesh := BoxMesh.new()
	sight_mesh.size = Vector3(0.018, 0.08, 0.018)
	sight_mesh.material = cb_metal_mat
	sight.mesh = sight_mesh
	sight.position = Vector3(0.0, 0.16, -0.23)
	_crossbow.add_child(sight)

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
const ITEM_WEIGHT_BOLT: float = 0.3
const ITEM_WEIGHT_COOKED_MEAT: float = 0.5
const ITEM_WEIGHT_APPLE: float = 0.4
const BAG_SLOTS: int = 24
const ITEM_STACK_LIMIT: int = 20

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
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.1
	mesh.bottom_radius = 0.1
	mesh.height = 0.012
	mesh.radial_segments = 16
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
	var side := 0.12 if (int(Time.get_ticks_msec() / 450.0) % 2 == 0) else -0.12
	var right := global_transform.basis.x.normalized()
	mi.global_position = Vector3(pos.x, y + 0.03, pos.z) + right * side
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

	# Ölüm cezası: sahip olunan altının %10'u kaybedilir (kayıt yüklenirken uygulanır).
	var penalty := int(money * 0.10)
	var session := get_node_or_null("/root/GameSession")
	if session:
		session.pending_death_penalty = penalty
	if penalty > 0:
		var pen_lbl := Label.new()
		pen_lbl.text = _tr("gameover.penalty") % penalty
		pen_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pen_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		vbox.add_child(pen_lbl)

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

func _is_npc_node(n: Node) -> bool:
	for g in NPC_INTERACT_GROUPS:
		if n.is_in_group(g):
			return true
	return false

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
	# Yay gerilimi: kiris oyuncuya dogru cekilir, doluluk cubugu dolar
	var draw_target := clampf(charge_time / 1.1, 0.0, 1.0) if (is_charging and weapon_mode == 2) else 0.0
	_bow_draw = lerpf(_bow_draw, draw_target, clampf(delta * 18.0, 0.0, 1.0))
	if _bow_string:
		_bow_string.position.z = lerpf(0.12, 0.32, _bow_draw)
	if _draw_bar:
		_draw_bar.visible = _bow_draw > 0.03
		if _draw_bar.visible:
			_draw_bar.offset_right = -24.0 + 48.0 * _bow_draw
			_draw_bar.color = Color(0.4, 1.0, 0.5, 0.85).lerp(Color(1.0, 0.55, 0.2, 0.95), _bow_draw)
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

func _is_on_ladder() -> bool:
	for n in get_tree().get_nodes_in_group("ladder"):
		if n is Area3D and n.overlaps_body(self):
			return true
	return false

## Çömelme durumunu günceller: kapsül boyu, kafa yüksekliği ve kalkış kontrolü.
func _update_crouch(delta: float, on_ladder: bool) -> void:
	var pressed := InputBindings.is_pressed("crouch")
	if pressed and is_on_floor() and not on_ladder:
		_crouch_amount = minf(1.0, _crouch_amount + delta * 8.0)
	elif _crouch_amount > 0.0 and _can_stand():
		_crouch_amount = maxf(0.0, _crouch_amount - delta * 8.0)
	if _collision_shape and _collision_shape.shape is CapsuleShape3D:
		var cap := _collision_shape.shape as CapsuleShape3D
		cap.height = lerpf(STAND_CAPSULE_HEIGHT, CROUCH_CAPSULE_HEIGHT, _crouch_amount)
		_collision_shape.position.y = cap.height * 0.5
	if head:
		head.position.y = lerpf(STAND_HEAD_Y, CROUCH_HEAD_Y, _crouch_amount)

## Baş üstünde kalkacak kadar yer var mı diye yukarı doğru ışın gönderir.
func _can_stand() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from := global_position + Vector3(0.0, CROUCH_CAPSULE_HEIGHT, 0.0)
	var to := global_position + Vector3(0.0, STAND_CAPSULE_HEIGHT + 0.2, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 0xFFFFFFFF
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()

## Oyuncunun altında yürünebilir zemin var mı diye aşağıya ışın gönderir.
func _has_ground_below() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from := global_position + Vector3(0.0, 0.2, 0.0)
	var to := global_position + Vector3(0.0, -60.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 0xFFFFFFFF
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()

## Harita dışına düşüldüyse en yakın kurtarma noktasına ışınlar.
func _check_off_map() -> void:
	if global_position.y < -450.0 or not _has_ground_below():
		_rescue_from_off_map()

func _rescue_from_off_map() -> void:
	var world := get_parent()
	var target := Vector3.INF
	if world and world.has_method("nearest_rescue_point"):
		target = world.nearest_rescue_point(global_position)
	if not target.is_finite():
		target = Vector3(0.0, 1.0, 0.0)
	velocity = Vector3.ZERO
	_falling = false
	_fall_peak_y = 0.0
	if world and world.has_method("_teleport_player"):
		world._teleport_player(target)
	else:
		global_position = target
	_show_toast(_tr("notice.rescued"))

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

	_update_crouch(delta, on_ladder)

	if (InputBindings.is_pressed("jump") or touch_jump) and is_on_floor() and not on_ladder and _crouch_amount < 0.5:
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
	var is_crouching := _crouch_amount > 0.5
	var wants_sprint := (InputBindings.is_pressed("sprint") or touch_move.length() > 0.85) and not on_ladder and stamina > 1.0 and not is_crouching
	var is_sprinting := wants_sprint and direction != Vector3.ZERO
	var current_speed := speed * move_speed_mult
	if is_crouching:
		current_speed *= CROUCH_SPEED_MULT
	if is_sprinting:
		current_speed = speed * 1.8 * move_speed_mult

	if direction != Vector3.ZERO:
		var target_velocity := direction * current_speed
		velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)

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
	# Harita dışına düşme: havada iken periyodik olarak alt ışını; zemin yoksa kurtar
	if not is_on_floor():
		_offmap_check_timer += delta
		if _offmap_check_timer >= 0.2:
			_offmap_check_timer = 0.0
			_check_off_map()
	else:
		_offmap_check_timer = 0.0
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
		if in_water:
			# Sudan susuzluk otomatik dolar
			thirst = minf(100.0, thirst + 30.0 * delta)
		var water_y: float = world._get_height(global_position.x, global_position.z)
		var water_depth := water_y - global_position.y
		# Ayaklar sudayken ıslak sayılır (köprü üstünde gezen ıslanmaz)
		_feet_wet = in_water and water_depth > -0.3
		if in_water and water_depth > 0.0 and water_depth <= water_damage_depth and not is_underwater:
			if _step_dist >= 2.4 and _water_splash_audio:
				_water_splash_audio.stream = SFX.make_water_splash()
				_water_splash_audio.play()
	# Sudan çıkınca ayak izleri bir süre kalır
	if _was_feet_wet and not _feet_wet:
		_wet_feet_timer = 30.0
		_last_footprint_pos = global_position
	_was_feet_wet = _feet_wet

	# Islak ayak izleri
	if _wet_feet_timer > 0.0:
		_wet_feet_timer = maxf(_wet_feet_timer - delta, 0.0)
		_footprint_timer -= delta
		if is_on_floor() and hspeed > 0.6 and not is_underwater and not _feet_wet and _footprint_timer <= 0.0:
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

	# --- Baş sallanması (head bob) ---
	hspeed = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 1.0:
		var bob_speed := HEAD_BOB_WALK_SPEED
		var bob_amount := HEAD_BOB_WALK_AMOUNT
		wants_sprint = (InputBindings.is_pressed("sprint") or touch_move.length() > 0.85) and not _is_on_ladder() and stamina > 1.0
		if wants_sprint:
			bob_speed = HEAD_BOB_SPRINT_SPEED
			bob_amount = HEAD_BOB_SPRINT_AMOUNT
		# Sprintte FOV genişlemesi
		if camera:
			var target_fov := _base_fov + (8.0 if wants_sprint else 0.0)
			if _is_zoomed:
				target_fov = 45.0
			if absf(camera.fov - target_fov) > 0.1:
				camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 10.0, 0.0, 1.0))
		_head_bob_timer += delta * bob_speed
		_head_bob_amount = lerpf(_head_bob_amount, bob_amount, delta * 5.0)
		var bob_x := sin(_head_bob_timer * 2.0) * _head_bob_amount * 0.5
		var bob_y := absf(sin(_head_bob_timer)) * _head_bob_amount
		camera.position = Vector3(bob_x, bob_y, 0.0)
	else:
		# FOV yavaşça normale dön
		if camera and not _is_zoomed:
			if absf(camera.fov - _base_fov) > 0.1:
				camera.fov = lerpf(camera.fov, _base_fov, clampf(delta * 10.0, 0.0, 1.0))
		# Kamera pozisyonunu yavaşça sıfırla
		if camera:
			camera.position = camera.position.lerp(Vector3.ZERO, delta * 8.0)
		_head_bob_timer = 0.0
		_head_bob_amount = 0.0

	# --- Geri tepme (recoil) azalması ---
	if _recoil_pitch != 0.0 or _recoil_yaw != 0.0:
		_recoil_pitch = lerpf(_recoil_pitch, 0.0, delta * RECOIL_DECAY_SPEED)
		_recoil_yaw = lerpf(_recoil_yaw, 0.0, delta * RECOIL_DECAY_SPEED)
		if absf(_recoil_pitch) < 0.001:
			_recoil_pitch = 0.0
		if absf(_recoil_yaw) < 0.001:
			_recoil_yaw = 0.0
		if camera:
			camera.rotation.x = _recoil_pitch
			camera.rotation.y = _recoil_yaw

	# --- Muzzle flash ---
	if _muzzle_timer > 0.0:
		_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
		if _muzzle_flash:
			_muzzle_flash.color.a = _muzzle_timer / MUZZLE_FLASH_DURATION
			_muzzle_flash.visible = _muzzle_timer > 0.0
			if _muzzle_timer <= 0.0:
				_muzzle_flash.visible = false

	_pickup_stuck_arrows()


# --- Modullere tasinan fonksiyonlar icin delege (dis API korunur) ---
func _add_hunger(v: float) -> void:
	return inventory._add_hunger(v)
func _apply_recoil(amount: float) -> void:
	return weapons._apply_recoil(amount)
func _bag_full() -> bool:
	return inventory._bag_full()
func _bag_load() -> float:
	return inventory._bag_load()
func _can_carry(weight: float) -> bool:
	return inventory._can_carry(weight)
func _can_carry_item(var_name: String, amount: int) -> bool:
	return inventory._can_carry_item(var_name, amount)
func _has_bag_room(var_name: String, amount: int = 1) -> bool:
	return inventory._can_carry_item(var_name, amount)
func _slots_used() -> int:
	return inventory._slots_used()
func _collect_arena_reward(body: Node) -> void:
	return inventory._collect_arena_reward(body)
func _find_prompt_target() -> Node:
	return interaction._find_prompt_target()
func _game_hours() -> float:
	return inventory._game_hours()
func _get_aim_target(_spawn_pos: Vector3) -> Vector3:
	return interaction._get_aim_target(_spawn_pos)
func _holding_ball() -> bool:
	return interaction._holding_ball()
func _hotbar_var_for_slot(slot: int) -> String:
	return inventory._hotbar_var_for_slot(slot)
func _interact_hint_text(target: Node) -> String:
	return interaction._interact_hint_text(target)
func _near_drinkable_water() -> bool:
	return interaction._near_drinkable_water()
func _npc_aim_score(n: Node) -> float:
	return weapons._npc_aim_score(n)
func _pick_aimed_npc() -> Node:
	return weapons._pick_aimed_npc()
func _pickup_stuck_arrows() -> void:
	return weapons._pickup_stuck_arrows()
func _quick_use_food() -> void:
	return inventory._quick_use_food()
func _release_grab() -> void:
	return interaction._release_grab()
func _report_event(kind: String) -> void:
	return inventory._report_event(kind)
func _set_weapon_mode(mode: int) -> void:
	return weapons._set_weapon_mode(mode)
func _shoot(charge: float = 0.0) -> void:
	return weapons._shoot(charge)
func _show_damage_number(amount: int, world_pos: Vector3) -> void:
	return weapons._show_damage_number(amount, world_pos)
func _show_hit_marker() -> void:
	return weapons._show_hit_marker()
func _show_muzzle_flash() -> void:
	return weapons._show_muzzle_flash()
func _stick_arrow_to_body(arrow: RigidBody3D, hit_body: Node3D, gtf: Transform3D) -> void:
	return weapons._stick_arrow_to_body(arrow, hit_body, gtf)
func _sync_weapon_view() -> void:
	return weapons._sync_weapon_view()
func _throw_ball(charge: float) -> void:
	return interaction._throw_ball(charge)
func _try_grab() -> void:
	return interaction._try_grab()
func _try_grab_drone() -> void:
	return interaction._try_grab_drone()
func _try_interact() -> void:
	return interaction._try_interact()
func _update_bag_ui() -> void:
	return inventory._update_bag_ui()
func _update_grab(delta: float) -> void:
	return interaction._update_grab(delta)
func _update_hotbar() -> void:
	return inventory._update_hotbar()
func _use_hotbar_slot(slot: int) -> void:
	return inventory._use_hotbar_slot(slot)
func _use_item_var(var_name: String) -> void:
	return inventory._use_item_var(var_name)
func _virtual_secondary(down: bool) -> void:
	return weapons._virtual_secondary(down)
func _weapon_name() -> String:
	return weapons._weapon_name()
func add_item(var_name: String, amount: int = 1) -> int:
	return inventory.add_item(var_name, amount)
func assign_hotbar(var_name: String, slot: int) -> void:
	return inventory.assign_hotbar(var_name, slot)
func collect_apple(amount: int = 1) -> bool:
	return inventory.collect_apple(amount)
func collect_bolt_reward(amount: int = 1) -> bool:
	return inventory.collect_bolt_reward(amount)
func collect_arrow_reward(amount: int = 1) -> bool:
	return inventory.collect_arrow_reward(amount)
func collect_cooked_meat(amount: int = 1) -> void:
	return inventory.collect_cooked_meat(amount)
func collect_dried_meat(amount: int = 1) -> void:
	return inventory.collect_dried_meat(amount)
func collect_fruit(amount: int = 1) -> bool:
	return inventory.collect_fruit(amount)
func collect_meat(amount: int = 1) -> bool:
	return inventory.collect_meat(amount)
func collect_wood(amount: int = 1) -> bool:
	return inventory.collect_wood(amount)
func cook_corn_meal() -> void:
	return inventory.cook_corn_meal()
func cook_potato_meal() -> void:
	return inventory.cook_potato_meal()
func craft_arrows() -> void:
	return inventory.craft_arrows()
func craft_dried_meat() -> void:
	return inventory.craft_dried_meat()
func drink() -> void:
	return interaction.drink()
func eat_food(kind: String) -> void:
	return inventory.eat_food(kind)
func eat_fruit() -> void:
	return inventory.eat_fruit()
func heal_with_meat() -> void:
	return inventory.heal_with_meat()
func hotbar_slot_for(var_name: String) -> int:
	return inventory.hotbar_slot_for(var_name)
func tick_meat_spoil(hours: float) -> void:
	return inventory.tick_meat_spoil(hours)
func virtual_fire_down() -> void:
	return weapons.virtual_fire_down()
func virtual_fire_up() -> void:
	return weapons.virtual_fire_up()
