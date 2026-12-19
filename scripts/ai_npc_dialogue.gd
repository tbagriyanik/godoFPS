extends CanvasLayer
## Ollama ile isteğe bağlı Türkçe NPC sohbeti ve kalıcı kısa hafıza.

const MAX_MEMORY := 12

signal panel_closed

var _request: HTTPRequest
var _panel: PanelContainer
var _line: RichTextLabel
var _status_label: Label
var _help_button: Button
var _status_rows: VBoxContainer
var _text_input: LineEdit
var _suggestions_box: VBoxContainer
var _suggestion_buttons: Array[Button] = []
var _title: Label
var _npc_id := ""
var _personality := ""
var _memory: Dictionary = {}
var _message_log: Array[String] = []
var _last_prompt := ""
var _duplicate_retry_count := 0
var _loading := false
var _loading_time := 0.0
var _pending_player: Node
var _pending_npc: Node
var _was_paused := false
# Yaya gibi dinamik karakterler için isim/kişilik/cinsiyet; boşsa NPC_NAMES ve PERSONALITIES kullanılır.
var _persona: Dictionary = {}

# Oyuncunun düşük canlı NPC'ye verebileceği yiyecekler (öncelik sırasıyla) ve adları: [Türkçe, İngilizce].
const HELP_FOODS := ["apple", "potato", "corn", "milk"]
const HELP_FOOD_NAMES := {"apple": ["elma", "apple"], "potato": ["patates", "potato"], "corn": ["mısır", "corn"], "milk": ["süt", "milk"]}

const STORY_FLAGS := ["gul_story_seen", "greeted", "spider_quest_given", "spider_quest_done", "boss_unlocked", "boss_defeated", "eagle_unlocked", "eagle_defeated"]

const PERSONALITIES := {
	"gul_ana": "Gül Ana; köyün anne şefkatiyle konuşan, bilge, korumacı ve yaşlı bir köy kadınıdır. Oyuncuya çoğunlukla evladım, canım veya yavrum diye hitap eder; sıcak öğütler verir.",
	"sirin": "Şirin Dayı; neşeli, deneyimli ve maceracı yaşlı bir avcıdır. Oyuncuya evlat veya delikanlı diye hitap eder; avcılık benzetmeleri yapar ve ara sıra takılır.",
	"merchant": "Tacir Eren; hesabını bilen, pazarlıkçı ama yardımsever bir tüccardır. Oyuncuyla mal, fiyat ve kazanç üzerinden konuşur; ticari fırsatları öne çıkarır.",
	"seren": "Seren; meraklı, umutlu, cesur ve genç bir kızdır. Heyecanlı, samimi ve kısa konuşur; bazen şaşırır, sevinir veya soru sorar.",
	"city_return": "Şehir Görevlisi; sakin, resmi ve yol gösterici bir görevli kişidir. Net, ölçülü ve güven veren ifadeler kullanır; sokak ağzı veya aşırı samimi hitaplar kullanmaz.",
}

const PERSONALITIES_EN := {
	"gul_ana": "Granny Gul; a wise, protective old village woman who speaks with a mother's warmth. She calls the player dear or child and gives caring advice.",
	"sirin": "Uncle Sirin; a cheerful, experienced old hunter who likes adventure and gentle teasing. He calls the player child and uses hunting comparisons.",
	"merchant": "Merchant Eren; a practical, bargaining but helpful trader. He talks in terms of goods, prices and profit, and highlights useful deals.",
	"seren": "Seren; a curious, hopeful, brave young girl. She speaks warmly and excitedly in short sentences, sometimes sounding surprised or delighted.",
	"city_return": "The City Guide; a calm, formal and helpful official. They use clear, measured and reassuring language, never slang or excessive familiarity.",
}

const NPC_NAMES := {
	"gul_ana": {"tr": "Gül Ana", "en": "Granny Gul"},
	"sirin": {"tr": "Şirin Dayı", "en": "Uncle Sirin"},
	"merchant": {"tr": "Tacir Eren", "en": "Merchant Eren"},
	"seren": {"tr": "Seren", "en": "Seren"},
	"city_return": {"tr": "Şehir Görevlisi", "en": "City Guide"},
}

const ANIMAL_NAMES := {
	"rabbit": {"tr": "tavşan", "en": "rabbit"},
	"bird": {"tr": "kuş", "en": "bird"},
	"crab": {"tr": "yengeç", "en": "crab"},
	"squirrel": {"tr": "sincap", "en": "squirrel"},
	"snake": {"tr": "yılan", "en": "snake"},
	"duck": {"tr": "ördek", "en": "duck"},
	"cat": {"tr": "kedi", "en": "cat"},
	"dog": {"tr": "köpek", "en": "dog"},
	"seagull": {"tr": "martı", "en": "seagull"},
	"hedgehog": {"tr": "kirpi", "en": "hedgehog"},
	"sheep": {"tr": "koyun", "en": "sheep"},
	"wolf": {"tr": "kurt", "en": "wolf"},
	"wild_dog": {"tr": "yaban köpeği", "en": "wild dog"},
}

