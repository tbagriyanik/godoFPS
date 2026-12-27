extends CanvasLayer
## İnşaat modu arayüzü: seçilen yapıyı ve maliyetini gösterir.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UITheme := preload("res://scripts/ui_theme.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var base_building: BaseBuilding = null
var _label: Label = null
var _cost_label: RichTextLabel = null
var _status_label: Label = null
var _hint_label: Label = null
var _type_grid: GridContainer = null
var _type_buttons: Dictionary = {}
var _selected_type: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 4
	visible = false
	_build_ui()

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(340, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -24.0
	panel.offset_bottom = -24.0
	add_child(panel)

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

	_cost_label = RichTextLabel.new()
	_cost_label.bbcode_enabled = true
	_cost_label.fit_content = true
	_cost_label.scroll_active = false
	_cost_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cost_label.custom_minimum_size = Vector2(320, 0)
	_cost_label.add_theme_font_size_override("normal_font_size", 14)
	vbox.add_child(_cost_label)

	_type_grid = UITheme.grid(6, 4)
	_type_grid.columns = 2
	_type_grid.custom_minimum_size = Vector2(300, 0)
	_type_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_type_grid)
	_rebuild_type_buttons()

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_status_label)

	vbox.add_child(HSeparator.new())

	_hint_label = Label.new()
	_hint_label.text = _tr("build.place_hint")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

func _process(_delta: float) -> void:
	if visible and _selected_type != "":
		_refresh_cost_display()
		_refresh_type_buttons()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# UI açıkken fare/klavye girdilerini tüket: oyun içi eylemle (taş atma, yerleştirme vb.)
	# çakışmasın.
	if event is InputEventMouseButton and event.pressed:
		# Tekerlek build modunda ghost döndürme içindir; tüketme.
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if base_building and base_building.has_method("exit_build_mode"):
				base_building.exit_build_mode()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_Z or event.keycode == KEY_C:
			var step := -1 if event.keycode == KEY_Z else 1
			var types: Array = base_building.STRUCTURES.keys() if base_building else []
			if not types.is_empty():
				var idx := types.find(_selected_type)
				if idx < 0:
					idx = 0
				var next_type: String = str(types[posmod(idx + step, types.size())])
				if base_building.has_method("enter_build_mode"):
					base_building.enter_build_mode(next_type)
				else:
					set_type(next_type)
				get_viewport().set_input_as_handled()

func _tr(key: String) -> String:
	var v := LanguageManager.t(key)
	if v == null or str(v) == "" or str(v) == key:
		return _fallback(key)
	return str(v)

func _fallback(key: String) -> String:
	match key:
		"build.cost_label": return "Maliyet"
		"build.free": return "Ücretsiz"
		"build.ready_to_place": return "Yerleştirmeye hazır"
		"build.missing_resources": return "Eksik"
		"build.place_hint": return "Q/E veya tekerlek: Döndür | Z/C: Tür değiştir | Enter: Yerleştir / yapıya uygula\nDel: Sil | Sol/sağ tık, Esc: İptal"
		"build.edit_hint": return "Q/E: Döndür | Enter: Onayla\nDel: Sil | Sol/sağ tık, Esc: İptal"
		"build.panel_title": return "İnşa"
		"build.edit_title": return "Düzenle"
		_:
			if key.begins_with("build.name."):
				return key.trim_prefix("build.name.").capitalize()
			if key.begins_with("res."):
				return key.trim_prefix("res.").capitalize()
			return key

func set_building(bb: BaseBuilding) -> void:
	base_building = bb
	_rebuild_type_buttons()

func _rebuild_type_buttons() -> void:
	if _type_grid == null:
		return
	for child in _type_grid.get_children():
		_type_grid.remove_child(child)
		child.queue_free()
	_type_buttons.clear()
	if base_building == null:
		return
	for type_name in base_building.STRUCTURES.keys():
		var t := str(type_name)
		var btn := Button.new()
		# İkon eşlemesi: yapı türüne göre uygun simge
		var icon_id := ""
		match t:
			"wall": icon_id = "shield"
			"floor": icon_id = "square"
			"door": icon_id = "door"
			"window": icon_id = "square"
			"roof": icon_id = "house"
			"chest": icon_id = "chest"
			"bed": icon_id = "person"
			"defense_tower": icon_id = "shield"
			"workbench": icon_id = "hammer"
			"furnace": icon_id = "hammer"
			"blacksmith": icon_id = "hammer"
			_: icon_id = ""
		if icon_id != "":
			btn.icon = UIIcons.icon_texture(icon_id)
			btn.text = _tr("build.name." + t)
		else:
			UIIcons.set_button_text(btn, _tr("build.name." + t))
		btn.custom_minimum_size = Vector2(150, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_on_type_selected.bind(t))
		_type_grid.add_child(btn)
		_type_buttons[t] = btn
	_refresh_type_buttons()

