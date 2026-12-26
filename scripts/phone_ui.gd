extends CanvasLayer
## Evdeki telefon: rehberdeki kişilerle sohbet. AI açıksa Ollama ile yanıt verir,
## kapalıysa hazır sorulara önceden yazılmış cevaplar döner. Geçmiş save.cfg'de tutulur.

const UIIcons := preload("res://scripts/ui_icons.gd")
const UIAnim := preload("res://scripts/ui_anim.gd")
const MAX_VISIBLE_MESSAGES := 10
const MAX_PROMPT_MESSAGES := 12
const NPC_MEMORY_SECTION := "npc_memory"
const LEGACY_HISTORY_SECTION := "phone_chat"

const CONTACTS := [
	{
		"id": "anne",
		"name": "Anne",
		"personality": {"tr": "Oyuncunun annesi. Şefkatli, endişeli ama destekleyici bir ev kadını; oyuncuya evladı gibi hitap eder, romantik bir dil kullanmaz.", "en": "The player's mother. A caring, slightly worried but supportive homemaker who speaks to the player as her child, never in a romantic way."},
		"quick": [
			{"q": {"tr": "Nasılsın anne?", "en": "How are you, Mom?"}, "a": {"tr": "İyiyim evladım. Yemeğini yedin mi? Sesin yorgun geliyor.", "en": "I'm fine, my child. Did you eat? You sound tired."}},
			{"q": {"tr": "Ne zaman eve döneceksin?", "en": "When will you come home?"}, "a": {"tr": "Hava kararmadan dönmeye bak. Dışarısı geceleri pek güvenli değil.", "en": "Please come back before dark. It isn't very safe outside at night."}},
		],
		"npc_type": "city_pedestrian",
		"npc_gender": "female",
		"profession": {"tr": "Ev Hanımı", "en": "Homemaker"},
	},
	{
		"id": "ahmet",
		"name": "Ahmet Abi",
		"personality": {"tr": "Neşeli, esprili bir komşu.", "en": "A cheerful, witty neighbor."},
		"quick": [
			{"q": {"tr": "Ne var ne yok Ahmet Abi?", "en": "What's new, Ahmet Abi?"}, "a": {"tr": "Ah evladım, her şey yolunda! Dün kıyıda dev gibi bir balık tuttum, kaçtı tabii ama hikâyesi güzel.", "en": "Ah, kid, all good! I caught a huge fish by the shore yesterday. It got away, of course, but what a story."}},
			{"q": {"tr": "Bana bir fıkra anlat.", "en": "Tell me a joke."}, "a": {"tr": "Adam sormuş: Tavuk neden yoldan karşıya geçmiş? Sen ona sor, ben balık tutuyorum!", "en": "Someone asked why the chicken crossed the road. Ask the chicken, I'm busy fishing!"}},
		],
		"npc_type": "city_pedestrian",
		"npc_gender": "male",
		"profession": {"tr": "Komşu", "en": "Neighbor"},
	},
	{
		"id": "deniz",
		"name": "Kaptan Deniz",
		"personality": {"tr": "Maceracı, uzak yerlerden haber getiren bir denizci.", "en": "An adventurous sailor who brings news from distant places."},
		"quick": [
			{"q": {"tr": "Denizde durum nasıl?", "en": "How are things at sea?"}, "a": {"tr": "Dalgalar bu sabah çok sertti. Kıyıdaki sisin içinde garip ışıklar gördüm, dikkatli ol.", "en": "The waves were rough this morning. I saw strange lights in the fog by the shore, so be careful."}},
			{"q": {"tr": "Bir macera önerir misin?", "en": "Can you suggest an adventure?"}, "a": {"tr": "Kıyıyı takip et, eski bir teknenin izi var. Kayalıklar kaygan, sağlam adım at.", "en": "Follow the shore, there are old boat tracks. The rocks are slippery, so step carefully."}},
		],
		"npc_type": "city_pedestrian",
		"npc_gender": "male",
		"profession": {"tr": "Denizci", "en": "Sailor"},
	},
	{
		"id": "leyla",
		"name": "Eczacı Leyla",
		"personality": {"tr": "Bilgili ve sakin, bitkiler ve sağlık hakkında öğütler veren biri.", "en": "A calm, knowledgeable person who gives advice about herbs and health."},
		"quick": [
			{"q": {"tr": "Bir şifa tarifi var mı?", "en": "Do you have a healing recipe?"}, "a": {"tr": "Papatya çayı sinirleri yatıştırır, biraz bal ekle. Yaraları da temiz tutmayı unutma.", "en": "Chamomile tea calms the nerves; add a little honey. And don't forget to keep wounds clean."}},
			{"q": {"tr": "Hastalıktan nasıl korunurum?", "en": "How can I avoid getting sick?"}, "a": {"tr": "Düzenli uyu, iyi beslen ve zehirli bitkilere dokunma. Küçük bir yara bile temizlenmeli.", "en": "Sleep well, eat well, and don't touch poisonous plants. Even small wounds should be cleaned."}},
		],
		"npc_type": "city_pedestrian",
		"npc_gender": "female",
		"profession": {"tr": "Eczacı", "en": "Pharmacist"},
	},
]

