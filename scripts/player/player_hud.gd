class_name PlayerHUD
extends RefCounted

## Oyuncu HUD'ü: can, zırh, stamina, çanta, açlık ve susuzluk barları,
## toast bildirimleri, su-altı etkisi, vurma işareti, yay gerilim çubuğu,
## etkileşim ipucu ve çapraz işareti yönetir.

var player

const MUSHROOM_POISON_SECONDS := 60.0
const UIIcons := preload("res://scripts/ui_icons.gd")

## Hasar yönü yayı: ekranın kenarında hasarın geldiği yönü gösterir.
class DamageDirectionArc extends Control:
	var dir_angle := 0.0
	var strength := 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if strength <= 0.01:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.33
		var a0 := dir_angle - 0.32
		var a1 := dir_angle + 0.32
		draw_arc(c, r, a0, a1, 28, Color(1.0, 0.15, 0.12, 0.15 + 0.55 * strength), 9.0, true)
		draw_arc(c, r + 8.0, a0 + 0.06, a1 - 0.06, 28, Color(1.0, 0.4, 0.3, 0.4 * strength), 3.0, true)

# --- HUD barları ---
var health_bar: ProgressBar
var armor_bar: ProgressBar
var stamina_bar: ProgressBar
var bag_bar: ProgressBar
var hunger_bar: ProgressBar
var thirst_bar: ProgressBar

# --- Etki / overlay ---
var _damage_vignette: ColorRect = null
var _damage_vignette_alpha: float = 0.0
var _damage_dir_arc: DamageDirectionArc = null
var _poison_vignette: ColorRect = null
## Düşük can/açlık/susuzluk için sürekli nabız atan ekran kenarı uyarısı.
var _warn_vignette: ColorRect = null
var _warn_t: float = 0.0
var _mushroom_overlay: ColorRect = null
var _poison_label: RichTextLabel = null
var _poison_effect_time: float = 0.0

# --- "Oyun hissi" geri bildirimleri ---
var _flash: ColorRect = null
var _health_flash: float = 0.0
var _bar_alert_t: float = 0.0
# Durum etkisi (yanma/zehirlenme/soğuk) ekran tonu
var _status_overlay: ColorRect = null
var _status_overlay_kind: int = -1
var _status_overlay_t: float = 0.0

# --- Bildirim ---
var _toast_label: RichTextLabel = null
var _toast_timer: float = 0.0
var _save_indicator: Panel = null
var _save_indicator_timer: float = 0.0
var _night_warning_label: RichTextLabel = null
var _tutorial_label: RichTextLabel = null
var _tutorial_state: Dictionary = {}

# --- Su altı ---
var _underwater_overlay: ColorRect = null
var _bubble_particles: GPUParticles3D = null

# --- Silah / ateş görselleri ---
var _crosshair: Control = null
var _muzzle_flash: ColorRect = null
var _muzzle_timer: float = 0.0
var _draw_bar: ColorRect = null

# --- Hareket bulanıklığı ---
var _motion_blur_rect: ColorRect = null

# --- Ses ---
var _step_audio: AudioStreamPlayer
var _footstep_sounds: Array[AudioStreamPlayer] = []
var _eat_audio: AudioStreamPlayer = null
var _water_splash_audio: AudioStreamPlayer = null
var _switch_audio: AudioStreamPlayer = null

# --- Etkileşim / toplama alanı ---
var _pickup_area: Area3D = null
var interact_label: RichTextLabel = null
var _grab_label: Label = null

# --- Hotbar ---
var _hotbar_labels: Array = []
var _hotbar_icons: Array = []
var _hotbar_panels: Array = []
var _hotbar_key_labels: Array = []
var _bag_ui_t: float = 0.0

# --- Renk körü dostu renkler ---
var colorblind_mode: bool = false
var colorblind_kind: int = 0
const CB_HEALTH := Color(0.25, 0.55, 0.95)
const CB_STAMINA := Color(0.95, 0.7, 0.15)
const CB_BAG := Color(0.65, 0.4, 0.9)
const HUD_HEALTH := Color(0.95, 0.2, 0.2)
const HUD_STAMINA := Color(0.2, 0.85, 0.35)
const HUD_BAG := Color(0.95, 0.55, 0.15)
const HUD_HUNGER := Color(0.85, 0.5, 0.15)
const HUD_THIRST := Color(0.2, 0.55, 0.95)
## Renk körlüğü türüne göre paletler: [can, stamina, çanta, açlık, susuzluk]
const CB_PALETTES := {
	1: [Color(0.20, 0.55, 0.95), Color(0.95, 0.60, 0.10), Color(0.62, 0.35, 0.90), Color(0.90, 0.75, 0.15), Color(0.35, 0.80, 0.90)],  # protanopi
	2: [Color(0.20, 0.55, 0.95), Color(0.95, 0.72, 0.12), Color(0.25, 0.70, 0.70), Color(0.85, 0.55, 0.10), Color(0.45, 0.75, 0.95)],  # deuteranopi
	3: [Color(0.85, 0.30, 0.75), Color(0.95, 0.70, 0.15), Color(0.35, 0.75, 0.95), Color(0.90, 0.60, 0.20), Color(0.30, 0.85, 0.70)],  # tritanopi
}

const MUZZLE_FLASH_DURATION := 0.06

func _init(p: Node3D) -> void:
	player = p

func _is_city_world() -> bool:
	var world: Node = player.get_parent() if player != null else null
	return world != null and world.name == "CityWorld"

