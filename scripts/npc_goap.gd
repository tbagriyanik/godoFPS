class_name NpcGOAP
extends RefCounted

## NPC duygu, ilişki, olay hafızası, tepki ve GOAP (Goal-Oriented Action Planning) sistemi.
## Hareket, çarpışma, güvenlik ve oyun kuralları Godot tarafından yönetilir;
## LLM yalnızca karar önerisi ve konuşma üretir.

enum Emotion { HAPPY, NEUTRAL, SAD, ANGRY, SCARED }
enum Relationship { STRANGER, ACQUAINTANCE, FRIEND, ENEMY }

var emotion: int = Emotion.NEUTRAL
var event_memory: Array[String] = []
const MAX_EVENTS := 12

func set_emotion(new_emotion: int) -> void:
	emotion = new_emotion

func get_emotion_name(lang: String = "tr") -> String:
	var en := lang == "en"
	match emotion:
		Emotion.HAPPY: return "happy" if en else "mutlu"
		Emotion.SAD: return "sad" if en else "üzgün"
		Emotion.ANGRY: return "angry" if en else "kızgın"
		Emotion.SCARED: return "scared" if en else "korkmuş"
		_: return "neutral" if en else "nötr"

static func get_relationship_from_trust(trust: float) -> int:
	if trust >= 50.0:
		return Relationship.FRIEND
	if trust >= 15.0:
		return Relationship.ACQUAINTANCE
	if trust <= -30.0:
		return Relationship.ENEMY
	return Relationship.STRANGER

static func get_relationship_name(rel: int, lang: String = "tr") -> String:
	var en := lang == "en"
	match rel:
		Relationship.FRIEND: return "friend" if en else "dost"
		Relationship.ACQUAINTANCE: return "acquaintance" if en else "tanıdık"
		Relationship.ENEMY: return "enemy" if en else "düşman"
		_: return "stranger" if en else "yabancı"

func remember_event(text: String) -> void:
	var note := text.strip_edges()
	if note.is_empty():
		return
	event_memory.append(note)
	while event_memory.size() > MAX_EVENTS:
		event_memory.pop_front()

func react_to_event(event_type: String) -> void:
	match event_type:
		"weapon_shown", "explosion", "attacked":
			emotion = Emotion.SCARED
			remember_event(event_type)
		"insulted", "stolen_from":
			emotion = Emotion.ANGRY
			remember_event(event_type)
		"helped", "gift", "compliment":
			emotion = Emotion.HAPPY
			remember_event(event_type)
		"bad_news", "lost_friend":
			emotion = Emotion.SAD
			remember_event(event_type)
		_:
			if not event_type.is_empty():
				remember_event(event_type)

## LLM'den gelen hedef önerisini Godot'nun izin verdiği hedefler içinde doğrular.
static func validate_llm_goal(suggested_goal: String, allowed_goals: Array[String]) -> String:
	var clean := suggested_goal.strip_edges().to_lower()
	for goal in allowed_goals:
		if goal.to_lower() == clean:
			return goal
	return allowed_goals[0] if not allowed_goals.is_empty() else ""

## Basit GOAP planlayıcı:
## - goal: {"name": String, "desired": Dictionary}
## - actions: [{"name": String, "cost": float, "preconditions": Dictionary, "effects": Dictionary}]
## - world_state: Dictionary
## Döner: hedefe ulaştıran eylem listesi (maliyete göre en iyi tek/çok adımlı plan).
## Ziyaret edilmiş durumlar (visited_states) YALNIZCA bu çağrı içinde tutulur:
## hedefe ulaşma koşulu hedefe bağlı olduğundan ve derinlik sınırı köke göre
## sayıldığından, çağrılar arası paylaşılan bir önbellek farklı hedeflerde
## geçerli planları atlayıp boş plan döndürebilir.
static func plan(goal: Dictionary, actions: Array, world_state: Dictionary) -> Array:
	var desired: Dictionary = goal.get("desired", {})
	if _state_matches(world_state, desired):
		return []
	var frontier: Array = [{"state": world_state.duplicate(), "plan": [], "cost": 0.0}]
	var best_plan: Array = []
	var best_cost := INF
	var max_depth := 4
	var visited_states := {}
	while not frontier.is_empty():
		var current: Dictionary = frontier.pop_front()
		var cur_state: Dictionary = current["state"]
		var cur_plan: Array = current["plan"]
		var cur_cost: float = float(current["cost"])
		if cur_cost >= best_cost or cur_plan.size() >= max_depth:
			continue
		# Bu durum daha önce eşit/düşük maliyetle genişletildiyse tekrar arama.
		var key := state_key(cur_state)
		var seen_cost := float(visited_states.get(key, INF))
		if seen_cost <= cur_cost:
			continue
		visited_states[key] = cur_cost
		for action in actions:
			if not _state_matches(cur_state, action.get("preconditions", {})):
				continue
			var next_state := cur_state.duplicate()
			var effects: Dictionary = action.get("effects", {})
			for k in effects.keys():
				next_state[k] = effects[k]
			var next_plan := cur_plan.duplicate()
			next_plan.append(action)
			var next_cost := cur_cost + float(action.get("cost", 1.0))
			if _state_matches(next_state, desired):
				if next_cost < best_cost:
					best_cost = next_cost
					best_plan = next_plan
			elif next_plan.size() < max_depth:
				frontier.append({"state": next_state, "plan": next_plan, "cost": next_cost})
	return best_plan

static func _state_matches(state: Dictionary, conditions: Dictionary) -> bool:
	for k in conditions.keys():
		if state.get(k) != conditions[k]:
			return false
	return true

## Dünya durumunu kanonik bir anahtara çevirir; visited_states sözlüğünde
## "bu durum daha önce bu maliyetle görüldü mi" kontrolü için kullanılır.
static func state_key(state: Dictionary) -> String:
	var keys := state.keys()
	keys.sort()
	var parts: Array[String] = []
	for k in keys:
		parts.append("%s=%s" % [str(k), str(state[k])])
	return "|".join(parts)
