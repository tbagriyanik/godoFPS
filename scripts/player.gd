class_name Player
extends CharacterBody3D

const Models := preload("res://scripts/models.gd")
const MD := preload("res://scripts/model_detail.gd")
const WeaponSystemScript := preload("res://scripts/player/weapon_system.gd")
const PlayerInventoryScript := preload("res://scripts/player/player_inventory.gd")
const PlayerInteractionScript := preload("res://scripts/player/player_interaction.gd")
const PlayerMovementScript := preload("res://scripts/player/player_movement.gd")
const PlayerHUDScript := preload("res://scripts/player/player_hud.gd")
const PlayerSurvivalScript := preload("res://scripts/player/player_survival.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const NPC_INTERACT_GROUPS := ["girl_npc", "gul_npc", "merchant", "city_pedestrians"]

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
@onready var interact_label: RichTextLabel = get_node_or_null("../HUD/InteractLabel")
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D
const UIIcons := preload("res://scripts/ui_icons.gd")

## Yüzey türleri (ayak sesi çeşitliliği için)
const SURFACE_DEFAULT := 0
const SURFACE_GRASS := 1
const SURFACE_STONE := 2
const SURFACE_WOOD := 3
const SURFACE_METAL := 4
const SURFACE_WATER := 5
const SURFACE_SNOW := 6
const SURFACE_CONCRETE := 7
const SURFACE_SAND := 8

var _current_surface: int = SURFACE_DEFAULT
var _ground_ray: RayCast3D = null

# Çömelme (crouch)
## FPS oyuncusu referans boyutu (metre). Insan ve hayvan orantıları bu
## boyuta gore ayarlanir: yetiskin insan ~1.6-1.8 m, buyuk hayvanlar
## 0.5-1.0 m, kucuk hayvanlar 0.2-0.4 m olmali.
const STAND_CAPSULE_HEIGHT := 1.8
const PLAYER_HEIGHT := 1.8
const CROUCH_CAPSULE_HEIGHT := 1.05
const STAND_HEAD_Y := 1.6
const CROUCH_HEAD_Y := 0.9
const CROUCH_SPEED_MULT := 0.55

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var in_drone: bool = false
var meat_count: int = 0
const MEAT_SPOIL_HOURS: float = 24.0
var meat_spoil_queue: Array[float] = []
var wood_count: int = 0
var stone_count: int = 0
var arrow_count: int = 0
var bolt_count: int = 0
# Özel ok türleri: yay seçili ok türünü harcar, biterse normal oka döner.
var fire_arrow_count: int = 0
var poison_arrow_count: int = 0
var explosive_arrow_count: int = 0
## 0 = normal, 1 = ateşli, 2 = zehirli, 3 = patlayıcı (Combat.DamageType sırası ile uyumlu)
var ammo_type: int = 0
var fruit_count: int = 0
var potato_count: int = 0
var corn_count: int = 0
var milk_count: int = 0
var meal_count: int = 0
var apple_count: int = 0
var weapon_mode: int = 1 # 1 = Taş, 2 = Ok, 3 = Arbalet, 4 = Kılıç (yakın dövüş)
var has_crossbow: bool = false
## Yakın dövüş kılıcı: hafif kesme (sol tık) ve ağır ezme (basılı tut).
var has_sword: bool = true
var money: int = 0
var armor_level: int = 0 # 0=yok, 1=%15, 2=%30, 3=%45 hasar azaltma
var armor_set: int = 0 # 0=yok, 1=deri (hafif), 2=demir (ağır)
## Ağır zırh hareketi yavaşlatır; zalim etkilerle birlikte çarpılır.
var armor_speed_mult: float = 1.0
## Geçici durum etkisi (yanma/zehirlenme/soğuk): hız çarpanı + süreli hasar.
var status_kind: int = -1
var status_timer: float = 0.0
var status_dps: float = 0.0
var status_speed_mult: float = 1.0
var _status_tick: float = 0.0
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
var venom_count: int = 0
var tonic_count: int = 0
var spice_count: int = 0
var flashlight_count: int = 0
var flashlight_on: bool = false
var _flashlight: SpotLight3D = null
var mine_end_reward_claimed: bool = false

# Keşif ve hazine eşyaları
var treasure_map_count: int = 0
var rusted_key_count: int = 0
var weathered_key_count: int = 0
var ancient_coin_count: int = 0
var old_ring_count: int = 0
var broken_compass_count: int = 0
var strange_amulet_count: int = 0
var hotbar_assign: Dictionary = {"fruit_count": 5, "apple_count": 6}

# HUD bar referansları (PlayerHUD tarafından oluşturulur)
var health_bar: ProgressBar
var armor_bar: ProgressBar
var stamina_bar: ProgressBar
var bag_bar: ProgressBar
var hunger_bar: ProgressBar
var thirst_bar: ProgressBar

var hunger: float = 100.0
var _survival_warn_cd: float = 0.0
var _damage_vignette: ColorRect = null
var _damage_vignette_alpha: float = 0.0
var _mine_pickaxe: Node3D = null
var _mine_headlamp: SpotLight3D = null
var in_mine_mode: bool = false
var poison_timer: float = 0.0
var mushroom_poisoned: bool = false
var _poison_label: Label = null
var _poison_vignette: ColorRect = null
var _poison_effect_time: float = 0.0
var _pickaxe_swing: float = 0.0

var thirst: float = 100.0
const FOOD_HUNGER := {"meat": 20.0, "cooked": 45.0, "dried": 30.0, "fruit": 15.0, "apple": 15.0, "potato": 20.0, "corn": 20.0, "milk": 8.0, "meal": 45.0, "tonic": 10.0, "spice": 40.0}
# Meyve/elma su içerir: yemek açlığı kadar olmasa da susuzluğu biraz giderir.
const FOOD_THIRST := {"fruit": 12.0, "apple": 12.0, "milk": 35.0, "tonic": 5.0, "spice": 15.0}
const BAG_SLOTS: int = 24
const ITEM_STACK_LIMIT: int = 20
const HOTBAR_EDIBLE := {
	"meat_count": "meat",
	"cooked_meat_count": "cooked",
	"dried_meat_count": "dried",
	"fruit_count": "fruit",
	"apple_count": "apple",
	"potato_count": "potato",
	"corn_count": "corn",
	"milk_count": "milk",
	"meal_count": "meal",
	"tonic_count": "tonic",
	"spice_count": "spice",
}
const HOTBAR_ICONS := {
	"meat_count": "meat",
	"cooked_meat_count": "cooked_meat",
	"dried_meat_count": "dried_meat",
	"fruit_count": "fruit",
	"apple_count": "apple",
	"potato_count": "potato",
	"corn_count": "corn",
	"milk_count": "milk",
	"meal_count": "meal",
	"tonic_count": "tonic",
	"spice_count": "spice",
	"arrow_count": "bow",
	"bolt_count": "bolt",
	"fire_arrow_count": "arrow",
	"poison_arrow_count": "arrow",
	"explosive_arrow_count": "arrow",
}
const HOTBAR_FOOD_ORDER: Array = ["meat_count", "cooked_meat_count", "dried_meat_count", "fruit_count", "apple_count", "potato_count", "corn_count", "milk_count", "meal_count", "tonic_count", "spice_count"]

var _footstep_sounds: Array[AudioStreamPlayer] = []
var _toast_label: Label = null
var _toast_timer: float = 0.0

# --- Etkileşimli hedef üzerinde çerçeve vurgulama (E ile seçilebilir eşya/NPC) ---
# Hedefin malzemesini boyamak yerine etrafına parlayan ince bir 3B çerçeve çizilir.
var _highlighted_target: Node = null
var _highlight_frame: MeshInstance3D = null
var _highlight_mat: StandardMaterial3D = null
var _highlight_pulse: float = 0.0

func _clear_highlight() -> void:
	if _highlight_frame and is_instance_valid(_highlight_frame):
		_highlight_frame.queue_free()
	_highlight_frame = null
	_highlight_mat = null
	_highlighted_target = null

func _target_local_aabb(target: Node3D) -> AABB:
	var meshes: Array = []
	if target is MeshInstance3D:
		meshes.append(target)
	for child in target.find_children("*", "MeshInstance3D", true, false):
		meshes.append(child)
	var inv := target.global_transform.affine_inverse()
	var result := AABB()
	var found := false
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = inv * mi.global_transform
		var box: AABB = xf * mi.get_aabb()
		if found:
			result = result.merge(box)
		else:
			result = box
			found = true
	return result

func _build_frame_mesh(box: AABB) -> ArrayMesh:
	var b := box.grow(0.04)
	var pos := b.position
	var size := b.size
	var min_dim := minf(size.x, minf(size.y, size.z))
	# İnce çerçeve: kenar kalınlığı nesne boyutuna göre ölçeklenir ama çok kalınlaşmaz.
	var t := clampf(min_dim * 0.015, 0.005, 0.018)
	var mid := b.get_center()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 12 kenar çubuğu: her eksende 4 kenar
	for i in 4:
		var a := float(i & 1)
		var c := float((i >> 1) & 1)
		var along_x := BoxMesh.new()
		along_x.size = Vector3(size.x + t, t, t)
		st.append_from(along_x, 0, Transform3D(Basis(), Vector3(mid.x, pos.y + size.y * a, pos.z + size.z * c)))
		var along_y := BoxMesh.new()
		along_y.size = Vector3(t, size.y + t, t)
		st.append_from(along_y, 0, Transform3D(Basis(), Vector3(pos.x + size.x * a, mid.y, pos.z + size.z * c)))
		var along_z := BoxMesh.new()
		along_z.size = Vector3(t, t, size.z + t)
		st.append_from(along_z, 0, Transform3D(Basis(), Vector3(pos.x + size.x * a, pos.y + size.y * c, mid.z)))
	return st.commit()

func _apply_highlight(target: Node) -> void:
	if target == _highlighted_target:
		return
	_clear_highlight()
	if target == null or not (target is Node3D):
		return
	var node3d := target as Node3D
	var box := _target_local_aabb(node3d)
	if box.size == Vector3.ZERO:
		return
	if _highlight_mat == null:
		_highlight_mat = StandardMaterial3D.new()
		_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_highlight_mat.albedo_color = Color(1.0, 0.84, 0.32, 0.85)
	var frame := MeshInstance3D.new()
	frame.name = "InteractHighlightFrame"
	frame.mesh = _build_frame_mesh(box)
	frame.material_override = _highlight_mat
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node3d.add_child(frame)
	_highlight_frame = frame
	_highlighted_target = target
	_highlight_pulse = 0.0

func _update_highlight_pulse(delta: float) -> void:
	if _highlight_frame == null or not is_instance_valid(_highlight_frame):
		return
	_highlight_pulse += delta
	var k := 0.5 + 0.5 * sin(_highlight_pulse * 5.0)
	if _highlight_mat:
		_highlight_mat.albedo_color = Color(1.0, 0.84, 0.32, 0.55 + 0.4 * k)

# --- Dinamik çapraz işaret (nişan) geri bildirimi ---

## Ateş anında işareti kısa süre açar (WeaponSystem çağırır).
func _crosshair_kick(px: float) -> void:
	var cross := _crosshair as HudCrosshair
	if cross:
		cross.add_kick(px)

# --- "Oyun hissi" geri bildirimleri: uçan yazı, ekran parlaması, hit-stop ---

## Dünya konumunda beliren, büyüyerek yükselen ve sönen yazı.
## Ödül/para kazanımları ve hasar sayıları aynı yolu kullanır.
func _show_floating_text(text: String, world_pos: Vector3, color: Color = Color(1.0, 1.0, 1.0), font_size: int = 22, rise: float = 46.0) -> void:
	var hud := get_node_or_null("../HUD")
	if hud == null or not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	var screen_pos := Vector2.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam:
		screen_pos = cam.unproject_position(world_pos) - get_viewport().get_visible_rect().size * 0.5
	lbl.offset_left = screen_pos.x - 60.0
	lbl.offset_right = screen_pos.x + 60.0
	lbl.offset_top = screen_pos.y - 16.0
	lbl.offset_bottom = screen_pos.y + 16.0
	hud.add_child(lbl)
	# Belirirken büyür, yükselir, sonra söner: klasik "juice" hissi.
	lbl.pivot_offset = Vector2(60.0, 16.0)
	lbl.scale = Vector2(0.55, 0.55)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "offset_top", lbl.offset_top - rise, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "offset_bottom", lbl.offset_bottom - rise, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5).set_delay(0.45)
	tw.chain().tween_callback(lbl.queue_free)