var _manager_request_id := ""
var _request_serial := 0
var _open := false
var _we_paused := false
var _player: Node = null
var _mode := "list"
var _contact_id := ""
var _pending_contact := ""
var _loading_time := 0.0
var _history: Dictionary = {}
var _title: Label
var _log_scroll: ScrollContainer
var _log_box: VBoxContainer
var _status: Label
var _input_field: LineEdit
var _send_button: Button
var _action_buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 71
	visible = false
	if not AIManager.request_finished.is_connected(_on_manager_request_finished):
		AIManager.request_finished.connect(_on_manager_request_finished)
	_build_ui()

func _process(delta: float) -> void:
	if not _open:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _pending_contact != "":
		_loading_time += delta
		_refresh_title()

func _input(event: InputEvent) -> void:
	if not InputBindings.event_is("phone", event):
		return
	# Sohbet alanında T yazılabilsin; panel diğer durumlarda T ile açılıp kapanır.
	if is_text_input_focused():
		return
	get_viewport().set_input_as_handled()
	if _open:
		close()
	else:
		var player := get_tree().get_first_node_in_group("player")
		if player == null:
			return
		# Mağara ve boss arenasinda telefon engelli: sessiz kalmak yerine sebebini soyle.
		if _open_blocked(player):
			if player.get("in_mine_mode") == true:
				player._show_toast(_tr("phone.blocked_mine"))
			else:
				player._show_toast(_tr("phone.blocked_arena"))
			return
		open(player)

func is_open() -> bool:
	return _open

func is_text_input_focused() -> bool:
	return is_instance_valid(_input_field) and _input_field.has_focus()

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _loc(data: Dictionary) -> String:
	return str(data.get("tr" if LanguageManager.lang == "tr" else "en", data.get("tr", "")))

func _ai_enabled() -> bool:
	GameSettings.ensure_loaded()
	return GameSettings.ai_available()

func _find_contact(contact_id: String) -> Dictionary:
	for contact in CONTACTS:
		if contact["id"] == contact_id:
			return contact
	return {}

func _refresh_ui_texts() -> void:
	_build_ui()

## Telefonun oyuncunun bulunduğu yerde açılıp açılamayacağını döndürür.
## Mağara (in_mine_mode) ve boss arena bölgeleri kapalıdır.
func _open_blocked(player: Node) -> bool:
	if player.get("in_mine_mode") == true:
		return true
	var world := get_tree().current_scene
	if world != null and world.has_method("is_position_in_arena") \
			and world.call("is_position_in_arena", player.global_position):
		return true
	return false

