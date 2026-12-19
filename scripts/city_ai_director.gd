extends Node

const GroupCache := preload("res://scripts/group_cache.gd")
const BATCH_SIZE := 6
const REQUEST_INTERVAL := 35.0
const RETRY_INTERVAL := 90.0

var _request: HTTPRequest
var _timer := 8.0
var _cursor := 0
var _pending: Array[Dictionary] = []

func _ready() -> void:
	_request = HTTPRequest.new()
	_request.timeout = 45.0
	_request.request_completed.connect(_on_request_completed)
	add_child(_request)

func _set_pending_thinking(active: bool) -> void:
	for entry in _pending:
		var actor: Node = entry["actor"].get_ref()
		if is_instance_valid(actor) and actor.has_method("set_ai_thinking"):
			actor.call("set_ai_thinking", active)

func _process(delta: float) -> void:
	var dialogue := get_node_or_null("/root/AINPCDialogue") as CanvasLayer
	if GameSettings.ai_mode == 2 or (dialogue and dialogue.visible):
		if not _pending.is_empty():
			_request.cancel_request()
			_set_pending_thinking(false)
			_pending.clear()
			_timer = 5.0
		return
	if not _pending.is_empty():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_request_goals()

func _request_goals() -> void:
	var actors: Array[Node] = []
	for group in ["city_pedestrians", "city_animals", "city_vehicles"]:
		for actor in GroupCache.nodes_in_group(get_tree(), group, 0.3):
			if is_instance_valid(actor) and actor.has_method("apply_city_goal"):
				actors.append(actor)
	if actors.is_empty():
		_timer = REQUEST_INTERVAL
		return
	var descriptions: Array[Dictionary] = []
	var decision_schemas: Array[Dictionary] = []
	_pending.clear()
	for i in mini(BATCH_SIZE, actors.size()):
		var actor := actors[(_cursor + i) % actors.size()] as Node3D
		var kind := "driver"
		var personality := "attentive"
		var actions: Array[String] = ["steady", "careful"]
		if actor.is_in_group("city_pedestrians"):
			kind = "pedestrian"
			personality = str(actor.get("personality"))
			actions = ["walk", "pause", "reverse"]
		elif actor.is_in_group("city_animals"):
			kind = str(actor.get("animal_type"))
			personality = str(actor.get("city_personality"))
			if actor.is_in_group("city_flyers"):
				actions = ["circle", "reverse"]
			else:
				actions = ["explore", "pause", "reverse"]
		var nearby := 0
		for neighbor in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
			if neighbor != actor and is_instance_valid(neighbor) and actor.global_position.distance_to(neighbor.global_position) < 3.0:
				nearby += 1
		descriptions.append({"id": i, "kind": kind, "personality": personality,
			"goal": str(actor.get("city_goal")), "nearby_walkers": nearby, "actions": actions})
		decision_schemas.append({"type": "object", "properties": {
			"id": {"type": "integer", "const": i},
			"action": {"type": "string", "enum": actions},
		}, "required": ["id", "action"]})
		_pending.append({"actor": weakref(actor), "actions": actions})
	_cursor = (_cursor + mini(BATCH_SIZE, actors.size())) % actors.size()
	var prompt := "Choose one safe short-term goal for each simulated city character. Respect personality and nearby walkers. " \
		+ "Return one decision per character, using its id and one action from its own actions list. Characters: " \
		+ JSON.stringify(descriptions)
	var schema := {"type": "object", "properties": {"decisions": {
		"type": "array", "items": {"oneOf": decision_schemas},
	}}, "required": ["decisions"]}
	var body := JSON.stringify({
		"model": GameSettings.ai_model, "prompt": prompt, "stream": false, "think": false,
		"format": schema, "options": {"num_predict": 256, "temperature": 0.4},
	})
	var err := _request.request(GameSettings.ai_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_set_pending_thinking(false)
		_pending.clear()
		_timer = RETRY_INTERVAL
		push_warning("City AI request could not start: %s" % error_string(err))
		return
	_set_pending_thinking(true)

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_timer = REQUEST_INTERVAL
	if GameSettings.ai_mode == 2:
		_set_pending_thinking(false)
		_pending.clear()
		return
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_set_pending_thinking(false)
		_pending.clear()
		_timer = RETRY_INTERVAL
		push_warning("City AI request failed (result %d, HTTP %d); local behavior continues." % [result, code])
		return
	var response: Variant = JSON.parse_string(body.get_string_from_utf8())
	var data: Variant = JSON.parse_string(str(response.get("response", ""))) if response is Dictionary else null
	if not data is Dictionary or not data.get("decisions") is Array:
		_set_pending_thinking(false)
		_pending.clear()
		push_warning("City AI returned invalid decisions; local behavior continues.")
		return
	var applied := {}
	for decision in data["decisions"]:
		if not decision is Dictionary or not decision.has("id") or not decision.get("action") is String:
			continue
		var id_value: Variant = decision["id"]
		if typeof(id_value) not in [TYPE_INT, TYPE_FLOAT] or float(id_value) != floorf(float(id_value)):
			continue
		var index := int(id_value)
		if index < 0 or index >= _pending.size() or applied.has(index):
			continue
		var entry: Dictionary = _pending[index]
		if decision["action"] not in entry["actions"]:
			continue
		var actor: Node = entry["actor"].get_ref()
		if is_instance_valid(actor) and actor.is_inside_tree():
			actor.call("apply_city_goal", decision["action"])
			applied[index] = true
	if applied.is_empty():
		push_warning("City AI returned no usable decisions; local behavior continues.")
	_set_pending_thinking(false)
	_pending.clear()
