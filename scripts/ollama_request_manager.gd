class_name OllamaRequestManager
extends Node

## Tek Ollama geçidi. Kuyruk, eşzamanlılık, iptal, timeout, retry ve fallback burada yönetilir.
signal request_finished(request_id: String, ok: bool, response: String)

const MAX_CONCURRENT := 2
const MAX_RESPONSE_CHARS := 220
const MAX_LLM_DISTANCE := 20.0
const MAX_HISTORY_SUMMARY_CHARS := 400
const REQUEST_TIMEOUT_SEC := 45.0
const RETRY_INTERVAL_SEC := 10.0
const HEALTH_CHECK_TIMEOUT_SEC := 8.0
const MAX_RETRIES := 1
const MAX_QUEUED_REQUESTS := 8

var ollama_online := true
var _active_requests: Dictionary = {}
var _queue: Array[Dictionary] = []
var _summaries: Dictionary = {}
var _retry_timer := 0.0
var _health_check: HTTPRequest = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("ollama_request_manager")
	_startup_health_check()

## Açılışta Ollama ve seçili modelin gerçekten kullanılabilir olduğunu doğrula.
## Ollama kapalıysa ya da model kurulu değilse istekler anında fallback'e
## düşer; ollama_online=false yapıldığı için _process'teki sağlık kontrolü
## döngüsü otomatik olarak tekrar dener.
func _startup_health_check() -> void:
	GameSettings.ensure_loaded()
	if int(GameSettings.ai_mode) == 2:
		return
	_start_health_check()

func can_use_llm(distance_to_player: float) -> bool:
	return ollama_online and distance_to_player <= MAX_LLM_DISTANCE

func enqueue_request(request_id: String, prompt: String, distance_to_player: float, fallback_text: String = "", response_format: String = "", max_chars: int = MAX_RESPONSE_CHARS) -> bool:
	if request_id.is_empty():
		return false
	if _active_requests.has(request_id):
		return true
	for job in _queue:
		if str(job.id) == request_id:
			return true
	if not can_use_llm(distance_to_player) or _active_requests.size() + _queue.size() >= MAX_QUEUED_REQUESTS:
		request_finished.emit(request_id, false, clamp_response(fallback_text, max_chars))
		return false
	_queue.append({"id": request_id, "prompt": prompt, "fallback": fallback_text, "format": response_format, "attempt": 0, "max_chars": max_chars})
	_pump_queue()
	return true

func cancel_request(request_id: String) -> void:
	for index in range(_queue.size() - 1, -1, -1):
		if str(_queue[index].get("id", "")) == request_id:
			_queue.remove_at(index)
	var http: HTTPRequest = _active_requests.get(request_id)
	if http != null:
		_active_requests.erase(request_id)
		if is_instance_valid(http):
			http.cancel_request()
			http.queue_free()
	_pump_queue()

func _pump_queue() -> void:
	while ollama_online and _active_requests.size() < MAX_CONCURRENT and not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var request_id := str(job.id)
		if not is_inside_tree():
			complete_request(request_id, false, str(job.fallback), int(job.get("max_chars", MAX_RESPONSE_CHARS)))
			continue
		var http := HTTPRequest.new()
		http.timeout = REQUEST_TIMEOUT_SEC
		http.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(http)
		_active_requests[request_id] = http
		http.request_completed.connect(_on_http_request_completed.bind(job.duplicate(true), http))
		var payload := {"model": GameSettings.ai_model, "prompt": str(job.prompt), "stream": false,
			"think": false, "options": {"temperature": 1.05, "top_p": 0.92, "repeat_penalty": 1.18, "repeat_last_n": 128, "num_predict": 260}}
		if not str(job.get("format", "")).is_empty():
			payload["format"] = str(job.format)
		var err := http.request(GameSettings.ai_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload))
		if err != OK:
			_on_attempt_failed(job, http)

func _on_http_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, job: Dictionary, http: HTTPRequest) -> void:
	var request_id := str(job.id)
	if _active_requests.get(request_id) != http:
		return
	_active_requests.erase(request_id)
	if is_instance_valid(http):
		http.queue_free()
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and parsed.has("response") and not str(parsed.response).strip_edges().is_empty():
			ollama_online = true
			GameSettings.mark_ai_connection_restored()
			request_finished.emit(request_id, true, clamp_response(str(parsed.response), int(job.get("max_chars", MAX_RESPONSE_CHARS))))
			_pump_queue()
			return
	_on_attempt_failed(job, null)

