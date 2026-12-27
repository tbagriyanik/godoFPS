extends CanvasLayer

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

const GQ := preload("res://scripts/graphics_quality.gd")
const MapLookScript := preload("res://scripts/world/map_look.gd")
const ICONS := {
	"play": "res://assets/ui_icons/play.svg",
	"settings": "res://assets/ui_icons/cog.svg",
	"quit": "res://assets/ui_icons/doorway_exit.svg",
	"back": "res://assets/ui_icons/arrow_left.svg",
	"close": "res://assets/ui_icons/arrow_cross.svg",
	"reset": "res://assets/ui_icons/arrow_clockwise.svg",
	"graphics": "res://assets/ui_icons/television_flat_screen.svg",
	"audio": "res://assets/ui_icons/speaker.svg",
	"controls": "res://assets/ui_icons/controller.svg",
	"language": "res://assets/ui_icons/translate.svg",
}
# Grafik kalitesi on ayarlari icin ortak kutuphane referansi.

@onready var main_panel: PanelContainer = $MainPanel
@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var start_button: Button = $MainPanel/Scroll/Margin/VBox/StartButton
@onready var sensitivity_slider: HSlider = $SettingsPanel/Scroll/Margin/VBox/SensitivitySlider
@onready var fullscreen_check: CheckBox = $SettingsPanel/Scroll/Margin/VBox/FullscreenCheck
@onready var player: CharacterBody3D = get_node_or_null("../Player")

const SAVE_VERSION := 3
const AI_MODEL_OPTIONS := [
	"qwen3:4b",
	"qwen3.5:4b",
	"deepseek-r1:8b",
	"llama-3.1-swallow-8b-v0.1--nstruct-lmsys.q4_k_s:latest",
]

var has_started: bool = false
var settings_only_mode: bool = false
var save_slot := 1
var save_path := "user://save.cfg"
var backup_path := "user://save.cfg.bak"

func _save_path_for_slot(slot: int) -> String:
	var s := clampi(slot, 1, 3)
	return "user://save.cfg" if s == 1 else "user://save_%d.cfg" % s

func _backup_path_for_slot(slot: int) -> String:
	return _save_path_for_slot(slot) + ".bak"

func _refresh_save_paths() -> void:
	save_slot = clampi(save_slot, 1, 3)
	save_path = _save_path_for_slot(save_slot)
	backup_path = _backup_path_for_slot(save_slot)

func _set_save_slot(slot: int, persist: bool = true) -> void:
	save_slot = clampi(slot, 1, 3)
	_refresh_save_paths()
	if persist:
		var cfg := ConfigFile.new()
		cfg.load("user://settings.cfg")
		cfg.set_value("settings", "save_slot", save_slot)
		cfg.save("user://settings.cfg")
	_show_notice(("Kayıt yuvası: %d" % save_slot) if LanguageManager.lang == "tr" else ("Save slot: %d" % save_slot))
	_update_slot_button_text()
var checkpoint_path := "user://checkpoint.cfg"
var aa_opt: OptionButton
var lang_opt: OptionButton
var adv_box: VBoxContainer
var fog_check: CheckBox
var shadow_check: CheckBox
var volume_slider: HSlider
var music_slider: HSlider
var sfx_slider: HSlider
var ambient_slider: HSlider
var volume_label: Label
const SETTINGS_TAB_KEYS := ["tab.graphics", "tab.audio", "tab.controls", "tab.language", "tab.ai", "tab.accessibility"]

var tabs_node: TabContainer
var fov_slider: HSlider
var scale_slider: HSlider
var cb_check: CheckBox
var shake_check: CheckBox
var shake_slider: HSlider
var mb_slider: HSlider
var cb_mode_opt: OptionButton
var subtitle_slider: HSlider
var subtitle_bg_slider: HSlider
var touch_opt: OptionButton
var touch_scale_slider: HSlider
var quality_opt: OptionButton
var ai_opt: OptionButton
var ai_model_opt: OptionButton
var ai_model_input: LineEdit
var ai_connect_btn: Button
var ai_status_label: Label
var _slot_button: Button
var _ollama_tags_request: HTTPRequest
var _ollama_local_models: Array = []
var _ollama_manual_check: bool = false
var ai_tts_check: CheckBox
var theme_opt: OptionButton
var _loading_settings: bool = false
var _fps_label: Label = null
var _bind_buttons: Dictionary = {}
var _bind_descs: Dictionary = {}
var _rebind_action := ""
var _returned_from_city := false
# Diske ek olarak kaydedilen oyuncu/dünya alanları (GameSession kaydıyla aynı anahtarlar).
const PLAYER_EXTRA_SAVE_KEYS := [
	"treasure_map_count", "rusted_key_count", "weathered_key_count", "ancient_coin_count",
	"old_ring_count", "broken_compass_count", "strange_amulet_count",
	"mushroom_poisoned", "poison_timer",
]
const WORLD_EXTRA_SAVE_KEYS := [
	"completed_quests", "failed_quests", "discovery_claims", "exploration_keys",
	"gul_story_seen", "gul_favor", "boran_quest_given", "boran_stage", "boran_chain_done",
	"rain_enabled", "rain_chance", "rain_timer",
]
var _reset_dialog: ConfirmationDialog = null
var _resume_tween: Tween = null

func _process(_delta: float) -> void:
	# Menü açıkken FPS denetleyicisi imleci tekrar yakalasa bile görünür tut.
	if visible and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_fps_label()

func _ensure_fps_label() -> void:
	if _fps_label != null and is_instance_valid(_fps_label):
		return
	_fps_label = Label.new()
	_fps_label.name = "FPSLabel"
	_fps_label.anchor_left = 0.0
	_fps_label.anchor_top = 0.0
	_fps_label.offset_left = 10.0
	_fps_label.offset_top = 10.0
	_fps_label.add_theme_font_size_override("font_size", 14)
	_fps_label.modulate = Color(1, 1, 0.6, 0.9)
	add_child(_fps_label)