func open(player: Node) -> void:
	if _open or get_tree().paused or player == null or player.get("in_drone") == true:
		return
	if _open_blocked(player):
		return
	for ui_name in ["InventoryUI", "StorageUI", "TradeUI", "GirlUI", "NpcDialog"]:
		var ui := get_node_or_null("../" + ui_name)
		if ui and ui.has_method("is_open") and ui.is_open():
			return
	if DialogueFlow.is_active():
		return
	_player = player
	_open = true
	_mode = "list"
	_contact_id = ""
	_ensure_city_contacts()
	_load_history()
	_build_ui()
	visible = true
	_we_paused = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UIAnim.pop_in(UIAnim.window_root(self), 0.15, 4.0)

func close() -> void:
	if not _open:
		return
	if not _manager_request_id.is_empty():
		AIManager.cancel_request(_manager_request_id)
		_manager_request_id = ""
	_open = false
	_pending_contact = ""
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if DialogueFlow.is_active() else Input.MOUSE_MODE_CAPTURED
	_player = null
	UIAnim.fade_out_then(UIAnim.window_root(self), func() -> void:
		visible = false
	)

func _open_contact(contact_id: String) -> void:
	_ensure_city_contacts()
	_mode = "chat"
	_contact_id = contact_id
	_build_ui()

func _back_to_list() -> void:
	_mode = "list"
	_contact_id = ""
	_build_ui()

func _ensure_city_contacts() -> void:
	var city_world := _get_city_world()
	if city_world == null:
		return
	var city_npc: Variant = city_world.get("city_npc")
	if city_npc == null or not city_npc.has_method("ensure_phone_contact"):
		push_warning("Phone contacts could not be added: city NPC manager is unavailable.")
		# Sessiz kalmak yerine oyuncuya da göster: rehber boş görünebilir.
		if _player != null and _player.has_method("_show_toast"):
			_player.call("_show_toast", _tr("phone.contacts_failed"))
		return
	for index in CONTACTS.size():
		city_npc.call("ensure_phone_contact", CONTACTS[index], index)
	# UI oyun duraklatıldıktan sonra açılabileceği için yeni yayaların hareketini
	# görünür olduklarında sürdür; şehirde doğrudan bulunmaları için bu yeterli.

func _get_city_world() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	var root := tree.get_root()
	if root == null:
		return null
	return root.get_node_or_null("CityWorld") as Node3D

func _build_ui() -> void:
	_title = null
	_log_scroll = null
	_log_box = null
	_status = null
	_input_field = null
	_send_button = null
	_action_buttons.clear()
	for child in get_children():
		child.queue_free()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := UITheme.panel()
	panel.custom_minimum_size = Vector2(380, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)
	var box := UITheme.vbox()
	panel.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	if _mode == "chat":
		_build_chat(box)
	else:
		_build_list(box)
	UIAnim.decorate_buttons(self)
	_refresh_title()
	_refresh_messages()

func _build_list(box: VBoxContainer) -> void:
	for contact in CONTACTS:
		var button := Button.new()
		button.text = str(contact["name"])
		button.custom_minimum_size = Vector2(0, 40)
		button.pressed.connect(_open_contact.bind(str(contact["id"])))
		box.add_child(button)
		var description := Label.new()
		description.text = _loc(contact["personality"])
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.add_theme_font_size_override("font_size", 12)
		box.add_child(description)
	var close_button := Button.new()
	close_button.text = _tr("phone.close")
	close_button.pressed.connect(close)
	box.add_child(close_button)

