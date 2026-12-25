extends StaticBody3D
## Şehir posta memuru: adadan getirilen öğün yemeklerini teslim alıp
## altın öder. Görev durumu GameSession.world_state üzerinden kalıcıdır;
## şehirden çıkıp dönünce de hatırlanır. Tekrarlanabilir.

const SFX := preload("res://scripts/SFX.gd")
const NpcModels := preload("res://scripts/npc_models.gd")

const REQUIRED_MEALS := 3
const BASE_REWARD := 60
const REPEAT_BONUS := 15

## AI sohbetinin önerebileceği teslimat görevleri: eşya id → çanta değişkeni.
const LLM_QUEST_ITEMS := {
	"meal": {"var": "meal_count", "tr": "Öğün yemeği", "en": "Meal"},
	"wood": {"var": "wood_count", "tr": "Odun", "en": "Wood"},
	"fruit": {"var": "fruit_count", "tr": "Meyve", "en": "Fruit"},
	"apple": {"var": "apple_count", "tr": "Elma", "en": "Apple"},
	"potato": {"var": "potato_count", "tr": "Patates", "en": "Potato"},
	"corn": {"var": "corn_count", "tr": "Mısır", "en": "Corn"},
	"milk": {"var": "milk_count", "tr": "Süt", "en": "Milk"},
	"meat": {"var": "meat_count", "tr": "Et", "en": "Meat"},
	"cooked_meat": {"var": "cooked_meat_count", "tr": "Pişmiş et", "en": "Cooked meat"},
	"dried_meat": {"var": "dried_meat_count", "tr": "Kurutulmuş et", "en": "Dried meat"},
	"spice": {"var": "spice_count", "tr": "Ada baharatı", "en": "Island spice"},
}
const LLM_QUEST_MAX_AMOUNT := 10
const LLM_QUEST_MIN_REWARD := 5
const LLM_QUEST_MAX_REWARD := 300

var quest_stage := 0        # 0: görev alınmadı, 1: aktif
var quest_completions := 0
var llm_quest := {}         # {"item", "amount", "reward", "desc"} — AI sohbet görevi
var llm_quest_active := false
var _player: Node = null