func _update_fps_label() -> void:
	if _fps_label == null or not is_instance_valid(_fps_label):
		_ensure_fps_label()
	if _fps_label:
		var fps := Engine.get_frames_per_second()
		var ms := 1000.0 / maxf(float(fps), 1.0)
		_fps_label.text = "FPS: %d (%.1f ms)" % [fps, ms]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings_only_mode:
		_apply_menu_icons()
		visible = false
		main_panel.visible = false
		settings_panel.visible = false
	else:
		_apply_menu_icons()
		var session := get_node_or_null("/root/GameSession")
		if session and session.has_method("consume_main_scene_resume_after_city") and session.consume_main_scene_resume_after_city():
			_returned_from_city = true
			has_started = true
			visible = false
			get_tree().paused = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			var loading := get_node_or_null("../LoadingScreen")
			if loading and loading.visible:
				visible = false
				main_panel.visible = false
				settings_panel.visible = false
			else:
				_open_menu()
	if player:
		sensitivity_slider.value = player.mouse_sensitivity
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	var autosave := Timer.new()
	autosave.name = "AutoSaveTimer"
	autosave.wait_time = 10.0
	autosave.autostart = true
	autosave.process_mode = Node.PROCESS_MODE_ALWAYS
	autosave.timeout.connect(_autosave_tick)
	add_child(autosave)

	var vbox := main_panel.get_node_or_null("Scroll/Margin/VBox")
	if vbox:
		var title_node := vbox.get_node_or_null("Title")
		var ver := Label.new()
		ver.name = "VersionLabel"
		ver.text = "v" + LanguageManager.GAME_VERSION
		ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ver.add_theme_font_size_override("font_size", 12)
		ver.modulate = Color(1, 1, 1, 0.45)
		vbox.add_child(ver)
		if title_node:
			vbox.move_child(ver, title_node.get_index() + 1)

		var help := Label.new()
		help.name = "HelpLabel"
		help.text = _tr("help.keys")
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.add_theme_font_size_override("font_size", 13)
		vbox.add_child(help)

		_slot_button = Button.new()
		_slot_button.name = "SaveSlotButton"
		_slot_button.custom_minimum_size = Vector2(220, 0)
		_slot_button.add_theme_font_size_override("font_size", 15)
		_slot_button.pressed.connect(func() -> void:
			_set_save_slot((save_slot % 3) + 1, true)
		)
		vbox.add_child(_slot_button)
		_update_slot_button_text()

		var close_btn := Button.new()
		close_btn.name = "MenuCloseButton"
		UIIcons.set_button_text(close_btn, _tr("menu.close"))
		_set_icon(close_btn, "close")
		close_btn.custom_minimum_size = Vector2(140, 0)
		close_btn.add_theme_font_size_override("font_size", 16)
		close_btn.pressed.connect(func() -> void:
			_resume_game()
		)
		vbox.add_child(close_btn)

	var svbox := settings_panel.get_node_or_null("Scroll/Margin/VBox")
	var back_btn := settings_panel.get_node_or_null("Scroll/Margin/VBox/BackButton")
	if svbox and back_btn:
		# --- Sekmeler: Grafik / Ses / Kontroller / Dil ---
		tabs_node = TabContainer.new()
		tabs_node.name = "Tabs"
		tabs_node.custom_minimum_size = Vector2(0, 300)
		tabs_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
		svbox.add_child(tabs_node)
		svbox.move_child(tabs_node, back_btn.get_index())

		var pg := VBoxContainer.new()
		pg.name = "TabGraphics"
		var pa := VBoxContainer.new()
		pa.name = "TabAudio"
		var pc := VBoxContainer.new()
		pc.name = "TabControls"
		var pl := VBoxContainer.new()
		pl.name = "TabLanguage"
		var pai := VBoxContainer.new()
		pai.name = "TabAI"
		var pacc := VBoxContainer.new()
		pacc.name = "TabAccessibility"
		var tab_keys := SETTINGS_TAB_KEYS
		var pages := [pg, pa, pc, pl, pai, pacc]
		for i in pages.size():
			var p: VBoxContainer = pages[i]
			p.add_theme_constant_override("separation", 8)
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mc := MarginContainer.new()
			mc.name = p.name + "Margin"
			mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			mc.add_theme_constant_override("margin_left", 14)
			mc.add_theme_constant_override("margin_right", 14)
			mc.add_theme_constant_override("margin_top", 12)
			mc.add_theme_constant_override("margin_bottom", 12)
			mc.add_child(p)
			tabs_node.add_child(mc)
			tabs_node.set_tab_title(i, _tr(tab_keys[i]))
		var tab_icon_paths := [ICONS["graphics"], ICONS["audio"], ICONS["controls"], ICONS["language"]]
		for i in 4:
			var tab_icon_path: String = tab_icon_paths[i]
			if ResourceLoader.exists(tab_icon_path):
				tabs_node.set_tab_icon(i, load(tab_icon_path))

		# Sahnedeki kontrolleri ilgili sekmelere taşı
		var sens_lbl_node := svbox.get_node_or_null("SensitivityLabel")
		if sens_lbl_node:
			sens_lbl_node.reparent(pc)
		sensitivity_slider.reparent(pc)
		fullscreen_check.reparent(pg)

		# --- Grafik sekmesi: hızlı grafik kalitesi ön ayarı ---
		var quality_label := Label.new()
		quality_label.name = "QualityLabel"
		quality_label.text = _tr("setting.quality")
		pg.add_child(quality_label)

		quality_opt = OptionButton.new()
		quality_opt.name = "QualityOption"
		quality_opt.add_item(_tr("quality.low"))
		quality_opt.add_item(_tr("quality.medium"))
		quality_opt.add_item(_tr("quality.high"))
		quality_opt.add_item(_tr("quality.ultra"))
		quality_opt.add_item(_tr("quality.custom"))
		quality_opt.select(clampi(GameSettings.quality, 0, 4))
		quality_opt.item_selected.connect(func(idx: int) -> void:
			if idx == GQ.Level.CUSTOM:
				GameSettings.quality = GQ.Level.CUSTOM
			else:
				_apply_quality(idx)
			_save_all()
		)
		pg.add_child(quality_opt)
		pg.move_child(quality_label, 0)
		pg.move_child(quality_opt, 1)

		var ai_label := Label.new()
		ai_label.name = "AILabel"
		ai_label.text = _tr("setting.ai")
		pai.add_child(ai_label)
		ai_opt = OptionButton.new()
		ai_opt.name = "AIOption"
		ai_opt.add_item(_tr("ai.auto"))
		ai_opt.add_item(_tr("ai.on"))
		ai_opt.add_item(_tr("ai.off"))
		ai_opt.select(clampi(GameSettings.ai_mode, 0, 2))
		ai_opt.item_selected.connect(func(idx: int) -> void:
			GameSettings.ai_mode = idx
			_save_all()
		)
		pai.add_child(ai_opt)

		var ai_model_label := Label.new()
		ai_model_label.name = "AIModelLabel"
		ai_model_label.text = _tr("setting.ai_model")
		pai.add_child(ai_model_label)
		ai_model_opt = OptionButton.new()
		ai_model_opt.name = "AIModelOption"
		_rebuild_ai_model_options()
		ai_model_opt.item_selected.connect(func(idx: int) -> void:
			GameSettings.ai_model = ai_model_opt.get_item_text(idx)
			_sync_ai_model_input()
			_save_all()
		)
		pai.add_child(ai_model_opt)
		ai_model_input = LineEdit.new()
		ai_model_input.name = "AIModelInput"
		ai_model_input.text_submitted.connect(func(_text: String) -> void: _apply_manual_ai_model())
		ai_model_input.focus_exited.connect(_apply_manual_ai_model)
		pai.add_child(ai_model_input)
		var ai_connect_row := HBoxContainer.new()
		ai_connect_row.name = "AIConnectRow"
		ai_connect_btn = Button.new()
		ai_connect_btn.name = "AIConnectButton"
		ai_connect_btn.text = _tr("setting.ai_connect")
		ai_connect_btn.pressed.connect(func() -> void: _request_local_ollama_models(true))
		ai_connect_row.add_child(ai_connect_btn)
		ai_status_label = Label.new()
		ai_status_label.name = "AIStatusLabel"
		ai_connect_row.add_child(ai_status_label)
		pai.add_child(ai_connect_row)
		_sync_ai_model_input()
		_request_local_ollama_models(false)
		ai_tts_check = CheckBox.new()
		ai_tts_check.name = "AITTSCheck"
		ai_tts_check.text = _tr("setting.ai_tts")
		ai_tts_check.button_pressed = GameSettings.ai_tts_enabled
		ai_tts_check.toggled.connect(func(on: bool) -> void:
			GameSettings.ai_tts_enabled = on
			_save_all()
		)
		pai.add_child(ai_tts_check)
		var ai_hint := Label.new()
		ai_hint.name = "AIHint"
		ai_hint.text = _tr("setting.ai_hint")
		ai_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ai_hint.add_theme_font_size_override("font_size", 12)
		pai.add_child(ai_hint)

		# --- Grafik sekmesi: FOV ve erişilebilirlik ---
		var fov_lbl := Label.new()
		fov_lbl.name = "FovLabel"
		fov_lbl.text = _tr("setting.fov")
		pg.add_child(fov_lbl)
		fov_slider = HSlider.new()
		fov_slider.name = "FovSlider"
		fov_slider.min_value = 60.0
		fov_slider.max_value = 110.0
		fov_slider.step = 1.0
		fov_slider.value = GameSettings.fov
		fov_slider.custom_minimum_size = Vector2(220, 0)
		fov_slider.value_changed.connect(func(v: float) -> void:
			GameSettings.fov = v
			if player:
				player.set_base_fov(v)
			_save_all()
		)
		pg.add_child(fov_slider)

		shake_check = CheckBox.new()
		shake_check.name = "ShakeCheck"
		shake_check.text = _tr("setting.shake")
		shake_check.button_pressed = GameSettings.camera_shake
		shake_check.toggled.connect(func(on: bool) -> void:
			GameSettings.camera_shake = on
			_save_all()
		)
		pacc.add_child(shake_check)

		# Kamera sarsıntısı şiddeti
		var shake_lbl := Label.new()
		shake_lbl.name = "ShakeIntensityLabel"
		shake_lbl.text = _tr("setting.shake_intensity")
		pacc.add_child(shake_lbl)
		shake_slider = HSlider.new()
		shake_slider.name = "ShakeIntensitySlider"
		shake_slider.min_value = 0.0
		shake_slider.max_value = 100.0
		shake_slider.step = 5.0
		shake_slider.value = GameSettings.shake_intensity
		shake_slider.custom_minimum_size = Vector2(220, 0)
		shake_slider.value_changed.connect(func(v: float) -> void:
			GameSettings.shake_intensity = v
			_save_all()
		)
		pacc.add_child(shake_slider)

		# Hareket bulanıklığı
		var mb_lbl := Label.new()
		mb_lbl.name = "MotionBlurLabel"
		mb_lbl.text = _tr("setting.motion_blur")
		pg.add_child(mb_lbl)
		mb_slider = HSlider.new()
		mb_slider.name = "MotionBlurSlider"
		mb_slider.min_value = 0.0
		mb_slider.max_value = 100.0
		mb_slider.step = 5.0
		mb_slider.value = GameSettings.motion_blur
		mb_slider.custom_minimum_size = Vector2(220, 0)
		mb_slider.value_changed.connect(func(v: float) -> void:
			GameSettings.motion_blur = v
			_save_all()
		)
		pg.add_child(mb_slider)

		# Renk körlüğü türü
		var cb_lbl := Label.new()
		cb_lbl.name = "ColorblindLabel"
		cb_lbl.text = _tr("setting.colorblind_mode")
		pacc.add_child(cb_lbl)
		cb_mode_opt = OptionButton.new()
		cb_mode_opt.name = "ColorblindOption"
		for i in 4:
			cb_mode_opt.add_item(_tr("cb.mode%d" % i))
		cb_mode_opt.select(clampi(GameSettings.colorblind_mode, 0, 3))
		cb_mode_opt.item_selected.connect(func(idx: int) -> void:
			GameSettings.colorblind_mode = idx
			GameSettings.colorblind = idx > 0
			if player and player.has_method("apply_colorblind_mode"):
				player.apply_colorblind_mode(idx)
			_save_all()
		)
		pacc.add_child(cb_mode_opt)

		# Altyazı/diyalog yazı boyutu ve arka planı
		var sub_lbl := Label.new()
		sub_lbl.name = "SubtitleSizeLabel"
		sub_lbl.text = _tr("setting.subtitle_size")
		pacc.add_child(sub_lbl)
		subtitle_slider = HSlider.new()
		subtitle_slider.name = "SubtitleSizeSlider"
		subtitle_slider.min_value = 50.0
		subtitle_slider.max_value = 200.0
		subtitle_slider.step = 10.0
		subtitle_slider.value = GameSettings.subtitle_size
		subtitle_slider.custom_minimum_size = Vector2(220, 0)
		subtitle_slider.value_changed.connect(func(v: float) -> void:
			GameSettings.subtitle_size = v
			_save_all()
		)
		pacc.add_child(subtitle_slider)

		var subbg_lbl := Label.new()
		subbg_lbl.name = "SubtitleBgLabel"
		subbg_lbl.text = _tr("setting.subtitle_bg")
		pacc.add_child(subbg_lbl)
		subtitle_bg_slider = HSlider.new()
		subtitle_bg_slider.name = "SubtitleBgSlider"
		subtitle_bg_slider.min_value = 0.0
		subtitle_bg_slider.max_value = 100.0
		subtitle_bg_slider.step = 10.0
		subtitle_bg_slider.value = GameSettings.subtitle_bg
		subtitle_bg_slider.custom_minimum_size = Vector2(220, 0)
		subtitle_bg_slider.value_changed.connect(func(v: float) -> void:
			GameSettings.subtitle_bg = v
			_save_all()
		)
		pacc.add_child(subtitle_bg_slider)

		# --- Kontroller sekmesi: dokunmatik + tuş atama ---
		var touch_lbl := Label.new()
		touch_lbl.name = "TouchLabel"
		touch_lbl.text = _tr("setting.touch")
		pc.add_child(touch_lbl)
		touch_opt = OptionButton.new()
		touch_opt.name = "TouchOption"
		touch_opt.add_item(_tr("touch.auto"))
		touch_opt.add_item(_tr("touch.on"))
		touch_opt.add_item(_tr("touch.off"))
		touch_opt.select(clampi(GameSettings.touch_controls, 0, 2))
		touch_opt.item_selected.connect(func(idx: int) -> void:
			GameSettings.touch_controls = idx
			_apply_touch_controls()
			_save_all()
		)
		pc.add_child(touch_opt)

		# Mobil düğme boyutu
		var touch_scale_lbl := Label.new()
		touch_scale_lbl.name = "TouchScaleLabel"
		touch_scale_lbl.text = _tr("setting.touch_scale")
		pc.add_child(touch_scale_lbl)
		touch_scale_slider = HSlider.new()
		touch_scale_slider.name = "TouchScaleSlider"
		touch_scale_slider.min_value = 50.0
		touch_scale_slider.max_value = 150.0
		touch_scale_slider.step = 10.0
		touch_scale_slider.value = GameSettings.touch_scale
		touch_scale_slider.custom_minimum_size = Vector2(220, 0)
		touch_scale_slider.value_changed.connect(func(v: float) -> void:
			GameSettings.touch_scale = v
			var tc := get_node_or_null("../TouchControls")
			if tc and tc.has_method("apply_scale"):
				tc.apply_scale()
			_save_all()
		)
		pc.add_child(touch_scale_slider)

		var bind_title := Label.new()
		bind_title.name = "BindTitle"
		bind_title.text = _tr("bind.title")
		pc.add_child(bind_title)

		var bind_scroll := ScrollContainer.new()
		bind_scroll.name = "BindScroll"
		bind_scroll.custom_minimum_size = Vector2(0, 260)
		bind_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pc.add_child(bind_scroll)
		var bind_box := VBoxContainer.new()
		bind_box.name = "BindBox"
		bind_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bind_box.add_theme_constant_override("separation", 4)
		bind_scroll.add_child(bind_box)

		for action in InputBindings.actions():
			var row := HBoxContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var desc := Label.new()
			desc.text = _tr("bind." + action)
			desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(desc)
			_bind_descs[action] = desc
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(90, 0)
			btn.pressed.connect(_on_bind_button_pressed.bind(action))
			row.add_child(btn)
			bind_box.add_child(row)
			_bind_buttons[action] = btn
		_refresh_bind_labels()

		var bind_reset := Button.new()
		bind_reset.name = "BindReset"
		bind_reset.text = _tr("bind.reset")
		bind_reset.pressed.connect(func() -> void:
			InputBindings.reset_binds()
			_refresh_bind_labels()
			_update_hotbar_labels()
			_save_all()
		)
		pc.add_child(bind_reset)

		# --- Ses sekmesi ---
		# (volume_label/volume_slider aşağıda pa'ya eklenir)

		# --- Dil sekmesi ---
		# (lang_label/lang_opt aşağıda pl'ye eklenir)

		# Gelismis ayarlar (MSAA, sis, golgeler)
		adv_box = VBoxContainer.new()
		adv_box.name = "AdvancedBox"
		adv_box.visible = true
		adv_box.add_theme_constant_override("separation", 6)
		pg.add_child(adv_box)

		var aa_label := Label.new()
		aa_label.name = "AALabel"
		aa_label.text = _tr("setting.aa")
		adv_box.add_child(aa_label)

		aa_opt = OptionButton.new()
		aa_opt.add_item(_tr("setting.off"))
		aa_opt.add_item("2x")
		aa_opt.add_item("4x")
		aa_opt.add_item("8x")
		aa_opt.item_selected.connect(func(idx: int) -> void:
			var modes := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
			get_viewport().msaa_3d = modes[clampi(idx, 0, modes.size() - 1)]
			_mark_custom_quality()
			_save_all()
		)
		adv_box.add_child(aa_opt)

		var lang_label := Label.new()
		lang_label.name = "LangLabel"
		lang_label.text = _tr("setting.language")
		pl.add_child(lang_label)

		lang_opt = OptionButton.new()
		lang_opt.add_item(_tr("lang.tr"))
		lang_opt.add_item(_tr("lang.en"))
		lang_opt.select(0 if LanguageManager.lang == "tr" else 1)
		lang_opt.item_selected.connect(func(idx: int) -> void:
			LanguageManager.set_lang("tr" if idx == 0 else "en")
			_refresh_ui_texts()
			# Refresh UI texts on all other scripts
			var pl_node := get_node_or_null("../Player")
			if pl_node and pl_node.has_method("_refresh_ui_texts"):
				pl_node._refresh_ui_texts()
			var world := get_parent()
			if world and world.has_method("_refresh_ui_texts"):
				world._refresh_ui_texts()
			var inv := get_node_or_null("../InventoryUI")
			if inv and inv.has_method("_refresh_ui_texts"):
				inv._refresh_ui_texts()
			var su := get_node_or_null("../StorageUI")
			if su and su.has_method("_refresh_ui_texts"):
				su._refresh_ui_texts()
			var tu := get_node_or_null("../TradeUI")
			if tu and tu.has_method("_refresh_ui_texts"):
				tu._refresh_ui_texts()
			var gui := get_node_or_null("../GirlUI")
			if gui and gui.has_method("_refresh_ui_texts"):
				gui._refresh_ui_texts()
			var phone_ui := get_node_or_null("../PhoneUI")
			if phone_ui and phone_ui.has_method("_refresh_ui_texts"):
				phone_ui._refresh_ui_texts()
			var drone := get_node_or_null("../Drone")
			if drone and drone.has_method("_refresh_ui_texts"):
				drone._refresh_ui_texts()
			_save_all()
		)
		pl.add_child(lang_opt)

		volume_label = Label.new()
		volume_label.name = "VolumeLabel"
		volume_label.text = _tr("setting.volume")
		pa.add_child(volume_label)

		volume_slider = HSlider.new()
		volume_slider.name = "VolumeSlider"
		volume_slider.min_value = 0.0
		volume_slider.max_value = 100.0
		volume_slider.step = 1.0
		volume_slider.value = 100.0
		volume_slider.custom_minimum_size = Vector2(220, 0)
		volume_slider.value_changed.connect(func(v: float) -> void:
			_apply_volume(v)
			_save_all()
		)
		pa.add_child(volume_slider)

		# Kanal bazli ses: muzik / efekt / ambient
		for ch in [["vol_music", "setting.vol_music", "Music"], ["vol_sfx", "setting.vol_sfx", "SFX"], ["vol_ambient", "setting.vol_ambient", "Ambient"]]:
			var cl := Label.new()
			cl.name = ch[1] + "Label"
			cl.text = _tr(ch[1])
			pa.add_child(cl)
			var cs := HSlider.new()
			cs.name = ch[0] + "Slider"
			cs.min_value = 0.0
			cs.max_value = 100.0
			cs.step = 1.0
			cs.value = 100.0
			cs.custom_minimum_size = Vector2(220, 0)
			var bus_name: StringName = ch[2]
			cs.value_changed.connect(func(v: float) -> void:
				SFX.set_bus_volume(bus_name, v)
				_save_all()
			)
			pa.add_child(cs)
			match ch[0]:
				"vol_music":
					music_slider = cs
				"vol_sfx":
					sfx_slider = cs
				"vol_ambient":
					ambient_slider = cs

		fog_check = CheckBox.new()
		fog_check.text = _tr("setting.fog")
		var env_node := get_node_or_null("../WorldEnvironment") as WorldEnvironment
		if env_node and env_node.environment:
			fog_check.button_pressed = env_node.environment.fog_enabled
		fog_check.toggled.connect(func(on: bool) -> void:
			if env_node and env_node.environment:
				env_node.environment.fog_enabled = on
				if on:
					MapLookScript.apply_fog_look(env_node.environment)
				env_node.environment.fog_light_color = Color(0.7, 0.78, 0.85)
			_mark_custom_quality()
			_save_all()
		)
		adv_box.add_child(fog_check)

		shadow_check = CheckBox.new()
		shadow_check.text = _tr("setting.shadows")
		var sun := get_node_or_null("../DirectionalLight3D") as DirectionalLight3D
		if sun:
			shadow_check.button_pressed = sun.shadow_enabled
		shadow_check.toggled.connect(func(on: bool) -> void:
			if sun:
				sun.shadow_enabled = on
			_mark_custom_quality()
			_save_all()
		)
		adv_box.add_child(shadow_check)

		var theme_lbl := Label.new()
		theme_lbl.name = "ThemeLabel"
		theme_lbl.text = _tr("setting.ui_theme")
		adv_box.add_child(theme_lbl)

		theme_opt = OptionButton.new()
		theme_opt.name = "ThemeOption"
		for i in UITheme.ACCENT_NAMES.size():
			theme_opt.add_item(_tr(UITheme.ACCENT_NAMES[i]))
		theme_opt.select(UITheme.accent_idx)
		theme_opt.item_selected.connect(func(idx: int) -> void:
			UITheme.set_accent(idx)
			_save_all()
		)
		adv_box.add_child(theme_opt)

		var reset_btn := Button.new()
		reset_btn.name = "ResetButton"
		reset_btn.text = _tr("menu.reset")
		_set_icon(reset_btn, "reset")
		reset_btn.pressed.connect(_on_reset_game_pressed)
		svbox.add_child(reset_btn)
		svbox.move_child(reset_btn, back_btn.get_index())

	_load_settings()
	if not settings_only_mode:
		call_deferred("_load_startup_state")