func _build_chat(box: VBoxContainer) -> void:
	var back := Button.new()
	back.text = _tr("phone.back")
	back.pressed.connect(_back_to_list)
	box.add_child(back)

	_log_scroll = ScrollContainer.new()
	_log_scroll.custom_minimum_size = Vector2(340, 260)
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(_log_scroll)
	_log_box = UITheme.vbox(UITheme.SPACE_SM)
	_log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.add_child(_log_box)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 13)
	box.add_child(_status)

	var row := UITheme.hbox()
	box.add_child(row)
	_input_field = LineEdit.new()
	_input_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_field.add_theme_font_override("font", UITheme.chat_font())
	_input_field.focus_mode = Control.FOCUS_ALL
	_input_field.placeholder_text = _tr("phone.placeholder") if _ai_enabled() else _tr("phone.ai_off")
	_input_field.text_submitted.connect(_send)
	row.add_child(_input_field)
	_send_button = Button.new()
	_send_button.text = _tr("phone.send")
	_send_button.focus_mode = Control.FOCUS_NONE
	_send_button.pressed.connect(_on_send_pressed)
	row.add_child(_send_button)
	var quick_label := Label.new()
	quick_label.text = _tr("ai.suggestions")
	quick_label.add_theme_font_size_override("font_size", 13)
	box.add_child(quick_label)
	var contact := _find_contact(_contact_id)
	var quick: Array = contact.get("quick", [])
	for index in quick.size():
		var button := Button.new()
		button.text = _loc(quick[index]["q"])
		button.custom_minimum_size = Vector2(0, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_ask_quick.bind(index))
		box.add_child(button)
		_action_buttons.append(button)

	var close_button := Button.new()
	close_button.text = _tr("phone.close")
	close_button.pressed.connect(close)
	box.add_child(close_button)
	_update_controls()
	if is_instance_valid(_input_field) and _input_field.editable:
		_input_field.call_deferred("grab_focus")

func _refresh_title() -> void:
	if not is_instance_valid(_title):
		return
	if _mode == "chat":
		var contact_name := str(_find_contact(_contact_id).get("name", ""))
		var thinking := ""
		if _pending_contact == _contact_id:
			var frames := ["💭", "💭.", "💭..", "💭..."]
			thinking = " " + frames[int(_loading_time * 3.0) % frames.size()]
		_title.text = _tr("phone.title") + " • " + contact_name + thinking
	else:
		_title.text = _tr("phone.title") + " • " + _tr("phone.contacts")

func _refresh_messages() -> void:
	if not is_instance_valid(_log_box) or _contact_id.is_empty():
		return
	for child in _log_box.get_children():
		_log_box.remove_child(child)
		child.free()
	var contact := _find_contact(_contact_id)
	var messages: Array = _history.get(_contact_id, [])
	if messages.is_empty():
		var empty := Label.new()
		empty.text = _tr("phone.empty")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(0.6, 0.65, 0.72))
		_log_box.add_child(empty)
	else:
		var first_visible := maxi(0, messages.size() - MAX_VISIBLE_MESSAGES)
		var now := Time.get_unix_time_from_system()
		for index in range(first_visible, messages.size()):
			var message: Dictionary = messages[index]
			var is_user: bool = message["role"] == "user"
			var kind := "user" if is_user else ("fallback" if message.get("fallback", false) else "ai")
			var speaker: String = _tr("ai.you") if is_user else str(contact.get("name", ""))
			var ts_raw: Variant = message.get("timestamp", "")
			var ts_label := _format_relative_time(ts_raw, now)
			_log_box.add_child(UITheme.chat_bubble_row(is_user, kind, speaker, str(message["content"]), ts_label))
	_scroll_log_to_end.call_deferred()

func _scroll_log_to_end() -> void:
	if is_instance_valid(_log_scroll):
		_log_scroll.scroll_vertical = int(_log_scroll.get_v_scroll_bar().max_value)

func _set_status(text: String) -> void:
	if is_instance_valid(_status):
		_status.text = text

func _update_controls() -> void:
	var busy := _pending_contact != ""
	var ai_on := _ai_enabled()
	for button in _action_buttons:
		if is_instance_valid(button):
			button.disabled = busy or not ai_on
	if is_instance_valid(_send_button):
		_send_button.disabled = busy or not ai_on
	if is_instance_valid(_input_field):
		_input_field.editable = ai_on and not busy
		if _input_field.editable and _mode == "chat":
			_input_field.call_deferred("grab_focus")

func _on_send_pressed() -> void:
	if is_instance_valid(_input_field):
		_send(_input_field.text)

