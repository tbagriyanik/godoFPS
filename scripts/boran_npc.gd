extends StaticBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Boran: evin yanında duran demirci NPC. E ile boran.dialogue diyalogunu açar;
## zincir görev (boran_meat -> boran_fruit -> boran_cooked) diyalog içinden yönetilir.

const NpcModels := preload("res://scripts/npc_models.gd")
var boran_chat_idx := 0
var _alert_timer := 0.0
var _alert_label: Label3D = null

const NPC_ALERT_TIME := 20.0

func _ready() -> void:
	add_to_group("boran_npc")
	add_to_group("water_ripple_objects")
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.5
	col.shape = cs
	col.position.y = 0.75
	add_child(col)
	_build_visual()
	_setup_npc_alert()

func _process(delta: float) -> void:
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

func _build_visual() -> void:
	# Quaternius işçi modeli (CC0): demirci için işçi kıyafetli erkek.
	var model := NpcModels.spawn("Worker.glb", 1.75, self)
	if model:
		NpcModels.play(model, "Idle")

	var label := Label3D.new()
	label.text = _tr("boran.name")
	label.position = Vector3(0, 2.0, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 30
	label.modulate = Color(0.75, 0.85, 1.0)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(label)

	# Örs ve kütük: küçük demirci tezgâhı.
	var anvil_mat := StandardMaterial3D.new()
	anvil_mat.albedo_color = Color(0.16, 0.16, 0.18)
	anvil_mat.metallic = 0.8
	anvil_mat.roughness = 0.4
	var stump := MeshInstance3D.new()
	var stump_mesh := CylinderMesh.new()
	stump_mesh.top_radius = 0.28
	stump_mesh.bottom_radius = 0.34
	stump_mesh.height = 0.55
	stump_mesh.material = StandardMaterial3D.new()
	(stump_mesh.material as StandardMaterial3D).albedo_color = Color(0.35, 0.22, 0.12)
	stump.mesh = stump_mesh
	stump.position = Vector3(0.9, 0.28, 0.4)
	add_child(stump)
	var anvil := MeshInstance3D.new()
	var anvil_mesh := BoxMesh.new()
	anvil_mesh.size = Vector3(0.55, 0.28, 0.22)
	anvil_mesh.material = anvil_mat
	anvil.mesh = anvil_mesh
	anvil.position = Vector3(0.9, 0.68, 0.4)
	add_child(anvil)

func _setup_npc_alert() -> void:
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 64
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 14
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 2.15, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func is_npc_alerted() -> bool:
	return _alert_timer > 0.0

func _trigger_npc_alert() -> void:
	_alert_timer = NPC_ALERT_TIME
	if _alert_label:
		_alert_label.visible = true

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> void:
	_trigger_npc_alert()

func hit_by_stone(_vel: Vector3) -> void:
	_trigger_npc_alert()

func _npc_alert_notice() -> void:
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(LanguageManager.t("notice.npc_angry"))

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return LanguageManager.t("hint.boran")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	if is_npc_alerted():
		_npc_alert_notice()
		return
	var w := get_parent()
	if w == null:
		return
	DialogueFlow.start_dialogue("res://dialogues/boran.dialogue", "start", player, [w, self])

## AI sohbeti için bağlam: Boran'ın sipariş zincirinin o anki durumu.
func dialogue_social_context() -> String:
	var w := get_parent()
	if w == null:
		return ""
	var en := LanguageManager.lang == "en"
	var stage_v: Variant = w.get("boran_stage")
	var stage := int(stage_v) if stage_v != null else 0
	var done_v: Variant = w.get("boran_chain_done")
	var done: bool = done_v == true
	var given_v: Variant = w.get("boran_quest_given")
	var given: bool = given_v == true
	var stage_names := ["", "3 et", "4 meyve", "2 pişmiş et"] if not en else ["", "3 meat", "4 fruit", "2 cooked meat"]
	var line := ""
	if done:
		line = "Oyuncu sipariş zincirinin tamamını teslim etti; Boran ona gerçekten minnettar." if not en \
			else "The player delivered the whole order chain; Boran is truly grateful."
	elif given and stage > 0:
		line = "Şu an %s istiyor (aşama %d); oyuncu bu siparişi biliyor." % [stage_names[mini(stage, 3)], stage] if not en \
			else "He currently wants %s (stage %d); the player knows this order." % [stage_names[mini(stage, 3)], stage]
	else:
		line = "Henüz sipariş vermedi; oyuncu malzeme teklif ederse kabul edebilir." if not en \
			else "He has not given an order yet; he may accept if the player offers materials."
	return "\n\n" + line + "\n"

func dialogue_status() -> Dictionary:
	var en := LanguageManager.lang == "en"
	var w := get_parent()
	var stage_v: Variant = w.get("boran_stage") if w else null
	var stage := int(stage_v) if stage_v != null else 0
	var done_v: Variant = w.get("boran_chain_done") if w else null
	var mood: String
	if done_v == true:
		mood = "Minnettar" if not en else "Grateful"
	elif stage > 0:
		mood = "Sipariş bekliyor" if not en else "Awaiting delivery"
	else:
		mood = "Beklemede" if not en else "Idle"
	return {
		"personality": "Sert ama adil demirci" if not en else "Sturdy but fair blacksmith",
		"health": "—",
		"money": "—",
		"mood": mood,
		"friends": "Oyuncu" if not en else "The player",
		"relationships": ("Sipariş zinciri tamamlandı." if done_v == true else "Henüz kalıcı bağ yok." if not en else "No lasting bond yet."),
	}
