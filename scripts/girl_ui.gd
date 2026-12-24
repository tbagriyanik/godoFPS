extends CanvasLayer
## Küçük Kız diyalog penceresi: sağlık hediyesi al / yiyecek hediye et.
## Kıza bakıp E'ye basınca açılır; açıkken oyun duraklar.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var _open := false
var _we_paused := false
var _player: Node = null
var _girl: Node = null

var _line_label: RichTextLabel = null
var _health_btn: Button = null
var _food_btn: Button = null
var _food_name_label: Label = null
var _override_line := ""

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 3
	visible = false

func is_open() -> bool:
	return _open

func _refresh_ui_texts() -> void:
	if _open:
		_build_ui()
		_refresh()

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	_line_label = null
	_health_btn = null
	_food_btn = null
	_food_name_label = null

	# Alttan hafif yükseltilmiş diyalog kutusu (tam ekran karartma yok)
	var anchor := MarginContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.add_theme_constant_override("margin_left", UITheme.EDGE_MARGIN)
	anchor.add_theme_constant_override("margin_right", UITheme.EDGE_MARGIN)
	anchor.offset_top = -270
	anchor.offset_bottom = -90
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_SHRINK_END
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := UITheme.vbox()
	panel.add_child(vbox)

	# İsim rozeti: pembe hap içinde "🎀 Seren"
	var badge := PanelContainer.new()
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(1.0, 0.78, 0.87, 0.95)
	badge_style.set_corner_radius_all(8)
	badge_style.content_margin_left = 14.0
	badge_style.content_margin_right = 14.0
	badge_style.content_margin_top = 3.0
	badge_style.content_margin_bottom = 3.0
	badge.add_theme_stylebox_override("panel", badge_style)
	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 6)
	var name_icon := UIIcons.make_texture_rect("gift", Vector2(18, 18))
	name_row.add_child(name_icon)
	var name_label := Label.new()
	name_label.text = _tr("girl.name")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", Color(0.4, 0.12, 0.25))
	name_row.add_child(name_label)
	badge.add_child(name_row)
	var badge_center := CenterContainer.new()
	badge_center.add_child(badge)
	vbox.add_child(badge_center)

	_line_label = RichTextLabel.new()
	_line_label.fit_content = true
	_line_label.scroll_active = false
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.custom_minimum_size = Vector2(520, 0)
	_line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_line_label)

	vbox.add_child(HSeparator.new())

	var btn_row := UITheme.hbox(UITheme.SPACE_SM)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	_health_btn = Button.new()
	UIIcons.set_button_text(_health_btn, _tr("girl.health_gift"))
	_health_btn.custom_minimum_size = Vector2(165, 0)
	_health_btn.pressed.connect(_on_health_gift)
	btn_row.add_child(_health_btn)

	var food_col := VBoxContainer.new()
	food_col.add_theme_constant_override("separation", 2)
	btn_row.add_child(food_col)

	_food_btn = Button.new()
	UIIcons.set_button_text(_food_btn, _tr("girl.food_gift"))
	_food_btn.custom_minimum_size = Vector2(140, 0)
	_food_btn.pressed.connect(_on_food_gift)
	food_col.add_child(_food_btn)

	_food_name_label = Label.new()
	_food_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_food_name_label.add_theme_font_size_override("font_size", 12)
	_food_name_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85, 0.9))
	food_col.add_child(_food_name_label)

	var chat_btn := Button.new()
	UIIcons.set_button_text(chat_btn, _tr("girl.chat_btn"))
	chat_btn.custom_minimum_size = Vector2(80, 0)
	chat_btn.pressed.connect(_on_chat)
	btn_row.add_child(chat_btn)

	var quest_btn := Button.new()
	UIIcons.set_button_text(quest_btn, _tr("girl.quest_btn"))
	quest_btn.custom_minimum_size = Vector2(90, 0)
	quest_btn.pressed.connect(_on_quest)
	btn_row.add_child(quest_btn)

	var close_btn := Button.new()
	UIIcons.set_button_text(close_btn, _tr("inv.close"))
	close_btn.custom_minimum_size = Vector2(80, 0)
	close_btn.pressed.connect(close)
	btn_row.add_child(close_btn)
	UIAnim.decorate_buttons(self)

func open(player: Node, girl: Node) -> void:
	if _open or player == null or girl == null:
		return
	if player.get("in_drone") == true:
		return
	if get_tree().paused:
		return
	var inv := get_node_or_null("../InventoryUI")
	if inv and inv.has_method("is_open") and inv.is_open():
		return
	var su := get_node_or_null("../StorageUI")
	if su and su.has_method("is_open") and su.is_open():
		return
	var tu := get_node_or_null("../TradeUI")
	if tu and tu.has_method("is_open") and tu.is_open():
		return
	_player = player
	_girl = girl
	_override_line = ""
	_build_ui()
	_open = true
	_we_paused = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)
	_refresh()
	if _girl.has_method("mark_greeted"):
		_girl.mark_greeted()

func close() -> void:
	if not _open:
		return
	_open = false
	_player = null
	_girl = null
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh() -> void:
	if _girl == null:
		return
	if _line_label:
		UIIcons.set_rich_text(_line_label, _override_line if _override_line != "" \
			else (_girl.dialog_line() if _girl.has_method("dialog_line") else ""), 15)
	if _health_btn and _girl.has_method("can_health_gift"):
		_health_btn.disabled = not _girl.can_health_gift(_player)
	if _food_btn:
		var food_ok := false
		if _girl.has_method("can_food_gift"):
			food_ok = _girl.can_food_gift(_player)
		elif _girl.has_method("has_food_gift"):
			food_ok = _girl.has_food_gift(_player)
		_food_btn.disabled = not food_ok
	if _food_name_label and _girl.has_method("food_gift_name"):
		var fname: String = _girl.food_gift_name(_player)
		_food_name_label.text = fname if fname != "" else "—"

func _set_line(text: String) -> void:
	_override_line = text
	if _line_label:
		UIIcons.set_rich_text(_line_label, text, 15)

func _on_health_gift() -> void:
	if _girl == null or _player == null:
		return
	if _girl.has_method("give_health_gift") and _girl.give_health_gift(_player):
		_set_line(_tr("girl.health_done"))
	_refresh()

func _on_food_gift() -> void:
	if _girl == null or _player == null:
		return
	if _girl.has_method("give_food_gift") and _girl.give_food_gift(_player):
		if _girl.has_method("gift_thanks_line"):
			_set_line(_girl.gift_thanks_line())
	_refresh()

func _on_chat() -> void:
	if _girl == null:
		return
	if _girl.has_method("next_chat_line"):
		_set_line(_girl.next_chat_line())

func _on_quest() -> void:
	var w := get_parent()
	if w and w.has_method("_seren_quest_result"):
		_set_line(w._seren_quest_result())

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