func _initialize_settings_only_ui() -> void:
	if not is_inside_tree():
		return
	_refresh_ui_texts()
	_apply_menu_icons()
	_apply_quality(GameSettings.quality)

func save_before_scene_change() -> void:
	has_started = true
	_save_all()

func _load_startup_state() -> void:
	# Şehir/maden dönüşünde güncel durum GameSession'da; diskteki eski kayıt bunun üstüne yazılmasın.
	if not _returned_from_city:
		_load_state()
		return
	if start_button:
		start_button.text = _tr("menu.resume")
	has_started = true
	# Geri yükleme ve kayıt temizliği world_gen.gd'de, ev sandığı gibi geç kurulan
	# nesneler hazır olduktan sonra yapılır; burada yapılırsa sandık içerikleri boş
	# kalır ve diske yazılır.
	_returned_from_city = false

func _tr(key: String) -> String:
	return LanguageManager.t(key)

## GEÇİCİ: Test için final alanlarını sıfırlar (Shift+R menüde).
func _reset_final_fields() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		_show_notice("Save dosyası yüklenemedi")
		return
	if not cfg.has_section("state"):
		_show_notice("state bölümü yok")
		return
	var changed := false
	if cfg.has_section_key("state", "story_stage"):
		cfg.erase_section_key("state", "story_stage")
		changed = true
	if cfg.has_section_key("state", "ending_choice"):
		cfg.erase_section_key("state", "ending_choice")
		changed = true
	if cfg.has_section_key("state", "secret_ending_unlocked"):
		cfg.erase_section_key("state", "secret_ending_unlocked")
		changed = true
	if changed:
		if cfg.save(save_path) == OK:
			_show_notice("Final alanları sıfırlandı. Oyunu yeniden başlat.")
		else:
			_show_notice("Kaydetme hatası")
	else:
		_show_notice("Final alanları zaten temiz")


func _set_icon(button: Button, icon_name: String) -> void:
	if button == null or not ICONS.has(icon_name):
		return
	var icon_path: String = ICONS[icon_name]
	if not ResourceLoader.exists(icon_path):
		return
	var icon := load(icon_path) as Texture2D
	if icon:
		button.icon = icon
		button.expand_icon = true

func _apply_menu_icons() -> void:
	_set_icon(main_panel.get_node_or_null("Scroll/Margin/VBox/StartButton"), "play")
	_set_icon(main_panel.get_node_or_null("Scroll/Margin/VBox/SettingsButton"), "settings")
	_set_icon(main_panel.get_node_or_null("Scroll/Margin/VBox/QuitButton"), "quit")
	_set_icon(settings_panel.get_node_or_null("Scroll/Margin/VBox/BackButton"), "back")

func _show_notice(text: String) -> void:
	if player and player.has_method("_show_toast"):
		player._show_toast(text)

## Seçilen grafik ön ayarını uygular ve ilgili tekil ayar kontrollerini senkronize eder.
func _apply_quality(level: int) -> void:
	GameSettings.quality = level
	if quality_opt:
		quality_opt.select(clampi(level, 0, 4))
	var p: Dictionary = GQ.preset(level)
	if p.is_empty():
		return
	GQ.apply(level, get_tree().current_scene)
	if aa_opt:
		aa_opt.set_block_signals(true)
		aa_opt.selected = clampi(int(p["msaa"]), 0, 3)
		aa_opt.set_block_signals(false)
	if fog_check:
		fog_check.set_block_signals(true)
		fog_check.button_pressed = bool(p["fog"])
		fog_check.set_block_signals(false)
	if shadow_check:
		shadow_check.set_block_signals(true)
		shadow_check.button_pressed = bool(p["shadows"])
		shadow_check.set_block_signals(false)

## MSAA/sis/gölge elle değiştirilirse ön ayar "Özel" olarak işaretlenir.
func _mark_custom_quality() -> void:
	if _loading_settings:
		return
	if GameSettings.quality == GQ.Level.CUSTOM:
		return
	GameSettings.quality = GQ.Level.CUSTOM
	if quality_opt:
		quality_opt.select(GQ.Level.CUSTOM)
	_save_all()

