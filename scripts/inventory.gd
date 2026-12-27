extends CanvasLayer
## Envanter, üretim (craft) ve yemek yeme arayüzü.
## Tab veya I tuşu ile açılır; açıkken oyun duraklar.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var player: Node = null
var _open := false
var _we_paused := false

var _count_labels: Dictionary = {}
var _item_cells: Dictionary = {}
var _drop_buttons: Dictionary = {}
var _craft_entries: Array = []
var _eat_entries: Array = []
var _total_weight_label: Label = null
var _slots_label: Label = null
var _money_label: Label = null
var _sort_mode := 0 # 0=tanım sırası, 1=isim, 2=adet, 3=kategori
## Karşılaştırma için seçili eşya id'leri (en fazla 2)
var _compare: Array = []
var _compare_panel: PanelContainer = null
var _compare_text: RichTextLabel = null
var _quest_list: VBoxContainer = null
var _quest_mode := 0 # 0=yapilacaklar, 1=yapilanlar, 2=tumu, 3=basarisizlar

var _level_info_label: RichTextLabel = null
var _level_rewards_box: VBoxContainer = null

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _refresh_ui_texts() -> void:
	# Rebuild UI with new language
	_build_ui()

const ITEMS := [
	{"id": "meat", "name": "Et", "icon": "res://assets/meat.svg", "var": "meat_count", "weight_g": 1000},
	{"id": "cooked", "name": "Pişmiş Et", "icon": "res://assets/cooked_meat.svg", "var": "cooked_meat_count", "weight_g": 500},
	{"id": "dried", "name": "Kurutulmuş Et", "icon": "res://assets/meat.svg", "var": "dried_meat_count", "weight_g": 1000},
	{"id": "wood", "name": "Odun", "icon": "res://assets/wood.svg", "var": "wood_count", "weight_g": 3000},
	{"id": "stone", "name": "Taş", "icon": "res://assets/wood.svg", "var": "stone_count", "weight_g": 3000},
	{"id": "arrow", "name": "Ok", "icon": "res://assets/arrow.svg", "var": "arrow_count", "weight_g": 250},
	{"id": "bolt", "name": "Bolt", "icon": "res://assets/bolt.svg", "var": "bolt_count", "weight_g": 300},
	{"id": "fruit", "name": "Meyve", "icon": "res://assets/apple.svg", "var": "fruit_count", "weight_g": 1000},
	{"id": "apple", "name": "Elma", "icon": "res://assets/apple.svg", "var": "apple_count", "weight_g": 400},
	{"id": "potato", "name": "Patates", "icon": "res://assets/potato.svg", "var": "potato_count", "weight_g": 500},
	{"id": "corn", "name": "Mısır", "icon": "res://assets/corn.svg", "var": "corn_count", "weight_g": 400},
	{"id": "milk", "name": "Süt", "icon": "res://assets/milk.svg", "var": "milk_count", "weight_g": 1000},
	{"id": "meal", "name": "Yemek", "icon": "res://assets/meal.svg", "var": "meal_count", "weight_g": 700},
	{"id": "venom", "name": "Hayvan Zehri", "icon": "res://assets/venom.svg", "var": "venom_count", "weight_g": 200},
	{"id": "tonic", "name": "Şifa İksiri", "icon": "res://assets/tonic.svg", "var": "tonic_count", "weight_g": 150},
	{"id": "spice", "name": "Ada Baharatı", "icon": "res://assets/spice.svg", "var": "spice_count", "weight_g": 50},
	{"id": "flashlight", "name": "Cep Feneri", "icon": "res://assets/flashlight.svg", "var": "flashlight_count", "weight_g": 200},
	# Keşif ve hazine eşyaları
	{"id": "treasure_map", "name": "Hazine Haritası", "icon": "res://assets/venom.svg", "var": "treasure_map_count", "weight_g": 100},
	{"id": "rusted_key", "name": "Paslı Anahtar", "icon": "res://assets/bolt.svg", "var": "rusted_key_count", "weight_g": 50},
	{"id": "weathered_key", "name": "Yıpranmış Anahtar", "icon": "res://assets/bolt.svg", "var": "weathered_key_count", "weight_g": 50},
	{"id": "ancient_coin", "name": "Kadim Sikkə", "icon": "res://assets/coin.svg", "var": "ancient_coin_count", "weight_g": 20},
	{"id": "old_ring", "name": "Eski Yüzük", "icon": "res://assets/coin.svg", "var": "old_ring_count", "weight_g": 10},
	{"id": "broken_compass", "name": "Kırık Pusalı", "icon": "res://assets/coin.svg", "var": "broken_compass_count", "weight_g": 30},
	{"id": "strange_amulet", "name": "Garip Muska", "icon": "res://assets/coin.svg", "var": "strange_amulet_count", "weight_g": 40},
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
	_item_cells.clear()
	_drop_buttons.clear()
	_craft_entries.clear()
	_eat_entries.clear()
	_total_weight_label = null
	_slots_label = null
	_money_label = null
	_level_info_label = null
	_level_rewards_box = null
	_compare_panel = null
	_compare_text = null

	# Arka planı karart (tıklamaları da yakalar)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Sol tarafa sabit genişlikte panel (ekran kenarından boşluklu)
	var panel := UITheme.panel()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = UITheme.EDGE_MARGIN
	panel.offset_right = 560.0
	panel.offset_top = UITheme.EDGE_MARGIN
	panel.offset_bottom = -UITheme.EDGE_MARGIN

	var vbox := UITheme.vbox()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(vbox)

	# Başlık + kapat (tek satır)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, _tr("inv.title"), 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	header.add_child(title)

	var x_btn := Button.new()
	x_btn.text = "X"
	x_btn.custom_minimum_size = Vector2(34, 34)
	x_btn.pressed.connect(close)
	header.add_child(x_btn)

	var hint := Label.new()
	hint.text = _tr("inv.hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1.0, 1.0, 1.0, 0.55)
	vbox.add_child(hint)

	var tabs := TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(tabs)

	# --- Çanta sekmesi ---
	var bag_vb := _add_tab(tabs, _tr("inv.tab.bag"))
	_section(bag_vb, _tr("inv.resources"))

	# Sıralama seçici
	var sort_row := HBoxContainer.new()
	sort_row.add_theme_constant_override("separation", 8)
	bag_vb.add_child(sort_row)
	var sort_lbl := Label.new()
	sort_lbl.text = _tr("inv.sort")
	sort_lbl.add_theme_font_size_override("font_size", 13)
	sort_lbl.modulate = Color(1.0, 1.0, 1.0, 0.7)
	sort_row.add_child(sort_lbl)
	var sort_opt := OptionButton.new()
	sort_opt.add_item(_tr("sort.order"))
	sort_opt.add_item(_tr("sort.name"))
	sort_opt.add_item(_tr("sort.count"))
	sort_opt.add_item(_tr("sort.category"))
	sort_opt.select(_sort_mode)
	sort_opt.item_selected.connect(func(i: int) -> void:
		_sort_mode = i
		_build_ui()
		_refresh()
	)
	sort_row.add_child(sort_opt)

	var grid := UITheme.grid()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_vb.add_child(grid)
	var icon_texture
	for item in _sorted_items():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		cell.custom_minimum_size = Vector2(96, 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.tooltip_text = _item_tooltip(item)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var item_var: String = item.var
		cell.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.double_click:
					_deposit_all_to_chest(item_var)
				else:
					_compare_pick(item.id)
		)
		grid.add_child(cell)

		var ic := TextureRect.new()
		icon_texture = load(item.icon)
		if icon_texture:
			ic.texture = icon_texture
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(64, 64)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(ic)

		var nl := Label.new()
		nl.text = _tr("item." + item.id)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 13)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(nl)

		var cl := Label.new()
		cl.name = item.id + "_count"
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.custom_minimum_size = Vector2(50, 0)
		cl.add_theme_font_size_override("font_size", 18)
		cl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(cl)
		_count_labels[item.id] = cl
		_item_cells[item.id] = cell
		if _compare.has(item.id):
			cell.self_modulate = Color(1.0, 0.9, 0.5)

		var wl := Label.new()
		wl.text = str(int(item.weight_g)) + " g"
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.add_theme_font_size_override("font_size", 11)
		wl.modulate = Color(1.0, 1.0, 1.0, 0.6)
		wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(wl)

		# Eşya bırakma: tık = 1 adet, basılı tut (0.45sn+) = tümü
		var drop_btn := Button.new()
		drop_btn.text = "⇩"
		drop_btn.tooltip_text = _tr("inv.drop_hint")
		drop_btn.custom_minimum_size = Vector2(0, 24)
		drop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var item_def: Dictionary = item
		var press_t := {"t": 0.0}
		drop_btn.button_down.connect(func() -> void:
			press_t["t"] = Time.get_ticks_msec() / 1000.0
		)
		drop_btn.button_up.connect(func() -> void:
			if not _open:
				return
			var held := (Time.get_ticks_msec() / 1000.0) - float(press_t["t"])
			_drop_item(item_def, -1 if held >= 0.45 else 1)
			_refresh()
		)
		cell.add_child(drop_btn)
		_drop_buttons[item.id] = drop_btn

		# Yenebilir eşyalar: 4-9 hızlı kullanım tuşuna atanabilir
		if player and player.HOTBAR_EDIBLE.has(item.id + "_count"):
			cell.add_child(_build_hotkey_option(item.var))

	_total_weight_label = Label.new()
	_total_weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_total_weight_label.add_theme_font_size_override("font_size", 13)
	_total_weight_label.modulate = Color(1.0, 0.95, 0.8, 0.9)
	bag_vb.add_child(_total_weight_label)
	_slots_label = Label.new()
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_label.add_theme_font_size_override("font_size", 13)
	_slots_label.modulate = Color(0.7, 0.85, 1.0, 0.9)
	bag_vb.add_child(_slots_label)
	_money_label = Label.new()
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money_label.add_theme_font_size_override("font_size", 14)
	_money_label.modulate = Color(1.0, 0.85, 0.25)
	bag_vb.add_child(_money_label)

	# --- Eşya karşılaştırma paneli ---
	_compare_panel = PanelContainer.new()
	_compare_panel.visible = false
	var cmp_style := StyleBoxFlat.new()
	cmp_style.bg_color = Color(0.08, 0.1, 0.14, 0.9)
	cmp_style.set_corner_radius_all(6)
	cmp_style.content_margin_left = 8.0
	cmp_style.content_margin_right = 8.0
	cmp_style.content_margin_top = 6.0
	cmp_style.content_margin_bottom = 6.0
	_compare_panel.add_theme_stylebox_override("panel", cmp_style)
	_compare_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_vb.add_child(_compare_panel)
	_compare_text = RichTextLabel.new()
	_compare_text.fit_content = true
	_compare_text.scroll_active = false
	_compare_text.add_theme_font_size_override("normal_font_size", 13)
	_compare_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compare_panel.add_child(_compare_text)

	# --- Üretim sekmesi ---
	var craft_vb := _add_tab(tabs, _tr("inv.tab.craft"))
	_section(craft_vb, _tr("inv.crafting"))
	_add_craft_button(craft_vb, _tr("craft.arrows"), [["wood_count", 1]], func() -> void:
		if player:
			player.craft_arrows()
	)
	_add_craft_button(craft_vb, _tr("craft.dried"), [["meat_count", 2]], func() -> void:
		if player:
			player.craft_dried_meat()
	)
	_add_craft_button(craft_vb, _tr("craft.potato_meal"), [["potato_count", 1], ["corn_count", 1]], func() -> void:
		if player and player.has_method("cook_potato_meal"):
			player.cook_potato_meal()
	)
	_add_craft_button(craft_vb, _tr("craft.corn_meal"), [["corn_count", 2]], func() -> void:
		if player and player.has_method("cook_corn_meal"):
			player.cook_corn_meal()
	)
	_add_craft_button(craft_vb, _tr("craft.tonic"), [["fruit_count", 2]], func() -> void:
		if player and player.has_method("craft_tonic"):
			player.craft_tonic()
	)
	_add_craft_button(craft_vb, _tr("craft.spice"), [["corn_count", 1], ["fruit_count", 1]], func() -> void:
		if player and player.has_method("craft_spice"):
			player.craft_spice()
	)
	_add_craft_button(craft_vb, _tr("craft.flashlight"), [["wood_count", 2], ["bolt_count", 2]], func() -> void:
		if player and player.has_method("craft_flashlight"):
			player.craft_flashlight()
	)
	# --- Savaş zanaati: kılıç, zırh takımları ve ok türleri ---
	_section(craft_vb, _tr("inv.tab.combat"))
	_add_craft_button(craft_vb, _tr("craft.sword"), [["wood_count", 2], ["bolt_count", 3]], func() -> void:
		if player and player.has_method("craft_sword"):
			player.craft_sword()
	)
	_add_craft_button(craft_vb, _tr("craft.armor_leather"), [["meat_count", 2], ["wood_count", 1]], func() -> void:
		if player and player.has_method("craft_armor_set"):
			player.craft_armor_set(1)
	)
	_add_craft_button(craft_vb, _tr("craft.armor_iron"), [["bolt_count", 5], ["wood_count", 2]], func() -> void:
		if player and player.has_method("craft_armor_set"):
			player.craft_armor_set(2)
	)
	_add_craft_button(craft_vb, _tr("craft.fire_arrows"), [["wood_count", 1], ["bolt_count", 1]], func() -> void:
		if player and player.has_method("craft_special_arrows"):
			player.craft_special_arrows(1, 2)
	)
	_add_craft_button(craft_vb, _tr("craft.poison_arrows"), [["wood_count", 1], ["venom_count", 1]], func() -> void:
		if player and player.has_method("craft_special_arrows"):
			player.craft_special_arrows(2, 2)
	)
	_add_craft_button(craft_vb, _tr("craft.explosive_arrows"), [["wood_count", 2], ["venom_count", 1], ["bolt_count", 2]], func() -> void:
		if player and player.has_method("craft_special_arrows"):
			player.craft_special_arrows(3, 1)
	)

	# --- Yemek sekmesi ---
	var food_vb := _add_tab(tabs, _tr("inv.tab.food"))
	_section(food_vb, _tr("inv.food"))

	var eat_grid := UITheme.grid()
	eat_grid.columns = 2
	eat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	food_vb.add_child(eat_grid)

	_add_eat_button(eat_grid, _tr("eat.meat"), "meat", "meat_count")
	_add_eat_button(eat_grid, _tr("eat.cooked"), "cooked", "cooked_meat_count")
	_add_eat_button(eat_grid, _tr("eat.dried"), "dried", "dried_meat_count")
	_add_eat_button(eat_grid, _tr("eat.fruit"), "fruit", "fruit_count")
	_add_eat_button(eat_grid, _tr("eat.apple"), "apple", "apple_count")
	_add_eat_button(eat_grid, _tr("eat.potato"), "potato", "potato_count")
	_add_eat_button(eat_grid, _tr("eat.corn"), "corn", "corn_count")
	_add_eat_button(eat_grid, _tr("eat.milk"), "milk", "milk_count")
	_add_eat_button(eat_grid, _tr("eat.meal"), "meal", "meal_count")
	_add_eat_button(eat_grid, _tr("eat.tonic"), "tonic", "tonic_count")
	_add_eat_button(eat_grid, _tr("eat.spice"), "spice", "spice_count")

	# --- Görevler sekmesi ---
	var quest_vb := _add_tab(tabs, _tr("inv.tab.quest"))

	var filter := OptionButton.new()
	filter.add_item(_tr("questlog.todo"))
	filter.add_item(_tr("questlog.done"))
	filter.add_item(_tr("questlog.all"))
	filter.add_item(_tr("questlog.failed"))
	filter.select(_quest_mode)
	filter.item_selected.connect(func(i: int) -> void:
		_quest_mode = i
		_rebuild_quest_list()
	)
	quest_vb.add_child(filter)

	_quest_list = UITheme.vbox(UITheme.SPACE_XS)
	_quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_vb.add_child(_quest_list)

	# --- Seviye sekmesi ---
	var level_vb := _add_tab(tabs, _tr("inv.tab.level"))
	_section(level_vb, _tr("level.rewards_title"))
	_level_info_label = RichTextLabel.new()
	_level_info_label.fit_content = true
	_level_info_label.scroll_active = false
	_level_info_label.bbcode_enabled = true
	_level_info_label.custom_minimum_size = Vector2(0, 90)
	_level_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_info_label.add_theme_font_size_override("normal_font_size", 14)
	level_vb.add_child(_level_info_label)

	_level_rewards_box = UITheme.vbox()
	_level_rewards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_vb.add_child(_level_rewards_box)

	# Yeniden kurulumda (dil/sıralama değişimi) seçili karşılaştırmayı geri yükle
	_update_compare_panel()
	UIAnim.decorate_buttons(self)

func _add_tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var icon_info := UIIcons.split_leading_emoji(title)
	var tab_title := title
	if not icon_info.is_empty():
		tab_title = str(icon_info.text)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vb := UITheme.vbox()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	tabs.add_child(scroll)
	var tab_index := tabs.get_tab_count() - 1
	tabs.set_tab_title(tab_index, tab_title)
	if not icon_info.is_empty():
		tabs.set_tab_icon(tab_index, UIIcons.icon_texture(str(icon_info.icon)))
	return vb

func _section(parent: Control, text: String) -> void:
	var sep := HSeparator.new()
	parent.add_child(sep)
	var l := RichTextLabel.new()
	l.fit_content = true
	l.scroll_active = false
	UIIcons.set_rich_text(l, text, 15)
	l.add_theme_font_size_override("font_size", 15)
	l.modulate = Color(1.0, 1.0, 1.0, 0.85)
	parent.add_child(l)

## Eşya kategorisi sıralaması için rütbe: yemek, malzeme, alet, hazine.
func _item_category(item: Dictionary) -> int:
	var id := str(item.id)
	if FOOD_EFFECTS.has(id):
		return 0
	match id:
		"wood", "stone", "arrow", "bolt", "venom":
			return 1
		"flashlight":
			return 2
	return 3

func _sorted_items() -> Array:
	var items := ITEMS.duplicate()
	match _sort_mode:
		1:
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return _tr("item." + str(a.id)) < _tr("item." + str(b.id)))
		2:
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var ca := int(player.get(a.var)) if player else 0
				var cb := int(player.get(b.var)) if player else 0
				return ca > cb)
		3:
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var ca := _item_category(a)
				var cb := _item_category(b)
				if ca != cb:
					return ca < cb
				return _tr("item." + str(a.id)) < _tr("item." + str(b.id)))
	return items

