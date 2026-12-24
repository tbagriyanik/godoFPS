extends CanvasLayer
## Tüccar ticaret arayüzü: eşya satışı ve zırh alışı.
## Tüccara bakıp E'ye basınca açılır; açıkken oyun duraklar.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var _open := false
var _we_paused := false
var _player: Node = null

var _money_label: Label = null
var _sell_rows: Array = []
var _buy_rows: Array = []
var _armor_status: Label = null
var _house_btn: Button = null
var _house_label: Label = null
var _house_price: int = 0
var _bolt_btn: Button = null
var _upgrade_rows: Array = []

const ARMOR_MAX_DURABILITY := 100.0
const BOLT_BUNDLE := 5
const BOLT_BUNDLE_PRICE := 100

const SELL_ITEMS := [
	{"id": "arrow", "icon": "res://assets/arrow.svg", "var": "arrow_count", "price": 2},
	{"id": "bolt", "icon": "res://assets/bolt.svg", "var": "bolt_count", "price": 15},
	{"id": "wood", "icon": "res://assets/wood.svg", "var": "wood_count", "price": 1},
	{"id": "meat", "icon": "res://assets/meat.svg", "var": "meat_count", "price": 4},
	{"id": "cooked", "icon": "res://assets/cooked_meat.svg", "var": "cooked_meat_count", "price": 8},
	{"id": "dried", "icon": "res://assets/meat.svg", "var": "dried_meat_count", "price": 6},
	{"id": "fruit", "icon": "res://assets/apple.svg", "var": "fruit_count", "price": 3},
	{"id": "apple", "icon": "res://assets/apple.svg", "var": "apple_count", "price": 3},
	{"id": "potato", "icon": "res://assets/potato.svg", "var": "potato_count", "price": 3},
	{"id": "corn", "icon": "res://assets/corn.svg", "var": "corn_count", "price": 3},
	{"id": "milk", "icon": "res://assets/milk.svg", "var": "milk_count", "price": 4},
	{"id": "meal", "icon": "res://assets/meal.svg", "var": "meal_count", "price": 12},
	{"id": "tonic", "icon": "res://assets/tonic.svg", "var": "tonic_count", "price": 15},
	{"id": "spice", "icon": "res://assets/spice.svg", "var": "spice_count", "price": 20},
	{"id": "fire_arrow", "icon": "res://assets/arrow.svg", "var": "fire_arrow_count", "price": 8},
	{"id": "poison_arrow", "icon": "res://assets/arrow.svg", "var": "poison_arrow_count", "price": 10},
	{"id": "explosive_arrow", "icon": "res://assets/arrow.svg", "var": "explosive_arrow_count", "price": 15},
	{"id": "venom", "icon": "res://assets/venom.svg", "var": "venom_count", "price": 10},
]

const BUY_ITEMS := [
	{"id": "armor1", "level": 1, "price": 100},
	{"id": "armor2", "level": 2, "price": 250},
	{"id": "armor3", "level": 3, "price": 500},
]