func _apply_volume(v: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	if v <= 0.0:
		AudioServer.set_bus_mute(bus, true)
	else:
		AudioServer.set_bus_mute(bus, false)
		# 0-100 -> -30 dB .. 0 dB
		var db := lerpf(-30.0, 0.0, v / 100.0)
		AudioServer.set_bus_volume_db(bus, db)

func _select_ai_model_option() -> void:
	if ai_model_opt == null:
		return
	var found := 0
	for i in ai_model_opt.item_count:
		if ai_model_opt.get_item_text(i) == GameSettings.ai_model:
			found = i
			break
	ai_model_opt.select(found)
	GameSettings.ai_model = ai_model_opt.get_item_text(found)
	_sync_ai_model_input()

func _sync_ai_model_input() -> void:
	if ai_model_input != null:
		ai_model_input.text = GameSettings.ai_model

## Elle girilen model adını uygular ve listeye ekler.
func _apply_manual_ai_model() -> void:
	if ai_model_input == null:
		return
	var model := ai_model_input.text.strip_edges()
	if model.is_empty() or model == GameSettings.ai_model:
		return
	GameSettings.ai_model = model
	_rebuild_ai_model_options()
	_save_all()

## Sabit model listesi ile son Ollama taramasındaki modelleri birleştirir.
func _rebuild_ai_model_options() -> void:
	if ai_model_opt == null:
		return
	var names: Array[String] = []
	for model in AI_MODEL_OPTIONS + _ollama_local_models:
		if not names.has(str(model)):
			names.append(str(model))
	if not names.has(GameSettings.ai_model):
		names.append(GameSettings.ai_model)
	ai_model_opt.clear()
	for model_name in names:
		ai_model_opt.add_item(model_name)
	_select_ai_model_option()

## manual=true ise sonuç Bağlan düğmesinin yanında ✅ / ❌ olarak gösterilir.
func _request_local_ollama_models(manual: bool) -> void:
	if _ollama_tags_request != null:
		return
	_ollama_manual_check = manual
	if manual and ai_status_label != null:
		ai_status_label.text = ""
	var tags_url := GameSettings.ai_url.replace("/api/generate", "/api/tags")
	_ollama_tags_request = HTTPRequest.new()
	_ollama_tags_request.timeout = 5.0
	add_child(_ollama_tags_request)
	_ollama_tags_request.request_completed.connect(_on_ollama_tags_received)
	if _ollama_tags_request.request(tags_url) != OK:
		_ollama_tags_request.queue_free()
		_ollama_tags_request = null
		_report_ollama_status(false)

func _report_ollama_status(ok: bool) -> void:
	if not _ollama_manual_check or ai_status_label == null:
		return
	ai_status_label.text = ("✅ " + _tr("setting.ai_connected")) if ok else ("❌ " + _tr("setting.ai_failed"))

func _on_ollama_tags_received(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _ollama_tags_request != null:
		_ollama_tags_request.queue_free()
		_ollama_tags_request = null
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_report_ollama_status(false)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary) or not parsed.has("models"):
		_report_ollama_status(false)
		return
	_ollama_local_models = []
	for entry in parsed["models"]:
		if entry is Dictionary and entry.has("name"):
			_ollama_local_models.append(str(entry["name"]))
	_rebuild_ai_model_options()
	_report_ollama_status(true)

func _refresh_ui_texts() -> void:
	# Ana panel butonları
	var vbox_path := "Scroll/Margin/VBox/"
	var start_btn := main_panel.get_node_or_null(vbox_path + "StartButton") as Button
	if start_btn:
		start_btn.text = _tr("menu.resume") if has_started else _tr("menu.start")
	var settings_btn := main_panel.get_node_or_null(vbox_path + "SettingsButton") as Button
	if settings_btn:
		settings_btn.text = _tr("menu.settings")
	var quit_btn := main_panel.get_node_or_null(vbox_path + "QuitButton") as Button
	if quit_btn:
		quit_btn.text = _tr("menu.quit")
	var title_lbl := main_panel.get_node_or_null(vbox_path + "Title") as Label
	if title_lbl:
		title_lbl.text = _tr("menu.title")

	var help_label := main_panel.get_node_or_null("Scroll/Margin/VBox/HelpLabel") as Label
	if help_label:
		help_label.text = _tr("help.keys")

	# Ayarlar panelindeki etiketler
	var aa_label := settings_panel.find_child("AALabel", true, false) as Label
	if aa_label:
		aa_label.text = _tr("setting.aa")

	if aa_opt:
		aa_opt.set_item_text(0, _tr("setting.off"))
	if lang_opt:
		lang_opt.set_item_text(0, _tr("lang.tr"))
		lang_opt.set_item_text(1, _tr("lang.en"))
	if lang_opt:
		lang_opt.text = _tr("setting.language")
	if fog_check:
		fog_check.text = _tr("setting.fog")
	if shadow_check:
		shadow_check.text = _tr("setting.shadows")
	var q_lbl := settings_panel.find_child("QualityLabel", true, false) as Label
	if q_lbl:
		q_lbl.text = _tr("setting.quality")
	if quality_opt:
		quality_opt.set_item_text(0, _tr("quality.low"))
		quality_opt.set_item_text(1, _tr("quality.medium"))
		quality_opt.set_item_text(2, _tr("quality.high"))
		quality_opt.set_item_text(3, _tr("quality.ultra"))
		quality_opt.set_item_text(4, _tr("quality.custom"))
	var ai_label := settings_panel.find_child("AILabel", true, false) as Label
	if ai_label:
		ai_label.text = _tr("setting.ai")
	if ai_opt:
		ai_opt.set_item_text(0, _tr("ai.auto"))
		ai_opt.set_item_text(1, _tr("ai.on"))
		ai_opt.set_item_text(2, _tr("ai.off"))
	var ai_model_label := settings_panel.find_child("AIModelLabel", true, false) as Label
	if ai_model_label:
		ai_model_label.text = _tr("setting.ai_model")
	if ai_connect_btn:
		ai_connect_btn.text = _tr("setting.ai_connect")
	if ai_tts_check:
		ai_tts_check.text = _tr("setting.ai_tts")
	var ai_hint := settings_panel.find_child("AIHint", true, false) as Label
	if ai_hint:
		ai_hint.text = _tr("setting.ai_hint")
	var theme_lbl := settings_panel.find_child("ThemeLabel", true, false) as Label
	if theme_lbl:
		theme_lbl.text = _tr("setting.ui_theme")
	if theme_opt:
		for i in UITheme.ACCENT_NAMES.size():
			theme_opt.set_item_text(i, _tr(UITheme.ACCENT_NAMES[i]))
	if volume_label:
		volume_label.text = _tr("setting.volume")

	var s_title := settings_panel.get_node_or_null("Scroll/Margin/VBox/Title") as Label
	if s_title:
		s_title.text = _tr("menu.settings")
	var sens_lbl := settings_panel.find_child("SensitivityLabel", true, false) as Label
	if sens_lbl:
		sens_lbl.text = _tr("setting.sensitivity")
	if fullscreen_check:
		fullscreen_check.text = _tr("setting.fullscreen")

	var reset_btn := settings_panel.get_node_or_null("Scroll/Margin/VBox/ResetButton") as Button
	if reset_btn:
		reset_btn.text = _tr("menu.reset")
	var back_btn := settings_panel.get_node_or_null("Scroll/Margin/VBox/BackButton") as Button
	if back_btn:
		back_btn.text = _tr("menu.back")

	# Sekme başlıkları ve yeni ayar etiketleri
	if tabs_node:
		for i in SETTINGS_TAB_KEYS.size():
			tabs_node.set_tab_title(i, _tr(SETTINGS_TAB_KEYS[i]))
	for nm in ["FovLabel", "TouchLabel", "BindTitle"]:
		var l := settings_panel.find_child(nm, true, false) as Label
		if l:
			l.text = _tr({"FovLabel": "setting.fov", "TouchLabel": "setting.touch", "BindTitle": "bind.title"}[nm])
	var shc := settings_panel.find_child("ShakeCheck", true, false) as CheckBox
	if shc:
		shc.text = _tr("setting.shake")
	var toc := settings_panel.find_child("TouchOption", true, false) as OptionButton
	if toc:
		toc.set_item_text(0, _tr("touch.auto"))
		toc.set_item_text(1, _tr("touch.on"))
		toc.set_item_text(2, _tr("touch.off"))
	var br := settings_panel.find_child("BindReset", true, false) as Button
	if br:
		br.text = _tr("bind.reset")
	for action in _bind_descs.keys():
		var dl: Label = _bind_descs[action]
		if dl:
			dl.text = _tr("bind." + action)

	var warn := get_node_or_null("../HUD/WarningLabel") as RichTextLabel
	if warn:
		UIIcons.set_rich_text(warn, _tr("warning.low_battery"), 18)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		# GEÇİCİ: Final alanlarını sıfırlamak için Shift+R menüde çalıştır.
		if event.shift_pressed and event.keycode == KEY_R:
			_reset_final_fields()
			get_viewport().set_input_as_handled()

	# In the city, CityPauseMenu owns ESC. This Menu instance only displays
	# the shared settings panel and must not open a second pause window.
	if settings_only_mode:
		return
	# Sıfırlama onay penceresi açıkken ESC'yi ona bırak
	if is_instance_valid(_reset_dialog):
		return
	# Baska bir arayuz (envanter/sandik/ticaret/sohbet) acikken menuye gecme
	for ui_name in ["InventoryUI", "StorageUI", "TradeUI", "GirlUI", "PhoneUI"]:
		var ui := get_node_or_null("../" + ui_name)
		if ui and ui.has_method("is_open") and ui.is_open():
			return
	# İnşa/durum paneli açıkken ESC yalnızca o paneli kapatır; pause/ayarlar
	# menüsünün açılmasına izin verilmez.
	var build_ui := get_node_or_null("../BuildUI")
	if build_ui and build_ui.visible:
		return
	# Sohbet/diyalog acikken ESC sohbeti kapatir, pause menu'yu acmaz
	var dlg := get_node_or_null("../NpcDialog")
	if dlg and dlg.has_method("is_open") and dlg.is_open():
		return
	if DialogueFlow.is_active():
		return
	# Gamepad Start düğmesi de menüyü açar/kapatır (ui_cancel'e ek olarak)
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		if visible:
			if settings_panel.visible and not main_panel.visible:
				_on_back_button_pressed()
			elif has_started:
				_resume_game()
		elif has_started:
			_open_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if visible:
			# Ayarlar acikken Esc once ana menuye doner, oyunu direkt kapatmaz
			if settings_panel.visible and not main_panel.visible:
				_on_back_button_pressed()
			elif has_started:
				_resume_game()
		elif has_started:
			_open_menu()
	elif visible and main_panel.visible and event.is_action_pressed("ui_accept"):
		_resume_game()

func _open_menu() -> void:
	_save_all()
	visible = true
	main_panel.visible = true
	settings_panel.visible = false
	_refresh_ui_texts()
	start_button.grab_focus()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_menu_in()

## Menü açılış mikro animasyonu: karartma fade + panel fade/sarsıntı.
func _play_menu_in() -> void:
	var dim := get_node_or_null("DimBackground") as ColorRect
	if dim:
		UIAnim.pop_in(dim, 0.2, 0.0)
	var panel := settings_panel if settings_panel.visible else main_panel
	UIAnim.pop_in(panel, 0.16, 5.0)

func _resume_game() -> void:
	if _resume_tween != null and _resume_tween.is_valid():
		return
	has_started = true
	_resume_tween = create_tween()
	_resume_tween.set_parallel(true)
	var dim := get_node_or_null("DimBackground") as ColorRect
	if dim:
		_resume_tween.tween_property(dim, "modulate:a", 0.0, 0.12)
	for p in [main_panel, settings_panel]:
		if p and p.visible:
			_resume_tween.tween_property(p, "modulate:a", 0.0, 0.12)
	_resume_tween.finished.connect(_finish_resume, CONNECT_ONE_SHOT)

func _finish_resume() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var dim := get_node_or_null("DimBackground") as ColorRect
	if dim:
		dim.modulate.a = 1.0
	if main_panel:
		main_panel.modulate.a = 1.0
	if settings_panel:
		settings_panel.modulate.a = 1.0
	_resume_tween = null

func _on_start_button_pressed() -> void:
	if not has_started:
		var drone := get_node_or_null("../Drone")
		if drone:
			drone.global_position = Vector3(2.2, 0.25, -2.0)
			drone.velocity = Vector3.ZERO
			drone.battery = 100.0
			drone.water = 100.0
			drone.is_controlled = false
			drone.is_landing = false
			drone.controller_player = null
			drone._update_battery_ui()
			drone._update_water_ui()
	_resume_game()

func _on_settings_button_pressed() -> void:
	main_panel.visible = false
	settings_panel.visible = true
	UIAnim.slide_in(settings_panel, 140.0, 0.24)

func _on_back_button_pressed() -> void:
	# Ayarlar paneli sağa kayarak çıkar; ana menü arkadan görünür.
	main_panel.visible = true
	UIAnim.pop_in(main_panel, 0.12, 0.0)
	UIAnim.slide_out_then(settings_panel, func() -> void:
		settings_panel.visible = false
	)

# --- Tuş atama (rebind) ---

func _on_bind_button_pressed(action: String) -> void:
	_rebind_action = action
	var btn: Button = _bind_buttons.get(action)
	if btn:
		btn.text = "…"

func _refresh_bind_labels() -> void:
	for action in _bind_buttons.keys():
		var btn: Button = _bind_buttons[action]
		if btn:
			btn.text = "…" if action == _rebind_action else InputBindings.label_for(action)

func _input(event: InputEvent) -> void:
	# Rebind beklenirken basılan tuşu yakala (GUI'den önce gelir)
	if _rebind_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode != KEY_ESCAPE:
			InputBindings.set_bind(_rebind_action, event.keycode)
		_rebind_action = ""
		_refresh_bind_labels()
		if player and player.has_method("_update_hotbar"):
			player._update_hotbar()
		_save_all()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_rebind_action = ""
		_refresh_bind_labels()
		get_viewport().set_input_as_handled()

func _apply_touch_controls() -> void:
	var tc := get_node_or_null("../TouchControls")
	if tc and tc.has_method("refresh_visibility"):
		tc.refresh_visibility()

func _update_hotbar_labels() -> void:
	if player and player.has_method("_update_hotbar"):
		player._update_hotbar()

func _on_quit_button_pressed() -> void:
	_save_all()
	get_tree().quit()

func _on_reset_game_pressed() -> void:
	if is_instance_valid(_reset_dialog):
		return
	var confirm_dialog := ConfirmationDialog.new()
	# Menü açıkken ağaç duraklatılmış olur; diyalog da her zaman işlesin.
	confirm_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	# ESC ile de kapansın (varsayılan açık, yine de garanti altına alıyoruz).
	confirm_dialog.dialog_close_on_escape = true
	confirm_dialog.title = _tr("menu.reset")
	confirm_dialog.dialog_text = _tr("menu.reset_confirm")
	confirm_dialog.ok_button_text = _tr("ok")
	confirm_dialog.cancel_button_text = _tr("cancel")
	# Not: _reset_dialog bu kare içinde geçerli kalsın; aynı ESC olayının
	# menüye sızıp oyunu devam ettirmesini engeller (queue_free kare sonunda).
	confirm_dialog.confirmed.connect(func() -> void:
		confirm_dialog.queue_free()
		_on_reset_confirmed()
	)
	confirm_dialog.canceled.connect(func() -> void:
		confirm_dialog.queue_free()
		_on_reset_canceled()
	)
	# Pencere X düğmesiyle kapatılırsa da temizle.
	confirm_dialog.close_requested.connect(func() -> void:
		confirm_dialog.queue_free()
	)
	_reset_dialog = confirm_dialog
	get_tree().root.add_child(confirm_dialog)
	confirm_dialog.popup_centered()

func _on_reset_confirmed() -> void:
	# Silme ile sahne yeniden yükleme arasında otomatik kaydın state'i geri
	# yazmasını engelle.
	var autosave := get_node_or_null("AutoSaveTimer") as Timer
	if autosave:
		autosave.stop()
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		cfg.erase_section("state")
		cfg.save(save_path)
	# Checkpoint de silinsin; yoksa "checkpoint'e dön" eski ilerlemeyi geri getirir.
	if FileAccess.file_exists(checkpoint_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint_path))
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_reset_canceled() -> void:
	# User clicked cancel, do nothing
	pass