## Kısa süreli zaman yavaşlaması: vuruş/kırma anının ağırlığını hissettirir.
## 90 ms içinde tekrar çağrılırsa yok sayılır (üst üste binmesin).
func _impact_freeze(scale: float = 0.08, duration: float = 0.055) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hitstop_ms <= 90:
		return
	_last_hitstop_ms = now
	var prev_scale := Engine.time_scale
	Engine.time_scale = scale
	get_tree().create_timer(duration, true, false, true).timeout.connect(func() -> void:
		Engine.time_scale = prev_scale
	)

## Nişan işaretinin açıklığını oyuncu durumuna göre günceller: duruş ve zoom
## daraltır, yürüme/koşma/havada olma ve yay çekişi açıklık verir.
func _update_crosshair_feedback() -> void:
	var cross := _crosshair as HudCrosshair
	if cross == null:
		return
	cross.set_spread(HudCrosshair.spread_for_state(
		Vector2(velocity.x, velocity.z).length(),
		speed,
		is_on_floor(),
		is_charging and weapon_mode == 2,
		_bow_draw,
		_is_zoomed))
var is_underwater: bool = false
var _underwater_overlay: ColorRect = null
var _bubble_particles: GPUParticles3D = null
var _pickup_area: Area3D = null

# --- Ayak ıslaklığı / iz bırakma (PlayerMovement ve PlayerHUD tarafından erişilir) ---
var _wet_feet_timer: float = 0.0
var _feet_wet: bool = false
var _footprint_timer: float = 0.0
var _last_footprint_pos: Vector3 = Vector3.ZERO
var _step_dist: float = 0.0

