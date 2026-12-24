extends CanvasLayer
## Genel NPC diyalog penceresi: başlık + konuşma satırı + seçenek butonları.
## Notice spam'i yerine oyuncuya seçenek hissi verir. Açıkken oyun duraklar.
##
## open(player, npc, title, line, options)
## options: Array of Dictionary:
##   {"text": String, "action": Callable (opsiyonel), "after_close": Callable (opsiyonel)}
## action dönüş değerleri:
##   String    -> konuşma satırını günceller, seçenekler korunur (ör. sohbet)
##   Dictionary-> {"line": String, "options": Array, "close": bool} kısmi güncelleme
##   "close" / null / diğer -> pencereyi kapatır (after_close varsa kapandıktan sonra çalışır)
## "Kapat" butonu her zaman otomatik eklenir.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var _open := false
var _we_paused := false
var _player: Node = null
var _npc: Node = null

var _title_label: RichTextLabel = null
var _line_label: RichTextLabel = null
var _options_box: VBoxContainer = null
var _options: Array = []

func _process(_delta: float) -> void:
	# Diyalog paneli açıkken imleci görünür tut.
	if _open and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
var _title := ""
var _line := ""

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

func _refresh() -> void:
	if _title_label:
		UIIcons.set_rich_text(_title_label, _title, 16)
	if _line_label:
		UIIcons.set_rich_text(_line_label, _line, 16)
	if _options_box:
		_set_options(_options)

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	_title_label = null
	_line_label = null
	_options_box = null

	# Alttan hafif yükseltilmiş diyalog kutusu (tam ekran karartma yok)
	var anchor := MarginContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.add_theme_constant_override("margin_left", UITheme.EDGE_MARGIN)
	anchor.add_theme_constant_override("margin_right", UITheme.EDGE_MARGIN)
	anchor.offset_top = -250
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

	_title_label = RichTextLabel.new()
	_title_label.fit_content = true
	_title_label.scroll_active = false
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_title_label)

	_line_label = RichTextLabel.new()
	_line_label.fit_content = true
	_line_label.scroll_active = false
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.custom_minimum_size = Vector2(520, 0)
	_line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_line_label)

	vbox.add_child(HSeparator.new())

	_options_box = UITheme.vbox(UITheme.SPACE_SM)
	_options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var options_scroll := ScrollContainer.new()
	options_scroll.name = "OptionsScroll"
	options_scroll.custom_minimum_size = Vector2(0, 96)
	options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(options_scroll)
	options_scroll.add_child(_options_box)

func open(player: Node, npc: Node, title: String, line: String, options: Array) -> void:
	if _open or player == null or npc == null:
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
	var gui := get_node_or_null("../GirlUI")
	if gui and gui.has_method("is_open") and gui.is_open():
		return
	_player = player
	_npc = npc
	_build_ui()
	_title = title
	_line = line
	UIIcons.set_rich_text(_title_label, title, 16)
	UIIcons.set_rich_text(_line_label, line, 16)
	_set_options(options)
	_open = true
	_we_paused = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)
	if _npc.has_method("mark_greeted"):
		_npc.mark_greeted()

func close() -> void:
	if not _open:
		return
	_open = false
	_player = null
	_npc = null
	_options = []
	_title = ""
	_line = ""
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _set_options(options: Array) -> void:
	_options = options.duplicate()
	if _options_box == null:
		return
	for c in _options_box.get_children():
		c.queue_free()
	for opt in _options:
		var b := Button.new()
		UIIcons.set_button_text(b, str(opt.get("text", "")))
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var o: Dictionary = opt
		b.pressed.connect(func() -> void: _press_option(o))
		_options_box.add_child(b)
	var close_btn := Button.new()
	UIIcons.set_button_text(close_btn, _tr("inv.close"))
	close_btn.custom_minimum_size = Vector2(0, 38)
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.pressed.connect(close)
	_options_box.add_child(close_btn)
	UIAnim.decorate_buttons(self)

func _press_option(opt: Dictionary) -> void:
	var res = null
	if opt.get("action") is Callable:
		res = opt.action.call()
	if res is String:
		_line = res
		if _line_label:
			UIIcons.set_rich_text(_line_label, res, 16)
		return
	if res is Dictionary:
		if res.has("line"):
			_line = str(res.line)
			if _line_label:
				UIIcons.set_rich_text(_line_label, _line, 16)
		if res.has("options"):
			_set_options(res.options)
		if bool(res.get("close", false)):
			_finish_close(opt)
		return
	_finish_close(opt)

func _finish_close(opt: Dictionary) -> void:
	var after = opt.get("after_close", Callable())
	close()
	if after is Callable and after.is_valid():
		after.call()

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