const NPC_MEMORY_KEYS := {
	"gul_ana": "gul_ana",
	"sirin": "sirin",
	"merchant": "merchant",
	"seren": "seren",
	"city_return": "city_return",
}

const SUGGESTED_QUESTIONS := {
	"gul_ana": ["Bu köyün en büyük derdi ne?", "Bana bir öğüt verir misin?", "Elma görevi hakkında ne biliyorsun?"],
	"sirin": ["Bu bölgede hangi tehlikeler var?", "Örümcekleri nasıl daha kolay avlarım?", "Bana bir av hikâyesi anlatır mısın?"],
	"merchant": ["Bugün ne satıyorsun?", "Paramı en iyi nasıl kullanırım?", "Şehirde nereden alışveriş yapabilirim?"],
	"seren": ["Burada yaşamayı nasıl buluyorsun?", "Benden ne yapmamı istersin?", "Kartaldan sonra ne oldu?"],
	"city_return": ["Şehre nasıl gidebilirim?", "Şehirde hangi görevler var?", "Bana yolculuk için ne önerirsin?"],
}

const SUGGESTED_QUESTIONS_EN := {
	"gul_ana": ["What is the village's biggest problem?", "Can you give me some advice?", "What do you know about the apple quest?"],
	"sirin": ["What dangers are in this area?", "How can I hunt spiders more easily?", "Can you tell me a hunting story?"],
	"merchant": ["What are you selling today?", "How should I spend my money?", "Where can I shop in the city?"],
	"seren": ["What is it like living here?", "What do you want me to do?", "What happened after the eagle?"],
	"city_return": ["How can I get to the city?", "What quests are available in the city?", "What do you recommend for the journey?"],
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	visible = false
	_request = HTTPRequest.new()
	# İlk model yüklemesi özellikle qwen3.5 gibi modellerde 12 saniyeyi aşabilir.
	_request.timeout = 60.0
	_request.process_mode = Node.PROCESS_MODE_ALWAYS
	_request.request_completed.connect(_on_request_completed)
	add_child(_request)

func _process(_delta: float) -> void:
	if visible and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if visible and _loading:
		_loading_time += _delta
		if _title:
			_title.text = _npc_display_name() + " " + _thinking_bubble()

func _ai_enabled() -> bool:
	GameSettings.ensure_loaded()
	# Otomatik modda yerel Ollama sohbeti kullanılır; yalnızca Kapalı modu
	# klasik görev diyaloglarına döner.
	return GameSettings.ai_available()

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _thinking_bubble() -> String:
	var frames := ["💭", "💭.", "💭..", "💭..."]
	return frames[int(_loading_time * 3.0) % frames.size()]

func is_text_input_focused() -> bool:
	return is_instance_valid(_text_input) and _text_input.has_focus()

func _response_language() -> String:
	return "Turkish" if LanguageManager.lang == "tr" else "English"

func _movement_history_context() -> String:
	if _pending_npc == null or not is_instance_valid(_pending_npc) \
			or not _pending_npc.has_method("movement_history_summary"):
		return ""
	var summary := str(_pending_npc.call("movement_history_summary"))
	if summary.is_empty():
		return ""
	if LanguageManager.lang == "tr":
		return "\n\nNPC'nin geçmiş hareket özeti: %s" % summary
	return "\n\nSummary of this NPC's past movements: %s" % summary

func _npc_display_name() -> String:
	if _persona.has("name"):
		return str(_persona.name)
	var language := "tr" if LanguageManager.lang == "tr" else "en"
	var names: Dictionary = NPC_NAMES.get(_npc_id, {})
	return str(names.get(language, _npc_id))

func start(npc_id: String, player: Node, npc: Node, opening: String = "", persona: Dictionary = {}) -> bool:
	if not _ai_enabled() or player == null or npc == null or _request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return false
	_npc_id = npc_id
	_persona = persona
	var personality_bank: Dictionary = PERSONALITIES if LanguageManager.lang == "tr" else PERSONALITIES_EN
	_personality = str(persona.get("personality", personality_bank.get(npc_id, "Dengeli ve yardımsever bir karakter." if LanguageManager.lang == "tr" else "A balanced and helpful character.")))
	_pending_player = player
	_pending_npc = npc
	_load_memory()
	_build_ui()
	visible = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_message_log.clear()
	if not opening.is_empty():
		_message_log.append(_tr("ai.npc") + ": " + opening)
	_refresh_messages()
	_text_input.call_deferred("grab_focus")
	return true

func _build_ui() -> void:
	for child in get_children():
		if child != _request:
			child.queue_free()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_CENTER)
	margin.grow_horizontal = Control.GROW_DIRECTION_BOTH
	margin.grow_vertical = Control.GROW_DIRECTION_BOTH
	margin.custom_minimum_size = Vector2(980, 540)
	add_child(margin)
	_panel = UITheme.panel()
	margin.add_child(_panel)
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", UITheme.SPACE_MD)
	_panel.add_child(columns)
	var panel_scroll := ScrollContainer.new()
	panel_scroll.custom_minimum_size = Vector2(650, 510)
	panel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	columns.add_child(panel_scroll)
	var box := UITheme.vbox()
	panel_scroll.add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_line = RichTextLabel.new()
	_line.bbcode_enabled = false
	_line.fit_content = false
	_line.custom_minimum_size = Vector2(580, 120)
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var message_scroll := ScrollContainer.new()
	message_scroll.custom_minimum_size = Vector2(600, 135)
	message_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	message_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	message_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	message_scroll.add_child(_line)
	box.add_child(message_scroll)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	box.add_child(_status_label)
	_text_input = LineEdit.new()
	_text_input.placeholder_text = _tr("ai.placeholder")
	_text_input.focus_mode = Control.FOCUS_ALL
	_text_input.editable = true
	_text_input.text_submitted.connect(_send)
	box.add_child(_text_input)
	var suggestions_label := Label.new()
	suggestions_label.text = _tr("ai.suggestions")
	suggestions_label.add_theme_font_size_override("font_size", 13)
	box.add_child(suggestions_label)
	_suggestions_box = UITheme.vbox(UITheme.SPACE_SM)
	_suggestions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var suggestions_scroll := ScrollContainer.new()
	suggestions_scroll.custom_minimum_size = Vector2(600, 112)
	suggestions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	suggestions_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	suggestions_scroll.add_child(_suggestions_box)
	box.add_child(suggestions_scroll)
	_build_suggestions()
	var actions := HBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", UITheme.SPACE_SM)
	box.add_child(actions)
	var reset := Button.new()
	reset.text = _tr("ai.reset")
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(_reset_chat)
	actions.add_child(reset)
	_help_button = Button.new()
	_help_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_button.pressed.connect(_on_help_pressed)
	actions.add_child(_help_button)
	var close := Button.new()
	close.text = _tr("ai.close")
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(close_dialogue)
	actions.add_child(close)
	_build_npc_status_panel(columns)
	_refresh_title()
	_refresh_help_button()