func _on_type_selected(type_name: String) -> void:
	if base_building == null:
		return
	if base_building.has_method("select_edit_type"):
		base_building.select_edit_type(type_name)
	elif base_building.has_method("enter_build_mode"):
		base_building.enter_build_mode(type_name)
	else:
		set_type(type_name)
	# Tür seçildiğinde inşaat panelini kapat; fare tıklaması oyun içi eylemle (taş atma vb.)
	# çakışmasın.
	hide_ui()

func _refresh_type_buttons() -> void:
	var is_editing := false
	if base_building != null and base_building.get("_editing_structure") is Dictionary:
		is_editing = not (base_building.get("_editing_structure") as Dictionary).is_empty()
	for type_name in _type_buttons.keys():
		var btn: Button = _type_buttons[type_name]
		var affordable := is_editing or base_building == null or not base_building.has_method("can_afford") or base_building.can_afford(str(type_name))
		btn.disabled = not affordable
		if not affordable:
			btn.modulate = Color(1.0, 1.0, 1.0, 0.35)
		else:
			btn.modulate = Color.WHITE if type_name == _selected_type else Color(1.0, 1.0, 1.0, 0.62)

func set_type(type_name: String) -> void:
	_selected_type = type_name
	_refresh_type_buttons()
	if not visible:
		UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)
	visible = true
	if _label:
		var name_key = "build.name." + type_name
		_label.text = _tr(name_key)
	_refresh_cost_display()

func _refresh_cost_display() -> void:
	if _cost_label == null:
		return
	if base_building == null or not base_building.has_method("get_structure_cost"):
		_cost_label.clear()
		_cost_label.append_text("")
		if _status_label:
			_status_label.text = ""
		return
	var is_editing := false
	if base_building.get("_editing_structure") is Dictionary:
		is_editing = not (base_building.get("_editing_structure") as Dictionary).is_empty()
	if _hint_label:
		_hint_label.text = _tr("build.edit_hint") if is_editing else _tr("build.place_hint")
	var cost: Dictionary = {} if is_editing else base_building.get_structure_cost(_selected_type)
	if cost.is_empty():
		_cost_label.clear()
		_cost_label.append_text("[center][color=#b8f0b8]%s[/color][/center]" % _tr("build.free"))
		if _status_label:
			_status_label.text = _tr("build.ready_to_place")
			_status_label.modulate = Color(0.7, 1.0, 0.7, 1.0)
		return

	var lines: Array[String] = []
	var missing_parts: Array[String] = []
	var can_afford := true
	for key in cost.keys():
		var need := int(cost[key])
		var have := 0
		if base_building.has_method("resource_amount"):
			have = int(base_building.resource_amount(str(key)))
		var res_name := _tr("res." + str(key))
		var color := "#9be89b"
		if have < need:
			color = "#ff7a7a"
			can_afford = false
			var missing := need - have
			missing_parts.append("%s %d" % [res_name, missing])
		lines.append("[color=%s]%s: %d / %d[/color]" % [color, res_name, have, need])

	_cost_label.clear()
	_cost_label.append_text("[center]%s\n%s[/center]" % [_tr("build.cost_label"), "\n".join(lines)])

	if _status_label:
		if can_afford:
			_status_label.text = _tr("build.ready_to_place")
			_status_label.modulate = Color(0.65, 1.0, 0.65, 1.0)
		else:
			_status_label.text = _tr("build.missing_resources") + ": " + ", ".join(missing_parts)
			_status_label.modulate = Color(1.0, 0.55, 0.55, 1.0)

func hide_ui() -> void:
	_selected_type = ""
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)
