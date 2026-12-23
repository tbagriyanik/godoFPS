extends DialogueManagerExampleBalloon
## Eklentinin örnek balonundan türetilmiş oyun balonu.
## Örnek balonun eklediği "bu bir örnek balondur" uyarısını kaldırır.
## Görsel düzen addon içindeki example_balloon.tscn'den kopyalanmıştır.

## Yazı yazma hızı (saniye/karakter). Varsayılan 0.02, burası 0.005 = 4x daha hızlı.
@export var typing_speed: float = 0.005
const UI_ICONS := preload("res://scripts/ui_icons.gd")

func _ready() -> void:
	super()
	dialogue_label.seconds_per_step = typing_speed
	_apply_subtitle_style()

## Altyazı/diyalog ayarları: yazı boyutu ve arka plan opaklığı.
## Her diyalog satırında yeniden uygulanır; ayarlar menüden değişince de geçerli olur.
func _apply_subtitle_style() -> void:
	GameSettings.ensure_loaded()
	if GameSettings.subtitle_size != 100.0:
		var fs := int(round(20.0 * clampf(GameSettings.subtitle_size, 50.0, 200.0) / 100.0))
		dialogue_label.add_theme_font_size_override("normal_font_size", fs)
	else:
		dialogue_label.remove_theme_font_size_override("normal_font_size")
	if GameSettings.subtitle_bg != 60.0:
		var pc := balloon.get_node_or_null("MarginContainer/PanelContainer") as PanelContainer
		if pc:
			var sb := pc.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			if sb:
				sb.bg_color.a = clampf(GameSettings.subtitle_bg / 100.0, 0.0, 1.0)
				pc.add_theme_stylebox_override("panel", sb)

func apply_dialogue_line() -> void:
	_apply_subtitle_style()
	super()
	if not responses_menu.child_entered_tree.is_connected(_set_response_icon):
		responses_menu.child_entered_tree.connect(_set_response_icon)
	for child in responses_menu.get_children():
		_set_response_icon(child)
	for child in balloon.get_children():
		if child is Button and child.disabled:
			child.queue_free()
	_strip_response_number_prefixes()

func _set_response_icon(node: Node) -> void:
	if not node is Button or not node.has_meta("response"):
		return
	var response: Variant = node.get_meta("response")
	if response == null:
		return
	var button := node as Button
	var response_text := str(response.text).to_lower()
	if "yapay zekâ ile konuş" in response_text or "talk with ai" in response_text:
		button.disabled = not DialogueFlow.ai_chat_available()
		if button.disabled:
			button.tooltip_text = LanguageManager.t("ai.disabled")
	var icon_info := UI_ICONS.split_leading_emoji(str(response.text))
	if icon_info.is_empty():
		return
	button.icon = UI_ICONS.icon_texture(str(icon_info.icon))
	button.text = button.text.replace(str(response.text), str(icon_info.text))
	_strip_response_number_prefix(button)

func _strip_response_number_prefixes() -> void:
	if not is_instance_valid(responses_menu):
		return
	for child: Node in responses_menu.get_children():
		if child is Button:
			_strip_response_number_prefix(child as Button)

func _strip_response_number_prefix(button: Button) -> void:
	var label := button.text
	var dot := label.find(". ")
	if dot <= 0 or dot > 3:
		return
	var prefix := label.substr(0, dot)
	if prefix.is_valid_int() and int(prefix) >= 10:
		button.text = label.substr(dot + 2)

func _input(event: InputEvent) -> void:
	# ESC ile diyalogu kapat ve FPS moda don. GUI girdisinden once calisir; boylece
	# daktilo sirasinda veya bekleme durumunda da kapanir. AI paneli aciksa ESC ona aittir.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if AINPCDialogue.visible:
			return
		get_viewport().set_input_as_handled()
		dialogue_line = null
		DialogueFlow.end_dialogue()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_UP or event.keycode == KEY_DOWN) \
			and not dialogue_label.is_typing and responses_menu.visible:
		var items := _get_navigable_response_items()
		if not items.is_empty():
			var current_index := -1
			for i in items.size():
				if items[i].has_focus():
					current_index = i
					break
			var direction := -1 if event.keycode == KEY_UP else 1
			var next_index := posmod(current_index + direction, items.size())
			items[next_index].grab_focus()
			get_viewport().set_input_as_handled()
			return
	# 1-9 tuslariyla yanit secimi
	if event is InputEventKey and event.pressed and not event.echo:
		if not dialogue_label.is_typing and responses_menu.visible:
			var key_index: int = -1
			if event.keycode >= KEY_1 and event.keycode <= KEY_9:
				key_index = event.keycode - KEY_1
			elif event.keycode == KEY_0:
				key_index = 9
			if key_index >= 0:
				# get_menu_items() pasif secenekleri atlar, ama onlar da numarali gosterilir.
				# Numara ile tus ayni listeden eslensin diye tum yanit dugmeleri kullanilir.
				var items: Array = _get_numbered_response_items()
				if key_index < items.size():
					var item: Control = items[key_index]
					var response: Variant = item.get_meta("response")
					if response != null and response.is_allowed and not item.disabled:
						get_viewport().set_input_as_handled()
						responses_menu.response_selected.emit(response)
						return
	# Enter veya Space ile sonraki diyalog satırına geç
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			if is_waiting_for_input and is_instance_valid(dialogue_line) and dialogue_line.responses.size() == 0:
				get_viewport().set_input_as_handled()
				next(dialogue_line.next_id)
				return
	super(event)

## Ekranda numara ile gosterilen tum yanit dugmeleri (kosulu saglanmayanlar dahil), ayni sirada.
func _get_numbered_response_items() -> Array:
	var items: Array = []
	for child: Node in responses_menu.get_children():
		if child.has_meta("response"):
			items.append(child)
	return items

func _get_navigable_response_items() -> Array[Control]:
	var items: Array[Control] = []
	for child: Node in responses_menu.get_children():
		if child is Control and child.has_meta("response") and not child.disabled and child.visible:
			items.append(child as Control)
	return items