const CROSSBOW_PRICE := 200
const SUPPLY_ITEMS := [
	{"id": "tonic", "icon": "res://assets/tonic.svg", "var": "tonic_count", "price": 30},
	{"id": "spice", "icon": "res://assets/spice.svg", "var": "spice_count", "price": 40},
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
	if _open:
		_build_ui()
		_refresh()

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	_sell_rows.clear()
	_buy_rows.clear()
	_upgrade_rows.clear()
	_money_label = null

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
	panel.custom_minimum_size = Vector2(720, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := UITheme.vbox()
	panel.add_child(vbox)

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, _tr("trade.title"), 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	vbox.add_child(title)

	_money_label = Label.new()
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money_label.add_theme_font_size_override("font_size", 18)
	_money_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vbox.add_child(_money_label)

	vbox.add_child(HSeparator.new())

	var cols := UITheme.hbox(UITheme.COL_GAP)
	var content_scroll := ScrollContainer.new()
	content_scroll.name = "TradeScroll"
	content_scroll.custom_minimum_size = Vector2(0, 360)
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(content_scroll)
	content_scroll.add_child(cols)

	cols.add_child(_build_sell_column())
	cols.add_child(_build_buy_column())

	vbox.add_child(HSeparator.new())

	var close_btn := Button.new()
	UIIcons.set_button_text(close_btn, _tr("inv.close"))
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.pressed.connect(close)
	vbox.add_child(close_btn)
	UIAnim.decorate_buttons(self)

func _build_sell_column() -> Control:
	var col := UITheme.vbox()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title := Label.new()
	title.text = _tr("trade.sell")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	col.add_child(title)

	var icon_texture
	for item in SELL_ITEMS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)

		var ic := TextureRect.new()
		icon_texture = load(item.icon)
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
		cl.custom_minimum_size = Vector2(30, 0)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.add_theme_font_size_override("font_size", 16)
		row.add_child(cl)

		var price_l := Label.new()
		price_l.text = _tr("trade.price") % int(item.price)
		price_l.custom_minimum_size = Vector2(52, 0)
		price_l.add_theme_font_size_override("font_size", 13)
		price_l.modulate = Color(1.0, 0.85, 0.3, 0.9)
		row.add_child(price_l)

		var btn := Button.new()
		btn.text = _tr("trade.qty_one")
		btn.custom_minimum_size = Vector2(46, 0)
		var var_name: String = item.var
		var price: int = item.price
		btn.pressed.connect(func() -> void:
			_sell_one(var_name, price)
			_refresh()
		)
		row.add_child(btn)

		var btn_all := Button.new()
		btn_all.text = _tr("trade.sell_all")
		btn_all.custom_minimum_size = Vector2(52, 0)
		btn_all.pressed.connect(func() -> void:
			_sell_all_of(var_name, price)
			_refresh()
		)
		row.add_child(btn_all)

		_sell_rows.append({"var": var_name, "count": cl, "btn": btn, "btn_all": btn_all, "row": row})

	# Arbalet satis satiri (sahipse gorunur)
	var cb_row := HBoxContainer.new()
	cb_row.add_theme_constant_override("separation", 8)
	col.add_child(cb_row)
	var cb_ic := UIIcons.make_texture_rect("bow", Vector2(26, 26))
	cb_row.add_child(cb_ic)
	var cb_nl := Label.new()
	cb_nl.text = _tr("item.crossbow")
	cb_nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb_nl.add_theme_font_size_override("font_size", 15)
	cb_row.add_child(cb_nl)
	var cb_pl := Label.new()
	cb_pl.text = _tr("trade.crossbow_price") % CROSSBOW_PRICE
	cb_pl.custom_minimum_size = Vector2(52, 0)
	cb_pl.add_theme_font_size_override("font_size", 13)
	cb_pl.modulate = Color(1.0, 0.85, 0.3, 0.9)
	cb_row.add_child(cb_pl)
	var cb_btn := Button.new()
	cb_btn.text = _tr("trade.sell_btn")
	cb_btn.custom_minimum_size = Vector2(46, 0)
	cb_btn.pressed.connect(func() -> void:
		_sell_crossbow()
		_refresh()
	)
	cb_row.add_child(cb_btn)
	_sell_rows.append({"var": "_crossbow", "count": cb_btn, "btn": cb_btn})

	return col

func _build_buy_column() -> Control:
	var col := UITheme.vbox()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title := Label.new()
	title.text = _tr("trade.buy")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	col.add_child(title)

	_armor_status = Label.new()
	_armor_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_armor_status.add_theme_font_size_override("font_size", 13)
	_armor_status.modulate = Color(0.6, 0.85, 1.0)
	col.add_child(_armor_status)

	var icon_texture_armor = load("res://assets/bolt.svg")
	for item in BUY_ITEMS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)

		var ic := TextureRect.new()
		if icon_texture_armor:
			ic.texture = icon_texture_armor
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(64, 64)
		row.add_child(ic)

		var nl := Label.new()
		nl.text = _tr("trade.armor_desc") % [_tr("armor." + item.id), [15, 30, 45][item.level - 1]]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 15)
		row.add_child(nl)

		var price_l := Label.new()
		price_l.text = _tr("trade.price") % int(item.price)
		price_l.custom_minimum_size = Vector2(52, 0)
		price_l.add_theme_font_size_override("font_size", 13)
		price_l.modulate = Color(1.0, 0.85, 0.3, 0.9)
		row.add_child(price_l)

		var btn := Button.new()
		btn.text = _tr("trade.buy_btn")
		btn.custom_minimum_size = Vector2(46, 0)
		var lvl: int = item.level
		var price: int = item.price
		btn.pressed.connect(func() -> void:
			_buy_armor(lvl, price)
			_refresh()
		)
		row.add_child(btn)

		_buy_rows.append({"level": lvl, "btn": btn})

	# Nadir bolt cephanesi satin alimi
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	col.add_child(brow)

	var icon_texture_bolt = load("res://assets/bolt.svg")
	var bic := TextureRect.new()
	if icon_texture_bolt:
		bic.texture = icon_texture_bolt
	bic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bic.custom_minimum_size = Vector2(64, 64)
	brow.add_child(bic)

	var bnl := Label.new()
	bnl.text = _tr("trade.bolt_desc") % BOLT_BUNDLE
	bnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bnl.add_theme_font_size_override("font_size", 15)
	brow.add_child(bnl)

	var bpl := Label.new()
	bpl.text = _tr("trade.price") % BOLT_BUNDLE_PRICE
	bpl.custom_minimum_size = Vector2(52, 0)
	bpl.add_theme_font_size_override("font_size", 13)
	bpl.modulate = Color(1.0, 0.85, 0.3, 0.9)
	brow.add_child(bpl)

	_bolt_btn = Button.new()
	_bolt_btn.text = _tr("trade.buy_btn")
	_bolt_btn.custom_minimum_size = Vector2(46, 0)
	_bolt_btn.pressed.connect(func() -> void:
		_buy_bolts()
		_refresh()
	)
	brow.add_child(_bolt_btn)

	# Şehre özel erzak: adadan getirilen malların şehir karşılığı da satılır.
	for supply in SUPPLY_ITEMS:
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 8)
		col.add_child(srow)

		var sic := TextureRect.new()
		var supply_icon = load(str(supply.icon))
		if supply_icon:
			sic.texture = supply_icon
		sic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sic.custom_minimum_size = Vector2(64, 64)
		srow.add_child(sic)

		var snl := Label.new()
		snl.text = _tr("item." + str(supply.id))
		snl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		snl.add_theme_font_size_override("font_size", 15)
		srow.add_child(snl)

		var spl := Label.new()
		spl.text = _tr("trade.price") % int(supply.price)
		spl.custom_minimum_size = Vector2(52, 0)
		spl.add_theme_font_size_override("font_size", 13)
		spl.modulate = Color(1.0, 0.85, 0.3, 0.9)
		srow.add_child(spl)

		var sbtn := Button.new()
		sbtn.text = _tr("trade.buy_btn")
		sbtn.custom_minimum_size = Vector2(46, 0)
		var svar: String = supply.var
		var sprice: int = supply.price
		sbtn.pressed.connect(func() -> void:
			_buy_supply(svar, sprice)
			_refresh()
		)
		srow.add_child(sbtn)
		_buy_rows.append({"supply_var": svar, "supply_price": sprice, "btn": sbtn})

	# Silah yükseltmeleri: taş, ok ve arbalet hasarını kademeli artırır
	col.add_child(HSeparator.new())
	var utitle := Label.new()
	utitle.text = _tr("trade.upgrades")
	utitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	utitle.add_theme_font_size_override("font_size", 18)
	col.add_child(utitle)

	for w in [{"mode": 1, "icon": "stone"}, {"mode": 2, "icon": "bow"}, {"mode": 3, "icon": "bolt"}]:
		var urow := HBoxContainer.new()
		urow.add_theme_constant_override("separation", 8)
		col.add_child(urow)

		var uic := UIIcons.make_texture_rect(str(w.icon), Vector2(26, 26))
		urow.add_child(uic)

		var unl := Label.new()
		unl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		unl.add_theme_font_size_override("font_size", 15)
		urow.add_child(unl)

		var upl := Label.new()
		upl.custom_minimum_size = Vector2(52, 0)
		upl.add_theme_font_size_override("font_size", 13)
		upl.modulate = Color(1.0, 0.85, 0.3, 0.9)
		urow.add_child(upl)

		var ubtn := Button.new()
		ubtn.text = _tr("trade.buy_btn")
		ubtn.custom_minimum_size = Vector2(46, 0)
		var wmode: int = w.mode
		ubtn.pressed.connect(func() -> void:
			_buy_upgrade(wmode)
			_refresh()
		)
		urow.add_child(ubtn)

		_upgrade_rows.append({"mode": wmode, "name": unl, "price": upl, "btn": ubtn})

	# Ev gelişim satın alımı
	col.add_child(HSeparator.new())
	var htitle := Label.new()
	htitle.text = _tr("trade.house")
	htitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	htitle.add_theme_font_size_override("font_size", 18)
	col.add_child(htitle)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	col.add_child(hrow)

	var hic := TextureRect.new()
	var icon_texture_house = load("res://assets/coin.svg")
	if icon_texture_house:
		hic.texture = icon_texture_house
	hic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hic.custom_minimum_size = Vector2(64, 64)
	hrow.add_child(hic)

	_house_label = Label.new()
	_house_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_house_label.add_theme_font_size_override("font_size", 15)
	hrow.add_child(_house_label)

	var hprice_l := Label.new()
	hprice_l.name = "HousePrice"
	hprice_l.custom_minimum_size = Vector2(52, 0)
	hprice_l.add_theme_font_size_override("font_size", 13)
	hprice_l.modulate = Color(1.0, 0.85, 0.3, 0.9)
	hrow.add_child(hprice_l)

	_house_btn = Button.new()
	_house_btn.text = _tr("trade.buy_btn")
	_house_btn.custom_minimum_size = Vector2(46, 0)
	_house_btn.pressed.connect(func() -> void:
		_buy_house()
		_refresh()
	)
	hrow.add_child(_house_btn)

	return col