func _build_npc_status_panel(parent: HBoxContainer) -> void:
	var card := UITheme.panel()
	card.custom_minimum_size = Vector2(280, 0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var details := UITheme.vbox()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(details)
	var heading := Label.new()
	heading.text = "Kişi durumu" if LanguageManager.lang == "tr" else "Character status"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	details.add_child(heading)

	_status_rows = VBoxContainer.new()
	_status_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_status_rows)
	_refresh_status_rows()

func _refresh_status_rows() -> void:
	for child in _status_rows.get_children():
		_status_rows.remove_child(child)
		child.free()
	var data := _npc_status_data()
	_add_status_row(_status_rows, "Huy" if LanguageManager.lang == "tr" else "Temperament", str(data.get("personality", "")))
	_add_status_row(_status_rows, "Can" if LanguageManager.lang == "tr" else "Health", str(data.get("health", "")))
	_add_status_row(_status_rows, "Para" if LanguageManager.lang == "tr" else "Money", str(data.get("money", "")))
	_add_status_row(_status_rows, "Açlık" if LanguageManager.lang == "tr" else "Hunger", str(data.get("hunger", "")))
	_add_status_row(_status_rows, "Çanta" if LanguageManager.lang == "tr" else "Bag", str(data.get("bag", "")))
	_add_status_row(_status_rows, "Ruh hali" if LanguageManager.lang == "tr" else "Mood", str(data.get("mood", "")))
	_add_status_row(_status_rows, "Arkadaşlar" if LanguageManager.lang == "tr" else "Friends", str(data.get("friends", "")))
	_add_status_row(_status_rows, "İlişkiler" if LanguageManager.lang == "tr" else "Relationships", str(data.get("relationships", "")))

