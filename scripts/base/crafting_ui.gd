extends CanvasLayer
## Üretim arayüzü: bir üretim istasyonunun (çalışma masası, fırın, demirci)
## tarifelerini listeler ve craft işlemini gerçekleştirir.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UITheme := preload("res://scripts/ui_theme.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")

var _open := false
var _category: String = ""
var _station: Node = null
var _player: Node = null
var _base: BaseBuilding = null

var _recipe_buttons: Array = []
var _info_label: Label = null
var _scroll: ScrollContainer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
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
	panel.custom_minimum_size = Vector2(520, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := UITheme.vbox()
	panel.add_child(vbox)

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, LanguageManager.t("craft.panel_title"), 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_info_label = Label.new()
	_info_label.text = ""
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.add_theme_font_size_override("font_size", 14)
	_info_label.modulate = Color(1.0, 1.0, 1.0, 0.7)
	vbox.add_child(_info_label)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 300)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll)

	var list_vbox := UITheme.vbox()
	list_vbox.add_theme_constant_override("separation", 6)
	_scroll.add_child(list_vbox)

	var close_btn := Button.new()
	UIIcons.set_button_text(close_btn, "Kapat")
	close_btn.custom_minimum_size = Vector2(0, 36)
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.pressed.connect(close)
	vbox.add_child(close_btn)
	UIAnim.decorate_buttons(self)

func _tr(key: String) -> String:
	return LanguageManager.t(key)

## category: "workbench", "furnace", "blacksmith"; station: düğüm referansı.
func open(category: String, station: Node) -> void:
	if _open:
		close()
		open(category, station)
		return
	_category = category
	_station = station
	var world := get_tree().current_scene
	_player = world.get_node_or_null("Player") if world else null
	# BaseBuilding RefCounted olarak WorldGen üzerinde tutulur; düğüm değildir.
	_base = world.get("base_building") if world else null
	_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)
	_refresh()

func close() -> void:
	if not _open:
		return
	_open = false
	_category = ""
	_station = null
	_player = null
	_base = null
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		if not _open:
			visible = false
	)
	if get_tree():
		get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh() -> void:
	var list: Node = _scroll.get_child(0) if _scroll.get_child_count() > 0 else null
	if list == null:
		return
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	_recipe_buttons.clear()

	var cat_label := Label.new()
	cat_label.text = _tr("craft.category." + _category) if _category != "" else _tr("craft.station")
	cat_label.add_theme_font_size_override("font_size", 16)
	cat_label.modulate = Color(0.9, 0.95, 1.0)
	list.add_child(cat_label)

	var recipes: Array = []
	if _base and _base.has_method("get_available_recipes"):
		recipes = _base.get_available_recipes(_category)

	if recipes.is_empty():
		var empty := Label.new()
		empty.text = _tr("craft.no_recipes")
		empty.modulate = Color(1.0, 1.0, 1.0, 0.5)
		list.add_child(empty)
	else:
		for rid in recipes:
			_add_recipe_row(list, rid)

	var hint := Label.new()
	hint.text = _tr("craft.hint")
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1.0, 1.0, 1.0, 0.5)
	list.add_child(hint)

	_update_info()

func _add_recipe_row(list: Node, rid: String) -> void:
	var base := _base
	var rdef := {}
	if base and base.has_method("get_recipe_def"):
		rdef = base.get_recipe_def(rid)
	else:
		rdef = {}

	var name_key: String = str(rdef.get("name_key", rid))
	var cost: Dictionary = rdef.get("cost", {})
	var unlock: Dictionary = rdef.get("unlock", {})

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	row.add_child(icon)

	var name := Label.new()
	name.text = _tr(name_key)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.add_theme_font_size_override("font_size", 15)
	row.add_child(name)

	# Maliyet metni
	var cost_parts: Array = []
	var affordable := true
	for key in cost.keys():
		var need := int(cost[key])
		var have := 0
		if base and base.has_method("resource_amount"):
			have = int(base.resource_amount(str(key)))
		elif _player:
			var kv = _player.get(key)
			have = int(kv if kv != null else 0)
		if have < need:
			affordable = false
		cost_parts.append(_tr("res." + key) + ": " + str(have) + "/" + str(need))
	var cost_label := Label.new()
	cost_label.text = "  " + ", ".join(cost_parts)
	cost_label.add_theme_font_size_override("font_size", 13)
	cost_label.modulate = Color(1.0, 1.0, 1.0, 0.7) if affordable else Color(1.0, 0.4, 0.4, 0.8)
	row.add_child(cost_label)

	# Kilit durumu
	var locked := false
	if base and base.has_method("_is_recipe_unlocked"):
		locked = not base._is_recipe_unlocked(rid)
	var lock_label := Label.new()
	lock_label.text = "🔒" if locked else ""
	lock_label.add_theme_font_size_override("font_size", 16)
	row.add_child(lock_label)

	var btn := Button.new()
	btn.text = LanguageManager.t("craft.button")
	btn.custom_minimum_size = Vector2(70, 0)
	btn.disabled = not affordable or locked
	btn.pressed.connect(func() -> void:
		if base and base.has_method("craft_recipe"):
			base.craft_recipe(rid, _station)
		_refresh()
	)
	row.add_child(btn)

	_recipe_buttons.append({"btn": btn, "rid": rid})

func _update_info() -> void:
	if _info_label == null:
		return
	var level := 0
	if _base != null and "base_level" in _base:
		level = int(_base.base_level)
	_info_label.text = _tr("craft.base_level") % str(level)

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
