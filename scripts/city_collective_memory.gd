class_name CityCollectiveMemory
extends Node

## Şehri yaşayan bir dünyaya dönüştüren ortak bellek ve dürüstlük/organizasyon sistemi.
## Local AI aktifken NPC'ler birbirleriyle anlaşır, ortak bellek edinip organize olur,
## doğrulanmış gerçeklerle çelişen iddiaları (yalanları) reddeder ve uyarır.

signal fact_recorded(key: String, value: Variant, source_npc: String)
signal lie_detected(npc_id: String, key: String, claimed_value: Variant, truth_value: Variant)
signal agreement_formed(agreement_id: String, topic: String, participants: Array)

var facts: Dictionary = {} # key -> {"value": Variant, "source": String, "time": float}
var warnings: Dictionary = {} # npc_id -> int (yalan uyarısı sayısı)
var agreements: Dictionary = {} # agreement_id -> {"topic": String, "participants": Array, "confirmed": Array}
var _agreement_seq := 0

func submit_claim(npc_id: String, key: String, value: Variant, local_ai_active: bool = true) -> bool:
	if key.is_empty():
		return false
	if facts.has(key):
		var truth: Variant = (facts[key] as Dictionary).get("value")
		if truth != value:
			warnings[npc_id] = int(warnings.get(npc_id, 0)) + 1
			lie_detected.emit(npc_id, key, value, truth)
			_warn_city_about_lie(npc_id, key)
			return false
		return true
	# Yeni ve çelişmeyen bilgi ortak belleğe kaydedilir.
	facts[key] = {
		"value": value,
		"source": npc_id,
		"local_ai": local_ai_active,
		"time": Time.get_unix_time_from_system(),
	}
	fact_recorded.emit(key, value, npc_id)
	return true

func get_fact(key: String, default_value: Variant = null) -> Variant:
	if not facts.has(key):
		return default_value
	return (facts[key] as Dictionary).get("value", default_value)

func get_warning_count(npc_id: String) -> int:
	return int(warnings.get(npc_id, 0))

func is_trustworthy(npc_id: String) -> bool:
	return get_warning_count(npc_id) == 0

func propose_agreement(initiator_id: String, topic: String, participants: Array, local_ai_active: bool = true) -> String:
	if not local_ai_active or topic.strip_edges().is_empty():
		return ""
	_agreement_seq += 1
	var agreement_id := "agr_%d" % _agreement_seq
	var all_participants := participants.duplicate()
	if not all_participants.has(initiator_id):
		all_participants.append(initiator_id)
	agreements[agreement_id] = {
		"topic": topic.strip_edges(),
		"participants": all_participants,
		"confirmed": [initiator_id],
	}
	return agreement_id

func confirm_agreement(agreement_id: String, npc_id: String) -> bool:
	if not agreements.has(agreement_id):
		return false
	var agr: Dictionary = agreements[agreement_id]
	var confirmed: Array = agr["confirmed"]
	if not confirmed.has(npc_id):
		confirmed.append(npc_id)
	var participants: Array = agr["participants"]
	if confirmed.size() >= participants.size():
		agreement_formed.emit(agreement_id, str(agr["topic"]), participants.duplicate())
		submit_claim(npc_id, "agreement:%s" % agreement_id, str(agr["topic"]), true)
		return true
	return false

func get_active_agreements() -> Array:
	return agreements.values()

func _warn_city_about_lie(npc_id: String, key: String) -> void:
	if not is_inside_tree():
		return
	var en := LanguageManager.lang == "en"
	var msg := ("Warning: %s gave false info about '%s'." % [npc_id, key]) if en \
		else ("Uyarı: %s, '%s' hakkında yanlış bilgi verdi." % [npc_id, key])
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p: Node = players[0]
		if p != null and p.has_method("_show_toast"):
			p.call("_show_toast", msg)
