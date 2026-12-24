extends CanvasLayer
## İnşaat modu arayüzü: seçilen yapıyı ve maliyetini gösterir.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UITheme := preload("res://scripts/ui_theme.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var base_building: Node = null
var _label: Label = null
var _cost_label: Label = null
var _hint_label: Label = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 4
	visible = false
	_build_ui()

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(340, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := UITheme.vbox()
	panel.add_child(vbox)

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, _tr("build.panel_title"), 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_label = Label.new()
	_label.text = ""
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_label)

	_cost_label = Label.new()
	_cost_label.text = ""
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.add_theme_font_size_override("font_size", 14)
	_cost_label.modulate = Color(1.0, 1.0, 1.0, 0.7)
	vbox.add_child(_cost_label)

	vbox.add_child(HSeparator.new())

	_hint_label = Label.new()
	_hint_label.text = _tr("build.place_hint")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.modulate = Color(1.0, 1.0, 1.0, 0.5)
	vbox.add_child(_hint_label)

	var close_btn := Button.new()
	UIIcons.set_button_text(close_btn, "İptal")
	close_btn.custom_minimum_size = Vector2(0, 34)
	close_btn.pressed.connect(func() -> void:
		if base_building and base_building.has_method("exit_build_mode"):
			base_building.exit_build_mode()
	)
	vbox.add_child(close_btn)
	UIAnim.decorate_buttons(self)

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func set_building(bb: Node) -> void:
	base_building = bb

func set_type(type_name: String) -> void:
	if not visible:
		UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)
	visible = true
	if _label:
		var name_key = "build.name." + type_name
		_label.text = _tr(name_key)
	if _cost_label and base_building and base_building.has_method("get_structure_cost"):
		var cost := base_building.get_structure_cost(type_name)
		var parts: Array = []
		for key in cost.keys():
			parts.append(_tr("res." + key) + " " + str(cost[key]))
		_cost_label.text = "Maliyet: " + ", ".join(parts)
	else:
		_cost_label.text = ""

func hide_ui() -> void:
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)
