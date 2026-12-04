extends CanvasLayer
## Envanter, üretim (craft) ve yemek yeme arayüzü.
## Tab veya I tuşu ile açılır; açıkken oyun duraklar.

var player: Node = null
var _open := false
var _we_paused := false

var _count_labels: Dictionary = {}
var _craft_entries: Array = []
var _eat_entries: Array = []
var _total_weight_label: Label = null

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _refresh_ui_texts() -> void:
	# Rebuild UI with new language
	_build_ui()

const ITEMS := [
	{"id": "meat", "name": "Et", "icon": "🍖", "var": "meat_count", "weight_g": 1000},
	{"id": "cooked", "name": "Pişmiş Et", "icon": "🍗", "var": "cooked_meat_count", "weight_g": 500},
	{"id": "dried", "name": "Kurutulmuş Et", "icon": "🥩", "var": "dried_meat_count", "weight_g": 1000},
	{"id": "wood", "name": "Odun", "icon": "🪵", "var": "wood_count", "weight_g": 3000},
	{"id": "arrow", "name": "Ok", "icon": "🏹", "var": "arrow_count", "weight_g": 250},
	{"id": "fruit", "name": "Meyve", "icon": "🍎", "var": "fruit_count", "weight_g": 1000},
	{"id": "apple", "name": "Elma", "icon": "🍏", "var": "apple_count", "weight_g": 400},
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 3
	player = get_node_or_null("../Player")
	visible = false
	_build_ui()

func is_open() -> bool:
	return _open

func _build_ui() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_count_labels.clear()
	_craft_entries.clear()
	_eat_entries.clear()
	_total_weight_label = null

	# Arka planı karart (tıklamaları da yakalar)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Sağ tarafa sabit genişlikte panel (ekran kenarından boşluklu)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -460.0
	panel.offset_right = -20.0
	panel.offset_top = 20.0
	panel.offset_bottom = -20.0

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.text = _tr("inv.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)

	var x_btn := Button.new()
	x_btn.text = "X"
	x_btn.custom_minimum_size = Vector2(36, 36)
	x_btn.pressed.connect(close)
	header.add_child(x_btn)

	var hint := Label.new()
	hint.text = _tr("inv.hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	vbox.add_child(hint)

	vbox.add_child(HSeparator.new())

	var res_title := Label.new()
	res_title.text = _tr("inv.resources")
	res_title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(res_title)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(grid)
	for item in ITEMS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.custom_minimum_size = Vector2(100, 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)

		var ic := Label.new()
		ic.text = item.icon
		ic.add_theme_font_size_override("font_size", 28)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(ic)

		var nl := Label.new()
		nl.text = _tr("item." + item.id)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 15)
		cell.add_child(nl)

		var cl := Label.new()
		cl.name = item.id + "_count"
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.custom_minimum_size = Vector2(50, 0)
		cl.add_theme_font_size_override("font_size", 20)
		cl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		cell.add_child(cl)
		_count_labels[item.id] = cl

		var wl := Label.new()
		wl.text = str(int(item.weight_g)) + " g"
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.add_theme_font_size_override("font_size", 12)
		wl.modulate = Color(1.0, 1.0, 1.0, 0.65)
		cell.add_child(wl)

	_total_weight_label = Label.new()
	_total_weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_total_weight_label.add_theme_font_size_override("font_size", 14)
	_total_weight_label.modulate = Color(1.0, 0.95, 0.8, 0.9)
	vbox.add_child(_total_weight_label)

	vbox.add_child(HSeparator.new())

	var craft_title := Label.new()
	craft_title.text = _tr("inv.crafting")
	craft_title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(craft_title)

	_add_craft_button(vbox, _tr("craft.arrows"), [["wood_count", 1]], func() -> void:
		if player:
			player.craft_arrows()
	)
	_add_craft_button(vbox, _tr("craft.dried"), [["meat_count", 2]], func() -> void:
		if player:
			player.craft_dried_meat()
	)

	vbox.add_child(HSeparator.new())

	var eat_title := Label.new()
	eat_title.text = _tr("inv.food")
	eat_title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(eat_title)

	var eat_grid := GridContainer.new()
	eat_grid.columns = 2
	eat_grid.add_theme_constant_override("h_separation", 8)
	eat_grid.add_theme_constant_override("v_separation", 8)
	eat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(eat_grid)

	_add_eat_button(eat_grid, _tr("eat.meat"), "meat", "meat_count")
	_add_eat_button(eat_grid, _tr("eat.cooked"), "cooked", "cooked_meat_count")
	_add_eat_button(eat_grid, _tr("eat.dried"), "dried", "dried_meat_count")
	_add_eat_button(eat_grid, _tr("eat.fruit"), "fruit", "fruit_count")

	vbox.add_child(HSeparator.new())

	var close_btn := Button.new()
	close_btn.text = _tr("inv.close")
	close_btn.pressed.connect(close)
	close_btn.custom_minimum_size = Vector2(160, 0)
	close_btn.add_theme_font_size_override("font_size", 16)
	vbox.add_child(close_btn)

func _add_craft_button(parent: Control, text: String, costs: Array, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		action.call()
		_refresh()
	)
	parent.add_child(b)
	_craft_entries.append({"button": b, "costs": costs})

func _add_eat_button(parent: Control, text: String, kind: String, var_name: String) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		if player:
			player.eat_food(kind)
		_refresh()
	)
	parent.add_child(b)
	_eat_entries.append({"button": b, "var": var_name})

func _refresh() -> void:
	if player == null:
		return
	var total_g := 0
	for item in ITEMS:
		var count := int(player.get(item.var))
		var l: Label = _count_labels[item.id]
		l.text = str(count)
		total_g += count * int(item.weight_g)
	if _total_weight_label:
		var cap_g := int(float(player.get("bag_capacity")) * 1000.0)
		_total_weight_label.text = "Toplam: %d g / %d g" % [total_g, cap_g]
	for c in _craft_entries:
		var ok := true
		for cost in c.costs:
			if int(player.get(cost[0])) < int(cost[1]):
				ok = false
				break
		c.button.disabled = not ok
	for e in _eat_entries:
		e.button.disabled = int(player.get(e.var)) <= 0

func toggle() -> void:
	if _open:
		close()
	else:
		open()

func _in_drone() -> bool:
	return player != null and player.get("in_drone") == true

func open() -> void:
	if _open or _in_drone():
		return
	# Duraklatma menüsü açıksa envanteri üstüne açma
	var menu := get_node_or_null("../Menu")
	if menu and menu.visible:
		return
	var su := get_node_or_null("../StorageUI")
	if su and su.has_method("is_open") and su.is_open():
		return
	_open = true
	_we_paused = not get_tree().paused
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()

func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if _in_drone():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.keycode == KEY_I:
			toggle()
			get_viewport().set_input_as_handled()
		elif _open and event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
