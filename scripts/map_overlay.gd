extends CanvasLayer

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")
## M tuşu: üstten görünüm haritası. Oyuncu konumu + turuncu POI işaretleri
## (çiftlik, Gül Ana, tüccar, portal). Kuzey haritanın üstüdür (-Z).

const MAP_HALF := 78.0   # haritanın kapsadığı yarı dünya genişliği
const MAP_PX := 440.0
const POI_COLOR := Color(1.0, 0.55, 0.1)

var world_half := MAP_HALF  # şehir gibi farklı dünyalar kendi yarı genişliğini verebilir
var _open := false
var _world: Node = null
var _player: Node3D = null
var _canvas: MapCanvas = null
var _markers: Array[Dictionary] = []

class MapCanvas:
	extends Control
	var world_half := 78.0
	var markers: Array = []
	var player: Node3D = null
	var filters: Dictionary = {}

	func _to_px(p: Vector3) -> Vector2:
		return Vector2(size.x * 0.5 + p.x / world_half * size.x * 0.5,
				size.y * 0.5 + p.z / world_half * size.y * 0.5)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Zemin + ızgara (her 25 dünya birimi)
		draw_rect(Rect2(0, 0, w, h), Color(0.09, 0.14, 0.09))
		var font := get_theme_default_font()
		var i := -world_half
		while i <= world_half:
			var px := w * 0.5 + i / world_half * w * 0.5
			draw_line(Vector2(px, 0), Vector2(px, h), Color(1, 1, 1, 0.05))
			draw_line(Vector2(0, px), Vector2(w, px), Color(1, 1, 1, 0.05))
			i += 25.0
		# Kuzey işareti
		draw_string(font, Vector2(w * 0.5 - 4.0, 14.0), "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.3))
		# POI işaretleri: renkli nokta + etiket (kategori filtreleri uygulanır)
		for m in markers:
			var kind := str(m.get("kind", "poi"))
			if kind != "poi" and not bool(filters.get(kind, true)):
				continue
			var pp: Vector2 = _to_px(m["pos"])
			if pp.x < -8.0 or pp.x > w + 8.0 or pp.y < -8.0 or pp.y > h + 8.0:
				continue
			draw_circle(pp, 4.5, m["color"])
			draw_arc(pp, 4.5, 0.0, TAU, 16, Color(0, 0, 0, 0.6), 1.0)
			var icon := str(m.get("icon", ""))
			var label := ("%s %s" % [icon, str(m["text"])]).strip_edges()
			draw_string(font, pp + Vector2(7.0, 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, m["color"])
		# Oyuncu: harita düzleminde ilerleme yönünü gösteren ok
		if player and is_instance_valid(player):
			var pp := _to_px(player.global_position)
			var fwd3 := -player.global_transform.basis.z
			fwd3.y = 0.0
			var fwd := Vector2(fwd3.x, fwd3.z)
			fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector2(0, -1)
			var tip := pp + fwd * 9.0
			var side := Vector2(-fwd.y, fwd.x) * 5.0
			var base := pp - fwd * 5.0
			draw_colored_polygon([tip, base + side, base - side], Color(0.35, 0.75, 1.0))
			draw_circle(pp, 2.5, Color(0.9, 0.95, 1.0))

func _ready() -> void:
	layer = 4
	visible = false
	_build_ui()
	_collect_markers.call_deferred()

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.13, 0.96)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var title := RichTextLabel.new()
	title.fit_content = true
	title.scroll_active = false
	UIIcons.set_rich_text(title, "🗺 %s  [%s]" % [_tr("map.title"), InputBindings.label_for("map")], 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	vb.add_child(title)

	# Kategori filtreleri: NPC / Görev / Kaynak (POI'ler her zaman görünür)
	var filter_row := HBoxContainer.new()
	filter_row.alignment = BoxContainer.ALIGNMENT_CENTER
	filter_row.add_theme_constant_override("separation", 10)
	for pair in [["npc", "map.filter_npc"], ["quest", "map.filter_quest"], ["resource", "map.filter_resource"]]:
		var kind := str(pair[0])
		var cb := CheckBox.new()
		cb.text = _tr(str(pair[1]))
		cb.button_pressed = bool(GameSettings.map_filters.get(kind, true))
		cb.toggled.connect(func(on: bool) -> void:
			GameSettings.map_filters[kind] = on
			if _canvas:
				_canvas.queue_redraw()
		)
		filter_row.add_child(cb)
	vb.add_child(filter_row)

	_canvas = MapCanvas.new()
	_canvas.world_half = MAP_HALF
	_canvas.custom_minimum_size = Vector2(MAP_PX, MAP_PX)
	_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(_canvas)

	var hint := Label.new()
	hint.text = _tr("map.hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.6)
	vb.add_child(hint)

func _collect_markers() -> void:
	_world = get_parent()
	if _world == null:
		return
	_player = _world.get_node_or_null("Player") as Node3D
	_markers.clear()
	if _world.has_method("map_markers"):
		# Dünya kendi POI listesini sağlıyorsa onu kullan (ör. şehir)
		for m in _world.map_markers():
			_markers.append(m)
	else:
		if "farm_center" in _world and _world.farm_center != Vector3.ZERO:
			_markers.append({"pos": _world.farm_center, "text": _tr("map.farm"), "color": POI_COLOR, "kind": "resource"})
		if "gul_pos" in _world and _world.gul_pos != Vector3.ZERO:
			_markers.append({"pos": _world.gul_pos, "text": _tr("map.gul"), "color": POI_COLOR, "kind": "npc"})
		var merchant := _world.get_node_or_null("Merchant") as Node3D
		if merchant:
			_markers.append({"pos": merchant.global_position, "text": _tr("map.merchant"), "color": POI_COLOR, "kind": "npc"})
		if "gul_portal" in _world and _world.gul_portal is Node3D:
			_markers.append({"pos": (_world.gul_portal as Node3D).global_position, "text": _tr("map.portal"), "color": POI_COLOR, "kind": "quest"})
	if _canvas:
		_canvas.markers = _markers
		_canvas.player = _player
		_canvas.world_half = world_half
		_canvas.filters = GameSettings.map_filters

func _any_ui_open() -> bool:
	for ui_name in ["InventoryUI", "StorageUI", "TradeUI", "GirlUI", "NpcDialog", "PhoneUI"]:
		var ui := get_node_or_null("../" + ui_name)
		if ui and ui.has_method("is_open") and ui.is_open():
			return true
	return false

func _set_open(on: bool) -> void:
	_open = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	var root := UIAnim.window_root(self)
	if on:
		visible = true
		UIAnim.pop_in(root, 0.15, 4.0)
	else:
		UIAnim.fade_out_then(root, func() -> void:
			visible = false
		)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		if InputBindings.event_is("map", event):
			if get_tree().paused or _any_ui_open():
				return
			_set_open(not _open)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if _open and event.keycode == KEY_ESCAPE:
			_set_open(false)
			get_viewport().set_input_as_handled()
			return
		if InputBindings.event_is("map", event):
			if get_tree().paused or _any_ui_open():
				return
			_set_open(not _open)
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	# Başka bir UI (menü, diyalog, envanter) oyunu duraklatırsa haritayı kapat;
	# fare moduna dokunma, duraklatan UI'ınki geçerli kalsın.
	if _open and get_tree().paused:
		_open = false
		visible = false
		return
	if _open and _canvas:
		_canvas.queue_redraw()
