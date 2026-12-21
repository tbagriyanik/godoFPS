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
const REQUEST_TIMEOUT_SEC := 45.0

var ollama_online: bool = true
var _active_count: int = 0
var _active_requests: Dictionary = {}
var _queue: Array[Dictionary] = []
var _summaries: Dictionary = {}
var _retry_timer := 0.0

func can_use_llm(distance_to_player: float) -> bool:
	return ollama_online and distance_to_player <= MAX_LLM_DISTANCE

func enqueue_request(request_id: String, prompt: String, distance_to_player: float, fallback_text: String = "") -> bool:
	if not can_use_llm(distance_to_player):
		request_finished.emit(request_id, false, clamp_response(fallback_text))
		return false
	if _active_requests.size() + _queue.size() >= MAX_CONCURRENT * 4:
		request_finished.emit(request_id, false, clamp_response(fallback_text))
		return false
	# Aynı isteğin yinelenmiş kuyruğu tek LLM çağrısına indirgenir.
	if not _queue.is_empty() or _active_requests.has(request_id):
		var duplicate := false
		for job in _queue:
			if str(job.get("id", "")) == request_id:
				duplicate = true
				break
		if duplicate:
			return true
	_queue.append({
		"id": request_id,
		"prompt": prompt,
		"fallback": fallback_text,
	})
	_pump_queue()
	return true

func _pump_queue() -> void:
	while ollama_online and _active_count < MAX_CONCURRENT and not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var request_id := str(job["id"])
		var fallback_text := str(job["fallback"])
		_active_count += 1
		if not is_inside_tree():
			complete_request(request_id, false, fallback_text)
			continue
		var http := HTTPRequest.new()
		http.timeout = REQUEST_TIMEOUT_SEC
		add_child(http)
		_active_requests[request_id] = http
		http.request_completed.connect(_on_http_request_completed.bind(request_id, fallback_text, http))
		var body := JSON.stringify({
			"model": GameSettings.ai_model,
			"prompt": str(job["prompt"]),
			"stream": false,
			"options": {"temperature": 0.7, "num_predict": 120},
		})
		var err := http.request(GameSettings.ai_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
		if err != OK:
			_active_requests.erase(request_id)
			http.queue_free()
			complete_request(request_id, false, fallback_text)

func _on_http_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, request_id: String, fallback_text: String, http: HTTPRequest) -> void:
	_active_requests.erase(request_id)
	if is_instance_valid(http):
		http.queue_free()
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and parsed.has("response"):
			var response_text := str(parsed["response"]).strip_edges()
			if not response_text.is_empty():
				complete_request(request_id, true, response_text)
				return
	complete_request(request_id, false, fallback_text)

func _process(delta: float) -> void:
	if not ollama_online:
		_retry_timer -= delta
		if _retry_timer <= 0.0:
			_retry_timer = 10.0
			set_online(true)
		_pump_queue()

func complete_request(request_id: String, ok: bool, response_text: String) -> void:
	var was_active := _active_requests.has(request_id)
	_active_requests.erase(request_id)
	_active_count = maxi(_active_count - (1 if was_active or _active_count > 0 else 0), 0)
	if not ok:
		ollama_online = false
		_retry_timer = 10.0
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
