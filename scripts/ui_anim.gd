class_name UIAnim
extends RefCounted

## UI pencereleri için mikro animasyonlar: açılışta fade-in + hafif
## sarsıntı (titreşim), kapanışta fade-out. Tüm tween'ler control'ın
## "ui_anim_tweens" meta'sında izlenir; yeni animasyon eskisini öldürür.

static func _kill(control: Control) -> void:
	if control == null:
		return
	var tweens: Array = control.get_meta("ui_anim_tweens", [])
	for t in tweens:
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	control.set_meta("ui_anim_tweens", [])

static func _track(control: Control, tw: Tween) -> void:
	var tweens: Array = control.get_meta("ui_anim_tweens", [])
	tweens.append(tw)
	control.set_meta("ui_anim_tweens", tweens)
	tw.finished.connect(_on_tween_finished.bind(control, tw), CONNECT_ONE_SHOT)

static func _on_tween_finished(control: Control, tw: Tween) -> void:
	if not is_instance_valid(control):
		return
	var tweens: Array = control.get_meta("ui_anim_tweens", [])
	if tweens.has(tw):
		tweens.erase(tw)
		control.set_meta("ui_anim_tweens", tweens)

## Açılış: hızlı fade-in + isteğe bağlı sarsıntı. shake_amp=0 sarsıntıyı atlar.
static func pop_in(control: Control, fade_time: float = 0.15, shake_amp: float = 5.0, shake_time: float = 0.26) -> void:
	if control == null or not is_instance_valid(control):
		return
	_kill(control)
	control.modulate.a = 0.0
	var fade := control.create_tween()
	fade.tween_property(control, "modulate:a", 1.0, fade_time)
	_track(control, fade)
	if shake_amp > 0.01:
		shake(control, shake_amp, shake_time)

## Kapanış: fade-out; bitince on_done çağrılır ve alfa sıfırlanır.
static func fade_out_then(control: Control, on_done: Callable, fade_time: float = 0.12) -> void:
	if control == null or not is_instance_valid(control):
		if on_done.is_valid():
			on_done.call()
		return
	_kill(control)
	var tw := control.create_tween()
	tw.tween_property(control, "modulate:a", 0.0, fade_time)
	tw.tween_callback(func() -> void:
		if is_instance_valid(control):
			control.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
	)
	_track(control, tw)

## Sağdan sola kayarak açılış: kontrol dist kadar sağda başlar,
## yerine doğru kayar; hafif fade ile birlikte.
static func slide_in(control: Control, dist: float = 140.0, dur: float = 0.24) -> void:
	if control == null or not is_instance_valid(control):
		return
	_kill(control)
	var base := control.position
	control.position.x = base.x + dist
	control.modulate.a = 0.0
	var tw := control.create_tween()
	tw.set_parallel(true)
	tw.tween_property(control, "position:x", base.x, dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "modulate:a", 1.0, dur * 0.8)
	_track(control, tw)

## Sağa doğru kayarak kapanış: bitince konum ve alfa sıfırlanıp
## on_done çağrılır.
static func slide_out_then(control: Control, on_done: Callable, dist: float = 140.0, dur: float = 0.2) -> void:
	if control == null or not is_instance_valid(control):
		if on_done.is_valid():
			on_done.call()
		return
	_kill(control)
	var base := control.position
	var tw := control.create_tween()
	tw.set_parallel(true)
	tw.tween_property(control, "position:x", base.x + dist, dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(control, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(control):
			control.position.x = base.x
			control.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
	)
	_track(control, tw)

## Pencere kökünü bulur: CanvasLayer'ın doğrudan çocuk Control'ü.
## Ortak kalıp: ColorRect(dim) + CenterContainer/MarginContainer/panel.
## CenterContainer varsa o, yoksa ilk ColorRect olmayan Control döner.
static func window_root(layer: Node) -> Control:
	if layer == null:
		return null
	for ch in layer.get_children():
		if ch is CenterContainer:
			return ch
	for ch in layer.get_children():
		if ch is Control and not (ch is ColorRect):
			return ch
	return null

## Tek bir düğmeye basma mikro animasyonu: hafif küçülüp yaylanarak yerine döner.
static func attach_press_fx(button: Button) -> void:
	if button == null or button.has_meta("ui_anim_press"):
		return
	button.set_meta("ui_anim_press", true)
	button.button_down.connect(func() -> void:
		_press_punch(button)
	)

static func _press_punch(c: Control) -> void:
	if c == null or not is_instance_valid(c):
		return
	if c.pivot_offset == Vector2.ZERO:
		c.pivot_offset = c.size * 0.5
	c.scale = Vector2(0.92, 0.92)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Kök altındaki tüm Button'lara basma animasyonu bağlar.
## UI her yeniden kurulduğunda (build_ui) çağrılabilir; meta koruması
## çift bağlantıyı önler.
static func decorate_buttons(root: Node) -> void:
	if root == null:
		return
	if root is Button:
		attach_press_fx(root)
	for ch in root.get_children():
		decorate_buttons(ch)

## Tek başına sarsıntı: konumu sönümlenen jitter ile yatay kaydırır.
## NOT: mevcut animasyonları öldürmez; pop_in içinden çağrılır.
static func shake(control: Control, amp: float = 5.0, dur: float = 0.26) -> void:
	if control == null or not is_instance_valid(control) or amp <= 0.01:
		return
	var base := control.position
	var tw := control.create_tween()
	_track(control, tw)
	var half := 4
	var step_d := dur / float(half * 2 + 1)
	var sign := 1.0
	for i in half * 2:
		sign = -sign
		var k := 1.0 - float(i + 1) / float(half * 2 + 1)
		tw.tween_property(control, "position:x", base.x + sign * amp * k, step_d)
	tw.tween_property(control, "position:x", base.x, step_d)