## Yenilebilir eşyaların etki değerleri (player_inventory.eat_food ile aynı).
## {id: [can, açlık, susuzluk]}
const FOOD_EFFECTS := {
	"meat": [10.0, 20.0, 0.0],
	"cooked": [40.0, 45.0, 0.0],
	"dried": [25.0, 30.0, 0.0],
	"fruit": [10.0, 15.0, 12.0],
	"apple": [10.0, 15.0, 12.0],
	"potato": [12.0, 20.0, 0.0],
	"corn": [12.0, 20.0, 0.0],
	"milk": [5.0, 8.0, 35.0],
	"meal": [35.0, 45.0, 0.0],
	"tonic": [25.0, 10.0, 5.0],
	"spice": [5.0, 40.0, 15.0],
}

func _item_by_id(id: String) -> Dictionary:
	for item in ITEMS:
		if str(item.id) == id:
			return item
	return {}

## Tek tıkla karşılaştırma seçimi: en fazla 2 eşya, üçüncüsü en eskiyi değiştirir.
func _compare_pick(id: String) -> void:
	if not _compare.has(id):
		_compare.append(id)
		if _compare.size() > 2:
			_compare.pop_front()
	else:
		_compare.erase(id)
	for cid in _item_cells.keys():
		var cell: Control = _item_cells[cid]
		if is_instance_valid(cell):
			cell.self_modulate = Color(1.0, 0.9, 0.5) if _compare.has(str(cid)) else Color.WHITE
	_update_compare_panel()