func _ready() -> void:
	add_to_group("water_ripple_objects")
	var model := NpcModels.spawn("Business.glb", 1.75, self)
	if model:
		NpcModels.play(model, "Idle")
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.7
	collision.shape = shape
	collision.position.y = 0.85
	add_child(collision)
	var label := Label3D.new()
	label.text = LanguageManager.t("city.quest_npc")
	label.position = Vector3(0.0, 2.0, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 18
	add_child(label)
	_restore_state()

func _restore_state() -> void:
	var session := get_node_or_null("/root/GameSession")
	if session == null or session.get("has_world_state") != true:
		return
	var ws: Dictionary = session.get("world_state")
	quest_stage = int(ws.get("city_quest_stage", 0))
	quest_completions = int(ws.get("city_quest_completions", 0))
	var saved_quest: Variant = ws.get("city_llm_quest", {})
	llm_quest = saved_quest if saved_quest is Dictionary else {}
	llm_quest_active = bool(ws.get("city_llm_quest_active", false)) and not llm_quest.is_empty()

func _persist_state() -> void:
	var session := get_node_or_null("/root/GameSession")
	if session == null or session.get("has_world_state") != true:
		return
	var ws: Dictionary = session.get("world_state")
	ws["city_quest_stage"] = quest_stage
	ws["city_quest_completions"] = quest_completions
	ws["city_llm_quest"] = llm_quest.duplicate(true) if llm_quest_active else {}
	ws["city_llm_quest_active"] = llm_quest_active

func interact_hint() -> String:
	return LanguageManager.t("hint.city_quest")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	_player = player
	var world := get_parent()
	var started := DialogueFlow.start_dialogue("res://dialogues/city_quest.dialogue", "start", player, [world, self])
	if not started:
		_player = null

## Diyalog "Kabul ediyorum" seçeneğinden çağrılır.
func quest_accept() -> void:
	quest_stage = 1
	_persist_state()

## Diyalog "Teslim et" seçeneğinden çağrılır; öğünleri düşer, ödülü verir.
func quest_turn_in() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var meals := int(_player.get("meal_count"))
	if meals < REQUIRED_MEALS:
		return
	_player.set("meal_count", meals - REQUIRED_MEALS)
	var reward := BASE_REWARD + REPEAT_BONUS * maxi(quest_completions, 0)
	_player.money = int(_player.money) + reward
	quest_completions += 1
	quest_stage = 0
	_persist_state()
	_player._update_bag_ui()
	if _player.has_method("refresh_hud"):
		_player.refresh_hud()
	_player._show_toast(LanguageManager.t("quest.city_done") % reward)
	SFX.play_2d(SFX.make_coin_sound())
	_player = null

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _llm_quest_item_name(item_id: String) -> String:
	var def: Dictionary = LLM_QUEST_ITEMS.get(item_id, {})
	if def.is_empty():
		return item_id
	return str(def.get("en" if LanguageManager.lang == "en" else "tr", item_id))

## AI sohbetinin görebileceği katalog: getirilebilir eşyalar ve oyuncudaki adet.
func dialogue_llm_quest_catalog(player: Node) -> Array:
	var result: Array = []
	for item_id in LLM_QUEST_ITEMS:
		var def: Dictionary = LLM_QUEST_ITEMS[item_id]
		result.append({
			"id": item_id,
			"name": _llm_quest_item_name(item_id),
			"player_count": int(player.get(str(def["var"]))) \
				if player != null and is_instance_valid(player) else 0,
		})
	return result

func llm_quest_status() -> Dictionary:
	if not llm_quest_active or llm_quest.is_empty():
		return {}
	return {
		"item": str(llm_quest.get("item", "")),
		"name": _llm_quest_item_name(str(llm_quest.get("item", ""))),
		"amount": int(llm_quest.get("amount", 0)),
		"reward": int(llm_quest.get("reward", 0)),
		"desc": str(llm_quest.get("desc", "")),
	}

## LLM'in önerdiği görevi doğrular ve normalize eder; kabul edilmeden
## durumu değiştirmez. Başarısızsa success=false + message döner.
func llm_quest_offer(raw: Dictionary) -> Dictionary:
	var fail := func(msg_tr: String, msg_en: String) -> Dictionary:
		return {"success": false, "message": msg_tr if LanguageManager.lang == "tr" else msg_en}
	if llm_quest_active:
		return fail.call("Zaten üzerinde çalıştığım aktif bir görevim var.", "I already have an active task for you.")
	var item_id := str(raw.get("item", raw.get("item_id", "")))
	if not LLM_QUEST_ITEMS.has(item_id):
		return fail.call("Böyle bir eşya getirtamam.", "I can't ask for that kind of item.")
	var raw_amount := int(raw.get("amount", 0))
	var raw_reward := int(raw.get("reward", 0))
	if raw_amount < 1 or raw_reward < LLM_QUEST_MIN_REWARD:
		return fail.call("Görev koşulları net değil; tekrar konuşalım.", "The task terms are unclear; let's talk again.")
	var amount := mini(raw_amount, LLM_QUEST_MAX_AMOUNT)
	var reward := clampi(raw_reward, LLM_QUEST_MIN_REWARD, LLM_QUEST_MAX_REWARD)
	var desc := str(raw.get("desc", "")).strip_edges().left(160)
	var item_name := _llm_quest_item_name(item_id)
	if desc.is_empty():
		desc = ("%d %s getir, %d altın öderim." % [amount, item_name, reward]) \
			if LanguageManager.lang == "tr" else ("Bring me %d %s and I will pay %d gold." % [amount, item_name, reward])
	return {
		"success": true,
		"quest": {"item": item_id, "amount": amount, "reward": reward, "desc": desc},
		"summary": desc,
	}

## AI sohbetindeki "Görevi kabul et" butonundan çağrılır; görevi kalıcı yapar.
func llm_quest_accept(quest: Dictionary, player: Node = null) -> Dictionary:
	if player != null and is_instance_valid(player):
		_player = player
	var check: Dictionary = llm_quest_offer(quest)
	if not bool(check.get("success", false)):
		return {"success": false, "message": str(check.get("message", ""))}
	llm_quest = check["quest"]
	llm_quest_active = true
	_persist_state()
	var desc := str(llm_quest.get("desc", ""))
	var message := ("Anlaştık! %s Getirince öderim." % desc) if LanguageManager.lang == "tr" \
		else ("Deal! %s Bring it and I will pay." % desc)
	return {"success": true, "message": message}

## Aktif AI görevini teslim alır; eşyaları düşer, ödülü verir.
func llm_quest_turn_in() -> Dictionary:
	var fail := func(msg_tr: String, msg_en: String) -> Dictionary:
		return {"success": false, "message": msg_tr if LanguageManager.lang == "tr" else msg_en}
	if not llm_quest_active or llm_quest.is_empty():
		return fail.call("Üzerimde aktif bir görev yok.", "I have no active task for you.")
	if _player == null or not is_instance_valid(_player):
		return fail.call("Oyuncu bulunamadı.", "Player not found.")
	var def: Dictionary = LLM_QUEST_ITEMS.get(str(llm_quest.get("item", "")), {})
	if def.is_empty():
		llm_quest = {}
		llm_quest_active = false
		_persist_state()
		return fail.call("Görev kaydı bozulmuş.", "The task record is corrupted.")
	var var_name := str(def["var"])
	var need := int(llm_quest.get("amount", 0))
	var have := int(_player.get(var_name))
	var item_name := _llm_quest_item_name(str(llm_quest.get("item", "")))
	if have < need:
		return fail.call(
			"Henüz tam getirmedin; %d %s lazım, sende %d var." % [need, item_name, have],
			"You haven't brought enough yet; I need %d %s, you carry %d." % [need, item_name, have])
	_player.set(var_name, have - need)
	var reward := int(llm_quest.get("reward", 0))
	_player.money = int(_player.money) + reward
	llm_quest = {}
	llm_quest_active = false
	_persist_state()
	_player._update_bag_ui()
	if _player.has_method("refresh_hud"):
		_player.refresh_hud()
	_player._show_toast(LanguageManager.t("quest.city_done") % reward)
	SFX.play_2d(SFX.make_coin_sound())
	var message := ("Teslim aldım, aferin! %d altın, eline sağlık." % reward) \
		if LanguageManager.lang == "tr" else ("Delivered and counted! Here is %d gold, well earned." % reward)
	return {"success": true, "message": message}