func _ask_quick(index: int) -> void:
	var contact := _find_contact(_contact_id)
	var quick: Array = contact.get("quick", [])
	if index < 0 or index >= quick.size():
		return
	var item: Dictionary = quick[index]
	if _ai_enabled():
		_send(_loc(item["q"]))
		return
	# AI kapalıyken hazır cevap doğrudan yazılır, istek atılmaz.
	_append_message(_contact_id, "user", _loc(item["q"]))
	_append_message(_contact_id, "assistant", _loc(item["a"]))
	_refresh_messages()

func _send(raw_text: String) -> void:
	var text := raw_text.strip_edges()
	if text.is_empty() or not _ai_enabled() or _pending_contact != "" or _contact_id.is_empty():
		return
	if not _pending_contact.is_empty():
		return
	var contact := _find_contact(_contact_id)
	if contact.is_empty():
		return
	if is_instance_valid(_input_field):
		_input_field.clear()
		_input_field.call_deferred("grab_focus")
	_append_message(_contact_id, "user", text)
	var messages: Array = _history.get(_contact_id, [])
	_pending_contact = _contact_id
	_loading_time = 0.0
	_set_status("")
	_refresh_messages()
	if is_instance_valid(_input_field) and _input_field.editable:
		_input_field.call_deferred("grab_focus")
	GameSettings.ensure_loaded()
	_request_serial += 1
	_manager_request_id = "phone:%s:%d:%d" % [_contact_id, get_instance_id(), _request_serial]
	# İlgili kişi dünyada bir yaya olarak varsa gerçek oyuncu-kişi mesafesi;
	# dünyada karşılığı olmayan tamamen uzaktan rehberlerde 0 (telefon her yerden çalışır).
	var contact_distance := 0.0
	var contact_node := _find_contact_node(str(contact["id"]))
	if contact_node != null and _player is Node3D:
		contact_distance = (_player as Node3D).global_position.distance_to(contact_node.global_position)
	var accepted: bool = AIManager.enqueue_request(_manager_request_id, _build_prompt(contact, messages), contact_distance, _fallback_reply(), "json")
	if not accepted and not _pending_contact.is_empty():
		_pending_contact = ""
		_refresh_title()
		_update_controls()

func _build_prompt(contact: Dictionary, messages: Array) -> String:
	var turkish: bool = LanguageManager.lang == "tr"
	var contact_name: String = str(contact["name"])
	var face_to_face := _is_contact_nearby(str(contact["id"]))
	var prompt := ""
	if turkish:
		prompt = "Sen oyuncuyla konuşan gerçek bir insansın. Adın: %s. Kişiliğin: %s " % [contact_name, _loc(contact["personality"])]
		prompt += "Oyun, oyun dünyası, yapay zekâ, NPC veya karakter gibi kavramlardan haberdar değilsin; asla söz etme. "
		if face_to_face:
			prompt += "Oyuncu şu anda şehirde yanında; yüz yüze konuşuyorsunuz. Onu uzakta veya telefonda sanma. "
		else:
			prompt += "Oyuncu şu anda fiziksel olarak yanında değil ve sana telefondan yazıyor. Uzak olduğunu bil ama tam konumunu tahmin etme; onu görüp duyuyormuş gibi davranma. "
		prompt += "Kısa ve doğal bir dille en fazla iki cümleyle cevap ver; arada emoji kullanabilirsin. Sıradan ve basmakalıp olma: kişiliğine uygun küçük bir ayrıntı, duygu veya canlı bir betimleme kat ama saçmalama; oyuncunun mesajına gerçekten karşılık ver, gerçekleri uydurma, eşya, para veya görev verme. "
		prompt += "Yalnızca geçerli JSON döndür: {\"answer\":\"kısa cevap\"}.\nMesajlaşma:\n"
	else:
		prompt = "You are a real person speaking with the player. Your name: %s. Personality: %s " % [contact_name, _loc(contact["personality"])]
		prompt += "You know nothing about games, game worlds, artificial intelligence, NPCs or characters; never mention them. "
		if face_to_face:
			prompt += "The player is beside you in the city and you are speaking face-to-face. Do not treat them as distant or on the phone. "
		else:
			prompt += "The player is not physically with you and is messaging you by phone. Know they are away, but do not guess their exact location or pretend you can see or hear them. "
		prompt += "Answer naturally and in at most two short sentences; you may use an emoji now and then. Do not be generic: add a small detail, feeling or lively description fitting your personality, but stay sane — really answer the player's message, do not invent facts or give items, money or quests. "
		prompt += "Return only valid JSON: {\"answer\":\"short answer\"}.\nMessages:\n"
	var start := maxi(0, messages.size() - MAX_PROMPT_MESSAGES)
	for index in range(start, messages.size()):
		var message: Dictionary = messages[index]
		var speaker: String
		if message["role"] == "user":
			speaker = "Oyuncu" if turkish else "Player"
		else:
			speaker = contact_name
		prompt += "%s: %s\n" % [speaker, str(message["content"])]
	var latest_message := str(messages.back().get("content", "")) if not messages.is_empty() else ""
	if turkish:
		prompt += "\nSon oyuncu mesajı: %s\nBu son mesaja doğrudan ve yeni bir cevap ver; önceki cevabı tekrarlama.\n" % latest_message
	else:
		prompt += "\nLatest player message: %s\nAnswer this latest message directly and newly; do not repeat the previous answer.\n" % latest_message
	prompt += contact_name + ":"
	return prompt