# --- Ses (PlayerHUD tarafından oluşturulur, diğer modüller player üzerinden erişir) ---
var _step_audio: AudioStreamPlayer = null
var _eat_audio: AudioStreamPlayer = null
var _water_splash_audio: AudioStreamPlayer = null
var _switch_audio: AudioStreamPlayer = null

# --- Hotbar (PlayerHUD tarafından oluşturulur, diğer modüller player üzerinden erişir) ---
var _hotbar_labels: Array = []
var _hotbar_icons: Array = []
var _hotbar_panels: Array = []
var _hotbar_key_labels: Array = []

@warning_ignore("unused_private_class_variable")
var _grabbed: RigidBody3D = null
@warning_ignore("unused_private_class_variable")
var _grabbed_drone: Node3D = null
var _grab_label: Label = null
var _arrow_pickup_cooldown: float = 0.0
var _drone: Node3D = null
var _bow: Node3D = null
var _crossbow: Node3D = null
var _sword: Node3D = null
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

# --- Görsel iyileştirmeler ---
var _head_bob_timer: float = 0.0
var _head_bob_amount: float = 0.0
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _damage_shake: float = 0.0
var _hit_shake: float = 0.0
var _last_hitstop_ms: int = 0
var _damage_source_pos: Vector3 = Vector3.INF
var _damage_dir_timer: float = 0.0
var _crosshair: Control = null
var _muzzle_flash: ColorRect = null
var _muzzle_timer: float = 0.0
const HEAD_BOB_WALK_SPEED := 8.0
const HEAD_BOB_SPRINT_SPEED := 14.0
const HEAD_BOB_WALK_AMOUNT := 0.015
const HEAD_BOB_SPRINT_AMOUNT := 0.03
const RECOIL_DECAY_SPEED := 6.0
const MUZZLE_FLASH_DURATION := 0.06

