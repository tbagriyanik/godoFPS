extends Node
## Dialogue Manager balonunu oyun akışına bağlar.
##
## - Oyunu duraklatır, fareyi serbest bırakır.
## - Diyalog bitince (DialogueManager.dialogue_ended) eski duruma döner.
## - Diyalog ifadelerinde oyuncunun özelliklerine erişebilmek için
##   oyuncu düğümünü ekstra durum (state) olarak geçirir.
## - on_ended callback'i diyalog bittiğinde çağrılır (ör. ticaret, seyahat gibi aksiyonlar için).
##
## Kullanım:
##   DialogueFlow.start_dialogue("res://dialogues/gul_ana.dialogue", "start", player)
##   DialogueFlow.start_dialogue("res://dialogues/merchant.dialogue", "start", player, [], func(): trade_ui.open())

const BALLOON_SCENE := "res://ui/dialogue_balloon.tscn"

var _balloon: Node = null
var _paused_by_us := false
var _previous_mouse_mode: int = Input.MOUSE_MODE_CAPTURED
var _on_ended: Callable = Callable()

func is_active() -> bool:
	return _balloon != null and is_instance_valid(_balloon)

func start_dialogue(resource_path: String, cue: String = "", player: Node = null, extra_states: Array = [], on_ended: Callable = Callable()) -> bool:
	if is_active():
		return false
	# Dialogue Manager kaynakları metin tabanlı olduğu için oyun diline göre
	# aynı akışın çevrilmiş kaynağını seç.
	if LanguageManager.lang == "en":
		var english_path := resource_path.replace(".dialogue", ".en.dialogue")
		if ResourceLoader.exists(english_path):
			resource_path = english_path
	if not ResourceLoader.exists(resource_path):
		push_error("DialogueFlow: diyalog dosyası bulunamadı: " + resource_path)
		return false
	var resource := load(resource_path)
	if resource == null:
		push_error("DialogueFlow: diyalog yüklenemedi: " + resource_path)
		return false

	var states: Array = []
	if player != null:
		states.append(player)
	states.append_array(extra_states)

	_on_ended = on_ended

	_previous_mouse_mode = Input.mouse_mode
	var balloon := DialogueManager.show_dialogue_balloon_scene(BALLOON_SCENE, resource, cue, states)
	if balloon == null:
		return false

	_balloon = balloon
	# Oyun duraklatılmış olsa da balonun yazma animasyonu ve tıklamaları çalışsın.
	balloon.process_mode = Node.PROCESS_MODE_ALWAYS
	if balloon is CanvasLayer:
		(balloon as CanvasLayer).layer = 60

	_paused_by_us = not get_tree().paused
	if _paused_by_us:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if not DialogueManager.dialogue_ended.is_connected(_on_dialogue_ended):
		DialogueManager.dialogue_ended.connect(_on_dialogue_ended, CONNECT_ONE_SHOT)
	return true

func _on_dialogue_ended(_resource: DialogueResource) -> void:
	_balloon = null
	if _paused_by_us:
		get_tree().paused = false
		_paused_by_us = false
	Input.mouse_mode = _previous_mouse_mode
	if _on_ended is Callable and _on_ended.is_valid():
		var callback = _on_ended
		_on_ended = Callable()
		callback.call_deferred()

## Diyalogi erken sonlandirir (ESC ile): balonu gizler, oyunu duraklatmadan
## cikar ve fareyi tekrar yakalar (FPS modu). _on_ended callback'i cagrilmaz.
func end_dialogue() -> void:
	_balloon = null
	if _paused_by_us:
		get_tree().paused = false
		_paused_by_us = false
	Input.mouse_mode = _previous_mouse_mode