## Telefon rehberinin şehirdeki yaya karşılığını bulur; yoksa null.
func _find_contact_node(contact_id: String) -> Node3D:
	for pedestrian in get_tree().get_nodes_in_group("city_pedestrians"):
		if pedestrian is Node3D and str(pedestrian.get_meta("phone_contact_id", "")) == contact_id:
			return pedestrian
	return null

func _is_contact_nearby(contact_id: String) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var player_node := _player as Node3D
	if player_node == null:
		return false
	for pedestrian in get_tree().get_nodes_in_group("city_pedestrians"):
		if not pedestrian is Node3D or not pedestrian.is_visible_in_tree():
			continue
		if str(pedestrian.get_meta("phone_contact_id", "")) != contact_id:
			continue
		var distance_limit := 3.5
		var interact_distance: Variant = _player.get("interact_distance")
		if interact_distance is float or interact_distance is int:
			distance_limit = float(interact_distance)
		return player_node.global_position.distance_to(pedestrian.global_position) <= distance_limit
	return false

func _fallback_reply() -> String:
	return "Şu an cevap veremiyorum. Daha sonra yeniden yaz." if LanguageManager.lang == "tr" else "I can't answer right now. Please message again later."

func _on_manager_request_finished(request_id: String, ok: bool, response_text: String) -> void:
	if request_id != _manager_request_id:
		return
	var contact_id := _pending_contact
	_pending_contact = ""
	_manager_request_id = ""
	_refresh_title()
	if not _open or contact_id.is_empty():
		return
	var answer := ""
	var error_text := ""
	if not ok:
		GameSettings.mark_ai_connection_failed()
		answer = response_text.strip_edges()
		if answer.is_empty():
			answer = _fallback_reply()
	else:
		answer = response_text.strip_edges()
		var structured = JSON.parse_string(answer)
		if structured is Dictionary and structured.has("answer"):
			answer = str(structured.answer).strip_edges()
		elif structured is Dictionary and structured.has("error"):
			answer = ""
		if answer.is_empty():
			GameSettings.mark_ai_connection_failed()
			error_text = _tr("ai.empty_response")

	var viewing := _mode == "chat" and _contact_id == contact_id
	if answer.is_empty():
		if viewing:
			_set_status(error_text)
		_update_controls()
		return
	if ok:
		GameSettings.mark_ai_connection_restored()
	_append_message(contact_id, "assistant", answer, not ok)
	if viewing:
		_set_status("")
		_refresh_messages()
	_update_controls()