# Dokunmatik kontrol girdisi
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var touch_jump := false
# Gamepad: sol analog hareket, sağ analog bakış (player_movement ve _process okur)
var gp_move := Vector2.ZERO
var gp_look := Vector2.ZERO
var _gp_fire_prev := false
var _gp_aim_prev := false
var _gp_lb_prev := false
var _gp_rb_prev := false
# Hareket bulanıklığı için bakış hızı (piksel/kare), player_hud okur
var _look_vel := Vector2.ZERO
var _look_vel_sm := Vector2.ZERO

# Renk körü dostu HUD renkleri
const CB_HEALTH := Color(0.25, 0.55, 0.95)
const CB_STAMINA := Color(0.95, 0.7, 0.15)
const CB_BAG := Color(0.65, 0.4, 0.9)
const HUD_HEALTH := Color(0.95, 0.2, 0.2)
const HUD_STAMINA := Color(0.2, 0.85, 0.35)
const HUD_BAG := Color(0.95, 0.55, 0.15)
var colorblind_mode: bool = false

# --- Modüller ---
var weapons: WeaponSystem
var inventory: PlayerInventory
var interaction: PlayerInteraction
var movement: PlayerMovement
var hud: PlayerHUD
var survival: PlayerSurvival

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _refresh_ui_texts() -> void:
	hud._refresh_ui_texts()

func _style_hud_bar(bar: ProgressBar, fill_color: Color, height: int = 20) -> void:
	hud._style_hud_bar(bar, fill_color, height)

func _ready() -> void:
	# Hayvanların kaçma ve bekçi köpeğinin oyuncuyu takip etme mantığı
	# bu gruba bakar; oyuncu daha önce hiçbir gruba eklenmiyordu.
	add_to_group("player")
	weapons = WeaponSystemScript.new(self)
	inventory = PlayerInventoryScript.new(self)
	interaction = PlayerInteractionScript.new(self)
	movement = PlayerMovementScript.new(self)
	hud = PlayerHUDScript.new(self)
	survival = PlayerSurvivalScript.new(self)

	hud.setup_hud()
	if get_parent() != null and get_parent().name == "CityWorld":
		weapon_mode = 1

	# Etkileşim ray'i mantar katmanını (2) da taramalı; gövde çarpışması katman 1 ile sınırlı.
	if raycast:
		raycast.collision_mask |= 1 << 1

	# Yeraltı raycast'i: ayak sesi yüzey tespiti için
	_ground_ray = get_node_or_null("GroundRayCast")
	if not _ground_ray:
		_ground_ray = RayCast3D.new()
		_ground_ray.name = "GroundRayCast"
		_ground_ray.position = Vector3(0.0, 0.9, 0.0)
		_ground_ray.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_ground_ray.target_position = Vector3(0.0, 0.0, 2.0)  # Aşşağıya doğru uzun ray (local +Z = global -Y)
		_ground_ray.enabled = true
		add_child(_ground_ray)

	_drone = get_node_or_null("../Drone") as Node3D

	# Silah modelleri (bow, crossbow) - PlayerMovement'in _physics_process'ta
	# _bow_draw ve _draw_bar kullanır; burada oluşturulur.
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
	# Menüde kayıtlı FOV tercihi oyun açılışında da geçerli olur (eskiden
	# yalnızca ayar kaydırıcısı oynatılınca uygulanıyordu).
	GameSettings.ensure_loaded()
	set_base_fov(GameSettings.fov)

	_build_sword_view()

	# Hızlı eşya çarkı (G basılı tutunca radyal menü)
	var wheel := CanvasLayer.new()
	wheel.set_script(load("res://scripts/quick_wheel.gd"))
	add_child(wheel)

	_refresh_ui_texts()

## Yakın dövüş kılıcı: kamera altında tutulan görünüm modeli.
## Hafif saldırı kesme, ağır saldırı ezme hasarı verir (bkz. WeaponSystem._melee_attack).
func _build_sword_view() -> void:
	_sword = Node3D.new()
	_sword.name = "Sword"
	_sword.position = Vector3(0.40, -0.34, -0.62)
	_sword.rotation_degrees = Vector3(-14.0, -26.0, 22.0)
	_sword.visible = false
	camera.add_child(_sword)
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
	_sword.add_child(blade)

	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.030
	tm.height = 0.12
	tm.radial_segments = 4
	tm.material = edge_mat
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.71, 0.0)
	_sword.add_child(tip)

	# Kan oluğu: bıçağın ortasında ince çıkıntı
	var fuller := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.016, 0.48, 0.016)
	fm.material = edge_mat
	fuller.mesh = fm
	fuller.position = Vector3(0.0, 0.32, 0.0)
	_sword.add_child(fuller)

	# Balçak (guard)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.20, 0.028, 0.038)
	gm.material = guard_mat
	guard.mesh = gm
	guard.position = Vector3(0.0, 0.02, 0.0)
	_sword.add_child(guard)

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
	_sword.add_child(grip)

	var pommel := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.028
	pm.height = 0.048
	pm.material = guard_mat
	pommel.mesh = pm
	pommel.position = Vector3(0.0, -0.155, 0.0)
	_sword.add_child(pommel)

