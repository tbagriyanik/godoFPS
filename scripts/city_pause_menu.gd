extends CanvasLayer

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var _resume_button: Button
var _dim: ColorRect = null
var _center: CenterContainer = null
var _panel: PanelContainer = null
var _resume_tween: Tween = null
var _fps_label: Label = null
const ICONS := {
	"play": "res://assets/ui_icons/play.svg",
	"home": "res://assets/ui_icons/doorway_exit.svg",
	"quit": "res://assets/ui_icons/door.svg",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_ui()
	_ensure_fps_label()
	visible = false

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

func _process(_delta: float) -> void:
	if _fps_label == null or not is_instance_valid(_fps_label):
		_ensure_fps_label()
	if _fps_label:
		var fps := Engine.get_frames_per_second()
		var ms := 1000.0 / maxf(float(fps), 1.0)
		_fps_label.text = "FPS: %d (%.1f ms)" % [fps, ms]

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_dim = dim

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_center = center

	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(420.0, 0.0)
	center.add_child(panel)
	_panel = panel

	var options := UITheme.vbox()
	panel.add_child(options)

	var title := Label.new()
	title.text = _tr("menu.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	options.add_child(title)

	_resume_button = _add_button(options, _tr("menu.resume"), _resume)
	_add_button(options, _tr("menu.settings"), _open_settings)
	_add_button(options, _tr("npc.return_home"), _return_home)
	_add_button(options, _tr("menu.quit"), get_tree().quit)

func _add_button(parent: VBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	UIIcons.set_button_text(button, text)
	button.custom_minimum_size = Vector2(0.0, 42.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon_path := ""
	if text == _tr("menu.resume"):
		icon_path = ICONS["play"]
	elif text == _tr("npc.return_home"):
		icon_path = ICONS["home"]
	else:
		icon_path = ICONS["quit"]
	if ResourceLoader.exists(icon_path):
		button.icon = load(icon_path)
		button.expand_icon = true
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.echo):
		return
	var menu := get_parent().get_node_or_null("Menu")
	if menu and menu.visible and menu.settings_panel.visible:
		menu.visible = false
		menu.settings_panel.visible = false
		visible = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_resume_button.grab_focus()
		_play_in()
		get_viewport().set_input_as_handled()
		return
	# Sohbet/diyalog açıkken ESC pause menüsünü açmaz, sohbeti kapatır
	if DialogueFlow.is_active():
		return
	# Açık başka bir arayüz varsa ESC'yi ona bırak; kendi kapanışını yapsın.
	for ui_name in ["NpcDialog", "TradeUI", "GirlUI", "InventoryUI", "StorageUI"]:
		var ui := get_parent().get_node_or_null(ui_name)
		if ui and ui.has_method("is_open") and ui.is_open():
			return
	if visible:
		_resume()
	else:
		_open_menu()
	get_viewport().set_input_as_handled()

func _open_menu() -> void:
	# Aktif diyalogu sonlandır (menü açıldığında diyalog devam etmemeli)
	if DialogueFlow.is_active():
		DialogueFlow.end_dialogue()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()
	_play_in()

## Menü açılış mikro animasyonu: karartma fade + panel fade, konteyner
## üzerinde sarsıntı (panel container-managed olduğu için sarsıntı
## CenterContainer'a uygulanır).
func _play_in() -> void:
	if _dim:
		UIAnim.pop_in(_dim, 0.2, 0.0)
	if _panel:
		UIAnim.pop_in(_panel, 0.16, 0.0)
	if _center:
		UIAnim.shake(_center, 5.0, 0.26)

func _resume() -> void:
	if _resume_tween != null and _resume_tween.is_valid():
		return
	_resume_tween = create_tween()
	_resume_tween.set_parallel(true)
	if _dim:
		_resume_tween.tween_property(_dim, "modulate:a", 0.0, 0.12)
	if _panel:
		_resume_tween.tween_property(_panel, "modulate:a", 0.0, 0.12)
	_resume_tween.finished.connect(_finish_resume, CONNECT_ONE_SHOT)

func _finish_resume() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _dim:
		_dim.modulate.a = 1.0
	if _panel:
		_panel.modulate.a = 1.0
	_resume_tween = null

func _open_settings() -> void:
	var menu := get_parent().get_node_or_null("Menu")
	if menu == null:
		# The city scene does not contain the main menu CanvasLayer. Add its
		# settings UI on demand; it will be freed with the city scene.
		var menu_scene := load("res://main.tscn") as PackedScene
		if menu_scene == null:
			push_error("CityPauseMenu: failed to load the settings menu scene.")
			return
		var main_scene := menu_scene.instantiate()
		menu = main_scene.get_node_or_null("Menu")
		if menu == null:
			main_scene.queue_free()
			push_error("CityPauseMenu: settings menu node is missing.")
			return
		# Keep only the Menu CanvasLayer; the instantiated world and player are
		# not part of the city settings overlay.
		# Its normal startup opens the title screen and loads the main world save.
		# In the city, initialize only the settings widgets so main-world state
		# cannot be applied to CityWorld.
		menu.settings_only_mode = true
		menu.has_started = true
		menu.name = "Menu"
		menu.process_mode = Node.PROCESS_MODE_ALWAYS
		menu.visible = false
		menu.player = get_parent().get_node_or_null("Player")
		# Set the mode before entering the tree: Menu._ready() runs on reparent.
		menu.reparent(get_parent())
		main_scene.queue_free()
		menu._refresh_ui_texts()
		menu._apply_menu_icons()
		menu._apply_quality(GameSettings.quality)
	visible = false
	get_tree().paused = false
	menu.call("_open_menu")
	menu.call("_on_settings_button_pressed")

func _return_home() -> void:
	_resume()
	var world := get_parent()
	if world.has_method("_return_home_from_city"):
		world._return_home_from_city()