func _update_compare_panel() -> void:
	if _compare_panel == null or _compare_text == null:
		return
	if _compare.is_empty():
		_compare_panel.visible = false
		return
	_compare_panel.visible = true
	_compare_text.clear()
	var rows := [
		[_tr("cmp.stat"), _tr("cmp.count"), _tr("cmp.weight"), _tr("cmp.heal"), _tr("cmp.hunger"), _tr("cmp.thirst"), _tr("cmp.category")],
	]
	for id in _compare:
		var item := _item_by_id(id)
		if item.is_empty():
			continue
		var count := int(player.get(item.var)) if player else 0
		var fx: Array = FOOD_EFFECTS.get(id, [0.0, 0.0, 0.0])
		rows.append([
			_tr("item." + id),
			str(count),
			"%d g" % int(item.weight_g),
			"+%d" % int(fx[0]) if fx[0] > 0.0 else "—",
			"+%d" % int(fx[1]) if fx[1] > 0.0 else "—",
			"+%d" % int(fx[2]) if fx[2] > 0.0 else "—",
			_tr("cmp.cat%d" % _item_category(item)),
		])
	# Markdown tablosu: | a | b | c |
	_compare_text.append_text("[table]")
	for r in rows:
		_compare_text.append_text("| " + " | ".join(PackedStringArray(r)) + " |\n")
	_compare_text.append_text("[/table]")
	if _compare.size() < 2:
		_compare_text.append_text("\n" + _tr("cmp.hint"))