## Yeraltı raycast'i ile yüzey türünü tespit eder.
## Dönen değer: SURFACE_* sabitlerinden biri.
func _detect_surface() -> int:
	# Konuma göre yüzey (ev içi, su, kıyı, yol izi, avlu); yoksa collider adı
	var world := get_parent()
	if world and world.has_method("_is_in_house"):
		var p := global_position
		if world._is_in_house(p.x, p.z, 0.0):
			return SURFACE_WOOD
		if world._is_in_water(p.x, p.z):
			return SURFACE_WATER
		if world._is_shore(p.x, p.z):
			return SURFACE_SAND
		if world._is_trail(p.x, p.z):
			return SURFACE_STONE
		if world._is_dirt_ground(p.x, p.z):
			return SURFACE_GRASS
	if not _ground_ray:
		return SURFACE_DEFAULT
	_ground_ray.force_raycast_update()
	if not _ground_ray.is_colliding():
		return SURFACE_DEFAULT
	var collider = _ground_ray.get_collider()
	if collider == null:
		return SURFACE_DEFAULT
	var name: String = str(collider.get("name")).to_lower()
	var meta_surface: Variant = collider.get("surface_type")
	if meta_surface != null:
		return int(meta_surface)
	if "grass" in name or "çim" in name or "dirt" in name or "toprak" in name:
		return SURFACE_GRASS
	if "stone" in name or "taş" in name or "rock" in name or "kaya" in name:
		return SURFACE_STONE
	if "wood" in name or "ahşap" in name or "plank" in name:
		return SURFACE_WOOD
	if "metal" in name or "demir" in name or "steel" in name:
		return SURFACE_METAL
	if "water" in name or "su" in name or "lake" in name or "göl" in name:
		return SURFACE_WATER
	if "snow" in name or "kar" in name:
		return SURFACE_SNOW
	if "concrete" in name or "beton" in name or "city" in name or "şehir" in name or "road" in name or "yol" in name:
		return SURFACE_CONCRETE
	return SURFACE_DEFAULT

## Yüzey türüne göre uygun ayak sesini çalar.
func _play_footstep_for_surface(surface: int) -> void:
	if not _step_audio:
		return
	var stream: AudioStream = null
	match surface:
		SURFACE_GRASS, SURFACE_SNOW, SURFACE_SAND, SURFACE_CONCRETE:
			stream = SFX.make_footstep_file("generic")
		SURFACE_STONE:
			stream = SFX.make_footstep_file("stone")
		SURFACE_WOOD:
			stream = SFX.make_footstep_file("wood")
		SURFACE_METAL:
			stream = SFX.make_footstep_file("metal")
		SURFACE_WATER:
			stream = SFX.make_water_splash()
		_:
			stream = SFX.make_footstep_file("generic")
	if stream:
		_step_audio.stream = stream
		_step_audio.pitch_scale = randf_range(0.85, 1.15)
		if not _step_audio.playing:
			_step_audio.play()

# --- Modullere tasinan fonksiyonlar icin delege (dis API korunur) ---

# Movement
func _update_crouch(delta: float, on_ladder: bool) -> void:
	movement._update_crouch(delta, on_ladder)
func _can_stand() -> bool:
	return movement._can_stand()
func _has_ground_below() -> bool:
	return movement._has_ground_below()
func _check_off_map() -> void:
	movement._check_off_map()
func _rescue_from_off_map() -> void:
	movement._rescue_from_off_map()
func _is_on_ladder() -> bool:
	return movement._is_on_ladder()

# HUD
func _update_underwater_fx(delta: float) -> void:
	hud._update_underwater_fx(delta)
func _spawn_wet_footprint(pos: Vector3, color: Color = Color(0.12, 0.16, 0.22, 0.42), lifetime: float = 2.5) -> void:
	hud._spawn_wet_footprint(pos, color, lifetime)

func _spawn_dust_puff(pos: Vector3) -> void:
	hud._spawn_dust_puff(pos)
func refresh_hud() -> void:
	hud.refresh_hud()
func _update_armor_ui() -> void:
	hud._update_armor_ui()
func _show_toast(text: String, color: Color = Color.WHITE) -> void:
	hud._show_toast(text, color)
func _update_bag_ui() -> void:
	hud._update_bag_ui()
func _update_hotbar() -> void:
	hud._update_hotbar()
func apply_colorblind(on: bool) -> void:
	hud.apply_colorblind(on)
func apply_colorblind_mode(mode: int) -> void:
	hud.apply_colorblind_mode(mode)

# Survival
func apply_mine_poison(seconds: float = 90.0) -> void:
	survival.apply_mine_poison(seconds)
func clear_mine_poison() -> void:
	survival.clear_mine_poison()
func apply_mushroom_poison(seconds: float = 60.0) -> void:
	survival.apply_mushroom_poison(seconds)
func clear_mushroom_poison() -> void:
	survival.clear_mushroom_poison()
func set_mine_mode(enabled: bool) -> void:
	survival.set_mine_mode(enabled)
func set_drone_mode(enabled: bool) -> void:
	survival.set_drone_mode(enabled)
func take_damage(amount: float, source_pos: Vector3 = Vector3.INF, kind: int = -1) -> void:
	survival.take_damage(amount, source_pos, kind)

## Geçici durum etkisi (yanma/zehirlenme/soğuk): süreli hasar + hız etkisi.
func apply_status(kind: int, duration: float = 5.0, dps: float = 0.0) -> void:
	survival.apply_status(kind, duration, dps)

# --- Vuruş geri bildirimi: hit-stop + kan parçacığı + kamera sarsıntısı ---

## Oyuncu bir düşmana isabet ettirdiğinde çağrılır: kısa hit-stop,
## kan efekti (flesh) ve kamera sarsıntısı uygular.
func _combat_hit_feedback(world_pos: Vector3, flesh: bool, shake_amount: float = 0.3) -> void:
	_impact_freeze()
	if GameSettings.camera_shake:
		_hit_shake = minf(_hit_shake + shake_amount, 1.0)
	if flesh:
		SFX.spawn_blood_particles(world_pos)

