extends CanvasLayer
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Basit mobil dokunmatik kontroller.

@export var enabled := true

var _player: Node = null
var _look_touch_index := -1
var _move_touch_index := -1
var _move_center := Vector2.ZERO
var _move_radius := 70.0
var _joy_base: Control = null
var _joy_knob: Control = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	GameSettings.ensure_loaded()
	refresh_visibility()
	_build_ui()
	apply_scale()
	_find_player()

## Menüden ve ilk dokunmada görünürlüğü ayarlardan günceller.
func refresh_visibility() -> void:
	if not enabled:
		visible = false
		return
	match GameSettings.touch_controls:
		1:
			visible = true
		2:
			visible = false
		_:
			visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web")

## GameSettings.touch_scale'e göre joystick ve düğme boyutlarını yeniden hesaplar.
func apply_scale() -> void:
	var k := clampf(GameSettings.touch_scale / 100.0, 0.6, 1.6)
	_move_radius = 70.0 * k
	if _joy_base and _joy_base.has_meta("base_rect"):
		var r: Vector4 = _joy_base.get_meta("base_rect")
		# Sol-alt köşe sabit: sol ve alt kenar boşlukları korunur, boyut ölçeklenir.
		_joy_base.offset_left = r.x
		_joy_base.offset_right = r.x + (r.z - r.x) * k
		_joy_base.offset_bottom = r.w
		_joy_base.offset_top = r.w - (r.w - r.y) * k
	if _joy_knob:
		var kh := 28.0 * k
		_joy_knob.offset_left = -kh
		_joy_knob.offset_top = -kh
		_joy_knob.offset_right = kh
		_joy_knob.offset_bottom = kh
	for c in get_children():
		if c is Button and c.has_meta("base_rect"):
			var rb: Vector4 = c.get_meta("base_rect")
			# Sağ-alt köşe sabit: sağ ve alt kenar boşlukları korunur.
			c.offset_right = rb.z
			c.offset_bottom = rb.w
			c.offset_left = rb.z - (rb.z - rb.x) * k
			c.offset_top = rb.w - (rb.w - rb.y) * k
			c.add_theme_font_size_override("font_size", int(round(18.0 * clampf(k, 0.7, 1.5))))

func _find_player() -> void:
	var w := get_tree().current_scene
	if w == null:
		return
	_player = w.get_node_or_null("Player")

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	# Sol joystick alanı
	_joy_base = Panel.new()
	_joy_base.name = "JoyBase"
	_joy_base.anchor_left = 0.0
	_joy_base.anchor_top = 1.0
	_joy_base.anchor_right = 0.0
	_joy_base.anchor_bottom = 1.0
	_joy_base.offset_left = 40.0
	_joy_base.offset_top = -220.0
	_joy_base.offset_right = 200.0
	_joy_base.offset_bottom = -60.0
	_joy_base.set_meta("base_rect", Vector4(40.0, -220.0, 200.0, -60.0))
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(1,1,1,0.08)
	base_style.border_color = Color(1,1,1,0.25)
	base_style.set_border_width_all(2)
	base_style.corner_radius_top_left = 80
	base_style.corner_radius_top_right = 80
	base_style.corner_radius_bottom_left = 80
	base_style.corner_radius_bottom_right = 80
	_joy_base.add_theme_stylebox_override("panel", base_style)
	add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.name = "JoyKnob"
	_joy_knob.anchor_left = 0.5
	_joy_knob.anchor_top = 0.5
	_joy_knob.anchor_right = 0.5
	_joy_knob.anchor_bottom = 0.5
	_joy_knob.offset_left = -28.0
	_joy_knob.offset_top = -28.0
	_joy_knob.offset_right = 28.0
	_joy_knob.offset_bottom = 28.0
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(1,1,1,0.28)
	knob_style.corner_radius_top_left = 28
	knob_style.corner_radius_top_right = 28
	knob_style.corner_radius_bottom_left = 28
	knob_style.corner_radius_bottom_right = 28
	_joy_knob.add_theme_stylebox_override("panel", knob_style)
	_joy_base.add_child(_joy_knob)

	# Sağ taraf butonlar
	_make_button("BtnJump", "Zıpla", -220, -150, -120, -90, func(down): _set_jump(down))
	_make_button("BtnInteract", "E", -320, -150, -240, -90, func(down): _tap_action("interact", down))
	_make_button("BtnInv", "Çanta", -320, -240, -220, -180, func(down): _tap_action("inventory", down))
	_make_button("BtnFire", "Atış", -120, -250, -20, -170, func(down): _tap_fire(down))
	_make_button("BtnAim", "Nişan", -120, -340, -20, -270, func(down): _tap_aim(down))

	var hint := Label.new()
	hint.text = _tr("touch.hint")
	hint.anchor_left = 0.5
	hint.anchor_top = 1.0
	hint.anchor_right = 0.5
	hint.anchor_bottom = 1.0
	hint.offset_left = -140.0
	hint.offset_top = -40.0
	hint.offset_right = 140.0
	hint.offset_bottom = -10.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1,1,1,0.5)
	add_child(hint)