func _save_all(path: String = "", pos_override = null) -> void:
	if path == "":
		path = save_path
	if settings_only_mode:
		var settings_cfg := ConfigFile.new()
		settings_cfg.load(path)
		settings_cfg.set_value("settings", "save_version", SAVE_VERSION)
		settings_cfg.set_value("settings", "sensitivity", sensitivity_slider.value)
		settings_cfg.set_value("settings", "fullscreen", fullscreen_check.button_pressed)
		settings_cfg.set_value("settings", "lang", LanguageManager.lang)
		if aa_opt: settings_cfg.set_value("settings", "msaa", aa_opt.selected)
		if lang_opt: settings_cfg.set_value("settings", "lang_opt", lang_opt.selected)
		if fog_check: settings_cfg.set_value("settings", "fog", fog_check.button_pressed)
		if shadow_check: settings_cfg.set_value("settings", "shadows", shadow_check.button_pressed)
		if volume_slider: settings_cfg.set_value("settings", "volume", volume_slider.value)
		if music_slider: settings_cfg.set_value("settings", "vol_music", music_slider.value)
		if sfx_slider: settings_cfg.set_value("settings", "vol_sfx", sfx_slider.value)
		if ambient_slider: settings_cfg.set_value("settings", "vol_ambient", ambient_slider.value)
		if theme_opt: settings_cfg.set_value("settings", "ui_theme", theme_opt.selected)
		settings_cfg.set_value("settings", "ai_mode", GameSettings.ai_mode)
		settings_cfg.set_value("settings", "ai_model", GameSettings.ai_model)
		settings_cfg.set_value("settings", "ai_tts_enabled", GameSettings.ai_tts_enabled)
		GameSettings.store_to(settings_cfg)
		settings_cfg.save(path)
		return
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("settings", "save_version", SAVE_VERSION)
	cfg.set_value("settings", "sensitivity", sensitivity_slider.value)
	cfg.set_value("settings", "fullscreen", fullscreen_check.button_pressed)
	cfg.set_value("settings", "lang", LanguageManager.lang)
	if aa_opt:
		cfg.set_value("settings", "msaa", aa_opt.selected)
	if lang_opt:
		cfg.set_value("settings", "lang_opt", lang_opt.selected)
	if fog_check:
		cfg.set_value("settings", "fog", fog_check.button_pressed)
	if shadow_check:
		cfg.set_value("settings", "shadows", shadow_check.button_pressed)
	if volume_slider:
		cfg.set_value("settings", "volume", volume_slider.value)
	if music_slider:
		cfg.set_value("settings", "vol_music", music_slider.value)
	if sfx_slider:
		cfg.set_value("settings", "vol_sfx", sfx_slider.value)
	if ambient_slider:
		cfg.set_value("settings", "vol_ambient", ambient_slider.value)
	if theme_opt:
		cfg.set_value("settings", "ui_theme", theme_opt.selected)
	cfg.set_value("settings", "ai_mode", GameSettings.ai_mode)
	cfg.set_value("settings", "ai_model", GameSettings.ai_model)
	cfg.set_value("settings", "ai_tts_enabled", GameSettings.ai_tts_enabled)
	GameSettings.store_to(cfg)

	if has_started:
		if player:
			cfg.set_value("state", "player_pos", pos_override if pos_override != null else player.global_position)
			cfg.set_value("state", "meat_count", player.meat_count)
			cfg.set_value("state", "wood_count", player.wood_count)
			cfg.set_value("state", "stone_count", player.stone_count)
			cfg.set_value("state", "arrow_count", player.arrow_count)
			cfg.set_value("state", "bolt_count", player.bolt_count)
			cfg.set_value("state", "fruit_count", player.fruit_count)
			cfg.set_value("state", "apple_count", player.apple_count)
			cfg.set_value("state", "cooked_meat_count", player.cooked_meat_count)
			cfg.set_value("state", "dried_meat_count", player.dried_meat_count)
			cfg.set_value("state", "potato_count", player.potato_count)
			cfg.set_value("state", "corn_count", player.corn_count)
			cfg.set_value("state", "milk_count", player.milk_count)
			cfg.set_value("state", "meal_count", player.meal_count)
			cfg.set_value("state", "venom_count", player.venom_count)
			cfg.set_value("state", "tonic_count", player.tonic_count)
			cfg.set_value("state", "spice_count", player.spice_count)
			cfg.set_value("state", "flashlight_count", player.flashlight_count)
			cfg.set_value("state", "mine_end_reward_claimed", player.mine_end_reward_claimed)
			cfg.set_value("state", "stamina", player.stamina)
			cfg.set_value("state", "max_stamina", player.max_stamina)
			cfg.set_value("state", "bag_capacity", player.bag_capacity)
			cfg.set_value("state", "move_speed_mult", player.move_speed_mult)
			cfg.set_value("state", "stone_power_mult", player.stone_power_mult)
			cfg.set_value("state", "hotbar_assign", player.hotbar_assign)
			cfg.set_value("state", "meat_spoil_queue", player.meat_spoil_queue)
			cfg.set_value("state", "hunger", player.hunger)
			cfg.set_value("state", "thirst", player.thirst)
			cfg.set_value("state", "health", player.health)
			cfg.set_value("state", "weapon_mode", player.weapon_mode)
			cfg.set_value("state", "has_crossbow", player.has_crossbow)
			cfg.set_value("state", "has_sword", player.has_sword)
			cfg.set_value("state", "armor_set", player.armor_set)
			cfg.set_value("state", "fire_arrow_count", player.fire_arrow_count)
			cfg.set_value("state", "poison_arrow_count", player.poison_arrow_count)
			cfg.set_value("state", "explosive_arrow_count", player.explosive_arrow_count)
			cfg.set_value("state", "ammo_type", player.ammo_type)
			cfg.set_value("state", "money", player.money)
			cfg.set_value("state", "armor_level", player.armor_level)
			cfg.set_value("state", "armor_durability", player.armor_durability)
			cfg.set_value("state", "weapon_upgrades", player.weapon_upgrades)
			for k in PLAYER_EXTRA_SAVE_KEYS:
				if k in player:
					cfg.set_value("state", k, player.get(k))
		var drone := get_node_or_null("../Drone")
		if drone:
			cfg.set_value("state", "drone_pos", drone.global_position)
			cfg.set_value("state", "drone_battery", drone.battery)
			cfg.set_value("state", "drone_water", drone.water)
			cfg.set_value("state", "drone_visible", drone.visible)
		var world := get_parent()
		if world and "day_count" in world and "time_of_day" in world:
			cfg.set_value("state", "day_count", world.day_count)
			cfg.set_value("state", "time_of_day", world.time_of_day)
			if "score" in world:
				cfg.set_value("state", "score", world.score)
			if "player_level" in world:
				cfg.set_value("state", "player_level", world.player_level)
			if "claimed_level_rewards" in world:
				cfg.set_value("state", "claimed_level_rewards", world.claimed_level_rewards)
			if "current_quest" in world:
				cfg.set_value("state", "current_quest", world.current_quest)
				cfg.set_value("state", "quest_progress", world.quest_progress)
				cfg.set_value("state", "last_quest_idx", world.last_quest_idx)
				cfg.set_value("state", "spider_quest_day", world.spider_quest_day)
			cfg.set_value("state", "spider_kills", world.spider_kills)
			cfg.set_value("state", "spider_quest_given", world.spider_quest_given)
			cfg.set_value("state", "spider_quest_done", world.spider_quest_done)
			cfg.set_value("state", "spider_count", world.spider_count)
			cfg.set_value("state", "rabbit_quest_day", world.rabbit_quest_day)
			cfg.set_value("state", "rabbit_kills", world.rabbit_kills)
			cfg.set_value("state", "rabbit_quest_given", world.rabbit_quest_given)
			cfg.set_value("state", "rabbit_quest_done", world.rabbit_quest_done)
			cfg.set_value("state", "rabbit_count", world.rabbit_count)
			cfg.set_value("state", "boss_unlocked", world.boss_unlocked)
			cfg.set_value("state", "boss_defeated", world.boss_defeated)
			cfg.set_value("state", "gul_quest_given", world.gul_quest_given)
			cfg.set_value("state", "eagle_unlocked", world.eagle_unlocked)
			cfg.set_value("state", "eagle_defeated", world.eagle_defeated)
			cfg.set_value("state", "story_stage", int(world.story_stage))
			cfg.set_value("state", "ending_choice", str(world.ending_choice))
			cfg.set_value("state", "secret_ending_unlocked", bool(world.secret_ending_unlocked))
			if "house_level" in world:
				cfg.set_value("state", "house_level", int(world.house_level))
			if "spider_quest_done_day" in world:
				cfg.set_value("state", "spider_quest_done_day", world.spider_quest_done_day)
			if "rabbit_quest_done_day" in world:
				cfg.set_value("state", "rabbit_quest_done_day", world.rabbit_quest_done_day)
			if "story_intro_done" in world:
				cfg.set_value("state", "story_intro_done", bool(world.story_intro_done))
			if "lore_notes" in world:
				var lore_keys: Array = []
				for k in world.lore_notes.keys():
					lore_keys.append(str(k))
				cfg.set_value("state", "lore_notes", lore_keys)
			if "seren_chain_done" in world:
				cfg.set_value("state", "seren_chain_done", bool(world.seren_chain_done))
			if "_lore_cache_spawned" in world:
				cfg.set_value("state", "lore_cache_spawned", bool(world._lore_cache_spawned))
			if world.girl_npc:
				cfg.set_value("state", "seren_gift_day", world.girl_npc._gift_day)
				cfg.set_value("state", "seren_food_gift_day", world.girl_npc._food_gift_day)
				cfg.set_value("state", "seren_food_gift_count", world.girl_npc._food_gift_count)
				cfg.set_value("state", "seren_pos", world.girl_npc.global_position)
				cfg.set_value("state", "seren_carry_potato", int(world.girl_npc._carry_potato))
				cfg.set_value("state", "seren_carry_corn", int(world.girl_npc._carry_corn))
				cfg.set_value("state", "seren_carry_milk", int(world.girl_npc._carry_milk))
				cfg.set_value("state", "seren_farm_work_active", bool(world.girl_npc._farm_work_active))
				cfg.set_value("state", "seren_farm_work_phase", str(world.girl_npc._farm_work_phase))
			var merchant := world.get_node_or_null("Merchant")
			if merchant:
				cfg.set_value("state", "merchant_hidden", bool(merchant.get("_is_hidden")))
				cfg.set_value("state", "merchant_pos", merchant.global_position)
			if "managed_fires" in world:
				var fire_states: Array = []
				for f in world.managed_fires:
					if is_instance_valid(f):
						fire_states.append({
							"pos": f.position,
							"extinguished": f.is_extinguished,
							"intensity": float(f.intensity),
						})
				cfg.set_value("state", "fire_states", fire_states)
			var door := world.get_node_or_null("Building/DoorPivot/Door")
			var door_pivot := world.get_node_or_null("Building/DoorPivot") as Node3D
			if door and door_pivot:
				cfg.set_value("state", "door_open", bool(door.get("is_open")))
				cfg.set_value("state", "door_pivot_rot_y", door_pivot.rotation.y)
			var room_light := world.get_node_or_null("Building/Lights/RoomLight") as Light3D
			if room_light:
				cfg.set_value("state", "room_light_energy", room_light.light_energy)
			var attic_light := world.get_node_or_null("Building/Lights/AtticLight") as Light3D
			if attic_light:
				cfg.set_value("state", "attic_light_energy", attic_light.light_energy)
			var chest := world.get_node_or_null("Chest")
			if chest:
				cfg.set_value("state", "chest_pos", chest.global_position)
				if "is_open" in chest:
					cfg.set_value("state", "chest_open", bool(chest.get("is_open")))
			var chests_state: Dictionary = {}
			for n in world.get_tree().get_nodes_in_group("storage_chest"):
				if is_instance_valid(n) and "stored" in n:
					var stored_items: Dictionary = n.get("stored")
					chests_state[str(n.name)] = stored_items.duplicate(true)
			cfg.set_value("state", "storage_chests", chests_state)
			# Tarla (patates/mısır) ekim-büyüme-hasat durumları
			var plots_state := {}
			for n in world.get_tree().get_nodes_in_group("farm_plots"):
				if n == null or not is_instance_valid(n):
					continue
				plots_state[str(n.name)] = n.get_save_state() if n.has_method("get_save_state") else {
					"crop_type": str(n.get("crop_type")), "state": str(n.get("_state")), "growth": float(n.get("_growth"))
				}
			cfg.set_value("state", "farm_plots", plots_state)
			# Koyun durumları
			var sheep_state: Array = []
			for n in world.get_tree().get_nodes_in_group("farm_sheep"):
				if n == null or not is_instance_valid(n):
					continue
				sheep_state.append({"name": str(n.name), "pos": n.global_position})
			cfg.set_value("state", "farm_sheep", sheep_state)
			# Kova/görev dolulukları
			var task_state: Dictionary = {}
			for n in world.get_tree().get_nodes_in_group("farm_tasks"):
				if n == null or not is_instance_valid(n):
					continue
				task_state[str(n.name)] = float(n.get("fill_level"))
			cfg.set_value("state", "farm_tasks", task_state)
			# Üs yapıları ve seviyesi
			# BaseBuilding bir Node değil, world_gen içindeki RefCounted yöneticidir.
			var bb = world.get("base_building")
			if bb == null and world.has_meta("BaseBuilding"):
				bb = world.get_meta("BaseBuilding")
			if bb and bb.has_method("get_save_state"):
				cfg.set_value("state", "base_building", bb.get_save_state())
			# NPC durumları: Seren hediye sayaçları + tüm NPC'lerin kalan öfke süreleri
			var girl := world.get_node_or_null("GirlNPC")
			if girl:
				cfg.set_value("state", "girl_gift_day", int(girl.get("_gift_day")))
				cfg.set_value("state", "girl_gift_count", int(girl.get("_gift_count")))
				cfg.set_value("state", "girl_food_gift_day", int(girl.get("_food_gift_day")))
				cfg.set_value("state", "girl_food_gift_count", int(girl.get("_food_gift_count")))
			var npc_alerts := {}
			for npc_name in ["Merchant", "GirlNPC", "CaveNPC", "GulAna"]:
				var npc := world.get_node_or_null(npc_name)
				if npc:
					npc_alerts[npc_name] = float(npc.get("_alert_timer"))
			cfg.set_value("state", "npc_alerts", npc_alerts)
			# NPC bellek durumları
			for npc_name in ["GirlNPC", "Merchant", "CaveNPC", "GulAna"]:
				var npc_m := world.get_node_or_null(npc_name)
				if npc_m and npc_m.has_method("get_memory_state"):
					cfg.set_value("state", "npc_memory:" + npc_name, npc_m.call("get_memory_state"))
			if "_achievements" in world:
				cfg.set_value("state", "achievements", world._achievements.keys())
				cfg.set_value("state", "score_milestone_idx", world._score_milestone_idx)
			for k in WORLD_EXTRA_SAVE_KEYS:
				if k in world:
					cfg.set_value("state", k, world.get(k))
			var exploration = world.get("exploration_manager")
			if exploration and exploration.has_method("get_save_state"):
				cfg.set_value("state", "exploration_state", exploration.get_save_state())
	# Kayıt öncesi mevcut dosyayı .bak olarak yedekle
	if FileAccess.file_exists(path):
		var old := FileAccess.open(path, FileAccess.READ)
		if old:
			var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
			if bak:
				bak.store_buffer(old.get_buffer(old.get_length()))
				bak.close()
			old.close()
	cfg.save(path)
	if path == save_path:
		_backup_save_file()