# --- Silah yükseltmeleri (tüccarda para ile alınır, ganimetlerle de desteklenir) ---
var weapon_upgrades := {"stone": 0, "arrow": 0, "crossbow": 0}
const WEAPON_UPGRADE_MAX := 5
const WEAPON_UPGRADE_STEP := 0.12
const WEAPON_UPGRADE_PRICES := [80, 150, 280, 450, 700]

func weapon_upgrade_key(mode: int) -> String:
	return "stone" if mode == 1 else ("arrow" if mode == 2 else "crossbow")

func weapon_upgrade_level(mode: int) -> int:
	return int(weapon_upgrades.get(weapon_upgrade_key(mode), 0))

func weapon_damage_mult(mode: int) -> float:
	return 1.0 + float(weapon_upgrade_level(mode)) * WEAPON_UPGRADE_STEP

func _apply_heal(amount: float, flash_color: Color = Color(0.2, 0.9, 0.35)) -> void:
	survival._apply_heal(amount, flash_color)
func _show_game_over() -> void:
	survival._show_game_over()

## Zırh takımı (0=yok, 1=deri, 2=demir): HUD ve kayıt için tek giriş noktası.
func set_armor_set(set_id: int, minimum_level: int = 0) -> void:
	survival.apply_armor_set(set_id, minimum_level)

# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if in_drone:
		return
	var current_world := get_tree().current_scene
	var in_city := current_world != null and current_world.name == "CityWorld"
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := mouse_sensitivity * (0.5 if _is_zoomed else 1.0)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-event.relative.y * sens)
		head.rotation.x = clamp(head.rotation.x, -PI / 2.0, PI / 2.0)
		_look_vel += event.relative

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# İnşaat modunda silah ateşi devre dışı bırakılır.
		var world := get_tree().current_scene
		var bb := world.get_node_or_null("BaseBuilding") if world else null
		if bb and bb.build_mode:
			return
		if in_mine_mode and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_pickaxe_swing = 0.25
			if raycast and raycast.is_colliding():
				var hit := raycast.get_collider()
				if hit and hit.has_method("hit_by_pickaxe"):
					if hit.hit_by_pickaxe():
						_combat_hit_feedback(raycast.get_collision_point(), true)
				elif hit and hit.has_method("interact_with_player") and hit.name.begins_with("GoldOre"):
					hit.interact_with_player(self)
			return
		if event.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				# Ateş hazırlığı (kılıçta ağır saldırı şarjı) silah sisteminde yönetilir.
				weapons.virtual_fire_down()
		elif is_charging:
			weapons.virtual_fire_up()

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_virtual_secondary(event.pressed)

	if event is InputEventAction and event.pressed and event.action == "interact":
		_try_interact()

	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not in_city:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var modes: Array = [1, 2]
			if has_crossbow:
				modes.append(3)
			if has_sword:
				modes.append(4)
			var idx := modes.find(weapon_mode)
			idx = (idx + 1) % modes.size()
			_set_weapon_mode(modes[idx])

	# Gamepad düğmeleri: InputBindings.JOY_BINDS ile eşleşen eylemler
	if event is InputEventJoypadButton and event.pressed:
		if InputBindings.event_is("interact", event):
			_try_interact()
		elif not in_city and InputBindings.event_is("quick_eat", event):
			_quick_use_food()
		elif not in_city and InputBindings.event_is("dog_call", event):
			_call_guard_dogs()
		elif not in_city and InputBindings.event_is("flashlight", event):
			_toggle_flashlight()
		elif not in_city and InputBindings.event_is("build", event):
			_toggle_build_mode()

	if event is InputEventKey and event.pressed and not event.echo:
		if in_city and event.keycode >= KEY_1 and event.keycode <= KEY_9:
			get_viewport().set_input_as_handled()
			return
		if InputBindings.event_is("interact", event):
			_try_interact()
		elif not in_city and InputBindings.event_is("weapon_stone", event):
			_set_weapon_mode(1)
		elif not in_city and InputBindings.event_is("weapon_arrow", event):
			if weapon_mode == 2:
				# Yay zaten seçiliyse tuş ok türünü döndürür (normal/ateş/zehir/patlayıcı).
				weapons.cycle_ammo_type()
			else:
				_set_weapon_mode(2)
		elif not in_city and InputBindings.event_is("weapon_crossbow", event):
			_set_weapon_mode(3)
		elif not in_city and InputBindings.event_is("weapon_melee", event):
			_set_weapon_mode(4)
		elif not in_city and InputBindings.event_is("ammo_next", event):
			weapons.cycle_ammo_type()
		elif not in_city and event.keycode >= KEY_5 and event.keycode <= KEY_9:
			_use_hotbar_slot(event.keycode - KEY_5 + 5)
		elif not in_city and InputBindings.event_is("quick_eat", event):
			_quick_use_food()
		elif not in_city and InputBindings.event_is("dog_call", event):
			_call_guard_dogs()
		elif not in_city and InputBindings.event_is("flashlight", event):
			_toggle_flashlight()
		elif event.keycode == KEY_K:
			if not in_city:
				craft_arrows()
		elif not in_city and InputBindings.event_is("build", event):
			_toggle_build_mode()