func _make_button(btn_name: String, text: String, ol: float, ot: float, orr: float, ob: float, cb: Callable) -> void:
	var b := Button.new()
	b.name = btn_name
	b.text = text
	b.anchor_left = 1.0
	b.anchor_top = 1.0
	b.anchor_right = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = ol
	b.offset_top = ot
	b.offset_right = orr
	b.offset_bottom = ob
	b.set_meta("base_rect", Vector4(ol, ot, orr, ob))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	# Yuvarlak köşeli, yarı saydam düğme stili
	var mk_style := func(bg: Color, border: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(2)
		s.set_corner_radius_all(36)
		s.content_margin_left = 8.0
		s.content_margin_right = 8.0
		return s
	b.add_theme_stylebox_override("normal", mk_style.call(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.35)))
	b.add_theme_stylebox_override("hover", mk_style.call(Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.5)))
	b.add_theme_stylebox_override("pressed", mk_style.call(Color(0.45, 0.75, 1.0, 0.4), Color(0.6, 0.85, 1.0, 0.8)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.button_down.connect(func(): cb.call(true))
	b.button_up.connect(func(): cb.call(false))
	add_child(b)

func _set_jump(down: bool) -> void:
	if _player == null:
		_find_player()
	if _player and "touch_jump" in _player:
		_player.touch_jump = down

func _tap_action(action: String, down: bool) -> void:
	if not down:
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)

func _tap_fire(down: bool) -> void:
	if _player == null:
		_find_player()
	if _player and _player.has_method("virtual_fire_down" if down else "virtual_fire_up"):
		_player.call("virtual_fire_down" if down else "virtual_fire_up")

func _tap_aim(down: bool) -> void:
	if _player == null:
		_find_player()
	if _player and _player.has_method("_virtual_secondary"):
		_player._virtual_secondary(down)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _player == null:
		_find_player()
	# Sağ yarı dokunma sürükleme = bakış
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var pos: Vector2 = t.position
		var vp: Vector2 = get_viewport().get_visible_rect().size
		if t.pressed:
			if pos.x < vp.x * 0.45 and pos.y > vp.y * 0.45:
				_move_touch_index = t.index
				_move_center = _joy_base.get_global_rect().get_center()
				_update_joystick(pos)
			elif pos.x >= vp.x * 0.45:
				# butonlar hariç bakış
				if not _is_over_button(pos):
					_look_touch_index = t.index
		else:
			if t.index == _move_touch_index:
				_move_touch_index = -1
				_reset_joystick()
			if t.index == _look_touch_index:
				_look_touch_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _move_touch_index:
			_update_joystick(d.position)
		elif d.index == _look_touch_index and _player and "touch_look" in _player:
			_player.touch_look += d.relative

func _is_over_button(pos: Vector2) -> bool:
	for c in get_children():
		if c is Button:
			if (c as Button).get_global_rect().has_point(pos):
				return true
	return false

func _update_joystick(pos: Vector2) -> void:
	if _player == null:
		return
	var delta_vec := pos - _move_center
	if delta_vec.length() > _move_radius:
		delta_vec = delta_vec.normalized() * _move_radius
	_joy_knob.position = (_joy_base.size * 0.5) + delta_vec - (_joy_knob.size * 0.5)
	var v := delta_vec / _move_radius
	# x sağ+, y ileri+ (ekranda yukarı negatif)
	if "touch_move" in _player:
		_player.touch_move = Vector2(v.x, -v.y)

func _reset_joystick() -> void:
	if _joy_knob and _joy_base:
		_joy_knob.position = (_joy_base.size * 0.5) - (_joy_knob.size * 0.5)
	if _player and "touch_move" in _player:
		_player.touch_move = Vector2.ZERO