func _item_tooltip(item: Dictionary, count: int = -1) -> String:
	var lines := "%s\n%d g\n%s" % [
		_tr("item." + item.id),
		int(item.weight_g),
		_tr("item." + item.id + ".tip"),
	]
	if count >= 0 and player:
		var stacks := int(ceil(float(count) / float(player.ITEM_STACK_LIMIT))) if count > 0 else 0
		lines += "\n" + (_tr("inv.stack_info") % [stacks, int(player.ITEM_STACK_LIMIT)])
	return lines

func _item_display_name(var_name: String) -> String:
	for item in ITEMS:
		if item.var == var_name:
			return _tr("item." + item.id)
	return var_name

# Envanterden 4-9 hızlı tuş ataması (OptionButton)
func _build_hotkey_option(var_name: String) -> OptionButton:
	var ob := OptionButton.new()
	ob.tooltip_text = _tr("inv.hotkey")
	ob.add_item("—")
	for s in range(4, 10):
		ob.add_item(str(s))
	var cur: int = int(player.hotbar_slot_for(var_name)) if player.has_method("hotbar_slot_for") else 0
	# Geçerli atamalar yalnızca 4-9 arasındadır; bozuk kayıt "—" seçsin.
	ob.select(cur - 3 if cur >= 4 and cur <= 9 else 0)
	ob.item_selected.connect(func(idx: int) -> void:
		if player and player.has_method("assign_hotbar"):
			player.assign_hotbar(var_name, idx + 3 if idx > 0 else 0)
	)
	return ob