## Ana kayıt başarıyla yazıldıktan sonra kopyasını yedek dosyaya alır.
func _backup_save_file() -> void:
	var src := FileAccess.open(save_path, FileAccess.READ)
	if src == null:
		return
	var data := src.get_buffer(src.get_length())
	src.close()
	var dst := FileAccess.open(backup_path, FileAccess.WRITE)
	if dst:
		dst.store_buffer(data)
		dst.close()

## Ana kayıt okunamazsa (bozuk/eksik) yedekten yükler. Başarılıysa ana kaydı onarır.
func _load_save_cfg(cfg: ConfigFile) -> int:
	var err := cfg.load(save_path)
	if err == OK:
		return OK
	var bak := ConfigFile.new()
	if bak.load(backup_path) != OK:
		return err
	bak.save(save_path)
	cfg.load(save_path)
	return OK

## Kayıttan okunan değeri hedef özelliğe atar. Hedef tipli bir dizi ise
## (Array[Dictionary], Array[String], ...) düz Array atamak yerine assign() ile
## dönüştürür; aksi halde Godot "Trying to assign an array of type Array..." hatası verir.
func _set_saved_property(obj: Object, key: String, value: Variant) -> void:
	if obj == null or not (key in obj):
		return
	var current: Variant = obj.get(key)
	if current is Array and value is Array:
		(current as Array).assign(value)
		return
	obj.set(key, value)

func _autosave_tick() -> void:
	_save_all()
	if player and player.has_method("_show_save_indicator"):
		player._show_save_indicator()
	# Ana haritadayken ve saglamken checkpoint'i de tazele (boss arenalarinda
	# arena-giris checkpoint'i korunur)
	if player == null or player.health <= 40.0:
		return
	var world := get_parent()
	if world and world.has_method("is_position_in_arena") and world.is_position_in_arena(player.global_position):
		return
	_save_all(checkpoint_path)

func save_checkpoint(pos: Vector3) -> void:
	if has_started:
		_save_all(checkpoint_path, pos)

func checkpoint_exists() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(checkpoint_path) == OK and cfg.has_section("state")

func checkpoint_position() -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(checkpoint_path) != OK or not cfg.has_section("state"):
		return null
	var v: Variant = cfg.get_value("state", "player_pos", null)
	return v if v is Vector3 else null

func load_checkpoint() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(checkpoint_path) != OK:
		return
	cfg.save(save_path)
	get_tree().paused = false
	get_tree().reload_current_scene()

func _load_settings() -> void:
	# Kayıt yuvasını kalıcı ayarlardan yükle (slot 1-3)
	var scfg := ConfigFile.new()
	if scfg.load("user://settings.cfg") == OK:
		save_slot = clampi(int(scfg.get_value("settings", "save_slot", save_slot)), 1, 3)
	_refresh_save_paths()
	var cfg := ConfigFile.new()
	var loaded := _load_save_cfg(cfg) == OK
	if loaded:
		GameSettings.load_from(cfg)
	_loading_settings = true
	# Sürüm kontrolü: eski veya bozuk kayıt varsa sıfırdan başla
	var file_ver := int(cfg.get_value("settings", "save_version", 0))
	if loaded and file_ver > 0 and file_ver != SAVE_VERSION:
		_show_notice(_tr("notice.save_migrated") % [file_ver, SAVE_VERSION])
	elif not loaded or not cfg.has_section("settings"):
		# Bozuk veya yoksa temiz başlat
		_show_notice(_tr("notice.save_corrupt"))
		_loading_settings = false
		_apply_quality(GameSettings.quality)
		return
	sensitivity_slider.value = cfg.get_value("settings", "sensitivity", 0.0025)
	if player:
		player.mouse_sensitivity = sensitivity_slider.value
	var fs: bool = cfg.get_value("settings", "fullscreen", false)
	fullscreen_check.button_pressed = fs
	_on_fullscreen_check_toggled(fs)
	LanguageManager.lang = cfg.get_value("settings", "lang", "tr")
	if aa_opt:
		var idx: int = clampi(int(cfg.get_value("settings", "msaa", 0)), 0, 3)
		aa_opt.selected = idx
		var modes := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
		get_viewport().msaa_3d = modes[idx]
	if lang_opt:
		var lang_idx: int = cfg.get_value("settings", "lang_opt", 0 if LanguageManager.lang == "tr" else 1)
		lang_opt.select(lang_idx)
	if fog_check:
		var fog_on: bool = cfg.get_value("settings", "fog", false)
		fog_check.button_pressed = fog_on
		fog_check.toggled.emit(fog_on)
	if shadow_check:
		var sh_on: bool = cfg.get_value("settings", "shadows", true)
		shadow_check.button_pressed = sh_on
		shadow_check.toggled.emit(sh_on)
	if volume_slider:
		var vol: float = cfg.get_value("settings", "volume", 100.0)
		volume_slider.value = vol
		_apply_volume(vol)
	if theme_opt:
		var ti: int = clampi(int(cfg.get_value("settings", "ui_theme", 0)), 0, UITheme.ACCENT_NAMES.size() - 1)
		theme_opt.select(ti)
		UITheme.set_accent(ti)
	for pair in [[music_slider, "vol_music", SFX.BUS_MUSIC], [sfx_slider, "vol_sfx", SFX.BUS_SFX], [ambient_slider, "vol_ambient", SFX.BUS_AMBIENT]]:
		var sl: HSlider = pair[0]
		if sl:
			var v: float = cfg.get_value("settings", pair[1], 100.0)
			sl.value = v
			SFX.set_bus_volume(pair[2], v)
	GameSettings.load_from(cfg)
	if fov_slider:
		fov_slider.value = GameSettings.fov
		if player:
			player.set_base_fov(GameSettings.fov)
	if scale_slider:
		scale_slider.value = GameSettings.ui_scale
		GameSettings.apply_ui_scale(get_tree())
	if cb_check:
		cb_check.button_pressed = GameSettings.colorblind
	if cb_mode_opt:
		cb_mode_opt.select(clampi(GameSettings.colorblind_mode, 0, 3))
	if player and player.has_method("apply_colorblind_mode"):
		player.apply_colorblind_mode(GameSettings.colorblind_mode)
	elif player and player.has_method("apply_colorblind"):
		player.apply_colorblind(GameSettings.colorblind)
	if shake_check:
		shake_check.button_pressed = GameSettings.camera_shake
	if shake_slider:
		shake_slider.value = GameSettings.shake_intensity
	if mb_slider:
		mb_slider.value = GameSettings.motion_blur
	if subtitle_slider:
		subtitle_slider.value = GameSettings.subtitle_size
	if subtitle_bg_slider:
		subtitle_bg_slider.value = GameSettings.subtitle_bg
	if touch_opt:
		touch_opt.select(clampi(GameSettings.touch_controls, 0, 2))
	if touch_scale_slider:
		touch_scale_slider.value = GameSettings.touch_scale
	if ai_opt:
		ai_opt.select(clampi(GameSettings.ai_mode, 0, 2))
	_select_ai_model_option()
	if ai_tts_check:
		ai_tts_check.button_pressed = GameSettings.ai_tts_enabled
	_apply_touch_controls()
	if tabs_node:
		for i in SETTINGS_TAB_KEYS.size():
			tabs_node.set_tab_title(i, _tr(SETTINGS_TAB_KEYS[i]))
	# Ön ayar seçimi, kaydedilmiş tekil ayarları ezer (elle değiştirildiyse "Özel" korunur).
	_apply_quality(GameSettings.quality)
	_loading_settings = false