## İnşaat modunu açar/kapatır. Açıkken fareyle yapı yerleştirilebilir.
func _toggle_build_mode() -> void:
	var world := get_tree().current_scene
	var bb := world.get_node_or_null("BaseBuilding") if world else null
	if bb == null:
		return
	if bb.build_mode:
		bb.exit_build_mode()
		_show_toast(_tr("build.mode_exited"))
	else:
		# Varsayılan olarak duvarla başla
		bb.enter_build_mode("wall")

func _call_guard_dogs() -> void:
	SFX.play_2d(SFX.make_whistle())
	for n in get_tree().get_nodes_in_group("animals"):
		if n.has_method("call_to_player"):
			n.call("call_to_player")

# --- Cep feneri (envanterden üretilen dayanıklı araç) ---
func _ensure_flashlight() -> void:
	if _flashlight != null or camera == null:
		return
	_flashlight = SpotLight3D.new()
	_flashlight.name = "PlayerFlashlight"
	_flashlight.light_color = Color(1.0, 0.95, 0.82)
	_flashlight.light_energy = 2.8
	_flashlight.spot_range = 20.0
	_flashlight.spot_angle = 45.0
	_flashlight.position = Vector3(0.0, 0.1, -0.1)
	_flashlight.visible = false
	camera.add_child(_flashlight)

func _toggle_flashlight() -> void:
	if flashlight_count <= 0:
		_show_toast(_tr("tool.no_flashlight"))
		return
	flashlight_on = not flashlight_on
	_ensure_flashlight()
	if _flashlight:
		_flashlight.visible = flashlight_on
	_show_toast(_tr("tool.flashlight_on") if flashlight_on else _tr("tool.flashlight_off"))

## Gamepad yoklaması: analog çubuklar, tetikleyiciler ve omuz düğmeleri.
## Kenar tetikli eylemler (zıpla, etkileşim vb.) InputBindings.is_pressed /
## event_is üzerinden JOY_BINDS ile zaten çalışır.
func _poll_gamepad(delta: float) -> void:
	gp_move = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if gp_move.length() < 0.18:
		gp_move = Vector2.ZERO
	gp_look = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if gp_look.length() < 0.15:
		gp_look = Vector2.ZERO
	if in_drone:
		return
	# Sağ analog bakış
	if gp_look != Vector2.ZERO:
		var gsens := mouse_sensitivity * 2.4 * (0.5 if _is_zoomed else 1.0)
		rotate_y(-gp_look.x * gsens * delta * 60.0)
		head.rotate_x(-gp_look.y * gsens * delta * 60.0)
		head.rotation.x = clamp(head.rotation.x, -PI / 2.0, PI / 2.0)
		_look_vel += gp_look * gsens * delta * 60.0
	# Tetikleyiciler: RT ateş, LT nişan
	var gp_fire := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	if gp_fire != _gp_fire_prev:
		if gp_fire:
			weapons.virtual_fire_down()
		else:
			weapons.virtual_fire_up()
		_gp_fire_prev = gp_fire
	var gp_aim := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4
	if gp_aim != _gp_aim_prev:
		_virtual_secondary(gp_aim)
		_gp_aim_prev = gp_aim
	# Omuz düğmeleri: LB önceki / RB sonraki silah
	var lb := Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)
	var rb := Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
	if lb and not _gp_lb_prev:
		_cycle_weapon(-1)
	if rb and not _gp_rb_prev:
		_cycle_weapon(1)
	_gp_lb_prev = lb
	_gp_rb_prev = rb

## Gamepad omuz düğmeleriyle silah çevirme (kaydırıcı ile aynı liste).
func _cycle_weapon(dir: int) -> void:
	var modes: Array = [1, 2]
	if has_crossbow:
		modes.append(3)
	if has_sword:
		modes.append(4)
	var idx := modes.find(weapon_mode)
	idx = posmod(idx + dir, modes.size())
	_set_weapon_mode(modes[idx])

func _is_npc_node(n: Node) -> bool:
	for g in NPC_INTERACT_GROUPS:
		if n.is_in_group(g):
			return true
	return false

func set_base_fov(f: float) -> void:
	_base_fov = f
	if camera and not _is_zoomed:
		camera.fov = f

# --- Process ---