# Çift tık: eşyayı tamamen yakındaki (veya açık olan) sandığa taşı
func _nearest_chest() -> Node:
	var su := get_node_or_null("../StorageUI")
	if su:
		var c: Node = su.get("_chest")
		if c != null and is_instance_valid(c):
			return c
	if player == null:
		return null
	var best: Node = null
	var best_d := float(player.get("interact_distance")) + 1.0
	for n in get_tree().get_nodes_in_group("storage_chest"):
		if not (n is Node3D):
			continue
		var d: float = player.global_position.distance_to((n as Node3D).global_position)
		if d <= best_d:
			best_d = d
			best = n
	return best

func _deposit_all_to_chest(var_name: String) -> void:
	if player == null:
		return
	var chest := _nearest_chest()
	if chest == null or not chest.has_method("deposit"):
		player._show_toast(_tr("inv.no_chest"))
		return
	var before := int(player.get(var_name))
	var guard := 0
	while int(player.get(var_name)) > 0 and guard < 10000:
		chest.deposit(var_name, player)
		guard += 1
	var moved := before - int(player.get(var_name))
	if moved > 0:
		player._show_toast(_tr("inv.to_chest") % [_item_display_name(var_name), moved])
		_refresh()

func _item_color(id: String) -> Color:
	match id:
		"meat": return Color(0.72, 0.16, 0.14)
		"cooked": return Color(0.6, 0.38, 0.2)
		"dried": return Color(0.5, 0.28, 0.16)
		"wood": return Color(0.45, 0.3, 0.16)
		"stone": return Color(0.5, 0.5, 0.52)
		"arrow": return Color(0.75, 0.65, 0.35)
		"bolt": return Color(0.55, 0.55, 0.6)
		"fruit": return Color(0.4, 0.75, 0.3)
		"apple": return Color(0.85, 0.15, 0.12)
		"potato": return Color(0.8, 0.62, 0.38)
		"corn": return Color(0.95, 0.8, 0.2)
		"milk": return Color(0.95, 0.97, 1.0)
		"meal": return Color(0.9, 0.55, 0.25)
		"venom": return Color(0.45, 0.9, 0.25)
		"tonic": return Color(0.35, 0.85, 0.55)
		"spice": return Color(0.9, 0.45, 0.2)
		"flashlight": return Color(0.9, 0.85, 0.4)
	return Color(0.8, 0.8, 0.8)