# Düşük canlı NPC'de "Yardım et" görünür; oyuncunun çantasından bir yiyecek verir.
func _refresh_help_button() -> void:
	if _help_button == null:
		return
	var needs_help := _pending_npc != null and is_instance_valid(_pending_npc) \
			and _pending_npc.has_method("needs_help") and bool(_pending_npc.call("needs_help"))
	_help_button.visible = needs_help
	_help_button.text = "Yardım et" if LanguageManager.lang == "tr" else "Help"
	_help_button.disabled = _player_help_food().is_empty()

func _player_help_food() -> String:
	if _pending_player == null or not is_instance_valid(_pending_player):
		return ""
	for food in HELP_FOODS:
		var count: Variant = _pending_player.get(food + "_count")
		if count != null and int(count) > 0:
			return food
	return ""

func _on_help_pressed() -> void:
	var food := _player_help_food()
	if food.is_empty() or _pending_npc == null or not _pending_npc.has_method("receive_help"):
		return
	_pending_player.set(food + "_count", int(_pending_player.get(food + "_count")) - 1)
	_pending_npc.call("receive_help", food)
	var food_name: String = HELP_FOOD_NAMES[food][0 if LanguageManager.lang == "tr" else 1]
	_status_label.text = ("Ona bir %s verdin." % food_name) if LanguageManager.lang == "tr" else ("You gave them a %s." % food_name)
	_refresh_status_rows()
	_refresh_help_button()

func _npc_status_data() -> Dictionary:
	if _pending_npc != null and is_instance_valid(_pending_npc) \
			and _pending_npc.has_method("dialogue_status"):
		var result: Variant = _pending_npc.call("dialogue_status")
		if result is Dictionary:
			return result
	var unknown := "Bilinmiyor" if LanguageManager.lang == "tr" else "Unknown"
	var not_tracked := "Takip edilmiyor" if LanguageManager.lang == "tr" else "Not tracked"
	var health: Variant = _pending_npc.get("health") if _pending_npc != null else null
	var money: Variant = _pending_npc.get("money") if _pending_npc != null else null
	return {
		"personality": _personality if not _personality.is_empty() else unknown,
		"health": str(health) if health != null else unknown,
		"money": str(money) if money != null else unknown,
		"mood": unknown,
		"friends": unknown,
		"relationships": not_tracked,
	}

func _add_status_row(parent: VBoxContainer, title: String, value: String) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 14)
	row.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.add_theme_font_size_override("font_size", 16)
	row.add_child(value_label)
	parent.add_child(row)

func _build_suggestions() -> void:
	_suggestion_buttons.clear()
	if _suggestions_box == null:
		return
	var question_bank: Dictionary = SUGGESTED_QUESTIONS if LanguageManager.lang == "tr" else SUGGESTED_QUESTIONS_EN
	var fallback := ["Bu bölgede bana nasıl yardımcı olabilirsin?", "Bu dünya hakkında ne biliyorsun?"] \
		if LanguageManager.lang == "tr" else ["How can you help me here?", "What do you know about this world?"]
	var questions: Array = question_bank.get(_npc_id, fallback)
	for question in questions:
		var button := Button.new()
		button.text = str(question)
		button.custom_minimum_size = Vector2(0, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_send.bind(str(question)))
		_suggestions_box.add_child(button)
		_suggestion_buttons.append(button)

func _set_suggestions_disabled(disabled: bool) -> void:
	for button in _suggestion_buttons:
		if is_instance_valid(button):
			button.disabled = disabled

func _reset_chat() -> void:
	if not visible:
		return
	if _request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_request.cancel_request()
		_loading = false
	var memory_key: String = NPC_MEMORY_KEYS.get(_npc_id, _npc_id)
	_memory[memory_key] = []
	_message_log.clear()
	_refresh_messages()
	_status_label.text = ""
	_save_memory()
	_set_suggestions_disabled(false)
	_text_input.clear()
	_text_input.call_deferred("grab_focus")

func _refresh_title() -> void:
	if _title:
		_title.text = _npc_display_name()

func _refresh_messages() -> void:
	if _line:
		_line.text = "\n".join(_message_log)

