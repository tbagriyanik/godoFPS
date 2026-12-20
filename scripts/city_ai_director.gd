extends Node

const GroupCache := preload("res://scripts/group_cache.gd")
const REQUEST_INTERVAL := 35.0

var _timer := 8.0
var _cursor := 0

func _ready() -> void:
	_timer = REQUEST_INTERVAL

func _set_pending_thinking(active: bool) -> void:
	# No-op: Ollama goal suggestions are disabled; local behaviors handle movement.
	pass

func _process(delta: float) -> void:
	var dialogue := get_node_or_null("/root/AINPCDialogue") as CanvasLayer
	if GameSettings.ai_mode == 2 or (dialogue and dialogue.visible):
		_timer = REQUEST_INTERVAL
		return
	_timer -= delta
	if _timer > 0.0:
		return
	# Ollama goal suggestions disabled - local Godot behaviors handle movement.
	_timer = REQUEST_INTERVAL

# Ollama city AI goal suggestions are disabled.
# NPCs use their own local Godot-based behaviors (predefined routes, steering,
# walker avoidance, traffic logic) for natural, deterministic movement.
# This ensures compatibility without requiring an external Ollama server,
# and prevents silly/weird paths from model-generated decisions.
func _request_goals() -> void:
	# Intentionally left empty - local behaviors handle all movement.
	pass

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	# No-op: Ollama responses are ignored; local behaviors continue unchanged.
	pass
