extends SceneTree

const Manager := preload("res://scripts/ollama_request_manager.gd")

var _results := {}

func _initialize() -> void:
	call_deferred("_run")

func _on_finished(request_id: String, ok: bool, response: String) -> void:
	_results[request_id] = {"ok": ok, "response": response}

func _run() -> void:
	GameSettings.ensure_loaded()
	var manager: OllamaRequestManager = Manager.new()
	root.add_child(manager)
	manager.request_finished.connect(_on_finished)
	manager.ollama_online = false
	manager.enqueue_request("far", "prompt", 30.0, "yerel cevap")
	assert(bool(_results.get("far", {}).get("ok", true)) == false, "Far NPC must use local fallback")
	assert(str(_results["far"]["response"]) == "yerel cevap", "Fallback text must survive")
	manager.set_online(true)
	manager.complete_request("active", false, "hata")
	assert(manager.ollama_online == false, "Failed requests must disable AI temporarily")
	manager.set_online(true)
	manager.complete_request("clamp", true, "a".repeat(300))
	assert(str(_results["clamp"]["response"]).length() == Manager.MAX_RESPONSE_CHARS, "Responses must be clamped")
	manager.queue_free()
	print("Ollama request manager tests passed.")
	quit()