func _game_context() -> String:
	if _pending_player == null:
		return ""
	var is_turkish: bool = LanguageManager.lang == "tr"
	var context: String = "\nOyun durumu:\n" if is_turkish else "\nCurrent game state:\n"
	var inventory: Array[String] = []
	var inventory_items := [
		["meat_count", "Et", "Meat"],
		["cooked_meat_count", "Pişmiş et", "Cooked meat"],
		["dried_meat_count", "Kurutulmuş et", "Dried meat"],
		["fruit_count", "Meyve", "Fruit"],
		["apple_count", "Elma", "Apples"],
		["potato_count", "Patates", "Potatoes"],
		["corn_count", "Mısır", "Corn"],
		["milk_count", "Süt", "Milk"],
		["meal_count", "Yemek", "Meals"],
		["wood_count", "Odun", "Wood"],
		["stone_count", "Taş", "Stone"],
		["arrow_count", "Ok", "Arrows"],
		["bolt_count", "Bolt", "Bolts"],
		["venom_count", "Zehir", "Venom"],
		["money", "Para", "Money"],
	]
	for item in inventory_items:
		var value: Variant = _pending_player.get(item[0])
		if value != null and int(value) > 0:
			inventory.append("%s: %d" % [item[1] if is_turkish else item[2], int(value)])
	context += ("%s: %s\n" % ["Çanta" if is_turkish else "Bag", ", ".join(inventory)]) \
		if not inventory.is_empty() else ("%s: %s\n" % ["Çanta" if is_turkish else "Bag", "Boş" if is_turkish else "Empty"])
	var health: Variant = _pending_player.get("health")
	if health != null:
		context += "%s: %.0f\n" % ["Can" if is_turkish else "Health", float(health)]
	var weapon_name: String = str(_pending_player._weapon_name()) if _pending_player.has_method("_weapon_name") else ""
	if not weapon_name.is_empty():
		context += "%s: %s\n" % ["Kuşanılan silah" if is_turkish else "Equipped weapon", weapon_name]
	var armor_level := clampi(int(_pending_player.get("armor_level")), 0, 3)
	var armor_names := ["Zırh yok", "Deri zırh", "Demir zırh", "Efsanevi zırh"] \
		if is_turkish else ["No armor", "Leather armor", "Iron armor", "Legendary armor"]
	context += "%s: %s\n" % ["Zırh" if is_turkish else "Armor", armor_names[armor_level]]
	var world := _pending_player.get_parent()
	if world != null:
		var day: Variant = world.get("day_count")
		if day != null:
			context += "%s: %d\n" % ["Gün" if is_turkish else "Day", int(day)]
		var time_value: Variant = world.get("time_of_day")
		if time_value != null:
			var total_minutes := int(float(time_value) * 24.0 * 60.0) % (24 * 60)
			var hour := total_minutes / 60
			var minute := total_minutes % 60
			var sun_height := sin((float(time_value) - 0.25) * TAU)
			var period := "gece" if sun_height < -0.05 else "gündüz"
			if sun_height >= -0.05 and sun_height < 0.15:
				period = "şafak/akşam"
			if not is_turkish:
				period = "night" if sun_height < -0.05 else "day"
				if sun_height >= -0.05 and sun_height < 0.15:
					period = "dawn/dusk"
			context += "%s: %02d:%02d (%s)\n" % [
				"Saat" if is_turkish else "Time", hour, minute, period
			]
		var rain_enabled: Variant = world.get("rain_enabled")
		if rain_enabled != null:
			context += "%s: %s\n" % [
				"Hava" if is_turkish else "Weather",
				"Yağmurlu" if is_turkish and rain_enabled else "Açık" if is_turkish else "Rainy" if rain_enabled else "Clear"
			]
		var player_level: Variant = world.get("player_level")
		if player_level != null:
			context += "%s: %d\n" % ["Oyuncu seviyesi" if is_turkish else "Player level", int(player_level)]
		var quest: Variant = world.get("current_quest")
		if quest != null and not str(quest).is_empty():
			context += "%s: %s\n" % ["Görev" if is_turkish else "Quest", str(quest)]
	var other_npcs: Array[String] = []
	if world != null:
		for npc_name in ["GulAna", "CaveNPC", "Merchant", "GirlNPC", "CityReturnNPC"]:
			var other: Node = world.get_node_or_null(npc_name)
			if other != null and other != _pending_npc:
				other_npcs.append(npc_name)
	context += ("%s: %s\n" % ["Diğer karakterler" if is_turkish else "Other NPCs", ", ".join(other_npcs)]) \
		if not other_npcs.is_empty() else ("%s\n" % ["Diğer karakter yok" if is_turkish else "No other NPCs nearby"])
	var story: Array[String] = []
	for flag in STORY_FLAGS:
		if _state_value(flag):
			story.append(flag)
	context += "%s: %s\n" % ["Hikâye durumu" if is_turkish else "Story progress", ", ".join(story) if not story.is_empty() else ("Henüz yok" if is_turkish else "None yet")]
	return context

func _state_value(key: String) -> Variant:
	var world: Node = _pending_player.get_parent() if _pending_player != null else null
	for source in [_pending_npc, _pending_player, world]:
		if source is Node:
			var value: Variant = source.get(key)
			if value != null:
				return value
	return null