## Tüm HUD düğümlerini oluşturur. Player._ready'dan çağrılır.
func setup_hud() -> void:
	var hud: Node = player.get_node_or_null("../HUD") as Node
	if not hud:
		return

	# Can barı
	if hud.get_node_or_null("HealthBar") == null:
		_add_status_icon(hud, "HealthIcon", "heart", 18, HUD_HEALTH)
		health_bar = ProgressBar.new()
		health_bar.name = "HealthBar"
		health_bar.max_value = 100.0
		health_bar.value = player.health
		health_bar.custom_minimum_size = Vector2(200, 20)
		health_bar.modulate = Color.WHITE
		health_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		health_bar.offset_left = -220
		health_bar.offset_top = 20
		health_bar.offset_right = -20
		health_bar.offset_bottom = 40
		hud.add_child(health_bar)
		var health_val_lbl := Label.new()
		health_val_lbl.name = "HealthVal"
		health_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		health_val_lbl.offset_left = -220
		health_val_lbl.offset_top = 18
		health_val_lbl.offset_right = -20
		health_val_lbl.offset_bottom = 42
		health_val_lbl.add_theme_font_size_override("font_size", 13)
		health_val_lbl.modulate = Color(1, 1, 1, 0.85)
		hud.add_child(health_val_lbl)
	else:
		health_bar = hud.get_node("HealthBar") as ProgressBar

	# Zırh barı
	if hud.get_node_or_null("ArmorBar") == null:
		armor_bar = ProgressBar.new()
		armor_bar.name = "ArmorBar"
		armor_bar.max_value = 100.0
		armor_bar.value = player.armor_durability if player.armor_level > 0 else 0.0
		armor_bar.show_percentage = false
		armor_bar.custom_minimum_size = Vector2(200, 7)
		armor_bar.modulate = Color.WHITE
		armor_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		armor_bar.offset_left = -220
		armor_bar.offset_top = 4
		armor_bar.offset_right = -20
		armor_bar.offset_bottom = 11
		hud.add_child(armor_bar)
		_add_status_icon(hud, "ArmorIcon", "shield", 2, Color(0.18, 0.55, 1.0, 0.9))
		var armor_val_lbl := Label.new()
		armor_val_lbl.name = "ArmorVal"
		armor_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		armor_val_lbl.offset_left = -220
		armor_val_lbl.offset_top = 2
		armor_val_lbl.offset_right = -20
		armor_val_lbl.offset_bottom = 26
		armor_val_lbl.add_theme_font_size_override("font_size", 13)
		armor_val_lbl.modulate = Color(1, 1, 1, 0.85)
		hud.add_child(armor_val_lbl)
	else:
		armor_bar = hud.get_node("ArmorBar") as ProgressBar

	# Çanta barı
	if hud.get_node_or_null("BagBar") == null:
		_add_status_icon(hud, "BagIcon", "backpack", 50, HUD_BAG)
		bag_bar = ProgressBar.new()
		bag_bar.name = "BagBar"
		bag_bar.max_value = float(player.bag_capacity)
		bag_bar.value = minf(player._bag_load(), float(player.bag_capacity))
		bag_bar.custom_minimum_size = Vector2(200, 20)
		bag_bar.modulate = Color.WHITE
		bag_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bag_bar.offset_left = -220
		bag_bar.offset_top = 52
		bag_bar.offset_right = -20
		bag_bar.offset_bottom = 72
		hud.add_child(bag_bar)
		var bag_val_lbl := Label.new()
		bag_val_lbl.name = "BagVal"
		bag_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bag_val_lbl.offset_left = -220
		bag_val_lbl.offset_top = 50
		bag_val_lbl.offset_right = -20
		bag_val_lbl.offset_bottom = 74
		bag_val_lbl.add_theme_font_size_override("font_size", 13)
		bag_val_lbl.modulate = Color(1, 1, 1, 0.85)
		hud.add_child(bag_val_lbl)
	else:
		bag_bar = hud.get_node("BagBar") as ProgressBar

	# Stamina barı
	if hud.get_node_or_null("StaminaBar") == null:
		stamina_bar = ProgressBar.new()
		stamina_bar.name = "StaminaBar"
		stamina_bar.max_value = player.max_stamina
		stamina_bar.value = player.stamina
		stamina_bar.custom_minimum_size = Vector2(200, 5)
		stamina_bar.show_percentage = false
		stamina_bar.modulate = Color.WHITE
		stamina_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		stamina_bar.offset_left = -220
		stamina_bar.offset_top = 84
		stamina_bar.offset_right = -20
		stamina_bar.offset_bottom = 89
		hud.add_child(stamina_bar)
		_add_status_icon(hud, "StaminaIcon", "stamina", 82, Color(0.2, 0.85, 0.35, 0.9))
		var stamina_val_lbl := Label.new()
		stamina_val_lbl.name = "StaminaVal"
		stamina_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		stamina_val_lbl.offset_left = -220
		stamina_val_lbl.offset_top = 82
		stamina_val_lbl.offset_right = -20
		stamina_val_lbl.offset_bottom = 106
		stamina_val_lbl.add_theme_font_size_override("font_size", 13)
		stamina_val_lbl.modulate = Color(1, 1, 1, 0.85)
		hud.add_child(stamina_val_lbl)
	else:
		stamina_bar = hud.get_node("StaminaBar") as ProgressBar

	# Açlık barı
	if hud.get_node_or_null("HungerBar") == null:
		hunger_bar = ProgressBar.new()
		hunger_bar.name = "HungerBar"
		hunger_bar.max_value = 100.0
		hunger_bar.value = player.hunger
		hunger_bar.custom_minimum_size = Vector2(200, 5)
		hunger_bar.show_percentage = false
		hunger_bar.modulate = Color.WHITE
		hunger_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		hunger_bar.offset_left = -220
		hunger_bar.offset_top = 100
		hunger_bar.offset_right = -20
		hunger_bar.offset_bottom = 105
		hud.add_child(hunger_bar)
		_add_status_icon(hud, "HungerIcon", "hunger", 98, Color(0.85, 0.5, 0.15, 0.9))
		var hunger_val_lbl := Label.new()
		hunger_val_lbl.name = "HungerVal"
		hunger_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		hunger_val_lbl.offset_left = -220
		hunger_val_lbl.offset_top = 98
		hunger_val_lbl.offset_right = -20
		hunger_val_lbl.offset_bottom = 122
		hunger_val_lbl.add_theme_font_size_override("font_size", 13)
		hunger_val_lbl.modulate = Color(1, 1, 1, 0.85)
		hud.add_child(hunger_val_lbl)
	else:
		hunger_bar = hud.get_node("HungerBar") as ProgressBar

	# Susuzluk barı
	if hud.get_node_or_null("ThirstBar") == null:
		thirst_bar = ProgressBar.new()
		thirst_bar.name = "ThirstBar"
		thirst_bar.max_value = 100.0
		thirst_bar.value = player.thirst
		thirst_bar.custom_minimum_size = Vector2(200, 5)
		thirst_bar.show_percentage = false
		thirst_bar.modulate = Color.WHITE
		thirst_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		thirst_bar.offset_left = -220
		thirst_bar.offset_top = 116
		thirst_bar.offset_right = -20
		thirst_bar.offset_bottom = 121
		hud.add_child(thirst_bar)
		_add_status_icon(hud, "ThirstIcon", "thirst", 114, Color(0.2, 0.55, 0.95, 0.9))
		var thirst_val_lbl := Label.new()
		thirst_val_lbl.name = "ThirstVal"
		thirst_val_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		thirst_val_lbl.offset_left = -220
		thirst_val_lbl.offset_top = 114
		thirst_val_lbl.offset_right = -20
		thirst_val_lbl.offset_bottom = 138
		thirst_val_lbl.add_theme_font_size_override("font_size", 13)
		thirst_val_lbl.modulate = Color(1, 1, 1, 0.85)
		hud.add_child(thirst_val_lbl)
	else:
		thirst_bar = hud.get_node("ThirstBar") as ProgressBar

	# Modern bar gorunumu: dolgu rengi dogrudan stil kutusunda tutulur.
	# Aksi halde tema dolgusu ile modulate rengi carpilip camur rengi olusuyordu.
	_style_hud_bar(health_bar, HUD_HEALTH, 20)
	_style_hud_bar(armor_bar, Color(0.18, 0.55, 1.0), 7)
	_style_hud_bar(bag_bar, HUD_BAG, 20)
	_style_hud_bar(stamina_bar, HUD_STAMINA, 5)
	_style_hud_bar(hunger_bar, HUD_HUNGER, 5)
	_style_hud_bar(thirst_bar, HUD_THIRST, 5)
	if colorblind_mode:
		apply_colorblind_mode(colorblind_kind)

	# Hasar vigneti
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

	# Hasar yönü yayı
	if hud.get_node_or_null("DamageDirection") == null:
		_damage_dir_arc = DamageDirectionArc.new()
		_damage_dir_arc.name = "DamageDirection"
		hud.add_child(_damage_dir_arc)
	else:
		_damage_dir_arc = hud.get_node("DamageDirection") as DamageDirectionArc

	# Hayatta kalma uyarısı: düşük can (kırmızı), susuzluk (mavi), açlık (turuncu)
	# kenar vinyeti; en kritik değer nabız atar.
	if hud.get_node_or_null("WarnVignette") == null:
		_warn_vignette = ColorRect.new()
		_warn_vignette.name = "WarnVignette"
		_warn_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
		_warn_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_warn_vignette.visible = false
		var wsh := Shader.new()
		wsh.code = """shader_type canvas_item;
uniform vec4 warn_color : source_color = vec4(0.85, 0.1, 0.08, 1.0);
uniform float strength = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float edge = smoothstep(0.42, 1.05, length(uv) * 1.4142);
	COLOR = vec4(warn_color.rgb, edge * strength);
}"""
		var wmat := ShaderMaterial.new()
		wmat.shader = wsh
		_warn_vignette.material = wmat
		hud.add_child(_warn_vignette)
	else:
		_warn_vignette = hud.get_node("WarnVignette") as ColorRect

	# Zehir vigneti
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

	# Mantar zehirlenmesi: tum ekrani yesile boyayan overlay
	if hud.get_node_or_null("MushroomPoisonOverlay") == null:
		_mushroom_overlay = ColorRect.new()
		_mushroom_overlay.name = "MushroomPoisonOverlay"
		_mushroom_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_mushroom_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mushroom_overlay.color = Color(0.08, 0.55, 0.08)
		_mushroom_overlay.visible = false
		hud.add_child(_mushroom_overlay)
	else:
		_mushroom_overlay = hud.get_node("MushroomPoisonOverlay") as ColorRect

	# Çapraz işaret
	if hud.get_node_or_null("Crosshair") == null:
		_crosshair = HudCrosshair.new()
		_crosshair.name = "Crosshair"
		hud.add_child(_crosshair)
	else:
		_crosshair = hud.get_node("Crosshair")
	# Player üzerinden de erişilebilir olmalı: isabet işareti (register_hit) ve
	# dinamik yayılma WeaponSystem/PlayerMovement tarafından buradan beslenir.
	player._crosshair = _crosshair

	# Mermi işareti
	_muzzle_flash = ColorRect.new()
	_muzzle_flash.name = "MuzzleFlash"
	_muzzle_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_muzzle_flash.color = Color(1.0, 0.9, 0.7, 0.0)
	_muzzle_flash.visible = false
	_muzzle_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_muzzle_flash)

	# Yay gerilim cubugu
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

	# Toast
	_toast_label = RichTextLabel.new()
	_toast_label.name = "ToastLabel"
	_toast_label.fit_content = true
	_toast_label.scroll_active = false
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.clip_contents = false
	_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_label.offset_left = -540
	_toast_label.offset_right = -20
	_toast_label.offset_top = -150
	_toast_label.offset_bottom = -30
	_toast_label.custom_minimum_size = Vector2(480, 80)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_label.visible = false
	hud.add_child(_toast_label)

	# Otomatik kayıt göstergesi: yazı yerine küçük yeşil nokta.
	_save_indicator = Panel.new()
	_save_indicator.name = "SaveIndicator"
	_save_indicator.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_save_indicator.offset_left = -42
	_save_indicator.offset_top = -52
	_save_indicator.offset_right = -22
	_save_indicator.offset_bottom = -32
	_save_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var indicator_style := StyleBoxFlat.new()
	indicator_style.bg_color = Color(0.25, 0.95, 0.45, 1.0)
	indicator_style.corner_radius_top_left = 10
	indicator_style.corner_radius_top_right = 10
	indicator_style.corner_radius_bottom_left = 10
	indicator_style.corner_radius_bottom_right = 10
	indicator_style.shadow_color = Color(0.1, 0.8, 0.3, 0.45)
	indicator_style.shadow_size = 6
	_save_indicator.add_theme_stylebox_override("panel", indicator_style)
	_save_indicator.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_save_indicator.visible = false
	hud.add_child(_save_indicator)

	# Gece tehdidi uyarısı (geri sayım + güvenli bölge)
	_night_warning_label = RichTextLabel.new()
	_night_warning_label.name = "NightWarningLabel"
	_night_warning_label.fit_content = true
	_night_warning_label.scroll_active = false
	_night_warning_label.bbcode_enabled = true
	_night_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_night_warning_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_night_warning_label.offset_left = 20
	_night_warning_label.offset_right = -20
	_night_warning_label.offset_top = 80
	_night_warning_label.offset_bottom = 120
	_night_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_warning_label.add_theme_font_size_override("normal_font_size", 15)
	_night_warning_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night_warning_label.visible = false
	hud.add_child(_night_warning_label)

	# İlk dakika rehberi (küçük checklist)
	_tutorial_label = RichTextLabel.new()
	_tutorial_label.name = "TutorialLabel"
	_tutorial_label.fit_content = true
	_tutorial_label.scroll_active = false
	_tutorial_label.bbcode_enabled = true
	_tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tutorial_label.offset_left = 18
	_tutorial_label.offset_top = 250
	_tutorial_label.offset_right = 360
	_tutorial_label.offset_bottom = 420
	_tutorial_label.add_theme_font_size_override("normal_font_size", 13)
	_tutorial_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_label.visible = not _is_city_world()
	hud.add_child(_tutorial_label)

	# Etki label
	_grab_label = Label.new()
	_grab_label.name = "GrabLabel"
	_grab_label.set_anchors_preset(Control.PRESET_CENTER)
	_grab_label.offset_top = 60
	_grab_label.custom_minimum_size = Vector2(200, 30)
	_grab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grab_label.add_theme_font_size_override("font_size", 16)
	_grab_label.modulate = Color(0.9, 0.9, 0.9, 0.0)
	_grab_label.visible = false
	hud.add_child(_grab_label)

	# Hotbar
	var hotbar := HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.visible = not _is_city_world()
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
		cl.add_theme_font_size_override("font_size", 13)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var item_row := HBoxContainer.new()
		item_row.alignment = BoxContainer.ALIGNMENT_CENTER
		item_row.add_theme_constant_override("separation", 2)
		item_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var item_icon := UIIcons.make_texture_rect("stone", Vector2(22, 22))
		item_row.add_child(item_icon)
		item_row.add_child(cl)
		vb.add_child(item_row)
		hotbar.add_child(slot)
		_hotbar_labels.append(cl)
		_hotbar_icons.append(item_icon)
		_hotbar_panels.append(slot)
	hud.add_child(hotbar)

	player._hotbar_labels = _hotbar_labels
	player._hotbar_icons = _hotbar_icons
	player._hotbar_panels = _hotbar_panels
	player._hotbar_key_labels = _hotbar_key_labels

	# Sesler
	_step_audio = AudioStreamPlayer.new()
	_step_audio.stream = SFX.make_footstep_file("generic")
	_step_audio.volume_db = -10.0
	_step_audio.bus = SFX.BUS_SFX
	player.add_child(_step_audio)
	player._step_audio = _step_audio

	for s in [100, 101, 102, 200, 201, 202]:
		var fs := AudioStreamPlayer.new()
		fs.stream = SFX.make_footstep_file("generic")
		fs.volume_db = -11.0
		fs.bus = SFX.BUS_SFX
		player.add_child(fs)
		_footstep_sounds.append(fs)

	# Toplama alanı
	_pickup_area = Area3D.new()
	_pickup_area.name = "PickupArea"
	var pcol := CollisionShape3D.new()
	pcol.shape = SphereShape3D.new()
	pcol.shape.radius = player.pickup_radius
	_pickup_area.add_child(pcol)
	_pickup_area.body_entered.connect(player._on_pickup_body_entered)
	player.add_child(_pickup_area)

	# Yeme sesi
	_eat_audio = AudioStreamPlayer.new()
	_eat_audio.stream = SFX.make_eat_sound()
	_eat_audio.bus = SFX.BUS_SFX
	player.add_child(_eat_audio)
	player._eat_audio = _eat_audio

	# Su splash sesi
	_water_splash_audio = AudioStreamPlayer.new()
	_water_splash_audio.stream = SFX.make_water_splash()
	_water_splash_audio.bus = SFX.BUS_SFX
	player.add_child(_water_splash_audio)
	player._water_splash_audio = _water_splash_audio

	# Silah değiştirme sesi
	_switch_audio = AudioStreamPlayer.new()
	_switch_audio.stream = SFX.make_switch_sound()
	_switch_audio.volume_db = -6.0
	_switch_audio.bus = SFX.BUS_SFX
	player.add_child(_switch_audio)
	player._switch_audio = _switch_audio

	# Hareket bulanıklığı: bakış yönünde ekran-uzayı örnekleme yapan tam ekran
	# örtü. GameSettings.motion_blur = 0 iken hiç çizilmez.
	_motion_blur_rect = ColorRect.new()
	_motion_blur_rect.name = "MotionBlur"
	_motion_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_motion_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motion_blur_rect.visible = false
	var mb_sh := Shader.new()
	mb_sh.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 dir = vec2(0.0, 0.0);