# Çantadan yere eşya düşürür; amount < 0 ise tümünü bırakır.
func _drop_item(item: Dictionary, amount: int) -> void:
	if player == null:
		return
	var var_name: String = item.var
	var cur := int(player.get(var_name))
	if cur <= 0:
		return
	var n := cur if amount < 0 else mini(amount, cur)
	if n <= 0:
		return
	var world := player.get_parent()
	if world == null:
		return
	var forward: Vector3 = -player.global_transform.basis.z
	var pos: Vector3 = player.global_position + forward * 3.0
	pos.y = player.global_position.y + 0.9
	pos += Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	var drop := RigidBody3D.new()
	drop.set_script(load("res://scripts/dropped_item.gd"))
	drop.call("setup", var_name, n, _tr("item." + str(item.id)), str(item.icon), _item_color(str(item.id)))
	drop.set("pickup_lock", 2.0)
	world.add_child(drop)
	drop.global_position = pos
	drop.linear_velocity = forward * 2.5 + Vector3(0.0, 2.0, 0.0)
	player.set(var_name, cur - n)
	if var_name == "meat_count":
		while player.meat_spoil_queue.size() > player.meat_count:
			player.meat_spoil_queue.pop_front()
	player._update_bag_ui()
	player._show_toast(_tr("inv.dropped") % [_tr("item." + str(item.id)), n])

func _add_craft_button(parent: Control, text: String, costs: Array, action: Callable) -> void:
	var b := Button.new()
	UIIcons.set_button_text(b, text)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		action.call()
		_refresh()
	)
	parent.add_child(b)
	var cost_l := Label.new()
	cost_l.add_theme_font_size_override("font_size", 11)
	cost_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(cost_l)
	_craft_entries.append({"button": b, "costs": costs, "cost_label": cost_l})

func _add_eat_button(parent: Control, text: String, kind: String, var_name: String) -> void:
	var b := Button.new()
	UIIcons.set_button_text(b, text)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size = Vector2(0, 40)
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
	for item in ITEMS:
		var count := int(player.get(item.var))
		var l: Label = _count_labels[item.id]
		l.text = str(count)
		var cell: Control = _item_cells.get(item.id)
		if cell:
			cell.tooltip_text = _item_tooltip(item, count)
		var db: Button = _drop_buttons.get(item.id)
		if db:
			db.disabled = count <= 0
	if _total_weight_label:
		# Toplam, kapasite kontrolunun kullandigi ayni agirlik hesabindan gelir.
		var total_g := int(round(float(player._bag_load()) * 1000.0))
		var cap_g := int(float(player.get("bag_capacity")) * 1000.0)
		_total_weight_label.text = _tr("inv.total") % [total_g, cap_g]
	if _slots_label and player.has_method("_slots_used"):
		_slots_label.text = _tr("inv.slots") % [player._slots_used(), int(player.BAG_SLOTS)]
	if _money_label:
		var money_val := int(player.get("money")) if player.get("money") != null else 0
		_money_label.text = _tr("inv.money") % money_val
	for c in _craft_entries:
		var ok := true
		var parts: Array = []
		for cost in c.costs:
			var have := int(player.get(cost[0]))
			var need := int(cost[1])
			if have < need:
				ok = false
			parts.append(_tr("craft.need") % [_item_display_name(cost[0]), need, have, need])
		c.button.disabled = not ok
		var cl: Label = c.get("cost_label")
		if cl:
			cl.text = _tr("craft.ready") if ok else " • ".join(parts)
			cl.modulate = Color(0.6, 0.95, 0.6) if ok else Color(1.0, 0.55, 0.5)
	for e in _eat_entries:
		e.button.disabled = int(player.get(e.var)) <= 0
	_rebuild_quest_list()
	_refresh_level_tab()