func _process(delta: float) -> void:
	if flashlight_on and flashlight_count <= 0:
		flashlight_on = false
		if _flashlight:
			_flashlight.visible = false
	_auto_collect_nearby()
	_update_highlight_pulse(delta)
	# Dokunmatik bakış
	if touch_look != Vector2.ZERO and not in_drone:
		var lsens := mouse_sensitivity * (0.5 if _is_zoomed else 1.0)
		rotate_y(-touch_look.x * lsens)
		head.rotate_x(-touch_look.y * lsens)
		head.rotation.x = clamp(head.rotation.x, -PI / 2.0, PI / 2.0)
		_look_vel += touch_look
		touch_look = Vector2.ZERO

	_poll_gamepad(delta)
	# Bakış hızı yumuşatma (hareket bulanıklığı bu vektörü kullanır)
	_look_vel_sm = _look_vel_sm.lerp(_look_vel, clampf(delta * 12.0, 0.0, 1.0))
	_look_vel = Vector2.ZERO

	if cooldown_timer > 0.0:
		cooldown_timer = maxf(cooldown_timer - delta, 0.0)
	if is_charging:
		charge_time = minf(charge_time + delta, 1.2)

	# Yay gerilimi (2) / kılıç ağır saldırı şarjı (4)
	var draw_target := 0.0
	if is_charging and weapon_mode == 2:
		draw_target = clampf(charge_time / 1.1, 0.0, 1.0)
	elif is_charging and weapon_mode == 4:
		draw_target = clampf(charge_time / weapons.MELEE_HEAVY_CHARGE, 0.0, 1.0)
	_bow_draw = lerpf(_bow_draw, draw_target, clampf(delta * 18.0, 0.0, 1.0))
	if _bow_string:
		_bow_string.position.z = lerpf(0.12, 0.32, _bow_draw)
	if _draw_bar:
		_draw_bar.visible = _bow_draw > 0.03
		if _draw_bar.visible:
			_draw_bar.offset_right = -24.0 + 48.0 * _bow_draw
			_draw_bar.color = Color(0.4, 1.0, 0.5, 0.85).lerp(Color(1.0, 0.55, 0.2, 0.95), _bow_draw)

	# Arbalet zoom
	if camera:
		var target_fov := 45.0 if _is_zoomed else _base_fov
		if absf(camera.fov - target_fov) > 0.1:
			camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 12.0, 0.0, 1.0))

	# HUD güncellemeleri
	survival.tick_status(delta)
	hud._process(delta)
	# Nişan işareti: hareket/havada olma/çekiş durumuna göre açıklık
	_update_crosshair_feedback()

	# Etkileşim ipucu
	if not interact_label or in_drone:
		_clear_highlight()
		return
	var prompt_target := _find_prompt_target()
	# Çerçeve vurgulama: E ile etkileşime geçilebilen hedef
	if prompt_target != _highlighted_target:
		_apply_highlight(prompt_target)
	var hint_text := ""
	if prompt_target != null:
		hint_text = _interact_hint_text(prompt_target)
	elif _near_drinkable_water() and thirst < 99.0:
		hint_text = "[%s] %s" % [InputBindings.label_for("interact"), _tr("hud.drink")]
	interact_label.visible = hint_text != ""
	if hint_text != "":
		UIIcons.set_rich_text(interact_label, hint_text, 18)

func _auto_collect_nearby() -> void:
	if in_drone:
		return
	var radius := pickup_radius
	var tree := get_tree()
	for plot in GroupCache.nodes_in_group(tree, "farm_plots", 0.3):
		if plot is Node3D and global_position.distance_to(plot.global_position) <= radius and plot.has_method("auto_collect"):
			plot.auto_collect(self)
	for meat in GroupCache.nodes_in_group(tree, "pickup_meat", 0.3):
		if meat is Node3D and global_position.distance_to(meat.global_position) <= radius and meat.has_method("interact_with_player"):
			meat.interact_with_player(self)
	for item in GroupCache.nodes_in_group(tree, "dropped_item", 0.3):
		if item is Node3D and global_position.distance_to(item.global_position) <= radius and item.has_method("interact_with_player"):
			item.interact_with_player(self)

# --- Physics ---

func _physics_process(delta: float) -> void:
	movement._physics_process(delta)
	interaction._update_grab(delta)

# --- Inventory / Interaction delegation (existing stubs preserved) ---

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

## Yakınlık toplama alanıyla (PickupArea) temas eden eşyaları çantaya ekler.
## PlayerHUD.setup_hud() tarafından body_entered sinyaline bağlanır.
func _on_pickup_body_entered(body: Node) -> void:
	if not body or not is_instance_valid(body):
		return
	# Yerde bırakılan eşya yığını: "E ile al" ile aynı mantıkla toplanır.
	if body.is_in_group("dropped_item") and body.has_method("interact_with_player"):
		body.interact_with_player(self)
		return
	# Arena ödülü: mevcut toplayıcı mantığıyla toplanır.
	if body.is_in_group("arena_reward"):
		_collect_arena_reward(body)
func _find_prompt_target() -> Node:
	return interaction._find_prompt_target()
func _game_hours() -> float:
	return inventory._game_hours()
func _get_aim_target(_spawn_pos: Vector3) -> Vector3:
	return interaction._get_aim_target(_spawn_pos)
func _holding_throwable() -> bool:
	return interaction._holding_throwable()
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
func _pickup_stuck_arrows(delta: float) -> void:
	return weapons._pickup_stuck_arrows(delta)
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
func _throw_grabbed(charge: float) -> void:
	return interaction._throw_grabbed(charge)
func _try_grab() -> void:
	return interaction._try_grab()
func _try_grab_drone() -> void:
	return interaction._try_grab_drone()
func _try_interact() -> void:
	return interaction._try_interact()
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
func collect_stone(amount: int = 1) -> bool:
	stone_count += amount
	if has_method("refresh_hud"):
		refresh_hud()
	return true
func cook_corn_meal() -> void:
	return inventory.cook_corn_meal()
func cook_potato_meal() -> void:
	return inventory.cook_potato_meal()
func craft_arrows() -> void:
	return inventory.craft_arrows()
func craft_dried_meat() -> void:
	return inventory.craft_dried_meat()
func craft_tonic() -> void:
	return inventory.craft_tonic()
func craft_spice() -> void:
	return inventory.craft_spice()
func craft_flashlight() -> void:
	return inventory.craft_flashlight()
func craft_sword() -> void:
	return inventory.craft_sword()
func craft_armor_set(set_id: int) -> void:
	return inventory.craft_armor_set(set_id)
func craft_special_arrows(kind: int, amount: int) -> void:
	return inventory.craft_special_arrows(kind, amount)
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
