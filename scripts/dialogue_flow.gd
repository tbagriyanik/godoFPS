extends Node
## Dialogue Manager balonunu oyun akışına bağlar.
##
## - Oyunu duraklatır, fareyi serbest bırakır.
## - Diyalog bitince (DialogueManager.dialogue_ended) eski duruma döner.
## - Diyalog ifadelerinde oyuncunun özelliklerine erişebilmek için
##   oyuncu düğümünü ekstra durum (state) olarak geçirir.
## - on_ended callback'i diyalog bittiğinde çağrılır (ör. ticaret, seyahat gibi aksiyonlar için).
##
## AI sohbeti (Ollama) hikâye diyaloğunun yerine geçmez; diyalog menülerindeki
## "Yapay zekâ ile konuş" seçeneği open_ai_chat() ile AI panelini açar. Hikâye
## maddeleri, görev verme ve on_ended aksiyonları her modda klasik akışla çalışır.
##
## Kullanım:
##   DialogueFlow.start_dialogue("res://dialogues/gul_ana.dialogue", "start", player)
##   DialogueFlow.start_dialogue("res://dialogues/merchant.dialogue", "start", player, [], func(): trade_ui.open())

const BALLOON_SCENE := "res://ui/dialogue_balloon.tscn"

var _balloon: Node = null
var _paused_by_us := false
var _on_ended: Callable = Callable()
var _npc_id := ""
var _player: Node = null
var _npc: Node = null
var _npc_rotation_before := Vector3.ZERO
var _npc_rotation_saved := false

func _process(_delta: float) -> void:
	# Diyalog sürerken imleç seçenekler üzerinde kullanılabilmelidir.
	if is_active() and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_active():
		_face_npc_to_player()

func is_active() -> bool:
	return _balloon != null and is_instance_valid(_balloon)

## Diyalog menülerindeki AI seçeneği koşulu (.dialogue [if ...] satırları).
func ai_chat_available() -> bool:
	return GameSettings.ai_available()

## Diyalog menüsündeki "Yapay zekâ ile konuş" maddesinden çağrılır.
## Diyalog akışındaki "do" mutasyonu olarak çağrılır; AI paneli kapanana kadar
## bekler. Böylece eski seçenek menüsü gizlenir ve paneli kapanınca akış menüye döner.
func open_ai_chat() -> void:
	if not is_active() or not ai_chat_available() or AINPCDialogue.visible:
		return
	if not AINPCDialogue.start(_npc_id, _player, _npc):
		return
	await AINPCDialogue.panel_closed

func start_dialogue(resource_path: String, cue: String = "", player: Node = null, extra_states: Array = [], on_ended: Callable = Callable()) -> bool:
	if is_active():
		return false
	_npc_id = resource_path.get_file().get_basename().replace(".en", "")
	_player = player
	_npc = player
	if not extra_states.is_empty() and extra_states.back() is Node:
		_npc = extra_states.back()
	_save_npc_rotation()
	_face_npc_to_player()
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
	_restore_npc_rotation()
	if _paused_by_us:
		get_tree().paused = false
		_paused_by_us = false
	_restore_mouse_mode()
	if _on_ended is Callable and _on_ended.is_valid():
		var callback = _on_ended
		_on_ended = Callable()
		callback.call_deferred()

## Diyalog bitince fareyi yakalar; başka bir arayüz (envanter, menü, mağaza vb.)
## açıksa imleç görünür kalır.
func _restore_mouse_mode() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _other_ui_open() else Input.MOUSE_MODE_CAPTURED

func _other_ui_open() -> bool:
	if AINPCDialogue.visible:
		return true
	var world: Node = _player.get_parent() if is_instance_valid(_player) else null
	if world == null:
		return false
	var inv := world.get_node_or_null("Inventory")
	if inv and inv.has_method("is_open") and inv.is_open():
		return true
	var menu := world.get_node_or_null("Menu")
	if menu and menu.visible:
		return true
	for ui_name in ["NpcDialog", "GirlUI", "StorageUI", "TradeUI"]:
		var ui := world.get_node_or_null(ui_name)
		if ui and ui.has_method("is_open") and ui.is_open():
			return true
	return false

func _save_npc_rotation() -> void:
	_npc_rotation_saved = _npc is Node3D
	if _npc_rotation_saved:
		_npc_rotation_before = (_npc as Node3D).rotation

func _face_npc_to_player() -> void:
	if not _npc is Node3D or not _player is Node3D:
		return
	var npc_3d := _npc as Node3D
	var player_3d := _player as Node3D
	var target := player_3d.global_position
	target.y = npc_3d.global_position.y
	if npc_3d.global_position.distance_squared_to(target) > 0.01:
		npc_3d.look_at(target, Vector3.UP)
		# NPC modelinin ön ekseni -Z yerine +Z yönünde olduğu için ters çevir.
		npc_3d.rotate_y(PI)

func _restore_npc_rotation() -> void:
	if _npc_rotation_saved and is_instance_valid(_npc):
		(_npc as Node3D).rotation = _npc_rotation_before
	_npc_rotation_saved = false

## Diyalogi erken sonlandirir (ESC ile): balonu gizler, oyunu duraklatmadan
## cikar ve fareyi duruma gore yakalar. _on_ended callback'i cagrilmaz.
func end_dialogue() -> void:
	_balloon = null
	_restore_npc_rotation()
	if _paused_by_us:
		get_tree().paused = false
		_paused_by_us = false
	_restore_mouse_mode()
