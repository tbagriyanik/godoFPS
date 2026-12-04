extends CanvasLayer
## Envanter, üretim (craft) ve yemek yeme arayüzü.
## Tab veya I tuşu ile açılır; açıkken oyun duraklar.

var player: Node = null
var _open := false
var _we_paused := false
var lang: String = "tr"

var _count_labels: Dictionary = {}
var _craft_entries: Array = []
var _eat_entries: Array = []

# Çeviri: anahtar -> {tr, en}
var TEXTS: Dictionary = {
	"inv.title": {"tr": "🎒 Envanter & Üretim", "en": "🎒 Inventory & Crafting"},
	"inv.hint": {"tr": "Tab / I: Kapat  •  Kamp Ateşi: Et pişirir", "en": "Tab / I: Close  •  Campfire: Cook meat"},
	"inv.resources": {"tr": "📦 Kaynaklar", "en": "📦 Resources"},
	"inv.crafting": {"tr": "⚒️ Üretim", "en": "⚒️ Crafting"},
	"inv.food": {"tr": "🍽️ Yiyecek", "en": "🍽️ Food"},
	"inv.close": {"tr": "❌ Kapat", "en": "❌ Close"},
	"item.meat": {"tr": "Et", "en": "Meat"},
	"item.cooked": {"tr": "Pişmiş Et", "en": "Cooked Meat"},
	"item.dried": {"tr": "Kurutulmuş Et", "en": "Dried Meat"},
	"item.wood": {"tr": "Odun", "en": "Wood"},
	"item.arrow": {"tr": "Ok", "en": "Arrow"},
	"item.fruit": {"tr": "Meyve", "en": "Fruit"},
	"craft.arrows": {"tr": "🏹 Ok x3 üret  —  🪵 Odun x1", "en": "🏹 Craft 3 Arrows  —  🪵 1 Wood"},
	"craft.dried": {"tr": "🥩 Kurutulmuş Et  —  🍖 Et x2", "en": "🥩 Dried Meat  —  🍖 2 Meat"},
	"eat.meat": {"tr": "🍖 Çiğ Et ye  (+10 can)", "en": "🍖 Eat Raw Meat  (+10 HP)"},
	"eat.cooked": {"tr": "🍗 Pişmiş Et ye  (+40 can)", "en": "🍗 Eat Cooked Meat  (+40 HP)"},
	"eat.dried": {"tr": "🥩 Kurutulmuş Et ye  (+25 can)", "en": "🥩 Eat Dried Meat  (+25 HP)"},
	"eat.fruit": {"tr": "🍎 Meyve ye  (+10 can)", "en": "🍎 Eat Fruit  (+10 HP)"},
}

func _tr(key: String) -> String:
	var entry: Dictionary = TEXTS.get(key, {})
	return str(entry.get(lang, entry.get("tr", key)))

const ITEMS := [
	{"id": "meat", "name": "Et", "icon": "🍖", "var": "meat_count"},
	{"id": "cooked", "name": "Pişmiş Et", "icon": "🍗", "var": "cooked_meat_count"},
	{"id": "dried", "name": "Kurutulmuş Et", "icon": "🥩", "var": "dried_meat_count"},
	{"id": "wood", "name": "Odun", "icon": "🪵", "var": "wood_count"},
	{"id": "arrow", "name": "Ok", "icon": "🏹", "var": "arrow_count"},
	{"id": "fruit", "name": "Meyve", "icon": "🍎", "var": "fruit_count"},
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
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = _tr("inv.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vbox.add_child(title)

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
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)
	for item in ITEMS:
		var ic := Label.new()
		ic.text = item.icon
		ic.add_theme_font_size_override("font_size", 20)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(ic)

		var nl := Label.new()
		nl.text = _tr("item." + item.id)
		nl.add_theme_font_size_override("font_size", 16)
		grid.add_child(nl)

		var cl := Label.new()
		cl.name = item.id + "_count"
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.custom_minimum_size = Vector2(50, 0)
		cl.add_theme_font_size_override("font_size", 18)
		cl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		grid.add_child(cl)
		_count_labels[item.id] = cl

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

	_add_eat_button(vbox, _tr("eat.meat"), "meat", "meat_count")
	_add_eat_button(vbox, _tr("eat.cooked"), "cooked", "cooked_meat_count")
	_add_eat_button(vbox, _tr("eat.dried"), "dried", "dried_meat_count")
	_add_eat_button(vbox, _tr("eat.fruit"), "fruit", "fruit_count")

	vbox.add_child(HSeparator.new())

	var close_btn := Button.new()
	close_btn.text = _tr("inv.close")
	close_btn.pressed.connect(close)
	vbox.add_child(close_btn)

func _add_craft_button(parent: Control, text: String, costs: Array, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void:
		action.call()
		_refresh()
	)
	parent.add_child(b)
	_craft_entries.append({"button": b, "costs": costs})

func _add_eat_button(parent: Control, text: String, kind: String, var_name: String) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	for item in ITEMS:
		var l: Label = _count_labels[item.id]
		l.text = str(int(player.get(item.var)))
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

func open() -> void:
	if _open or get_tree().paused:
		return
	_open = true
	_we_paused = true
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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.keycode == KEY_I:
			toggle()
			get_viewport().set_input_as_handled()
		elif _open and event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