func _world_node() -> Node:
	if _player == null:
		return null
	var w := _player.get_parent()
	return w if w != null and "house_level" in w else null

func _buy_house() -> void:
	if _player == null:
		return
	var world := _world_node()
	if world == null:
		return
	var lvl := int(world.house_level)
	if lvl >= 3 or _player.money < int(world.HOUSE_UPGRADE_PRICES[lvl]):
		return
	_player.money = int(_player.money) - int(world.HOUSE_UPGRADE_PRICES[lvl])
	world.house_level = lvl + 1
	if world.has_method("_apply_house_level"):
		world._apply_house_level()
	SFX.play_2d(SFX.make_coin_sound())

func _sell_one(var_name: String, price: int) -> void:
	if _player == null:
		return
	if int(_player.get(var_name)) <= 0:
		return
	_player.set(var_name, int(_player.get(var_name)) - 1)
	_player.money = int(_player.money) + price
	_player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())

func _sell_all_of(var_name: String, price: int) -> void:
	if _player == null:
		return
	var n := int(_player.get(var_name))
	if n <= 0:
		return
	_player.set(var_name, 0)
	_player.money = int(_player.money) + n * price
	_player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())

func _sell_crossbow() -> void:
	if _player == null or not _player.has_crossbow:
		return
	_player.has_crossbow = false
	if _player.weapon_mode == 3:
		_player.weapon_mode = 2
	_player._sync_weapon_view()
	_player.money = int(_player.money) + CROSSBOW_PRICE
	_player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())

