extends CanvasLayer
## Hızlı eşya çarkı: "quick_wheel" tuşu (varsayılan G) basılı tutulunca ekran
## merkezinde yenilebilir eşyalar radyal menü olarak açılır. Fare yönüyle
## sektör seçilir; tuş bırakılınca seçili eşya kullanılır.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")
const RADIUS := 120.0
const INNER := 46.0
const DEADZONE := 34.0
const MAX_ITEMS := 8

var player: Node = null
var _open := false
var _was_down := false
var _entries: Array = []      # [{"var","kind","icon","count"}]
var _sel := -1
var _closing := false
var _cursor := Vector2.ZERO   # merkeze göre fare ofseti (captured modda birikir)
var _wheel: WheelDraw = null
var _dim: ColorRect = null

class WheelDraw:
	extends Control
	var wheel = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if wheel == null or not wheel._open:
			return
		var font := get_theme_default_font()
		var center := get_viewport_rect().size * 0.5
		var n: int = wheel._entries.size()
		if n == 0:
			return
		var step := TAU / n
		var radius: float = wheel.RADIUS
		var inner: float = wheel.INNER
		for i in n:
			var e: Dictionary = wheel._entries[i]
			var a0 := -PI * 0.5 - step * 0.5 + i * step
			var a1 := a0 + step
			var mid := (a0 + a1) * 0.5
			var sel: bool = i == wheel._sel
			var col := Color(0.25, 0.45, 0.75, 0.55)
			if sel:
				col = Color(0.95, 0.8, 0.25, 0.85)
			draw_arc(center, (radius + inner) * 0.5, a0, a1, 24, col, 14.0 if sel else 11.0, true)
			# Simge
			var tex: Texture2D = UIIcons.icon_texture(str(e.get("icon", ""))) if str(e.get("icon", "")) != "" else null
			if tex:
				var ts := Vector2(30, 30)
				var pos := center + Vector2(cos(mid), sin(mid)) * ((radius + inner) * 0.5) - ts * 0.5
				draw_texture_rect(tex, Rect2(pos, ts), false, Color(1, 1, 1, 1) if sel else Color(1, 1, 1, 0.8))
			# Adet / iptal etiketi
			var cnt := "×%d" % int(e.get("count", 0))
			if e.get("cancel", false):
				cnt = wheel._tr("cancel")
			var cpos := center + Vector2(cos(mid), sin(mid)) * (radius + 16.0)
			draw_string(font, cpos + Vector2(-10, 4), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9) if sel else Color(1, 1, 1, 0.65))
		# Merkez halkası
		draw_arc(center, inner * 0.55, 0, TAU, 32, Color(0.1, 0.12, 0.16, 0.7), 3.0, true)

func _ready() -> void:
	layer = 2
	visible = false
	player = get_parent()
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.5)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.modulate.a = 0.0
	add_child(_dim)
	_wheel = WheelDraw.new()
	_wheel.wheel = self
	add_child(_wheel)

func _tr(key: String) -> String:
	return LanguageManager.t(key)

## Çarkta listelenecek eşyalar: atanmış hızlı yuvalar önce, sonra genel sıra.
func _collect_entries() -> Array:
	var out: Array = []
	if player == null:
		return out
	var seen := {}
	# 4-9 arası atanmış slotlar sırasıyla
	for slot in range(4, 10):
		var v := ""
		for k in player.hotbar_assign.keys():
			if int(player.hotbar_assign[k]) == slot:
				v = str(k)
		if v != "" and int(player.get(v)) > 0 and player.HOTBAR_EDIBLE.has(v) and not seen.has(v):
			seen[v] = true
			out.append({"var": v, "kind": player.HOTBAR_EDIBLE[v], "icon": player.HOTBAR_ICONS.get(v, ""), "count": int(player.get(v))})
	# Kalan yenilebilirler
	for v in player.HOTBAR_FOOD_ORDER:
		if int(player.get(v)) > 0 and not seen.has(v):
			seen[v] = true
			out.append({"var": v, "kind": player.HOTBAR_EDIBLE.get(v, ""), "icon": player.HOTBAR_ICONS.get(v, ""), "count": int(player.get(v))})
		if out.size() >= MAX_ITEMS:
			break
	return out

func _open_wheel() -> void:
	_closing = false
	_entries = _collect_entries()
	# Son sektör her zaman "İptal": seçim yapılmadan kapatmak için.
	_entries.append({"var": "", "kind": "cancel", "icon": "cross", "count": 0, "cancel": true})
	_sel = -1
	_cursor = Vector2.ZERO
	_open = true
	visible = true
	if _wheel:
		UIAnim.pop_in(_wheel, 0.12, 6.0)
		_wheel.queue_redraw()
	if _dim:
		UIAnim.pop_in(_dim, 0.12, 0.0)

func _close_wheel(activate: bool) -> void:
	if not _open or _closing:
		return
	if activate and _sel >= 0 and _sel < _entries.size():
		var chosen: Dictionary = _entries[_sel]
		if not chosen.get("cancel", false):
			player._use_item_var(str(chosen.get("var", "")))
	_sel = -1
	# Fade-out bitene kadar _open=true kalır: son çizim soluklaşarak kaybolur.
	_closing = true
	if _dim:
		UIAnim.fade_out_then(_dim, func() -> void: pass)
	UIAnim.fade_out_then(_wheel, func() -> void:
		_open = false
		_closing = false
		visible = false
		_entries.clear()
		if _wheel:
			_wheel.queue_redraw()
	)

func _update_selection() -> void:
	if _cursor.length() < DEADZONE:
		_sel = -1
	else:
		var n: int = _entries.size()
		if n == 0:
			_sel = -1
		else:
			var ang := atan2(_cursor.y, _cursor.x) + PI * 0.5 + TAU / n * 0.5
			ang = fposmod(ang, TAU)
			_sel = int(ang / (TAU / n)) % n
	if _wheel:
		_wheel.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if _open and event is InputEventMouseMotion:
		_cursor += event.relative
		_update_selection()

func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.get("in_drone") == true:
		if _open:
			_close_wheel(false)
		_was_down = false
		return
	var down := InputBindings.is_pressed("quick_wheel")
	if down and not _was_down:
		_open_wheel()
		print("WHEELDBG open")
	elif not down and _was_down:
		_close_wheel(true)
		print("WHEELDBG close-release")
	_was_down = down
	# Envanter/menü açıkken çarkı kapat
	if _open:
		var inv := player.get_node_or_null("../InventoryUI")
		var menu := player.get_node_or_null("../Menu")
		var why := ""
		if get_tree().paused:
			why = "paused"
		elif inv and inv.get("_open") == true:
			why = "inv"
		elif menu and menu.visible:
			why = "menu"
		if why != "":
			print("WHEELDBG close-cond ", why)
			_close_wheel(false)