func _refresh_level_tab() -> void:
	if _level_info_label == null or _level_rewards_box == null:
		return
	var w: Node = player.get_parent() if player else null
	var score := int(w.get("score")) if w and w.get("score") != null else 0
	var level := 1 + int(floor(float(maxi(score, 0)) / 300.0))
	var next_score := level * 300
	var cap := 30 + (level - 1) * 10
	var to_next := maxi(next_score - score, 0)

	_level_info_label.clear()
	_level_info_label.append_text("[b]" + (_tr("level.current") % level) + "[/b]\n")
	_level_info_label.append_text(_tr("level.capacity") % cap + "\n")
	_level_info_label.append_text(_tr("level.score") % [score, next_score] + "\n")
	if to_next > 0:
		var reward_prefix := _tr("level.next_reward") if w == null or not w.has_method("_level_reward_summary") else _tr("level.next_reward_detail") % w._level_reward_summary(mini(level + 1, 10))
		_level_info_label.append_text(reward_prefix + " (" + _tr("level.points_needed") % to_next + ")")
	else:
		_level_info_label.append_text(_tr("level.max"))

	for c in _level_rewards_box.get_children():
		c.queue_free()

	for i in range(1, 11):
		var row := UITheme.panel(UITheme.SPACE_MD)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hb := UITheme.hbox()
		row.add_child(hb)

		var lvl := Label.new()
		lvl.text = _tr("inv.level") % i
		lvl.custom_minimum_size = Vector2(52, 0)
		lvl.add_theme_font_size_override("font_size", 14)
		hb.add_child(lvl)

		var reward := Label.new()
		reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reward.add_theme_font_size_override("font_size", 13)
		var need := (i - 1) * 300
		var title := ""
		var detail := ""
		if i <= 1:
			title = ("Başlangıç" if LanguageManager.lang == "tr" else "Start")
			detail = (_tr("level.reward_bag") % 30)
		elif w != null and w.has_method("_level_reward_def"):
			var d: Dictionary = w._level_reward_def(i)
			title = str(d.get("title_tr" if LanguageManager.lang == "tr" else "title_en", ""))
			detail = w._level_reward_summary(i) if w.has_method("_level_reward_summary") else ""
		reward.text = _tr("inv.reward") % [need, title, detail]
		hb.add_child(reward)

		var status := Label.new()
		status.custom_minimum_size = Vector2(74, 0)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status.add_theme_font_size_override("font_size", 12)
		if i <= level:
			status.text = "✓ " + _tr("level.unlocked")
			status.modulate = Color(0.6, 0.95, 0.6)
			reward.modulate = Color(0.9, 1.0, 0.9)
		else:
			status.text = "• " + _tr("level.locked")
			status.modulate = Color(1.0, 1.0, 1.0, 0.55)
			reward.modulate = Color(1.0, 1.0, 1.0, 0.7)
		hb.add_child(status)

		_level_rewards_box.add_child(row)

	# --- Tamamlanan görevler logu ---
	var completed_box := UITheme.vbox(UITheme.SPACE_SM)
	completed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var completed_title := Label.new()
	completed_title.text = _tr("level.completed_quests")
	completed_title.add_theme_font_size_override("font_size", 15)
	completed_title.modulate = Color(1.0, 1.0, 1.0, 0.85)
	completed_box.add_child(completed_title)

	var world_node: Node = player.get_parent() if player else null
	var completed_quests: Array = []
	if world_node != null and world_node.has_method("_get_completed_quests"):
		completed_quests = world_node._get_completed_quests()

	if completed_quests.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = _tr("level.completed_quests_empty")
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.modulate = Color(1.0, 1.0, 1.0, 0.5)
		completed_box.add_child(empty_lbl)
	else:
		for q in completed_quests:
			var qname_key := str(q.get("name_key", ""))
			var qname_text := _tr(qname_key)
			var qday := int(q.get("day", 0))
			var row := UITheme.hbox()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var qname := Label.new()
			qname.text = qname_text
			qname.add_theme_font_size_override("font_size", 13)
			qname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(qname)
			var qday_lbl := Label.new()
			qday_lbl.text = _tr("level.quest_completed_on") % [qname_text, qday]
			qday_lbl.add_theme_font_size_override("font_size", 11)
			qday_lbl.modulate = Color(1.0, 1.0, 1.0, 0.6)
			row.add_child(qday_lbl)
			completed_box.add_child(row)

	_level_rewards_box.add_child(completed_box)

func _quest_entries() -> Array:
	var out: Array = []
	if player == null:
		return out
	var w: Node = player.get_parent()
	if w == null:
		return out
	var day := int(w.get("day_count"))
	# Günlük Şirin Dayı görevi
	var npc_prog := 0
	var cq = w.get("current_quest")
	if cq is Dictionary and str(cq.get("id", "")) == "npc_spider" and int(w.get("spider_quest_day")) == day:
		npc_prog = int(w.get("quest_progress"))
	out.append({"name": _tr("quest.npc_spider"), "done": int(w.get("spider_quest_done_day")) == day, "prog": npc_prog, "target": 3})
	# Mağara boss'u (ayı)
	out.append({"name": _tr("quest.bear"), "done": bool(w.get("boss_defeated")), "prog": mini(int(w.get("spider_kills")), 3), "target": 3})
	# Gül Ana elma görevi
	var gul_done := bool(w.get("eagle_unlocked"))
	var gul_prog := 3 if gul_done else mini(int(player.get("apple_count")), 3)
	out.append({"name": _tr("quest.gul"), "done": gul_done, "prog": gul_prog, "target": 3})
	# Kartal boss'u
	out.append({"name": _tr("quest.eagle"), "done": bool(w.get("eagle_defeated")), "prog": -1, "target": 0})
	# Ana hikâye: boss'lar ve final seçimi tek akışta görünür.
	# Not: Node.get() tek argüman alır; varsayılan değer için "in" kontrolü kullanılır.
	var story_stage := int(w.get("story_stage")) if "story_stage" in w else 0
	out.append({"name": _tr("quest.story_bear"), "done": story_stage >= 1, "prog": 1 if story_stage >= 1 else 0, "target": 1})
	out.append({"name": _tr("quest.story_eagle"), "done": story_stage >= 2, "prog": 1 if story_stage >= 2 else 0, "target": 1})
	var ending_done := ("ending_choice" in w) and str(w.get("ending_choice")) != ""
	out.append({"name": _tr("quest.story_ending"), "done": ending_done, "prog": 1 if ending_done else 0, "target": 1})
	# Başarısız günlük görevler
	if w.has_method("_get_failed_quests"):
		for q in w._get_failed_quests():
			out.append({"name": _tr(str(q.get("name_key", ""))), "done": false, "failed": true,
				"prog": -1, "target": 0, "day": int(q.get("day", 0))})
	# Aktif günlük görev (havuz veya Şirin Dayı dışındaki)
	if cq is Dictionary and not cq.is_empty() and str(cq.get("id", "")) != "npc_spider":
		var qname: String = w._quest_name(cq) if w.has_method("_quest_name") else _tr(str(cq.get("name_key", "")))
		out.append({"name": qname, "done": false, "prog": int(w.get("quest_progress")), "target": int(cq.get("target", 0))})
	return out