func _armor_can_buy(level: int) -> bool:
	if _player == null:
		return false
	# Zırh yoksa veya kırıldıysa (dayanıklılık 0) herhangi bir seviye zırh alınabilir.
	if float(_player.armor_durability) <= 0.0:
		return true
	return int(_player.armor_level) < level

func _buy_bolts() -> void:
	if _player == null:
		return
	if int(_player.money) < BOLT_BUNDLE_PRICE:
		return
	if _player.has_method("_has_bag_room") and not _player._has_bag_room("bolt_count", BOLT_BUNDLE):
		_player._show_toast(_tr("toast.bag_full"))
		return
	_player.money = int(_player.money) - BOLT_BUNDLE_PRICE
	_player.collect_bolt_reward(BOLT_BUNDLE)
	_player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())

func _weapon_item_key(mode: int) -> String:
	return "item.stone" if mode == 1 else ("item.arrow" if mode == 2 else "item.crossbow")

func _buy_upgrade(mode: int) -> void:
	if _player == null:
		return
	var lvl := int(_player.weapon_upgrade_level(mode))
	if lvl >= int(_player.WEAPON_UPGRADE_MAX):
		return
	if mode == 3 and not bool(_player.has_crossbow):
		return
	var price := int(_player.WEAPON_UPGRADE_PRICES[lvl])
	if int(_player.money) < price:
		return
	_player.money = int(_player.money) - price
	var key: String = _player.weapon_upgrade_key(mode)
	_player.weapon_upgrades[key] = lvl + 1
	SFX.play_2d(SFX.make_coin_sound())
	_player._show_toast(_tr("upgrade.got") % [_tr(_weapon_item_key(mode)), lvl + 1])

func _buy_supply(var_name: String, price: int) -> void:
	if _player == null:
		return
	if int(_player.money) < price:
		return
	if _player.has_method("_has_bag_room") and not _player._has_bag_room(var_name, 1):
		_player._show_toast(_tr("toast.bag_full"))
		return
	_player.money = int(_player.money) - price
	_player.set(var_name, int(_player.get(var_name)) + 1)
	_player._update_bag_ui()
	SFX.play_2d(SFX.make_coin_sound())

