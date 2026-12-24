extends CanvasLayer
## Sandık depolama arayüzü: envanter ↔ sandık arasında eşya transferi.
## Sandığa bakıp E'ye basınca açılır; açıkken oyun duraklar.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var _open := false
var _we_paused := false
var _chest: Node = null
var _player: Node = null

var _bag_rows: Array = []
var _chest_rows: Array = []
var _load_label: RichTextLabel = null

const ITEMS := [
	{"id": "meat", "icon": "res://assets/meat.svg", "var": "meat_count"},
	{"id": "cooked", "icon": "res://assets/cooked_meat.svg", "var": "cooked_meat_count"},
	{"id": "dried", "icon": "res://assets/meat.svg", "var": "dried_meat_count"},
	{"id": "wood", "icon": "res://assets/wood.svg", "var": "wood_count"},
	{"id": "stone", "icon": "res://assets/wood.svg", "var": "stone_count"},
	{"id": "arrow", "icon": "res://assets/arrow.svg", "var": "arrow_count"},
	{"id": "bolt", "icon": "res://assets/bolt.svg", "var": "bolt_count"},
	{"id": "fruit", "icon": "res://assets/apple.svg", "var": "fruit_count"},
	{"id": "apple", "icon": "res://assets/apple.svg", "var": "apple_count"},
	{"id": "potato", "icon": "res://assets/potato.svg", "var": "potato_count"},
	{"id": "corn", "icon": "res://assets/corn.svg", "var": "corn_count"},
	{"id": "milk", "icon": "res://assets/milk.svg", "var": "milk_count"},
	{"id": "meal", "icon": "res://assets/meal.svg", "var": "meal_count"},
	{"id": "venom", "icon": "res://assets/venom.svg", "var": "venom_count"},
]

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 3
	visible = false
	_build_ui()

func is_open() -> bool:
	return _open

func _refresh_ui_texts() -> void:
	_build_ui()

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	_bag_rows.clear()
	_chest_rows.clear()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := UITheme.vbox()
	panel.add_child(vbox)

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, _tr("chest.title"), 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = _tr("storage.hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	vbox.add_child(hint)

	_load_label = RichTextLabel.new()
	_load_label.fit_content = true
	_load_label.scroll_active = false
	_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_label.add_theme_font_size_override("font_size", 14)
	_load_label.modulate = Color(0.95, 0.8, 0.4, 0.95)
	vbox.add_child(_load_label)

	vbox.add_child(HSeparator.new())

	var cols := UITheme.hbox(UITheme.COL_GAP)
	var content_scroll := ScrollContainer.new()
	content_scroll.name = "StorageScroll"
	content_scroll.custom_minimum_size = Vector2(0, 360)
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(content_scroll)
	content_scroll.add_child(cols)

	cols.add_child(_build_column(_tr("storage.bag"), true))
	cols.add_child(_build_column(_tr("storage.chest"), false))

	vbox.add_child(HSeparator.new())

	var close_btn := Button.new()
	UIIcons.set_button_text(close_btn, _tr("inv.close"))
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.pressed.connect(close)
	vbox.add_child(close_btn)
	UIAnim.decorate_buttons(self)

func _build_column(title_text: String, is_bag: bool) -> Control:
	var col := UITheme.vbox()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, title_text, 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	col.add_child(title)

	for item in ITEMS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)

		var ic := TextureRect.new()
		var icon_texture = load(item.icon)
		if icon_texture:
			ic.texture = icon_texture
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(64, 64)
		row.add_child(ic)

		var nl := Label.new()
		nl.text = _tr("item." + item.id)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 15)
		row.add_child(nl)

		var cl := Label.new()
		cl.custom_minimum_size = Vector2(32, 0)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.add_theme_font_size_override("font_size", 18)
		cl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		row.add_child(cl)

		var btn := Button.new()
		btn.text = "→" if is_bag else "←"
		btn.custom_minimum_size = Vector2(40, 0)
		var var_name: String = item.var
		_bind_transfer_button(btn, var_name, is_bag)
		row.add_child(btn)

		var entry := {"var": var_name, "count": cl, "btn": btn}
		if is_bag:
			_bag_rows.append(entry)
		else:
			_chest_rows.append(entry)

	return col

func _bind_transfer_button(btn: Button, var_name: String, is_bag: bool) -> void:
	var press_time := {"t": 0.0}
	btn.button_down.connect(func() -> void:
		press_time["t"] = Time.get_ticks_msec() / 1000.0
	)
	btn.button_up.connect(func() -> void:
		if not _open:
			return
		var held := (Time.get_ticks_msec() / 1000.0) - float(press_time["t"])
		if held >= 0.45:
			_transfer_all(var_name, is_bag)
		else:
			_transfer_one(var_name, is_bag)
		_refresh()
	)

func _transfer_one(var_name: String, from_bag: bool) -> void:
	if _chest == null or _player == null:
		return
	if from_bag:
		_chest.deposit(var_name, _player)
	else:
		_chest.withdraw(var_name, _player)

func _transfer_all(var_name: String, from_bag: bool) -> void:
	if _chest == null or _player == null:
		return
	if from_bag:
		var count := int(_player.get(var_name))
		for i in count:
			if int(_player.get(var_name)) <= 0:
				break
			_chest.deposit(var_name, _player)
	else:
		# Sandıktan çantaya: kapasite yettiği kadar
		var guard := 0
		while _chest.count_of(var_name) > 0 and _player._has_bag_room(var_name, 1) and guard < 999:
			_chest.withdraw(var_name, _player)
			guard += 1

func _refresh() -> void:
	if _player == null or _chest == null:
		return
	if _player.has_method("refresh_hud"):
		_player.refresh_hud()
	for r in _bag_rows:
		var n := int(_player.get(r.var))
		r.count.text = str(n)
		r.btn.disabled = n <= 0
	for r in _chest_rows:
		var n: int = _chest.count_of(r.var)
		r.count.text = str(n)
		r.btn.disabled = n <= 0 or not _player._has_bag_room(r.var, 1)
	if _load_label and _player.has_method("_bag_load"):
		var load_val := int(_player._bag_load())
		var cap := int(_player.get("bag_capacity"))
		UIIcons.set_rich_text(_load_label, _tr("storage.load") % [load_val, cap], 14)

func toggle(chest: Node, player: Node) -> void:
	if _open:
		close()
	else:
		open(chest, player)

func open(chest: Node, player: Node) -> void:
	if _open or get_tree().paused or player == null or player.get("in_drone") == true:
		return
	var inv := get_node_or_null("../InventoryUI")
	if inv and inv.has_method("is_open") and inv.is_open():
		return
	var trade := get_node_or_null("../TradeUI")
	if trade and trade.has_method("is_open") and trade.is_open():
		return
	_chest = chest
	_player = player
	_open = true
	_we_paused = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _chest and _chest.has_method("set_lid_open"):
		_chest.set_lid_open(true)
	_refresh()
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)

func close() -> void:
	if not _open:
		return
	_open = false
	if _chest and _chest.has_method("set_lid_open"):
		_chest.set_lid_open(false)
	_chest = null
	_player = null
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
