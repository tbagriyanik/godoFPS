extends CanvasLayer

const UIIcons := preload("res://scripts/ui_icons.gd")

var _resume_button: Button
const ICONS := {
	"play": "res://assets/ui_icons/play.svg",
	"home": "res://assets/ui_icons/doorway_exit.svg",
	"quit": "res://assets/ui_icons/door.svg",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_ui()
	visible = false

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(420.0, 0.0)
	center.add_child(panel)

	var options := UITheme.vbox()
	panel.add_child(options)

	var title := Label.new()
	title.text = _tr("menu.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	options.add_child(title)

	_resume_button = _add_button(options, _tr("menu.resume"), _resume)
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

func _resume() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _return_home() -> void:
	_resume()
	var world := get_parent()
	if world.has_method("_return_home_from_city"):
		world._return_home_from_city()