func _load_state() -> void:
	var cfg := ConfigFile.new()
	if _load_save_cfg(cfg) != OK:
		return
	if not cfg.has_section("state"):
		return
	has_started = true
	if start_button:
		start_button.text = _tr("menu.resume")
	if player:
		player.global_position = cfg.get_value("state", "player_pos", player.global_position)
		player.meat_count = int(cfg.get_value("state", "meat_count", 0))
		player.wood_count = int(cfg.get_value("state", "wood_count", 0))
		player.stone_count = int(cfg.get_value("state", "stone_count", 0))
		player.arrow_count = int(cfg.get_value("state", "arrow_count", 0))
		player.bolt_count = int(cfg.get_value("state", "bolt_count", 0))
		player.fruit_count = int(cfg.get_value("state", "fruit_count", 0))
		player.apple_count = int(cfg.get_value("state", "apple_count", 0))
		player.cooked_meat_count = int(cfg.get_value("state", "cooked_meat_count", 0))
		player.dried_meat_count = int(cfg.get_value("state", "dried_meat_count", 0))
		player.potato_count = int(cfg.get_value("state", "potato_count", 0))
		player.corn_count = int(cfg.get_value("state", "corn_count", 0))
		player.milk_count = int(cfg.get_value("state", "milk_count", 0))
		player.meal_count = int(cfg.get_value("state", "meal_count", 0))
		player.venom_count = int(cfg.get_value("state", "venom_count", 0))
		player.tonic_count = int(cfg.get_value("state", "tonic_count", 0))
		player.spice_count = int(cfg.get_value("state", "spice_count", 0))
		player.flashlight_count = int(cfg.get_value("state", "flashlight_count", 0))
		player.mine_end_reward_claimed = bool(cfg.get_value("state", "mine_end_reward_claimed", false))
		player.stamina = float(cfg.get_value("state", "stamina", player.stamina))
		player.max_stamina = float(cfg.get_value("state", "max_stamina", player.max_stamina))
		player.bag_capacity = int(cfg.get_value("state", "bag_capacity", player.bag_capacity))
		player.move_speed_mult = float(cfg.get_value("state", "move_speed_mult", player.move_speed_mult))
		player.stone_power_mult = float(cfg.get_value("state", "stone_power_mult", player.stone_power_mult))
		var saved_hotbar: Variant = cfg.get_value("state", "hotbar_assign", null)
		if saved_hotbar is Dictionary:
			player.hotbar_assign = saved_hotbar
		player.health = float(cfg.get_value("state", "health", 80.0))
		player.weapon_mode = int(cfg.get_value("state", "weapon_mode", 1))
		player.has_crossbow = bool(cfg.get_value("state", "has_crossbow", false))
		player.has_sword = bool(cfg.get_value("state", "has_sword", true))
		player.fire_arrow_count = int(cfg.get_value("state", "fire_arrow_count", 0))
		player.poison_arrow_count = int(cfg.get_value("state", "poison_arrow_count", 0))
		player.explosive_arrow_count = int(cfg.get_value("state", "explosive_arrow_count", 0))
		player.ammo_type = clampi(int(cfg.get_value("state", "ammo_type", 0)), 0, 3)
		# Zırh takımı (deri/demir) tür bazlı savunmayı ve ağırlığı belirler.
		player.set_armor_set(int(cfg.get_value("state", "armor_set", 0)), 0)
		player.money = int(cfg.get_value("state", "money", 0))
		var gs := get_node_or_null("/root/GameSession")
		if gs and gs.has_method("consume_death_penalty"):
			player.money = maxi(0, player.money - int(gs.consume_death_penalty()))
		player.armor_level = int(cfg.get_value("state", "armor_level", 0))
		player.armor_durability = float(cfg.get_value("state", "armor_durability", 100.0 if player.armor_level > 0 else 0.0))
		var saved_upgrades: Variant = cfg.get_value("state", "weapon_upgrades", {})
		if saved_upgrades is Dictionary:
			player.weapon_upgrades = saved_upgrades
		var spoil_q: Array = cfg.get_value("state", "meat_spoil_queue", [])
		player.meat_spoil_queue.clear()
		for v in spoil_q:
			player.meat_spoil_queue.append(float(v))
		player.hunger = float(cfg.get_value("state", "hunger", 100.0))
		player.thirst = float(cfg.get_value("state", "thirst", 100.0))
		for k in PLAYER_EXTRA_SAVE_KEYS:
			if k in player and cfg.has_section_key("state", k):
				_set_saved_property(player, k, cfg.get_value("state", k, player.get(k)))
		if player.weapon_mode == 3 and not player.has_crossbow:
			player.weapon_mode = 2
		if player.weapon_mode == 4 and not player.has_sword:
			player.weapon_mode = 1
		if player.has_method("_update_armor_ui"):
			player._update_armor_ui()
		if player.has_method("_sync_weapon_view"):
			player._sync_weapon_view()
		if player.has_method("refresh_hud"):
			player.refresh_hud()
		else:
			player.collect_meat(0)
	var drone := get_node_or_null("../Drone")
	if drone:
		drone.global_position = cfg.get_value("state", "drone_pos", drone.global_position)
		drone.battery = float(cfg.get_value("state", "drone_battery", 100.0))
		drone.water = float(cfg.get_value("state", "drone_water", 100.0))
		if cfg.has_section_key("state", "drone_visible"):
			drone.visible = bool(cfg.get_value("state", "drone_visible", drone.visible))
		if drone.has_method("_update_battery_ui"):
			drone._update_battery_ui()
		if drone.has_method("_update_water_ui"):
			drone._update_water_ui()
	var world := get_parent()
	if world and not settings_only_mode and "day_count" in world and "time_of_day" in world:
		var saved_quest: Variant = cfg.get_value("state", "current_quest", null)
		if saved_quest is Dictionary and "current_quest" in world:
			world.current_quest = saved_quest
			world.quest_progress = int(cfg.get_value("state", "quest_progress", 0))
			world.last_quest_idx = int(cfg.get_value("state", "last_quest_idx", -1))
			world.spider_quest_day = int(cfg.get_value("state", "spider_quest_day", -1))
			if world.has_method("_update_quest_label"):
				world._update_quest_label()
		if "day_count" in world:
			world.day_count = int(cfg.get_value("state", "day_count", 1))
		if "time_of_day" in world:
			world.time_of_day = float(cfg.get_value("state", "time_of_day", 0.3))
		if "claimed_level_rewards" in world:
			var saved_rewards: Variant = cfg.get_value("state", "claimed_level_rewards", [])
			world.claimed_level_rewards = saved_rewards if saved_rewards is Array else []
		if "player_level" in world:
			world.player_level = int(cfg.get_value("state", "player_level", 1))
		if "score" in world:
			world.score = int(cfg.get_value("state", "score", 0))
			var smi := int(cfg.get_value("state", "score_milestone_idx", -1))
			world._score_milestone_idx = smi if smi >= 0 else world._score_milestone_index_for(world.score)
			if world.has_method("_apply_level_from_score"):
				world._apply_level_from_score(false)
			if world.has_method("_update_score_label"):
				world._update_score_label()
		world.spider_kills = int(cfg.get_value("state", "spider_kills", 0))
		world.spider_quest_given = bool(cfg.get_value("state", "spider_quest_given", false))
		world.spider_quest_done = bool(cfg.get_value("state", "spider_quest_done", false))
		world.spider_count = int(cfg.get_value("state", "spider_count", 0))
		world.rabbit_quest_day = int(cfg.get_value("state", "rabbit_quest_day", -1))
		world.rabbit_kills = int(cfg.get_value("state", "rabbit_kills", 0))
		world.rabbit_quest_given = bool(cfg.get_value("state", "rabbit_quest_given", false))
		world.rabbit_quest_done = bool(cfg.get_value("state", "rabbit_quest_done", false))
		world.rabbit_count = int(cfg.get_value("state", "rabbit_count", 0))
		world.boss_unlocked = bool(cfg.get_value("state", "boss_unlocked", false))
		world.boss_defeated = bool(cfg.get_value("state", "boss_defeated", false))
		if world.boss_unlocked and world.cave_gate_light:
			world.cave_gate_light.light_energy = 1.6
		if world.boss_defeated and is_instance_valid(world.boss_bear):
			world.boss_bear._die(true)
			world._build_return_portal()
		world.gul_quest_given = bool(cfg.get_value("state", "gul_quest_given", false))
		world.eagle_unlocked = bool(cfg.get_value("state", "eagle_unlocked", false))
		world.eagle_defeated = bool(cfg.get_value("state", "eagle_defeated", false))
		if "house_level" in world:
			world.house_level = int(cfg.get_value("state", "house_level", 0))
			if world.has_method("_apply_house_level"):
				world._apply_house_level()
		if world.eagle_unlocked and world.gul_gate_light:
			world.gul_gate_light.light_energy = 1.6
		if world.has_method("_refresh_gul_portal"):
			world._refresh_gul_portal()
		if world.eagle_defeated and is_instance_valid(world.eagle_boss):
			world.eagle_boss._die(true)
			world._build_eagle_return_portal()
		if "story_stage" in world:
			world.story_stage = int(cfg.get_value("state", "story_stage", 0))
		if "ending_choice" in world:
			world.ending_choice = str(cfg.get_value("state", "ending_choice", ""))
		if "secret_ending_unlocked" in world:
			world.secret_ending_unlocked = bool(cfg.get_value("state", "secret_ending_unlocked", false))
		# Eski kayıtlarda final alanları yoktu; boss durumlarından türet.
		if world.boss_defeated and world.eagle_defeated:
			world.secret_ending_unlocked = true
		var derived_stage := 0
		if world.boss_defeated:
			derived_stage = 1
		if world.eagle_defeated:
			derived_stage = 2
		if world.ending_choice != "":
			derived_stage = 3
		world.story_stage = maxi(int(world.story_stage), derived_stage)
		# Final seçimi kaydedilmeden çıkıldıysa tekrar göster.
		if world.secret_ending_unlocked and world.ending_choice == "":
			world.call_deferred("show_ending_choices")
		# Eski kayıtlarda final alanları düzeltildiyse save dosyasını güncelle.
		if world.boss_defeated and world.eagle_defeated:
			cfg.set_value("state", "secret_ending_unlocked", true)
			cfg.set_value("state", "story_stage", int(world.story_stage))
			if world.ending_choice != "":
				cfg.set_value("state", "ending_choice", str(world.ending_choice))
			cfg.save(save_path)
		if "spider_quest_done_day" in world:
			world.spider_quest_done_day = int(cfg.get_value("state", "spider_quest_done_day", -1))
		if "rabbit_quest_done_day" in world:
			world.rabbit_quest_done_day = int(cfg.get_value("state", "rabbit_quest_done_day", -1))
		if "story_intro_done" in world:
			world.story_intro_done = bool(cfg.get_value("state", "story_intro_done", false))
		if "lore_notes" in world:
			world.lore_notes.clear()
			for k in cfg.get_value("state", "lore_notes", []):
				world.lore_notes[str(k)] = true
		if "seren_chain_done" in world:
			world.seren_chain_done = bool(cfg.get_value("state", "seren_chain_done", false))
		if "_lore_cache_spawned" in world:
			world._lore_cache_spawned = bool(cfg.get_value("state", "lore_cache_spawned", false))
		if world.girl_npc:
			world.girl_npc._gift_day = int(cfg.get_value("state", "seren_gift_day", -1))
			world.girl_npc._food_gift_day = int(cfg.get_value("state", "seren_food_gift_day", -1))
			world.girl_npc._food_gift_count = int(cfg.get_value("state", "seren_food_gift_count", 0))
			if cfg.has_section_key("state", "seren_pos"):
				world.girl_npc.global_position = cfg.get_value("state", "seren_pos", world.girl_npc.global_position)
			if cfg.has_section_key("state", "seren_carry_potato"):
				world.girl_npc._carry_potato = int(cfg.get_value("state", "seren_carry_potato", 0))
			if cfg.has_section_key("state", "seren_carry_corn"):
				world.girl_npc._carry_corn = int(cfg.get_value("state", "seren_carry_corn", 0))
			if cfg.has_section_key("state", "seren_carry_milk"):
				world.girl_npc._carry_milk = int(cfg.get_value("state", "seren_carry_milk", 0))
			if cfg.has_section_key("state", "seren_farm_work_active"):
				world.girl_npc._farm_work_active = bool(cfg.get_value("state", "seren_farm_work_active", false))
			if cfg.has_section_key("state", "seren_farm_work_phase"):
				world.girl_npc._farm_work_phase = str(cfg.get_value("state", "seren_farm_work_phase", "idle"))
		if world.day_label:
			UIIcons.set_rich_text(world.day_label, _tr("hud.day") % world.day_count, 13)
		var fire_states: Array = cfg.get_value("state", "fire_states", [])
		if fire_states.size() > 0 and "managed_fires" in world:
			for i in mini(fire_states.size(), world.managed_fires.size()):
				var f = world.managed_fires[i]
				var s = fire_states[i]
				if not is_instance_valid(f) or not (s is Dictionary):
					continue
				var pos: Vector3 = s.get("pos", f.position)
				var extinguished: bool = s.get("extinguished", false) == true
				var intensity: float = float(s.get("intensity", 1.0))
				f.position = pos
				if extinguished:
					f.is_extinguished = true
					f.intensity = 0.0
					if f.flame_mesh:
						f.flame_mesh.visible = false
					if f.fire_light:
						f.fire_light.visible = false
					f.collision_layer = 0
				else:
					f.is_extinguished = false
					f.intensity = clampf(intensity, 0.0, 1.0)
					if f.flame_mesh:
						f.flame_mesh.visible = true
					if f.fire_light:
						f.fire_light.visible = true
					f.collision_layer = 1
			var remaining := 0
			for f in world.managed_fires:
				if is_instance_valid(f) and not f.is_extinguished:
					remaining += 1
			world.remaining_fires = remaining
			if world.has_method("_update_fire_label"):
				world._update_fire_label()
		var door := world.get_node_or_null("Building/DoorPivot/Door")
		var door_pivot := world.get_node_or_null("Building/DoorPivot") as Node3D
		if door and door_pivot:
			var door_open := bool(cfg.get_value("state", "door_open", false))
			door.set("is_open", door_open)
			var rot_y := float(cfg.get_value("state", "door_pivot_rot_y", 0.0))
			door_pivot.rotation.y = rot_y
			if door.has_method("set"):
				door.set("target_y", rot_y)
		var room_light := world.get_node_or_null("Building/Lights/RoomLight") as Light3D
		if room_light and cfg.has_section_key("state", "room_light_energy"):
			room_light.light_energy = float(cfg.get_value("state", "room_light_energy", room_light.light_energy))
		var attic_light := world.get_node_or_null("Building/Lights/AtticLight") as Light3D
		if attic_light and cfg.has_section_key("state", "attic_light_energy"):
			attic_light.light_energy = float(cfg.get_value("state", "attic_light_energy", attic_light.light_energy))
		var chest := world.get_node_or_null("Chest")
		if chest:
			if cfg.has_section_key("state", "chest_pos"):
				chest.global_position = cfg.get_value("state", "chest_pos", chest.global_position)
			if "is_open" in chest and cfg.has_section_key("state", "chest_open"):
				chest.set("is_open", bool(cfg.get_value("state", "chest_open", false)))
				var lid: Node3D = chest.get("lid_pivot") as Node3D
				if lid:
					var open_val := bool(chest.get("is_open"))
					lid.rotation.x = deg_to_rad(-105.0 if open_val else 0.0)
		var chests_saved: Dictionary = cfg.get_value("state", "storage_chests", {})
		if chests_saved.is_empty() and cfg.has_section_key("state", "chest_items"):
			chests_saved = {"Chest": cfg.get_value("state", "chest_items", {})}
		_apply_farm_plot_state(cfg.get_value("state", "farm_plots", {}))
		# Üs yapılarını önce yeniden inşa et (apply_save_state sandıkları yeniden oluşturur)
		var bb = world.get("base_building") if world else null
		if bb == null and world and world.has_meta("BaseBuilding"):
			bb = world.get_meta("BaseBuilding")
		if bb and bb.has_method("apply_save_state"):
			var bb_state: Variant = cfg.get_value("state", "base_building", {})
			if bb_state is Dictionary and not bb_state.is_empty():
				bb.apply_save_state(bb_state)
		# Sandık içeriklerini yeniden inşadan sonra geri yükle
		for n in world.get_tree().get_nodes_in_group("storage_chest"):
			if "stored" in n and chests_saved.has(str(n.name)):
				n.set("stored", chests_saved[str(n.name)])
		# Koyun konumlarını geri yükle
		var sheep_saved: Array = cfg.get_value("state", "farm_sheep", [])
		if not sheep_saved.is_empty():
			var sheep_nodes := world.get_tree().get_nodes_in_group("farm_sheep")
			for item in sheep_saved:
				if not (item is Dictionary):
					continue
				var sname := str(item.get("name", ""))
				for n in sheep_nodes:
					if n != null and is_instance_valid(n) and str(n.name) == sname:
						if item.has("pos"):
							n.global_position = item["pos"]
						break
		# Kova/görev doluluklarını geri yükle
		var task_saved: Dictionary = cfg.get_value("state", "farm_tasks", {})
		if not task_saved.is_empty():
			for n in world.get_tree().get_nodes_in_group("farm_tasks"):
				if n == null or not is_instance_valid(n):
					continue
				var key := str(n.name)
				if task_saved.has(key):
					n.set("fill_level", float(task_saved[key]))
					if n.has_method("_apply_fill_visual"):
						n._apply_fill_visual()
		var girl := world.get_node_or_null("GirlNPC")
		if girl:
			girl.set("_gift_day", int(cfg.get_value("state", "girl_gift_day", -1)))
			girl.set("_gift_count", int(cfg.get_value("state", "girl_gift_count", 0)))
			girl.set("_food_gift_day", int(cfg.get_value("state", "girl_food_gift_day", -1)))
			girl.set("_food_gift_count", int(cfg.get_value("state", "girl_food_gift_count", 0)))
		var npc_alerts: Dictionary = cfg.get_value("state", "npc_alerts", {})
		for npc_name in npc_alerts.keys():
			var npc := world.get_node_or_null(str(npc_name))
			if npc:
				npc.set("_alert_timer", float(npc_alerts[npc_name]))
		# NPC bellek durumlarını geri yükle
		for npc_name in ["GirlNPC", "Merchant", "CaveNPC", "GulAna"]:
			var mem_key: String = "npc_memory:" + npc_name
			if cfg.has_section_key("state", mem_key):
				var npc_m := world.get_node_or_null(npc_name)
				if npc_m and npc_m.has_method("load_memory_state"):
					npc_m.call("load_memory_state", cfg.get_value("state", mem_key, {}))
		var ach: Array = cfg.get_value("state", "achievements", [])
		if "_achievements" in world:
			world._achievements.clear()
			for k in ach:
				world._achievements[str(k)] = true
		for k in WORLD_EXTRA_SAVE_KEYS:
			if k in world and cfg.has_section_key("state", k):
				_set_saved_property(world, k, cfg.get_value("state", k, world.get(k)))
		var exploration = world.get("exploration_manager")
		if exploration and exploration.has_method("set_save_state") and cfg.has_section_key("state", "exploration_state"):
			exploration.set_save_state(cfg.get_value("state", "exploration_state", {}))
		var merchant := world.get_node_or_null("Merchant")
		if merchant and cfg.has_section_key("state", "merchant_pos"):
			merchant.global_position = cfg.get_value("state", "merchant_pos", merchant.global_position)
		if merchant and cfg.has_section_key("state", "merchant_hidden"):
			var mhidden := bool(cfg.get_value("state", "merchant_hidden", false))
			if merchant.has_method("_set_hidden"):
				merchant._set_hidden(mhidden)
			else:
				merchant.set("_is_hidden", mhidden)
				merchant.visible = not mhidden