func _append_message(contact_id: String, role: String, content: String, fallback: bool = false) -> void:
	var messages: Array = _history.get(contact_id, [])
	messages.append({"role": role, "content": content, "fallback": fallback, "timestamp": Time.get_unix_time_from_system()})
	_history[contact_id] = messages
	_save_history()

func _shortcut_input(event: InputEvent) -> void:
	if not _open or not is_instance_valid(_input_field) or not _input_field.has_focus():
		return
	# Yazı alanındayken I, Tab ve diğer oyun girişleri oyuncuya ulaşmasın.
	if event is InputEventKey and event.pressed and event.keycode != KEY_ESCAPE:
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if _open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _load_history() -> void:
	_history.clear()
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") != OK:
		return
	var legacy_found := false
	for contact in CONTACTS:
		var contact_id: String = contact["id"]
		var memory_key := _contact_memory_key(contact_id)
		var shared_history: Variant = cfg.get_value(NPC_MEMORY_SECTION, memory_key, [])
		var legacy_history: Variant = cfg.get_value(LEGACY_HISTORY_SECTION, contact_id, [])
		var value: Array = []
		if shared_history is Array:
			value.append_array(shared_history)
		if legacy_history is Array:
			if not legacy_history.is_empty() or cfg.has_section_key(LEGACY_HISTORY_SECTION, contact_id):
				legacy_found = true
			var combined: Array = legacy_history.duplicate()
			combined.append_array(value)
			value = combined
		var valid_messages: Array = []
		for item in value:
			if item is Dictionary and item.has("role") and item.has("content"):
				valid_messages.append({
					"role": str(item.role),
					"content": str(item.content),
					"fallback": bool(item.get("fallback", false)),
					"timestamp": str(item.get("timestamp", ""))
				})
		_history[contact_id] = valid_messages
	if legacy_found:
		for contact_id in _history:
			cfg.set_value(NPC_MEMORY_SECTION, _contact_memory_key(str(contact_id)), _history[contact_id])
			cfg.erase_section_key(LEGACY_HISTORY_SECTION, str(contact_id))
		var err := cfg.save("user://save.cfg")
		if err != OK:
			push_error("Shared phone chat history could not be migrated: %s" % err)

func _save_history() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	for contact_id in _history:
		cfg.set_value(NPC_MEMORY_SECTION, _contact_memory_key(str(contact_id)), _history[contact_id])
	var err := cfg.save("user://save.cfg")
	if err != OK:
		push_error("Shared phone chat history could not be saved: %s" % err)

func _contact_memory_key(contact_id: String) -> String:
	return "city_pedestrian_%s" % contact_id

## Unix zaman damgasını insan okunabilir göreli zamanla gösterir:
## "az önce", "4 dakika önce", "1 gün önce", "2 ay önce". Çok eskiyse kısa tarih döner.
static func _format_relative_time(ts_raw: Variant, now: float) -> String:
	if ts_raw is int or ts_raw is float:
		var ts := float(ts_raw)
		if ts <= 0.0:
			return ""
		var diff := now - ts
		if diff < 60.0:
			return LanguageManager.t("chat.just_now")
		if diff < 3600.0:
			var m := int(diff / 60.0)
			return LanguageManager.t("chat.minutes_ago") % m
		if diff < 86400.0:
			var h := int(diff / 3600.0)
			return LanguageManager.t("chat.hours_ago") % h
		if diff < 604800.0:
			var d := int(diff / 86400.0)
			return LanguageManager.t("chat.days_ago") % d
		if diff < 2592000.0:
			var w := int(diff / 604800.0)
			return LanguageManager.t("chat.weeks_ago") % w
		var mo := int(diff / 2592000.0)
		return LanguageManager.t("chat.months_ago") % mo
	var s := str(ts_raw)
	if s.is_empty():
		return ""
	var parts := s.split(":")
	if parts.size() >= 2:
		return parts[0] + ":" + parts[1]
	return s