func _nearby_animals_context() -> String:
	var origin := _pending_npc as Node3D
	var counts: Dictionary = {}
	for animal in get_tree().get_nodes_in_group("animals"):
		if not animal is Node3D or not is_instance_valid(animal):
			continue
		if animal.get("is_meat") or not (animal as Node3D).visible:
			continue
		if origin != null and origin.global_position.distance_to((animal as Node3D).global_position) > 60.0:
			continue
		var animal_type := str(animal.get("animal_type"))
		if not ANIMAL_NAMES.has(animal_type):
			continue
		counts[animal_type] = int(counts.get(animal_type, 0)) + 1
	var language := "tr" if LanguageManager.lang == "tr" else "en"
	var entries: Array[String] = []
	for animal_type in counts:
		var names: Dictionary = ANIMAL_NAMES[animal_type]
		entries.append("%s (%d)" % [names[language], counts[animal_type]])
	entries.sort()
	if entries.is_empty():
		return "\nÇevrede canlı hayvan görünmüyor.\n" if language == "tr" else "\nNo live animals are currently nearby.\n"
	return ("\nÇevrede gerçekten bulunan canlı hayvanlar: " if language == "tr" else "\nLive animals actually nearby: ") \
		+ ", ".join(entries) + ".\n"

func _speak_answer(text: String) -> void:
	var voices: Array = DisplayServer.tts_get_voices()
	if voices.is_empty():
		push_warning("AI NPC seslendirmesi kullanılamıyor: sistemde kullanılabilir TTS sesi yok.")
		return
	var lang_code := "tr" if LanguageManager.lang == "tr" else "en"
	var voice_id := pick_voice_id(voices, lang_code, bool(_persona.get("female", _npc_is_female(_npc_id))))
	if voice_id.is_empty():
		push_warning("AI NPC seslendirmesi kullanılamıyor: uygun TTS sesi bulunamadı.")
		return
	DisplayServer.tts_speak(text, voice_id)

# Cinsiyet bilgisi sistemde standart olmadığı için ses adına göre eşleşme yapılır.
static func pick_voice_id(voices: Array, lang_code: String, female: bool) -> String:
	var fallback := ""
	var lang_match := ""
	var gender_fallback := ""
	var language_voices: Array[String] = []
	for voice in voices:
		var voice_name := str(voice.get("name", "")).to_lower()
		var voice_language := str(voice.get("language", "")).to_lower().replace("_", "-")
		var is_lang := voice_language == lang_code or voice_language.begins_with(lang_code + "-")
		var voice_id := str(voice.get("id", ""))
		if fallback.is_empty():
			fallback = voice_id
		var is_female_voice := voice_name.contains("female") or voice_name.contains("kadın") or voice_name.contains("zira") or voice_name.contains("aylin") or voice_name.contains("samantha")
		var is_male_voice := voice_name.contains("male") or voice_name.contains("erkek") or voice_name.contains("david") or voice_name.contains("tolga") or voice_name.contains("mark")
		var gender := str(voice.get("gender", "")).to_lower()
		is_female_voice = is_female_voice or gender == "female" or gender == "f"
		is_male_voice = is_male_voice or gender == "male" or gender == "m"
		if gender_fallback.is_empty() and ((female and is_female_voice) or (not female and is_male_voice)):
			gender_fallback = voice_id
		if not is_lang:
			continue
		language_voices.append(voice_id)
		if lang_match.is_empty():
			lang_match = voice_id
		if (female and is_female_voice) or (not female and is_male_voice):
			return voice_id
	if not gender_fallback.is_empty():
		return gender_fallback
	return lang_match if not lang_match.is_empty() else fallback

static func _npc_is_female(npc_id: String) -> bool:
	return npc_id == "gul_ana" or npc_id == "seren"

