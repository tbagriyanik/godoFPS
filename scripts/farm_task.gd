extends StaticBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Çiftlik görev objesi: yem/su/süt kovaları.

@export var task_id: String = "feed" # feed | water | milk
@export var reward: int = 15

var fill_level: float = 0.5 # 0.0 boş, 1.0 dolu
var _cooldown: float = 0.0
var _fill_mesh: MeshInstance3D = null
var _label: Label3D = null
var _audio: AudioStreamPlayer3D = null

func _ready() -> void:
	add_to_group("farm_tasks")
	_fill_mesh = get_node_or_null("Fill")
	_label = get_node_or_null("Label")
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "FarmTaskAudio"
	_audio.bus = SFX.BUS_SFX
	_audio.max_distance = 25.0
	_audio.volume_db = -3.0
	add_child(_audio)
	# Başlangıç seviyeleri
	if task_id == "milk":
		fill_level = 0.2
	elif task_id == "water":
		fill_level = 0.7
	else:
		fill_level = 0.7
	_apply_fill_visual()

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)
	# Zamanla değişim
	if task_id == "milk":
		# Süt yavaş yavaş dolar
		fill_level = clampf(fill_level + delta * 0.008, 0.0, 1.0)
	elif task_id == "water":
		# Su yavaş yavaş azalır
		fill_level = clampf(fill_level - delta * 0.003, 0.0, 1.0)
	else:
		# Yem yavaş yavaş azalır
		fill_level = clampf(fill_level - delta * 0.0025, 0.0, 1.0)
	_apply_fill_visual()

func _play_sfx(stream: AudioStream) -> void:
	if _audio == null or stream == null:
		return
	_audio.stream = stream
	_audio.play()

func _apply_fill_visual() -> void:
	if _fill_mesh != null:
		var h: float = lerpf(0.02, 0.36, clampf(fill_level, 0.0, 1.0))
		_fill_mesh.scale = Vector3(1.0, h / 0.28, 1.0)
		_fill_mesh.position.y = 0.04 + h * 0.5
		_fill_mesh.visible = false
	if _label != null:
		var pct := int(round(fill_level * 100.0))
		var name_txt := LanguageManager.t("farm.feed") if task_id == "feed" else (LanguageManager.t("farm.water") if task_id == "water" else LanguageManager.t("farm.milk"))
		_label.text = "%s %d%%" % [name_txt, pct]
		if task_id == "water":
			_label.modulate = Color(0.45, 0.75, 1.0)
		elif task_id == "milk":
			_label.modulate = Color(0.98, 0.98, 0.95)
		else:
			_label.modulate = Color(1.0, 0.9, 0.25)

func interact_hint() -> String:
	var pct := int(fill_level * 100.0)
	match task_id:
		"water":
			return LanguageManager.t("farm.hint.water") % pct
		"milk":
			return LanguageManager.t("farm.hint.milk") % pct
		_:
			return LanguageManager.t("farm.hint.feed") % pct

func interact_with_player(player: Node) -> void:
	if player == null or _cooldown > 0.0:
		return
	var world := get_tree().current_scene
	match task_id:
		"water":
			if fill_level >= 0.95:
				if world and world.has_method("_show_notice"):
					world._show_notice(LanguageManager.t("farm.full.water"))
				return
			fill_level = 1.0
			_cooldown = 2.0
			_play_sfx(SFX.make_water_pour_sound())
			if world and world.has_method("report_event"):
				world.report_event("water")
			if world and world.has_method("_show_notice"):
				world._show_notice(_tr("farm.task.water_done"))
		"milk":
			if fill_level < 0.35:
				if world and world.has_method("_show_notice"):
					world._show_notice(LanguageManager.t("farm.not_ready.milk"))
				return
			# Kovadaki süt litre olarak çantaya eklenir (para yerine)
			var litres := 2
			var added: int = player.add_item("milk_count", litres) if player.has_method("add_item") else 0
			if added <= 0:
				return
			fill_level = 0.0
			_cooldown = 2.0
			_play_sfx(SFX.make_milk_sound())
			if world and world.has_method("report_event"):
				world.report_event("milk")
			if world and world.has_method("_show_notice"):
				world._show_notice(_tr("farm.task.milk_done") % added)
			if player.has_method("refresh_hud"):
				player.refresh_hud()
		_:
			# yem verme
			if fill_level >= 0.95:
				if world and world.has_method("_show_notice"):
					world._show_notice(LanguageManager.t("farm.full.feed"))
				return
			if player.get("fruit_count") != null and int(player.fruit_count) > 0:
				player.fruit_count = int(player.fruit_count) - 1
				fill_level = minf(fill_level + 0.5, 1.0)
				_cooldown = 1.0
				_play_sfx(SFX.make_feed_sound())
				if world and world.has_method("report_event"):
					world.report_event("sheep_feed")
				if world and world.has_method("_show_notice"):
					world._show_notice(_tr("farm.task.feed_done"))
				if player.has_method("refresh_hud"):
					player.refresh_hud()
			else:
				if world and world.has_method("_show_notice"):
					world._show_notice(_tr("farm.task.feed_need_fruit"))
	_apply_fill_visual()

## Seren'in çiftlik işi: oyuncunun çantasından yem istemeden kabı doldurur.
## Süt kovası Seren tarafından doldurulur ve evdeki sandığa taşınır.
func service_by_seren() -> bool:
	if fill_level >= 0.95:
		return false
	fill_level = 1.0
	_cooldown = 1.0
	if task_id == "water":
		_play_sfx(SFX.make_water_pour_sound())
	elif task_id == "feed":
		_play_sfx(SFX.make_feed_sound())
	else:
		# Süt sağımı - Seren sütü evdeki sandığa taşıyacak
		_play_sfx(SFX.make_milk_sound())
		var girl := get_tree().get_first_node_in_group("girl_npc")
		if girl and girl.has_method("_add_milk_to_carry"):
			girl._add_milk_to_carry(2)
	var world := get_tree().current_scene
	if world and world.has_method("report_event"):
		world.report_event("water" if task_id == "water" else ("milk" if task_id == "milk" else "sheep_feed"))
	_apply_fill_visual()
	return true