uniform float strength = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = vec3(0.0);
	float total = 0.0;
	for (int i = -3; i <= 3; i++) {
		float t = float(i) / 3.0;
		col += texture(screen_tex, uv - dir * t * strength * 0.012).rgb;
		total += 1.0;
	}
	COLOR = vec4(col / total, 1.0);
}"""
	var mb_mat := ShaderMaterial.new()
	mb_mat.shader = mb_sh
	_motion_blur_rect.material = mb_mat
	hud.add_child(_motion_blur_rect)

	_refresh_ui_texts()

func _add_status_icon(parent: Node, node_name: String, icon_id: String, top: float, tint: Color) -> void:
	var icon := UIIcons.make_texture_rect(icon_id, Vector2(20, 20), tint)
	icon.name = node_name
	icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	icon.offset_left = -244
	icon.offset_top = top
	icon.offset_right = -224
	icon.offset_bottom = top + 20
	parent.add_child(icon)

## Her fisikte HUD elemanlarını günceller. Player._process'tan çağrılır.
func _process(delta: float) -> void:
	# Degerler aniden sicramasin: barlar hedefe yumusak yaklasir.
	var k := clampf(delta * 14.0, 0.0, 1.0)
	if health_bar:
		health_bar.value = _smooth_bar(health_bar.value, player.health, k)
	if stamina_bar:
		stamina_bar.value = _smooth_bar(stamina_bar.value, player.stamina, k)
	if hunger_bar:
		hunger_bar.value = _smooth_bar(hunger_bar.value, player.hunger, k)
	if thirst_bar:
		thirst_bar.value = _smooth_bar(thirst_bar.value, player.thirst, k)

	# Bar geri bildirimleri (can parlaması, düşük stamina/açlık/susuzluk nabzı)
	_update_bar_alerts(delta)
	# Sürekli hayatta kalma uyarısı
	_update_survival_warnings(delta)
	_update_night_warning()
	_update_tutorial_guide()
	# Hareket bulanıklığı (ayar > 0 ve hızlı bakışta)
	_update_motion_blur()
	# Durum etkisi tonu (yanma/zehirlenme/soğuk)
	_update_status_overlay(delta)

	# Hasar vigneti azalması
	if _damage_vignette:
		player._damage_vignette_alpha = maxf(0.0, player._damage_vignette_alpha - delta * 1.4)
		_damage_vignette.modulate.a = player._damage_vignette_alpha
		_damage_vignette.visible = player._damage_vignette_alpha > 0.01

	# Hasar yönü yayı (0.8 sn söner)
	if _damage_dir_arc:
		player._damage_dir_timer = maxf(0.0, player._damage_dir_timer - delta)
		var arc_on: bool = player._damage_dir_timer > 0.0 and player._damage_source_pos.is_finite()
		_damage_dir_arc.visible = arc_on
		if arc_on:
			var cam: Camera3D = player.get_viewport().get_camera_3d()
			if cam:
				var local: Vector3 = cam.global_transform.affine_inverse() * player._damage_source_pos
				_damage_dir_arc.dir_angle = atan2(local.x, -local.z) - PI / 2.0
			_damage_dir_arc.strength = clampf(player._damage_dir_timer / 0.8, 0.0, 1.0)
			_damage_dir_arc.queue_redraw()

	# Mermi işareti
	if _muzzle_timer > 0.0:
		_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
		if _muzzle_flash:
			_muzzle_flash.color.a = _muzzle_timer / MUZZLE_FLASH_DURATION
			_muzzle_flash.visible = _muzzle_timer > 0.0
			if _muzzle_timer <= 0.0:
				_muzzle_flash.visible = false

	# Toast zamanlayıcısı
	if _toast_timer > 0.0:
		# Yumusak giris ve cikis: ani acilma yerine kisa fade.
		var fade_in := (3.0 - _toast_timer) / 0.2
		var fade_out := _toast_timer / 0.45
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_label:
			_toast_label.modulate.a = clampf(minf(fade_in, fade_out), 0.0, 1.0)
			if _toast_timer <= 0.0:
				_toast_label.visible = false

	if _save_indicator_timer > 0.0:
		_save_indicator_timer = maxf(0.0, _save_indicator_timer - delta)
		if _save_indicator:
			_save_indicator.modulate.a = clampf(_save_indicator_timer / 0.45, 0.0, 1.0)
			if _save_indicator_timer <= 0.0:
				_save_indicator.visible = false

	# Su altı etkisi
	_update_underwater_fx(delta)

	# Zehir etkisi
	if player.poison_timer > 0.0:
		player.poison_timer = maxf(0.0, player.poison_timer - delta)
		if _poison_vignette:
			_poison_effect_time += delta
			_poison_vignette.visible = true
			_poison_vignette.modulate.a = 0.85 + 0.15 * sin(_poison_effect_time * 3.5)
		if _poison_label == null:
			var hud: Node = player.get_node_or_null("../HUD") as Node
			if hud:
				_poison_label = RichTextLabel.new()
				_poison_label.name = "PoisonLabel"
				_poison_label.fit_content = true
				_poison_label.scroll_active = false
				_poison_label.add_theme_font_size_override("font_size", 20)
				_poison_label.add_theme_color_override("default_color", Color(0.3, 1.0, 0.3))
				_poison_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
				_poison_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_poison_label.offset_top = 48.0
				hud.add_child(_poison_label)
		if _poison_label:
			_poison_label.visible = true
			var lbl_key := "player.mushroom_poison_label" if player.mushroom_poisoned else "player.poison_label"
			UIIcons.set_rich_text(_poison_label, LanguageManager.t(lbl_key) % int(ceil(player.poison_timer)), 20)
		# Mantar zehri: ekran yesile doner; sure azaldikca renk koyulasir.
		if _mushroom_overlay:
			if player.mushroom_poisoned:
				var urgency := clampf(1.0 - player.poison_timer / MUSHROOM_POISON_SECONDS, 0.0, 1.0)
				var pulse := 0.5 + 0.5 * sin(_poison_effect_time * 4.0)
				_mushroom_overlay.visible = true
				_mushroom_overlay.modulate.a = clampf(0.22 + urgency * 0.30 + pulse * 0.06, 0.0, 0.65)
			else:
				_mushroom_overlay.visible = false
		if player.poison_timer <= 0.0:
			player.clear_mine_poison()
			if player.has_method("take_damage"):
				player.take_damage(9999.0)
	else:
		if _poison_label:
			_poison_label.visible = false
		if _poison_vignette:
			_poison_vignette.visible = false
		if _mushroom_overlay:
			_mushroom_overlay.visible = false
		_poison_effect_time = 0.0

	# Islak ayak izleri (görsel)
	if player._wet_feet_timer > 0.0:
		player._wet_feet_timer = maxf(0.0, player._wet_feet_timer - delta)

	# Çanta etiketi ve hotbar her karede değil ~7 Hz'de yenilenir;
	# envanter değişimlerinde _update_bag_ui zaten anında tazeler.
	_bag_ui_t -= delta
	if _bag_ui_t <= 0.0:
		_bag_ui_t = 0.15
		if _is_city_world():
			var hotbar: Variant = player.get_node_or_null("../HUD/Hotbar")
			if hotbar:
				hotbar.visible = false
			return
		var bag_label := player.get_node_or_null("../HUD/BagLabel") as RichTextLabel
		if bag_label:
			UIIcons.set_rich_text(bag_label, LanguageManager.t("hud.bag") % [int(player._bag_load()), player.bag_capacity, player._weapon_name()], 16)
		if bag_bar:
			# Kapasite kayit yuklemede/seviyede sonradan degisebilir; max'i her seferinde senkronla.
			bag_bar.max_value = maxf(float(player.bag_capacity), 1.0)
			bag_bar.value = minf(player._bag_load(), bag_bar.max_value)
		_update_hotbar()

## UI metinlerini diline gore gunceller.
func _refresh_ui_texts() -> void:
	if _grab_label and _grab_label.visible:
		_grab_label.text = player._tr("grab.label")
	if interact_label:
		UIIcons.set_rich_text(interact_label, player._tr("hud.interact"), 18)
	_update_bag_ui()
	_update_hotbar()

## HUD bar stilini ayarlar.
func _style_hud_bar(bar: ProgressBar, fill_color: Color, height: int = 20) -> void:
	if bar == null:
		return
	var r := 4 if height <= 8 else 8
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.04, 0.07, 0.66)
	bg.set_border_width_all(1)
	bg.border_color = Color(1.0, 1.0, 1.0, 0.12)
	bg.set_corner_radius_all(r)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(r)
	# Ust kenarda hafif parlaklik: dolu kismi daha "canli" gosterir.
	fill.border_width_top = 1
	fill.border_color = Color(1.0, 1.0, 1.0, 0.22)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.show_percentage = false
	bar.custom_minimum_size.y = height

## Bar degerini hedefe yumusak yaklastirir; cok kucuk farkta hedefe oturtur.
func _smooth_bar(cur: float, target: float, k: float) -> float:
	if absf(cur - target) < 0.05:
		return target
	return lerpf(cur, target, k)

## Bar dolgu rengini degistirir (renk koru paleti icin).
func _set_bar_fill(bar: ProgressBar, c: Color) -> void:
	if bar == null:
		return
	var fill := bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = c

## Zırh barını gunceller.
func _update_armor_ui() -> void:
	if armor_bar:
		armor_bar.max_value = 100.0
		armor_bar.value = player.armor_durability if player.armor_level > 0 else 0.0
		armor_bar.visible = player.armor_level > 0

## Geçici bildirim gösterir.
func _show_toast(text: String, color: Color = Color.WHITE) -> void:
	if not _toast_label:
		return
	UIIcons.set_rich_text(_toast_label, text, 16)
	_toast_label.modulate = Color(color.r, color.g, color.b, 1.0)
	_toast_label.visible = true
	_toast_timer = 3.0

## Kayıt tamamlandı göstergesini kısa süre gösterir.
func show_save_indicator() -> void:
	if _save_indicator == null:
		return
	_save_indicator.visible = true
	_save_indicator.modulate.a = 1.0
	_save_indicator_timer = 1.0

# --- Durum etkisi (yanma/zehirlenme/soğuk) tam ekran tonu ---

## Durum etkisi sürerken ekranın kenarlarını türün rengiyle hafifçe boyar.
func set_status_overlay(kind: int, active: bool) -> void:
	if not active:
		_status_overlay_kind = -1
		if _status_overlay and is_instance_valid(_status_overlay):
			_status_overlay.visible = false
		return
	if _status_overlay == null:
		var hud_node: Node = player.get_node_or_null("../HUD") as Node
		if hud_node == null:
			return
		_status_overlay = ColorRect.new()
		_status_overlay.name = "StatusOverlay"
		_status_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_status_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Combat.type_color(kind)
		_status_overlay.color = Color(col.r, col.g, col.b, 0.0)
		hud_node.add_child(_status_overlay)
	_status_overlay_kind = kind
	_status_overlay.visible = true

func _update_status_overlay(delta: float) -> void:
	if _status_overlay == null or not is_instance_valid(_status_overlay):
		return
	if _status_overlay_kind < 0:
		return
	_status_overlay_t += delta
	var col := Combat.type_color(_status_overlay_kind)
	var pulse := 0.10 + 0.05 * sin(_status_overlay_t * 7.0)
	_status_overlay.color = Color(col.r, col.g, col.b, pulse)

# --- "Oyun hissi": tam ekran parlama ve bar nabzı ---

## Tam ekran kısa parlama. Seviye atlama (altın), görev tamamlama (yeşil),
## iyileşme ve büyük ödüller için kullanılır.
func flash_screen(color: Color, alpha: float = 0.32, duration: float = 0.35) -> void:
	if _flash == null:
		var hud_node: Node = player.get_node_or_null("../HUD") as Node
		if hud_node == null:
			return
		_flash = ColorRect.new()
		_flash.name = "ScreenFlash"
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.visible = false
		hud_node.add_child(_flash)
	_flash.color = Color(color.r, color.g, color.b, alpha)
	_flash.visible = true
	var tw: Tween = player.create_tween()
	tw.tween_property(_flash, "color:a", 0.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_flash):
			_flash.visible = false
	)

## Hasar alındığında can barı kısa süre kızarıp titrer.
func health_flash() -> void:
	_health_flash = 1.0

## Can barı parlaması ve düşük değer nabızları (stamina/açlık/susuzluk).
func _update_bar_alerts(delta: float) -> void:
	_bar_alert_t += delta
	var pulse := 0.5 + 0.5 * sin(_bar_alert_t * 6.5)
	# Dolgu rengi stil kutusunda tutuldugu icin uyarilar alfa nabzi ile verilir.
	if _health_flash > 0.0:
		_health_flash = maxf(0.0, _health_flash - delta * 3.2)
		if health_bar:
			health_bar.modulate = Color(1.0, 1.0, 1.0, 1.0 - 0.45 * _health_flash)
	elif health_bar:
		health_bar.modulate = Color.WHITE
	if stamina_bar:
		var empty: bool = player.stamina <= 1.0
		stamina_bar.modulate = Color(1.0, 1.0, 1.0, 1.0 - 0.5 * pulse) if empty else Color.WHITE
	if hunger_bar:
		var low: bool = player.hunger <= 20.0
		hunger_bar.modulate = Color(1.0, 1.0, 1.0, 1.0 - (0.3 + 0.35 * pulse)) if low else Color.WHITE
	if thirst_bar:
		var low_t: bool = player.thirst <= 20.0
		thirst_bar.modulate = Color(1.0, 1.0, 1.0, 1.0 - (0.3 + 0.35 * pulse)) if low_t else Color.WHITE

## Düşük can/açlık/susuzluk uyarısı: en kritik statın renginde kenar vinyeti.
func _update_survival_warnings(delta: float) -> void:
	if _warn_vignette == null or not is_instance_valid(_warn_vignette):
		return
	_warn_t += delta
	# Her stat için eşik ve renk; en düşük oranlı olan gösterilir.
	var best_col := Color(0, 0, 0)
	var best_val := 0.0
	var best_ratio := 0.0
	for spec in [
		[player.health, 30.0, Color(0.85, 0.08, 0.05)],   # can
		[player.thirst, 25.0, Color(0.15, 0.42, 0.95)],   # susuzluk
		[player.hunger, 25.0, Color(0.95, 0.55, 0.10)],    # açlık
	]:
		var v: float = spec[0]
		var th: float = spec[1]
		if v < th:
			var ratio: float = v / th  # 0 = kritik, 1 = sınır
			if best_ratio == 0.0 or ratio < best_ratio:
				best_ratio = ratio
				best_val = v
				best_col = spec[2]
	if best_ratio <= 0.0:
		_warn_vignette.visible = false
		return
	var pulse := 0.5 + 0.5 * sin(_warn_t * 7.0)
	# Kritik değerde (<= %40 eşik) daha sert yanıp sönme
	var crit := 1.0 + clampf(0.4 - best_ratio, 0.0, 0.4) * 1.6
	var strength: float = (0.22 + 0.30 * pulse) * crit
	var m := _warn_vignette.material as ShaderMaterial
	if m:
		m.set_shader_parameter("warn_color", best_col)
		m.set_shader_parameter("strength", strength)
	_warn_vignette.visible = true

## Bakış hızına bağlı ekran-uzayı hareket bulanıklığı.
func _update_motion_blur() -> void:
	if _motion_blur_rect == null or not is_instance_valid(_motion_blur_rect):
		return
	var mb := 0.0
	if GameSettings.motion_blur > 0.0:
		var speed: float = player._look_vel_sm.length()
		if speed > 6.0:
			mb = (GameSettings.motion_blur / 100.0) * clampf(speed / 45.0, 0.0, 1.0)
	if mb <= 0.01:
		_motion_blur_rect.visible = false
		return
	_motion_blur_rect.visible = true
	var m := _motion_blur_rect.material as ShaderMaterial
	if m:
		m.set_shader_parameter("dir", player._look_vel_sm.normalized())
		m.set_shader_parameter("strength", mb)

## Su-altı etkisini gunceller.
func _update_underwater_fx(delta: float) -> void:
	var hud_node: Node = player.get_node_or_null("../HUD") as Node
	if _underwater_overlay == null and hud_node:
		_underwater_overlay = ColorRect.new()
		_underwater_overlay.name = "UnderwaterOverlay"
		_underwater_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_underwater_overlay.color = Color(0.05, 0.25, 0.45, 0.35)
		_underwater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_underwater_overlay.visible = false
		hud_node.add_child(_underwater_overlay)
	if _underwater_overlay:
		_underwater_overlay.visible = player.is_underwater

	if _bubble_particles == null and player.camera:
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
		bm.radius = 0.04
		bm.height = 0.08
		var bubble_shader := load("res://shaders/water_bubbles.gdshader")
		var mat := ShaderMaterial.new()
		mat.shader = bubble_shader
		mat.set_shader_parameter("bubble_color", Color(0.85, 0.92, 1.00, 0.55))
		mat.set_shader_parameter("bubble_rim", Color(1.00, 1.00, 1.00, 0.95))
		mat.set_shader_parameter("bubble_speed", 1.5)
		mat.set_shader_parameter("bubble_wobble", 0.6)
		mat.set_shader_parameter("bubble_shine", 0.85)
		bm.material = mat
		_bubble_particles.draw_pass_1 = bm
		_bubble_particles.position = Vector3(0.0, -0.15, -0.6)
		player.camera.add_child(_bubble_particles)
	if _bubble_particles:
		_bubble_particles.emitting = player.is_underwater

## Ayak izi olusturur (islak: koyu mavi, kum/camur: koyu kahve iz).
func _spawn_wet_footprint(pos: Vector3, color: Color = Color(0.12, 0.16, 0.22, 0.42), lifetime: float = 2.5) -> void:
	var flat := Vector2(pos.x - player._last_footprint_pos.x, pos.z - player._last_footprint_pos.z)
	if flat.length() < 0.4:
		return
	player._last_footprint_pos = pos
	var world: Node = player.get_parent() as Node
	var y := pos.y
	if world and world.has_method("_get_height"):
		y = float(world._get_height(pos.x, pos.z))
	var mi := MeshInstance3D.new()
	# Elliptik ayak iz: düz elips şeklinde; yukarı/düşük radius aynı olsun ama
	# non-uniform scale ellipse oluşturur. CylinderMesh top/bottom radius aynıysa
	# ancak node scale'u ile ellipse yapılır.
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.2, 0.2) # Başlangıç boyutu
	mesh.subdivide_width = 8
	mesh.subdivide_depth = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.3
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scene: Node = player.get_tree().current_scene
	if scene == null:
		mi.queue_free()
		return
	scene.add_child(mi)
	# Yürüme yönüne göre ellipse ölçekleri: ileri/geri yöne uzun, yana kisa
	var move_dir: Vector3 = player.velocity
	var speed: float = move_dir.length()
	var long_scale := 1.0
	var short_scale := 1.0
	if speed > 0.5:
		# Hareket yönüne dik olan eksen daha uzunsun (ileri/geri long)
		long_scale = 1.5
		short_scale = 0.7
	else:
		# Durma izi yuvarlak
		long_scale = 1.0
		short_scale = 1.0
	# Ellipse ölçeklerini uygula: x ekseni uzun, y ekseni kisa
	mi.scale = Vector3(long_scale, 1.0, short_scale)
	mi.global_position = Vector3(pos.x, y, pos.z)
	var tw := mi.create_tween()
	tw.tween_interval(lifetime)
	tw.tween_property(mi, "scale:x", long_scale, 0.0)
	tw.tween_property(mi, "scale:z", short_scale, 2.0)
	tw.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(mi.queue_free)

## HUD'u oyuncu durumu ile senkronize eder.
func _spawn_dust_puff(pos: Vector3) -> void:
	var scene: Node = player.get_tree().current_scene
	if scene == null:
		return
	var world: Node = player.get_parent() as Node
	var y := pos.y
	if world and world.has_method("_get_height"):
		y = float(world._get_height(pos.x, pos.z))
	SFX.play_2d(SFX.make_dust_sound())
	var dust := CPUParticles3D.new()
	dust.amount = 8
	dust.lifetime = 0.8
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.8
	dust.gravity = Vector3(0.0, -0.4, 0.0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.56, 0.45, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	dust.mesh = mesh
	scene.add_child(dust)
	dust.global_position = Vector3(pos.x, y + 0.1, pos.z)
	dust.emitting = true
	player.get_tree().create_timer(1.5).timeout.connect(dust.queue_free)

## HUD'u oyuncu durumu ile senkronize eder.
func refresh_hud() -> void:
	_update_bag_ui()
	if health_bar:
		health_bar.value = player.health
	_update_armor_ui()
	if stamina_bar:
		stamina_bar.max_value = player.max_stamina
		stamina_bar.value = player.stamina
	if player and player.inventory:
		player.inventory._update_bag_ui()

## Renk körü modunu uygular (eski ikili API; tür için apply_colorblind_mode kullanılır).
func apply_colorblind(on: bool) -> void:
	apply_colorblind_mode(1 if on else 0)

## Renk körlüğü türüne göre HUD paletini uygular: 0=normal, 1-3=protan/deuteran/tritan.
func apply_colorblind_mode(mode: int) -> void:
	colorblind_kind = clampi(mode, 0, 3)
	colorblind_mode = colorblind_kind > 0
	var pal: Array = CB_PALETTES.get(colorblind_kind, [])
	_set_bar_fill(health_bar, pal[0] if not pal.is_empty() else HUD_HEALTH)
	_set_bar_fill(armor_bar, Color(0.18, 0.55, 1.0) if colorblind_kind == 0 else (pal[0] if not pal.is_empty() else HUD_HEALTH))
	_set_bar_fill(bag_bar, pal[2] if pal.size() > 2 else HUD_BAG)
	_set_bar_fill(stamina_bar, pal[1] if pal.size() > 1 else HUD_STAMINA)
	_set_bar_fill(hunger_bar, pal[3] if pal.size() > 3 else HUD_HUNGER)
	_set_bar_fill(thirst_bar, pal[4] if pal.size() > 4 else HUD_THIRST)

## Çanta barını gunceller.
func _update_bag_ui() -> void:
	# Gerçek mantık PlayerInventory'da.
	pass

## Hotbar'ı gunceller.
func _update_hotbar() -> void:
	# Gerçek mantık PlayerInventory'da.
	if player and player.inventory:
		player.inventory._update_hotbar()

func _update_night_warning() -> void:
	if _night_warning_label == null or not is_instance_valid(_night_warning_label):
		return
	if _is_city_world():
		_night_warning_label.visible = false
		return
	var world: Node = player.get_tree().current_scene
	if world == null:
		_night_warning_label.visible = false
		return
	var tod_v = world.get("time_of_day")
	if tod_v == null:
		_night_warning_label.visible = false
		return
	var tod := float(tod_v)
	var sun_height := sin((tod - 0.25) * TAU)
	var is_night := sun_height < -0.02
	# Gece başlangıcına kalan süreyi tahmin et (gündüzse)
	var mins_to_night := -1
	if not is_night:
		# night when sun_height < -0.02 => sin((tod-0.25)*TAU) < -0.02
		# approximate by scanning forward in small steps
		var t := tod
		for i in range(240):
			t += 1.0 / (24.0 * 60.0) # 1 game minute
			if t >= 1.0:
				t -= 1.0
			var h := sin((t - 0.25) * TAU)
			if h < -0.02:
				mins_to_night = i + 1
				break
	# Saldırı/tehlike durumu
	var danger_text := ""
	var safe_text := ""
	var bb = world.get("base_building")
	if bb == null and world.has_method("get"):
		bb = world.get_meta("BaseBuilding", null) if world.has_meta("BaseBuilding") else null
	# base_building is stored as var in world_gen.gd; access directly
	if bb == null:
		bb = world.get("base_building")
	var in_safe := false
	var has_fire := false
	if bb != null and is_instance_valid(bb) and bb.has_method("is_in_safe_zone"):
		in_safe = bb.is_in_safe_zone(player.global_position)
		# check any active fire
		for n in player.get_tree().get_nodes_in_group("fires"):
			if is_instance_valid(n) and not bool(n.get("is_extinguished")):
				has_fire = true
				break

	var show := false
	var lines: Array[String] = []
	if is_night:
		show = true
		var attack_active := false
		if bb != null and is_instance_valid(bb):
			attack_active = bool(bb.get("attack_active"))
		if attack_active:
			lines.append("[center][color=#ff8a8a]Gece saldırısı![/color][/center]")
		else:
			lines.append("[center][color=#ffd27a]Gece[/color][/center]")
		if has_fire:
			if in_safe:
				lines.append("[center][color=#9be89b]Güvenli bölgedesin (kamp ateşi yakını).[/color][/center]")
			else:
				lines.append("[center][color=#ffb0a0]Güvenli bölge dışındasın. Kamp ateşine dön.[/color][/center]")
		else:
			lines.append("[center][color=#ffb0a0]Aktif kamp ateşi yok. Gece tehlikeli.[/color][/center]")
	elif mins_to_night >= 0 and mins_to_night <= 45:
		show = true
		var color := "#ffd27a" if mins_to_night > 15 else "#ff9a7a"
		lines.append("[center][color=%s]Geceye %d dk[/color][/center]" % [color, mins_to_night])
		if has_fire:
			if in_safe:
				lines.append("[center][color=#9be89b]Kamp ateşi hazır.[/color][/center]")
			else:
				lines.append("[center][color=#ffd7a0]Gece olmadan güvenli bölgeye (ateş yakını) dön.[/color][/center]")
		else:
			lines.append("[center][color=#ffb0a0]Kamp ateşi yok. Gece için ateş yak.[/color][/center]")

	_night_warning_label.visible = show
	if show:
		_night_warning_label.text = "\n".join(lines)

func _update_tutorial_guide() -> void:
	if _tutorial_label == null or not is_instance_valid(_tutorial_label):
		return
	if _is_city_world():
		_tutorial_label.visible = false
		return
	var world: Node = player.get_tree().current_scene
	if world == null:
		_tutorial_label.visible = false
		return
	# Kalıcı olarak tamamlandıysa gizle
	if bool(_tutorial_state.get("done", false)):
		_tutorial_label.visible = false
		return

	var has_wood := int(player.get("wood_count") if player.get("wood_count") != null else 0) > 0
	var has_fire := false
	for n in player.get_tree().get_nodes_in_group("fires"):
		if is_instance_valid(n) and not bool(n.get("is_extinguished")):
			has_fire = true
			break
	var cooked := int(player.get("cooked_meat_count") if player.get("cooked_meat_count") != null else 0) > 0
	var built := false
	var bb = world.get("base_building")
	if bb != null and is_instance_valid(bb):
		var st = bb.get("structures")
		built = st is Array and (st as Array).size() > 0

	var steps = [
		{"ok": has_wood, "text": "Odun topla (ağaç/kütük)"},
		{"ok": has_fire, "text": "Kamp ateşi yak (güvenli bölge)"},
		{"ok": cooked, "text": "Et pişir (ateşte)"},
		{"ok": built, "text": "İlk yapını yerleştir (B / inşa)"},
	]

	var all_ok := true
	for s in steps:
		if not bool(s["ok"]):
			all_ok = false
			break
	if all_ok:
		_tutorial_state["done"] = true
		_tutorial_label.visible = false
		if player.has_method("_show_toast"):
			player._show_toast("Rehber tamamlandı! Artık keşfe hazırsın.")
		return

	var lines: Array[String] = []
	lines.append("[b]İlk Dakika Rehberi[/b]")
	for s in steps:
		var ok := bool(s["ok"])
		var mark := "[color=#9be89b][x][/color]" if ok else "[color=#ffd27a][ ][/color]"
		var clr := "#9be89b" if ok else "#f2f2f2"
		lines.append("%s [color=%s]%s[/color]" % [mark, clr, str(s["text"])])
	lines.append("[color=#b8b8b8]İpucu: Envanter için Tab, inşa için B.[/color]")
	_tutorial_label.text = "\n".join(lines)
	_tutorial_label.visible = true
