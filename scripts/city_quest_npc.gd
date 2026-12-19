extends StaticBody3D
## Şehir posta memuru: adadan getirilen öğün yemeklerini teslim alıp
## altın öder. Görev durumu GameSession.world_state üzerinden kalıcıdır;
## şehirden çıkıp dönünce de hatırlanır. Tekrarlanabilir.

const SFX := preload("res://scripts/sfx.gd")
const NpcModels := preload("res://scripts/npc_models.gd")

const REQUIRED_MEALS := 3
const BASE_REWARD := 60
const REPEAT_BONUS := 15

var quest_stage := 0        # 0: görev alınmadı, 1: aktif
var quest_completions := 0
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

func _persist_state() -> void:
	var session := get_node_or_null("/root/GameSession")
	if session == null or session.get("has_world_state") != true:
		return
	var ws: Dictionary = session.get("world_state")
	ws["city_quest_stage"] = quest_stage
	ws["city_quest_completions"] = quest_completions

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