func _rebuild_quest_list() -> void:
	if _quest_list == null:
		return
	for c in _quest_list.get_children():
		c.queue_free()
	for e in _quest_entries():
		var is_failed := bool(e.get("failed", false))
		var should_show := false
		match _quest_mode:
			0: should_show = not bool(e.done) and not is_failed
			1: should_show = bool(e.done)
			2: should_show = true
			_: should_show = is_failed
		if not should_show:
			continue
		var l := RichTextLabel.new()
		l.fit_content = true
		l.scroll_active = false
		var prog := ""
		if int(e.target) > 0 and int(e.prog) >= 0:
			prog = "  %d/%d" % [int(e.prog), int(e.target)]
		var prefix := _tr("inv.quest_failed") if is_failed else (_tr("inv.quest_done") if e.done else _tr("inv.quest_pending"))
		var day_txt := ""
		if is_failed:
			day_txt = "  " + _tr("inv.quest_fail_day") % int(e.get("day", 0))
		UIIcons.set_rich_text(l, prefix % e.name + prog + day_txt, 14)
		l.add_theme_font_size_override("font_size", 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if e.done:
			l.modulate = Color(0.6, 0.9, 0.6)
		elif is_failed:
			l.modulate = Color(1.0, 0.55, 0.5)
		_quest_list.add_child(l)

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
	# Sohbet/diyalog açıkken envanteri üstüne açma
	var dlg := get_node_or_null("../NpcDialog")
	if dlg and dlg.has_method("is_open") and dlg.is_open():
		return
	var gui := get_node_or_null("../GirlUI")
	if gui and gui.has_method("is_open") and gui.is_open():
		return
	if DialogueFlow.is_active():
		return
	var su := get_node_or_null("../StorageUI")
	if su and su.has_method("is_open") and su.is_open():
		return
	var trade := get_node_or_null("../TradeUI")
	if trade and trade.has_method("is_open") and trade.is_open():
		return
	_open = true
	_we_paused = not get_tree().paused
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)

func close() -> void:
	if not _open:
		return
	_open = false
	# Durum değişimleri anında; yalnızca gizleme fade-out sonunda.
	# Böylece fade sürerken yeniden açılırsa durum tutarlı kalır.
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)

func _input(event: InputEvent) -> void:
	# AI paneli açıkken girdiyi GUI'ye bırak; yazı alanı ve düğmeler çalışsın.
	if AINPCDialogue.visible or AINPCDialogue.is_text_input_focused():
		return
	# Telefon AI sohbetindeki LineEdit'e yazılan i/ı gibi karakterler
	# envanter kısayoluna dönüşmemeli.
	var phone := get_node_or_null("../PhoneUI")
	if phone and phone.has_method("is_open") and phone.is_open():
		if phone.has_method("is_text_input_focused") and phone.is_text_input_focused():
			return
	if _in_drone():
		return
	# İnşaat menüsü açıkken envanter kısayolunu (TAB/I) engelle.
	var world := get_tree().current_scene
	if world:
		var build_ui = world.get_node_or_null("BuildUI")
		if build_ui == null and world.has_meta("BuildUI"):
			build_ui = world.get_meta("BuildUI")
		if build_ui and build_ui.visible:
			return
	# Dokunmatik "Çanta" düğmesi InputEventAction gönderir
	if event is InputEventAction and event.pressed and event.action == "inventory":
		toggle()
		get_viewport().set_input_as_handled()
		return
	# Gamepad Y düğmesi
	if event is InputEventJoypadButton and event.pressed and InputBindings.event_is("inventory", event):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if InputBindings.event_is("inventory", event) or event.keycode == KEY_I:
			toggle()
			get_viewport().set_input_as_handled()
		elif _open and event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
