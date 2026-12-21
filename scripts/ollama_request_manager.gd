class_name OllamaRequestManager
extends Node

## Tek merkezi Ollama istek yöneticisi:
## - Aynı anda en fazla MAX_CONCURRENT (2) LLM isteği çalıştırır.
## - Uzak NPC'ler için LLM yerine basit yedek davranış döndürür.
## - Konuşma geçmişini özetleyerek saklar.
## - Yanıt uzunluğunu sınırlar.
## - AI bağlantısı kesildiğinde standart davranışa döner.

signal request_finished(request_id: String, ok: bool, response: String)

const MAX_CONCURRENT := 2
const MAX_RESPONSE_CHARS := 220
const MAX_LLM_DISTANCE := 20.0
const MAX_HISTORY_SUMMARY_CHARS := 400

var ollama_online: bool = true
var _active_count: int = 0
var _queue: Array[Dictionary] = []
var _summaries: Dictionary = {}

func can_use_llm(distance_to_player: float) -> bool:
	return ollama_online and distance_to_player <= MAX_LLM_DISTANCE

func enqueue_request(request_id: String, prompt: String, distance_to_player: float, fallback_text: String = "") -> bool:
	if not can_use_llm(distance_to_player):
		request_finished.emit(request_id, false, clamp_response(fallback_text))
		return false
	_queue.append({
		"id": request_id,
		"prompt": prompt,
		"fallback": fallback_text,
	})
	_pump_queue()
	return true

func _pump_queue() -> void:
	while _active_count < MAX_CONCURRENT and not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		_active_count += 1
		# Gerçek HTTPRequest çağrısı bağlanana kadar sırayı yönetir.
		complete_request(str(job["id"]), false, str(job["fallback"]))

func complete_request(request_id: String, ok: bool, response_text: String) -> void:
	_active_count = maxi(_active_count - 1, 0)
	if not ok:
		ollama_online = false
	var safe_text := clamp_response(response_text)
	request_finished.emit(request_id, ok, safe_text)
	_pump_queue()

static func clamp_response(text: String, max_chars: int = MAX_RESPONSE_CHARS) -> String:
	var clean := text.strip_edges()
	if clean.length() <= max_chars:
		return clean
	return clean.substr(0, max_chars - 3).strip_edges() + "..."

func append_history_summary(npc_id: String, line: String) -> void:
	if npc_id.is_empty():
		return
	var clean_line := line.strip_edges()
	if clean_line.is_empty():
		return
	var prev := str(_summaries.get(npc_id, ""))
	var combined := clean_line if prev.is_empty() else prev + " | " + clean_line
	if combined.length() > MAX_HISTORY_SUMMARY_CHARS:
		combined = "..." + combined.substr(combined.length() - MAX_HISTORY_SUMMARY_CHARS + 3)
	_summaries[npc_id] = combined

func get_history_summary(npc_id: String) -> String:
	return str(_summaries.get(npc_id, ""))

func set_online(online: bool) -> void:
	ollama_online = online
	if online:
		_pump_queue()