func _buy_armor(level: int, price: int) -> void:
	if _player == null:
		return
	if not _armor_can_buy(level):
		return
	if int(_player.money) < price:
		return
	_player.money = int(_player.money) - price
	_player.armor_level = level
	_player.armor_durability = 100.0
	if _player.has_method("_update_armor_ui"):
		_player._update_armor_ui()
	SFX.play_2d(SFX.make_coin_sound())

func _refresh() -> void:
	if _player == null:
		return
	if _money_label:
		_money_label.text = _tr("trade.money") % int(_player.money)
	for r in _sell_rows:
		var v: String = r.var
		if v == "_crossbow":
			r.btn.disabled = not _player.has_crossbow
		else:
			var n := int(_player.get(v))
			r.count.text = str(n)
			# Yalnizca elinde 1'den fazla adet olan esyalar satis listesinde gorunur.
			r.row.visible = n > 1
			r.btn.disabled = n <= 0
			if r.has("btn_all") and r.btn_all:
				r.btn_all.disabled = n <= 0
	for r in _buy_rows:
		if r.has("supply_var"):
			var svar: String = r.supply_var
			r.btn.disabled = int(_player.money) < int(r.supply_price) \
				or (_player.has_method("_has_bag_room") and not _player._has_bag_room(svar, 1))
		else:
			r.btn.disabled = not _armor_can_buy(int(r.level)) or int(_player.money) < _buy_price(int(r.level))
	if _bolt_btn:
		_bolt_btn.disabled = int(_player.money) < BOLT_BUNDLE_PRICE \
			or (_player.has_method("_has_bag_room") and not _player._has_bag_room("bolt_count", BOLT_BUNDLE))
	for r in _upgrade_rows:
		var mode: int = r.mode
		var lvl := int(_player.weapon_upgrade_level(mode))
		var maxed := lvl >= int(_player.WEAPON_UPGRADE_MAX)
		var price := int(_player.WEAPON_UPGRADE_PRICES[lvl]) if lvl < _player.WEAPON_UPGRADE_PRICES.size() else 0
		r.name.text = "%s  %s" % [_tr(_weapon_item_key(mode)), _tr("trade.upgrade_lv") % lvl]
		r.price.text = "MAX" if maxed else _tr("trade.price") % price
		r.btn.disabled = maxed or int(_player.money) < price or (mode == 3 and not bool(_player.has_crossbow))
	if _armor_status:
		var lvl := int(_player.armor_level)
		if lvl <= 0:
			_armor_status.text = _tr("trade.armor_status_none")
		else:
			var dur := int(float(_player.armor_durability))
			_armor_status.text = _tr("trade.armor_status") % [_tr("armor.armor%d" % lvl), dur, int(ARMOR_MAX_DURABILITY)]
	# Ev gelişim satırı durumu
	var world := _world_node()
	var hlvl := int(world.house_level) if world else 0
	if _house_label:
		if hlvl >= 3:
			_house_label.text = _tr("trade.house_max")
		else:
			_house_label.text = _tr("trade.house_lv%d" % (hlvl + 1))
	if _house_btn:
		var hprice := int(world.HOUSE_UPGRADE_PRICES[hlvl]) if world and hlvl < 3 else 0
		_house_price = hprice
		var hprice_l := _house_btn.get_parent().get_node_or_null("HousePrice") as Label
		if hprice_l:
			hprice_l.text = _tr("trade.house_price") % hprice if hlvl < 3 else "—"
		_house_btn.disabled = hlvl >= 3 or int(_player.money) < hprice
	if _player.has_method("refresh_hud"):
		_player.refresh_hud()

func _buy_price(level: int) -> int:
	for item in BUY_ITEMS:
		if int(item.level) == level:
			return int(item.price)
	return 0

func open(player: Node) -> void:
	if _open or player == null or player.get("in_drone") == true:
		return
	if get_tree().paused:
		return
	var inv := get_node_or_null("../InventoryUI")
	if inv and inv.has_method("is_open") and inv.is_open():
		return
	var su := get_node_or_null("../StorageUI")
	if su and su.has_method("is_open") and su.is_open():
		return
	_player = player
	_open = true
	_we_paused = true
	# Guncel dil ile yeniden kur (UI _ready'de bir kez yapildi)
	_build_ui()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)

func close() -> void:
	if not _open:
		return
	_open = false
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