func _load_all() -> void:
	_load_settings()
	_load_state()

## Kayıtlı tarla durumlarını mevcut tarla düğümlerine uygular.
func _apply_farm_plot_state(plots_state: Dictionary) -> void:
	if plots_state.is_empty() or not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("farm_plots"):
		if n == null or not is_instance_valid(n):
			continue
		var s: Dictionary = plots_state.get(str(n.name), {})
		if s.is_empty():
			continue
		if n.has_method("apply_save_state"):
			n.apply_save_state(s)

## Dünya kurulumu tarlaları birkaç kare sonra oluşturduğu için kayıt
## yüklemesi sırasında henüz düğüm yoktur; sahne kurulduktan sonra
## tarla durumlarını burada tekrar uygularız.
func apply_saved_farm_plots() -> void:
	var cfg := ConfigFile.new()
	if _load_save_cfg(cfg) != OK or not cfg.has_section("state"):
		return
	_apply_farm_plot_state(cfg.get_value("state", "farm_plots", {}))

## Dünya kurulumu bittikten sonra (ilk açılış/disk yükleme) düğüm bağımlı
## kayıtlı durumu yeniden uygular. Harita değişimi dönüşünde session restore
## zaten çalışır; bu çağrı sadece eksik kalan düğümleri güvenceye alır.
func apply_saved_world_state() -> void:
	if settings_only_mode or not is_inside_tree():
		return
	var cfg := ConfigFile.new()
	if _load_save_cfg(cfg) != OK or not cfg.has_section("state"):
		return
	var world := get_parent()
	if world == null:
		return

	var drone := world.get_node_or_null("Drone")
	if drone:
		if cfg.has_section_key("state", "drone_pos"):
			drone.global_position = cfg.get_value("state", "drone_pos", drone.global_position)
		if cfg.has_section_key("state", "drone_battery"):
			drone.battery = float(cfg.get_value("state", "drone_battery", drone.battery))
		if cfg.has_section_key("state", "drone_water"):
			drone.water = float(cfg.get_value("state", "drone_water", drone.water))
		if cfg.has_section_key("state", "drone_visible"):
			drone.visible = bool(cfg.get_value("state", "drone_visible", drone.visible))
		if drone.has_method("_update_battery_ui"):
			drone._update_battery_ui()
		if drone.has_method("_update_water_ui"):
			drone._update_water_ui()

	# Kapı / ışıklar / ateşler
	var door := world.get_node_or_null("Building/DoorPivot/Door")
	var door_pivot := world.get_node_or_null("Building/DoorPivot") as Node3D
	if door and door_pivot and cfg.has_section_key("state", "door_open"):
		var door_open := bool(cfg.get_value("state", "door_open", false))
		door.set("is_open", door_open)
		var rot_y := float(cfg.get_value("state", "door_pivot_rot_y", door_pivot.rotation.y))
		door_pivot.rotation.y = rot_y
		door.set("target_y", rot_y)
	var room_light := world.get_node_or_null("Building/Lights/RoomLight") as Light3D
	if room_light and cfg.has_section_key("state", "room_light_energy"):
		room_light.light_energy = float(cfg.get_value("state", "room_light_energy", room_light.light_energy))
	var attic_light := world.get_node_or_null("Building/Lights/AtticLight") as Light3D
	if attic_light and cfg.has_section_key("state", "attic_light_energy"):
		attic_light.light_energy = float(cfg.get_value("state", "attic_light_energy", attic_light.light_energy))

	var fire_states: Array = cfg.get_value("state", "fire_states", [])
	if fire_states.size() > 0 and "managed_fires" in world:
		for i in mini(fire_states.size(), world.managed_fires.size()):
			var f = world.managed_fires[i]
			var s = fire_states[i]
			if not is_instance_valid(f) or not (s is Dictionary):
				continue
			f.position = s.get("pos", f.position)
			var extinguished: bool = s.get("extinguished", false) == true
			var intensity: float = float(s.get("intensity", 1.0))
			f.is_extinguished = extinguished
			f.intensity = 0.0 if extinguished else clampf(intensity, 0.0, 1.0)
			if f.flame_mesh:
				f.flame_mesh.visible = not extinguished
			if f.fire_light:
				f.fire_light.visible = not extinguished
			f.collision_layer = 0 if extinguished else 1
		var remaining := 0
		for f in world.managed_fires:
			if is_instance_valid(f) and not f.is_extinguished:
				remaining += 1
		world.remaining_fires = remaining
		if world.has_method("_update_fire_label"):
			world._update_fire_label()

	# Sandık (ana sahne)
	var chest := world.get_node_or_null("Chest")
	if chest:
		if cfg.has_section_key("state", "chest_pos"):
			chest.global_position = cfg.get_value("state", "chest_pos", chest.global_position)
		if "is_open" in chest and cfg.has_section_key("state", "chest_open"):
			chest.set("is_open", bool(cfg.get_value("state", "chest_open", false)))
			var lid: Node3D = chest.get("lid_pivot") as Node3D
			if lid:
				var open_val := bool(chest.get("is_open"))
				lid.rotation.x = deg_to_rad(-105.0 if open_val else 0.0)

	# Üs yapıları (yerleştirilen sandık/kapı/lamba vb.)
	var bb = world.get("base_building") if world else null
	if bb == null and world and world.has_meta("BaseBuilding"):
		bb = world.get_meta("BaseBuilding")
	if bb and bb.has_method("apply_save_state"):
		var bb_state: Variant = cfg.get_value("state", "base_building", {})
		if bb_state is Dictionary and not bb_state.is_empty():
			bb.apply_save_state(bb_state)

	# Sandık içerikleri (üs yeniden inşasından sonra)
	var chests_saved: Dictionary = cfg.get_value("state", "storage_chests", {})
	if chests_saved.is_empty() and cfg.has_section_key("state", "chest_items"):
		chests_saved = {"Chest": cfg.get_value("state", "chest_items", {})}
	for n in world.get_tree().get_nodes_in_group("storage_chest"):
		if "stored" in n and chests_saved.has(str(n.name)):
			n.set("stored", chests_saved[str(n.name)])

	# Tarlalar
	_apply_farm_plot_state(cfg.get_value("state", "farm_plots", {}))

	# Koyunlar
	var sheep_saved: Array = cfg.get_value("state", "farm_sheep", [])
	if not sheep_saved.is_empty():
		var sheep_nodes := world.get_tree().get_nodes_in_group("farm_sheep")
		for item in sheep_saved:
			if not (item is Dictionary):
				continue
			var sname := str(item.get("name", ""))
			for n in sheep_nodes:
				if n != null and is_instance_valid(n) and str(n.name) == sname:
					if item.has("pos"):
						n.global_position = item["pos"]
					break

	# Kova/görev dolulukları
	var task_saved: Dictionary = cfg.get_value("state", "farm_tasks", {})
	if not task_saved.is_empty():
		for n in world.get_tree().get_nodes_in_group("farm_tasks"):
			if n == null or not is_instance_valid(n):
				continue
			var key := str(n.name)
			if task_saved.has(key):
				n.set("fill_level", float(task_saved[key]))
				if n.has_method("_apply_fill_visual"):
					n._apply_fill_visual()

	# NPC durumları
	var girl := world.get_node_or_null("GirlNPC")
	if girl:
		girl.set("_gift_day", int(cfg.get_value("state", "girl_gift_day", girl.get("_gift_day"))))
		girl.set("_gift_count", int(cfg.get_value("state", "girl_gift_count", girl.get("_gift_count"))))
		if cfg.has_section_key("state", "girl_food_gift_day"):
			girl.set("_food_gift_day", int(cfg.get_value("state", "girl_food_gift_day", girl.get("_food_gift_day"))))
		if cfg.has_section_key("state", "girl_food_gift_count"):
			girl.set("_food_gift_count", int(cfg.get_value("state", "girl_food_gift_count", girl.get("_food_gift_count"))))
		if cfg.has_section_key("state", "seren_pos"):
			girl.global_position = cfg.get_value("state", "seren_pos", girl.global_position)
		if cfg.has_section_key("state", "seren_carry_potato"):
			girl._carry_potato = int(cfg.get_value("state", "seren_carry_potato", 0))
		if cfg.has_section_key("state", "seren_carry_corn"):
			girl._carry_corn = int(cfg.get_value("state", "seren_carry_corn", 0))
		if cfg.has_section_key("state", "seren_carry_milk"):
			girl._carry_milk = int(cfg.get_value("state", "seren_carry_milk", 0))
		if cfg.has_section_key("state", "seren_farm_work_active"):
			girl._farm_work_active = bool(cfg.get_value("state", "seren_farm_work_active", false))
		if cfg.has_section_key("state", "seren_farm_work_phase"):
			girl._farm_work_phase = str(cfg.get_value("state", "seren_farm_work_phase", "idle"))
	var npc_alerts: Dictionary = cfg.get_value("state", "npc_alerts", {})
	for npc_name in npc_alerts.keys():
		var npc := world.get_node_or_null(str(npc_name))
		if npc:
			npc.set("_alert_timer", float(npc_alerts[npc_name]))
	for npc_name in ["GirlNPC", "Merchant", "CaveNPC", "GulAna"]:
		var mem_key: String = "npc_memory:" + npc_name
		if cfg.has_section_key("state", mem_key):
			var npc_m := world.get_node_or_null(npc_name)
			if npc_m and npc_m.has_method("load_memory_state"):
				npc_m.call("load_memory_state", cfg.get_value("state", mem_key, {}))
	var merchant := world.get_node_or_null("Merchant")
	if merchant and cfg.has_section_key("state", "merchant_pos"):
		merchant.global_position = cfg.get_value("state", "merchant_pos", merchant.global_position)
	if merchant and cfg.has_section_key("state", "merchant_hidden"):
		var mhidden := bool(cfg.get_value("state", "merchant_hidden", false))
		if merchant.has_method("_set_hidden"):
			merchant._set_hidden(mhidden)
		else:
			merchant.set("_is_hidden", mhidden)
			merchant.visible = not mhidden

func _save_settings_only() -> void:
	if _loading_settings:
		return
	var prev := settings_only_mode
	settings_only_mode = true
	_save_all()
	settings_only_mode = prev

func _on_sensitivity_slider_value_changed(value: float) -> void:
	if _loading_settings:
		return
	if player:
		player.mouse_sensitivity = value
	_save_settings_only()

func _on_fullscreen_check_toggled(toggled_on: bool) -> void:
	if _loading_settings:
		return
	if toggled_on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_save_settings_only()


func _update_slot_button_text() -> void:
	if _slot_button == null or not is_instance_valid(_slot_button):
		return
	var label := ("Kayıt Yuvası: %d / 3" % save_slot) if LanguageManager.lang == "tr" else ("Save Slot: %d / 3" % save_slot)
	UIIcons.set_button_text(_slot_button, label)