func _send(text: String) -> void:
	if text.strip_edges().is_empty() or _loading or _request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_text_input.clear()
	_message_log.append(_tr("ai.you") + ": " + text.strip_edges())
	_refresh_messages()
	_loading = true
	_loading_time = 0.0
	_status_label.text = ""
	_set_suggestions_disabled(true)
	var memory_key: String = NPC_MEMORY_KEYS.get(_npc_id, _npc_id)
	var history: Array = _memory.get(memory_key, [])
	history.append({"role": "user", "content": text})
	var npc_name := _npc_display_name()
	if not _persona.is_empty():
		# Yayalar kendilerini gerçek bir insan sanır; oyun/karakter/NPC kavramı bilinmez.
		var human_prompt := "Sen gerçek bir insansın, adın " + npc_name + ". " + _personality \
			+ " Oyun, karakter, NPC, yapay zekâ veya senaryo olduğunu asla bilmezsin ve bunlardan bahsetmezsin. " \
			+ "Kendini normal bir şehir sakini olarak düşün ve konuş. " \
			+ "Önceki konuşmaları hatırla ve tutarlı cevap ver. Her zaman son mesaja özel cevap ver. " \
			+ "Yakında bir kedi veya köpek varsa sevebilirsin; bir insan yakınında bir hayvan varsa durup sevilmeyi bekleyebilir. " \
			+ "Başka kişilerin kişiliğini veya anılarını kullanma. "
		if LanguageManager.lang == "tr":
			human_prompt += "Sadece Türkçe, doğal ve en fazla iki kısa cümleyle cevap ver. Gerçekleri uydurma. Yalnızca geçerli JSON döndür: {\"answer\":\"kısa cevap\"}."
		else:
			human_prompt += "Answer only in English, naturally and in at most two short sentences. Do not invent facts. Return only valid JSON: {\"answer\":\"short answer\"}."
		human_prompt += "\nKonuşma geçmişi:\n" if LanguageManager.lang == "tr" else "\nConversation history:\n"
		human_prompt += _nearby_animals_context()
		for item in history:
			var human_speaker := ("Karşındaki" if LanguageManager.lang == "tr" else "Other") \
				if item.get("role", "") == "user" else npc_name
			human_prompt += human_speaker + ": " + str(item.get("content", "")) + "\n"
		human_prompt += _movement_history_context()
		human_prompt += ("\nSon mesaja özel yeni cevap üret.\n" if LanguageManager.lang == "tr" \
			else "\nProduce a new answer specifically for the latest message.\n") + npc_name + ":"
		_send_prompt(human_prompt, memory_key, history)
		return
	var prompt := "KİMLİK KURALI: Sen yalnızca " + npc_name + " karakterisin. " + _personality \
		+ " Bu rolü asla bırakma ve genel amaçlı bir yapay zekâ, anlatıcı veya asistan gibi konuşma. " \
		+ "Oyuncuyla yapılan önceki konuşmaları hatırla ve tutarlı cevap ver. " \
		+ "Her zaman geçmişteki son Oyuncu mesajına özel cevap ver; hazır soruların her birini ayrı soru kabul et. " \
		+ "Önceki NPC cevabını aynen tekrarlama, aynı genel cevabı farklı sorulara verme. " \
		+ "Başka NPC'lerin kişiliğini veya anılarını kullanma. " \
		+ "Oyun durumundaki hikâye ilerlemesine uy; görev, eşya, ödül veya para verme, hikâyeyi atlama veya değiştirme. " \
		+ ("Hikâye ilerlemesi ve görevler için oyuncuyu ilgili karaktere yönlendirebilirsin. " if LanguageManager.lang == "tr" else "For story progress and quests, you may point the player to the relevant character. ")
	if LanguageManager.lang == "tr":
		prompt += "Sadece Türkçe, doğal ve en fazla iki kısa cümleyle cevap ver. Gerçekleri uydurma. "
		prompt += "Yalnızca geçerli JSON döndür: {\"answer\":\"kısa cevap\"}."
	else:
		prompt += "Answer only in English, naturally and in at most two short sentences. Do not invent facts. "
		prompt += "Return only valid JSON: {\"answer\":\"short answer\"}."
	prompt += "\nKonuşma geçmişi:\n" if LanguageManager.lang == "tr" else "\nConversation history:\n"
	prompt += _game_context()
	prompt += _nearby_animals_context()
	for item in history:
		var speaker := ("Oyuncu" if LanguageManager.lang == "tr" else "Player") \
			if item.get("role", "") == "user" else npc_name
		prompt += speaker + ": " + str(item.get("content", "")) + "\n"
	prompt += _movement_history_context()
	prompt += ("\nSon Oyuncu mesajına özel yeni cevap üret.\n" if LanguageManager.lang == "tr" \
		else "\nProduce a new answer specifically for the latest Player message.\n") + npc_name + ":"
	_send_prompt(prompt, memory_key, history)