func _on_attempt_failed(job: Dictionary, http: HTTPRequest) -> void:
	var request_id := str(job.id)
	if http != null and _active_requests.get(request_id) == http:
		_active_requests.erase(request_id)
		if is_instance_valid(http):
			http.queue_free()
	if int(job.get("attempt", 0)) < MAX_RETRIES and ollama_online:
		job["attempt"] = int(job.get("attempt", 0)) + 1
		_queue.push_front(job)
		_pump_queue()
		return
	complete_request(request_id, false, str(job.get("fallback", "")), int(job.get("max_chars", MAX_RESPONSE_CHARS)))

func _process(delta: float) -> void:
	if ollama_online:
		return
	_retry_timer -= delta
	if _retry_timer <= 0.0 and _health_check == null:
		_start_health_check()

## Çevrimdışı kaldıktan sonra körü körüne açılmaz: Ollama'nın /api/tags
## ucuyla gerçekten erişilebilir olduğu ve seçili modelin kurulu olduğu
## doğrulanır; ancak o zaman istek kuyruğu yeniden açılır.
func _start_health_check() -> void:
	_health_check = HTTPRequest.new()
	_health_check.timeout = HEALTH_CHECK_TIMEOUT_SEC
	_health_check.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_health_check)
	_health_check.request_completed.connect(_on_health_check_completed)
	var err := _health_check.request(_tags_url(), [], HTTPClient.METHOD_GET)
	if err != OK:
		_health_check.queue_free()
		_health_check = null
		_retry_timer = RETRY_INTERVAL_SEC

func _tags_url() -> String:
	var url := GameSettings.ai_url.strip_edges()
	var api_idx := url.find("/api/")
	if api_idx >= 0:
		return url.substr(0, api_idx) + "/api/tags"
	return url

func _on_health_check_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var http := _health_check
	_health_check = null
	if is_instance_valid(http):
		http.queue_free()
	var reachable := result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300
	var model_ok := reachable and _response_has_model(body)
	if reachable and model_ok:
		GameSettings.mark_ai_connection_restored()
		set_online(true)
		return
	GameSettings.mark_ai_connection_failed()
	# Açılış kontrolü dahil her başarısız sağlık yoklaması çevrimdışı moda
	# sokar; _process bunu 10 sn'de bir yeniden dener.
	ollama_online = false
	_retry_timer = RETRY_INTERVAL_SEC
	if reachable and not model_ok:
		push_warning("Ollama erişilebilir ancak '%s' modeli kurulu değil; AI çevrimdışı kalıyor." % GameSettings.ai_model)

func _response_has_model(body: PackedByteArray) -> bool:
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		return false
	var models: Variant = parsed.get("models", [])
	if not (models is Array):
		return false
	var wanted := GameSettings.ai_model.strip_edges()
	for entry in models:
		if not (entry is Dictionary):
			continue
		for key in ["name", "model"]:
			var candidate := str(entry.get(key, "")).strip_edges()
			# "qwen3" gibi etiketsiz istekler "qwen3:*" ile eşleşir.
			if candidate == wanted or (not wanted.contains(":") and candidate.begins_with(wanted + ":")):
				return true
	return false

func complete_request(request_id: String, ok: bool, response_text: String, max_chars: int = MAX_RESPONSE_CHARS) -> void:
	var http: HTTPRequest = _active_requests.get(request_id)
	if http != null:
		_active_requests.erase(request_id)
		if is_instance_valid(http):
			http.queue_free()
	if not ok:
		ollama_online = false
		GameSettings.mark_ai_connection_failed()
		_retry_timer = RETRY_INTERVAL_SEC
	request_finished.emit(request_id, ok, clamp_response(response_text, max_chars))
	_pump_queue()

static func clamp_response(text: String, max_chars: int = MAX_RESPONSE_CHARS) -> String:
	var clean := text.strip_edges()
	if clean.length() <= max_chars:
		return clean
	return clean.substr(0, max_chars - 3).strip_edges() + "..."

func append_history_summary(npc_id: String, line: String) -> void:
	if npc_id.is_empty() or line.strip_edges().is_empty():
		return
	var prev := str(_summaries.get(npc_id, ""))
	var combined := line.strip_edges() if prev.is_empty() else prev + " | " + line.strip_edges()
	if combined.length() > MAX_HISTORY_SUMMARY_CHARS:
		combined = "..." + combined.substr(combined.length() - MAX_HISTORY_SUMMARY_CHARS + 3)
	_summaries[npc_id] = combined

func get_history_summary(npc_id: String) -> String:
	return str(_summaries.get(npc_id, ""))

func set_online(online: bool) -> void:
	ollama_online = online
	if online:
		GameSettings.mark_ai_connection_restored()
		_pump_queue()