func _send_prompt(prompt: String, memory_key: String, history: Array) -> void:
	_last_prompt = prompt
	_duplicate_retry_count = 0
	var body := JSON.stringify({
		"model": GameSettings.ai_model,
		"prompt": prompt,
		"stream": false,
		"think": false,
		"format": "json",
		"options": {"num_predict": 96, "temperature": 0.7},
	})
	var err := _request.request(GameSettings.ai_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		GameSettings.mark_ai_connection_failed()
		_loading = false
		_status_label.text = _tr("ai.request_error") % err
		_set_suggestions_disabled(true)
		_text_input.editable = false
		return
	_memory[memory_key] = history
	_save_memory()

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not visible:
		return
	_loading = false
	_refresh_title()
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		GameSettings.mark_ai_connection_failed()
		var error_code := response_code if response_code > 0 else result
		_status_label.text = _tr("ai.response_error") % error_code
		_set_suggestions_disabled(true)
		_text_input.editable = false
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not parsed.has("response"):
		GameSettings.mark_ai_connection_failed()
		_status_label.text = _tr("ai.invalid_response")
		_set_suggestions_disabled(true)
		_text_input.editable = false
		return
	var answer := str(parsed.response).strip_edges()
	var structured = JSON.parse_string(answer)
	if structured is Dictionary and structured.has("answer"):
		answer = str(structured.answer).strip_edges()
	elif structured is Dictionary and structured.has("error"):
		answer = ""
	if answer.is_empty():
		GameSettings.mark_ai_connection_failed()
		_status_label.text = _tr("ai.empty_response")
		_set_suggestions_disabled(true)
		_text_input.editable = false
		return
	GameSettings.mark_ai_connection_restored()
	_text_input.editable = true
	var memory_key: String = NPC_MEMORY_KEYS.get(_npc_id, _npc_id)
	var history: Array = _memory.get(memory_key, [])
	var repeated_answer := false
	for item in history:
		if item.get("role", "") == "assistant" and str(item.get("content", "")).strip_edges() == answer:
			repeated_answer = true
			break
	if repeated_answer and _duplicate_retry_count == 0:
		_duplicate_retry_count = 1
		_loading_time = 0.0
		_status_label.text = ""
		var retry_prompt := _last_prompt + ("\nÖNEMLİ: Bu cevap daha önce verildi. Aynı cümleleri kullanmadan, son soruya farklı ve somut bir açıdan cevap ver.\n" \
			if LanguageManager.lang == "tr" else "\nIMPORTANT: This answer was already given. Answer the latest question from a different concrete angle without repeating it.\n")
		var retry_body := JSON.stringify({
			"model": GameSettings.ai_model,
			"prompt": retry_prompt,
			"stream": false,
			"think": false,
			"format": "json",
			"options": {"num_predict": 96, "temperature": 0.9},
		})
		var retry_err := _request.request(GameSettings.ai_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, retry_body)
		if retry_err == OK:
			return
		GameSettings.mark_ai_connection_failed()
		_status_label.text = _tr("ai.request_error") % retry_err
		_set_suggestions_disabled(true)
		_text_input.editable = false
		return
	_message_log.append(_tr("ai.npc") + ": " + answer)
	_refresh_messages()
	_status_label.text = ""
	if GameSettings.ai_tts_enabled:
		_speak_answer(answer)
	history.append({"role": "assistant", "content": answer})
	while history.size() > MAX_MEMORY:
		history.pop_front()
	_memory[memory_key] = history
	_save_memory()
	_set_suggestions_disabled(false)

func close_dialogue() -> void:
	DisplayServer.tts_stop()
	if _request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_request.cancel_request()
	_loading = false
	visible = false
	# Hikâye balonu hâlâ açıksa oyun duraklı ve fare görünür kalmalı.
	get_tree().paused = _was_paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if DialogueFlow.is_active() else Input.MOUSE_MODE_CAPTURED
	_pending_player = null
	_pending_npc = null
	_persona = {}
	panel_closed.emit()

func _input(event: InputEvent) -> void:
	# GUI girdisinden önce çalışır; yazı alanı odaktayken de ESC paneli kapatır.
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_dialogue()
		get_viewport().set_input_as_handled()

func _shortcut_input(event: InputEvent) -> void:
	if not visible or _text_input == null or not _text_input.has_focus():
		return
	# Yazı alanında I, Tab ve diğer oyun girişleri oyuncuya ulaşmasın.
	if event is InputEventKey and event.pressed and event.keycode != KEY_ESCAPE:
		get_viewport().set_input_as_handled()

func _load_memory() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK:
		var memory_key: String = NPC_MEMORY_KEYS.get(_npc_id, _npc_id)
		var value = cfg.get_value("npc_memory", memory_key, [])
		if value is Array:
			var valid_history: Array = []
			for item in value:
				if item is Dictionary and item.has("role") and item.has("content"):
					valid_history.append({
						"role": str(item.role),
						"content": str(item.content),
					})
			while valid_history.size() > MAX_MEMORY:
				valid_history.pop_front()
			_memory[memory_key] = valid_history

func _save_memory() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	var memory_key: String = NPC_MEMORY_KEYS.get(_npc_id, _npc_id)
	cfg.set_value("npc_memory", memory_key, _memory.get(memory_key, []))
	var err := cfg.save("user://save.cfg")
	if err != OK:
		push_error("AI NPC hafızası kaydedilemedi: %s" % err)
