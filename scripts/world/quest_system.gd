@tool
class_name QuestSystem
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const UIIcons := preload("res://scripts/ui_icons.gd")
const MapLookScript := preload("res://scripts/world/map_look.gd")

var gen
## Son görülen puan: puan kazancı bildirimlerinin deltasını hesaplamak için.
## -1 = henüz taban alınmadı (ilk _update_score_label çağrısı).
var _last_score: int = -1

# --- İlk 10 dakika yönlendirici ipuçları ---
const GUIDE_SECONDS := 600.0
const GUIDE_ROTATE := 11.0
var _guide_elapsed := 0.0
var _guide_timer := 0.0
var _guide_idx := 0
var _guide_label: Label = null
var _guide_tween: Tween = null

func _init(g) -> void:
	gen = g
func _setup_fires() -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()

	var hud = gen.get_node_or_null("HUD")
	if hud:
		# Dijital kol saati tarzı saat/tarih (sol üst); şehir ile ortak (bkz. MapLook).
		var labels: Dictionary = MapLookScript.build_watch_panel(hud, gen)
		gen.clock_label = labels["clock"]
		gen.day_label = labels["day"]

		gen.fire_label = Label.new()
		gen.fire_label.name = "FireLabel"
		gen.fire_label.text = gen._tr("hud.fire") % [0, 0]
		gen.fire_label.position = Vector2(16, 78)
		gen.fire_label.add_theme_font_size_override("font_size", 16)
		hud.add_child(gen.fire_label)

		var bag_label := RichTextLabel.new()
		bag_label.name = "BagLabel"
		bag_label.fit_content = true
		bag_label.scroll_active = false
		UIIcons.set_rich_text(bag_label, gen._tr("hud.bag_short"), 16)
		bag_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		bag_label.offset_left = 230.0
		bag_label.offset_top = -36.0
		bag_label.offset_right = 830.0
		bag_label.offset_bottom = -8.0
		bag_label.add_theme_font_size_override("font_size", 16)
		bag_label.add_theme_color_override("font_color", Color(0.25, 0.9, 0.35))
		hud.add_child(bag_label)
		bag_label.visible = false

		gen.compass_dial = gen.CompassDial.new()
		gen.compass_dial.name = "CompassDial"
		gen.compass_dial.north_letter = gen._tr("compass.n")
		gen.compass_dial.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		gen.compass_dial.offset_left = 16.0
		gen.compass_dial.offset_top = -72.0
		gen.compass_dial.offset_right = 216.0
		gen.compass_dial.offset_bottom = -16.0
		hud.add_child(gen.compass_dial)

		gen.compass_label = Label.new()
		gen.compass_label.name = "CompassLabel"
		gen.compass_label.visible = false
		gen.compass_label.add_theme_font_size_override("font_size", 14)
		gen.compass_label.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0, 0.9))
		gen.compass_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		gen.compass_label.offset_left = 16.0
		gen.compass_label.offset_top = -98.0
		gen.compass_label.offset_right = 216.0
		gen.compass_label.offset_bottom = -78.0
		hud.add_child(gen.compass_label)

		gen.drone_arrow = Label.new()
		gen.drone_arrow.name = "DroneArrow"
		gen.drone_arrow.text = gen._tr("hud.drone") % 0
		gen.drone_arrow.add_theme_font_size_override("font_size", 16)
		gen.drone_arrow.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
		hud.add_child(gen.drone_arrow)

		gen.portal_arrow = Label.new()
		gen.portal_arrow.name = "PortalArrow"
		gen.portal_arrow.text = gen._tr("hud.portal") % 0
		gen.portal_arrow.add_theme_font_size_override("font_size", 16)
		gen.portal_arrow.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
		gen.portal_arrow.visible = false
		hud.add_child(gen.portal_arrow)

		gen.mission_label = Label.new()
		gen.mission_label.name = "MissionLabel"
		gen.mission_label.visible = false
		gen.mission_label.text = gen._tr("hud.mission")
		gen.mission_label.add_theme_font_size_override("font_size", 16)
		gen.mission_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
		hud.add_child(gen.mission_label)

		gen.quest_label = Label.new()
		gen.quest_label.name = "QuestLabel"
		gen.quest_label.position = Vector2(16, 124)
		gen.quest_label.add_theme_font_size_override("font_size", 16)
		gen.quest_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		hud.add_child(gen.quest_label)

		gen.quest_done_label = Label.new()
		gen.quest_done_label.name = "QuestDoneLabel"
		gen.quest_done_label.position = Vector2(16, 146)
		gen.quest_done_label.visible = false
		gen.quest_done_label.add_theme_font_size_override("font_size", 14)
		gen.quest_done_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
		hud.add_child(gen.quest_done_label)

		gen.score_label = Label.new()
		gen.score_label.name = "ScoreLabel"
		gen.score_label.text = gen._tr("hud.score") % 0
		gen.score_label.position = Vector2(16, 102)
		gen.score_label.add_theme_font_size_override("font_size", 16)
		gen.score_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
		hud.add_child(gen.score_label)

		gen.notice_box = VBoxContainer.new()
		gen.notice_box.name = "NoticeBox"
		gen.notice_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		gen.notice_box.add_theme_constant_override("separation", 4)
		gen.notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gen.notice_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 64)
		hud.add_child(gen.notice_box)

	var fires: Array[Node] = []
	_collect_fires(gen, fires)

	# Randomize existing fires and add 1 extra random fire
	for f in fires:
		f.position = gen._random_fire_pos(rng)
		f.connect("extinguished", _on_fire_extinguished)

	if fires.size() > 0:
		var extra = fires[0].duplicate()
		# Node.duplicate() alt düğümleri kopyalamaz; alev mesh'i, ışık ve
		# çarpışma şekli olmadan kopya görünmez ve etkileşime girmezdi.
		for child in fires[0].get_children():
			extra.add_child(child.duplicate())
		extra.position = gen._random_fire_pos(rng)
		gen.add_child(extra)
		extra.connect("extinguished", _on_fire_extinguished)
		fires.append(extra)

	gen.total_fires = fires.size()
	gen.remaining_fires = gen.total_fires
	gen.managed_fires = fires
	gen.fire_rng.randomize()
	_update_fire_label()

	var timer = Timer.new()
	timer.wait_time = 12.0
	timer.autostart = true
	timer.timeout.connect(_on_fire_respawn_timeout)
	gen.add_child(timer)

func _collect_fires(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		if child.has_method("extinguish") and child.has_signal("extinguished"):
			out.append(child)
		else:
			_collect_fires(child, out)

func _on_fire_respawn_timeout() -> void:
	for f in gen.managed_fires:
		if not is_instance_valid(f):
			continue
		if f.is_extinguished:
			f.reset_fire(gen._random_fire_pos(gen.fire_rng))
			gen.remaining_fires = mini(gen.remaining_fires + 1, gen.total_fires)
			_update_fire_label()
			break

func _on_fire_extinguished() -> void:
	gen.remaining_fires = maxi(gen.remaining_fires - 1, 0)
	gen.score += 10
	_update_score_label()
	report_event("fire")
	_update_fire_label()

func _update_fire_label() -> void:
	if gen.fire_label:
		gen.fire_label.text = gen._tr("hud.fire") % [gen.remaining_fires, gen.total_fires]
	if gen.mission_label and gen.remaining_fires == 0 and gen.total_fires > 0:
		gen.mission_label.text = gen._tr("hud.mission_done")

func _start_quest() -> void:
	var idx = gen.quest_rng.randi() % gen.QUEST_POOL.size()
	if gen.QUEST_POOL.size() > 1:
		while idx == gen.last_quest_idx:
			idx = gen.quest_rng.randi() % gen.QUEST_POOL.size()
	gen.last_quest_idx = idx
	gen.current_quest = gen.QUEST_POOL[idx]
	gen.quest_progress = 0
	_update_quest_label()

func _on_new_day() -> void:
	if not gen.current_quest.is_empty() and gen.quest_progress < int(gen.current_quest.target):
		_show_notice(gen._tr("notice.quest_fail") % gen._quest_name(gen.current_quest))
		# Başarısız görevi günlüğe işle (envanter > Görevler > Başarısızlar)
		var fail_key := str(gen.current_quest.get("name_key", ""))
		if fail_key != "":
			gen._log_failed_quest(fail_key, gen.day_count)
	_start_quest()

func report_event(kind: String) -> void:
	if gen.ACHIEVEMENT_KINDS.has(kind) and not gen._achievements.has(kind):
		gen._achievements[kind] = true
		_show_notice(gen._tr("ach." + kind))
	if kind == "spider_kill":
		gen.spider_kills += 1
		gen.spider_count = gen.spider_kills
		if gen.spider_kills >= 3 and not gen.boss_unlocked:
			gen.boss_unlocked = true
			gen.spider_quest_done = true
			_show_notice(gen._tr("notice.cave_open"))
			if gen.cave_gate_light:
				gen.cave_gate_light.light_energy = 1.6
	if kind == "rabbit_kill":
		gen.rabbit_kills += 1
		gen.rabbit_count = gen.rabbit_kills
	if gen.current_quest.is_empty() or gen.current_quest.get("event", "") != kind:
		return
	gen.quest_progress += 1
	if gen.quest_progress >= int(gen.current_quest.target):
		var reward = int(gen.current_quest.reward)
		var quest_name = gen._quest_name(gen.current_quest)
		var quest_id = str(gen.current_quest.get("id", ""))
		var quest_name_key = str(gen.current_quest.get("name_key", ""))
		gen.score += reward
		_update_score_label()
		_show_notice(gen._tr("notice.quest_done") % [quest_name, reward])
		_show_quest_done(gen._tr("hud.quest_done") % [quest_name, reward])
		# Tamamlanan görevi kaydet (Level sekmesindeki log için)
		if quest_name_key != "":
			gen._log_completed_quest(quest_name_key, gen.day_count)
		if quest_id == "npc_spider":
			gen.spider_quest_done_day = gen.day_count
		if quest_id == "seren_wood":
			gen.seren_chain_done = true
			_show_notice(gen._tr("notice.seren_chain_done"))
		if quest_id.begins_with("boran_"):
			gen.boran_stage = ["boran_meat", "boran_fruit", "boran_cooked"].find(quest_id) + 1
		if quest_id == "boran_cooked":
			gen.boran_chain_done = true
			_show_notice(gen._tr("notice.boran_chain_done"))
		var nxt = str(gen.current_quest.get("next", ""))
		if nxt != "" and gen.CHAIN_QUESTS.has(nxt):
			_start_chain_quest(nxt)
		else:
			_start_quest()
	else:
		_update_quest_label()

func _start_chain_quest(id: String) -> void:
	if not gen.CHAIN_QUESTS.has(id):
		_start_quest()
		return
	gen.current_quest = (gen.CHAIN_QUESTS[id] as Dictionary).duplicate()
	gen.quest_progress = 0
	_update_quest_label()
	_show_notice(gen._tr("notice.chain_next") % gen._quest_name(gen.current_quest))

func _seren_quest_result() -> String:
	if gen.seren_chain_done:
		return gen._tr("seren.chain_done")
	var qid = str(gen.current_quest.get("id", ""))
	if gen.CHAIN_QUESTS.has(qid):
		return gen._tr("seren.chain_progress") % [gen._quest_name(gen.current_quest), gen.quest_progress, gen.current_quest.target]
	_start_chain_quest("seren_fruit")
	return gen._tr("seren.chain_start")

func _update_quest_label() -> void:
	if gen.quest_label and not gen.current_quest.is_empty():
		gen.quest_label.text = gen._tr("hud.quest") % [gen._quest_name(gen.current_quest), gen.quest_progress, gen.current_quest.target, gen.current_quest.reward]

func _level_for_score(sv: int) -> int:
	# Her 300 puan = +1 seviye (Lv1: 0, Lv2: 300, Lv3: 600, ...)
	return 1 + int(floor(float(maxi(sv, 0)) / 300.0))

func _bag_capacity_for_level(level: int) -> int:
	return 30 + (maxi(level, 1) - 1) * 10

func _level_reward_def(level: int) -> Dictionary:
	# İlk 10 level için planlı ödüller (kümülatif özellikler + tek seferlik para)
	match level:
		2:
			return {"stone_mult": 1.10, "speed_mult": 1.0, "money": 0, "title_tr": "Güçlü Taş I", "title_en": "Strong Stone I"}
		3:
			return {"stone_mult": 1.10, "speed_mult": 1.05, "money": 0, "title_tr": "Hızlı Adım I", "title_en": "Quick Step I"}
		4:
			return {"stone_mult": 1.25, "speed_mult": 1.05, "money": 50, "title_tr": "Taş Ustası + Para", "title_en": "Stone Master + Coins"}
		5:
			return {"stone_mult": 1.25, "speed_mult": 1.10, "money": 75, "title_tr": "Koşucu I + Para", "title_en": "Runner I + Coins"}
		6:
			return {"stone_mult": 1.40, "speed_mult": 1.10, "money": 0, "title_tr": "Güçlü Taş II", "title_en": "Strong Stone II"}
		7:
			return {"stone_mult": 1.40, "speed_mult": 1.15, "money": 100, "title_tr": "Hızlı Adım II + Para", "title_en": "Quick Step II + Coins"}
		8:
			return {"stone_mult": 1.60, "speed_mult": 1.15, "money": 0, "title_tr": "Güçlü Taş III", "title_en": "Strong Stone III"}
		9:
			return {"stone_mult": 1.60, "speed_mult": 1.20, "money": 150, "title_tr": "Koşucu II + Para", "title_en": "Runner II + Coins"}
		10:
			return {"stone_mult": 1.80, "speed_mult": 1.25, "money": 250, "title_tr": "Usta Hayatta Kalıcı", "title_en": "Master Survivor"}
		_:
			# 10+ sonrası da devam etsin (hafif ölçekleme)
			var extra = maxi(level - 10, 0)
			return {"stone_mult": 1.80 + extra * 0.05, "speed_mult": 1.25 + extra * 0.02, "money": 50 * extra, "title_tr": "Bonus Seviye", "title_en": "Bonus Level"}

func _level_reward_summary(level: int) -> String:
	var def = _level_reward_def(level)
	var parts: Array[String] = []
	parts.append("+10 kg çanta" if LanguageManager.lang == "tr" else "+10 kg bag")
	var sm = float(def.get("stone_mult", 1.0))
	var sp = float(def.get("speed_mult", 1.0))
	var money = int(def.get("money", 0))
	if sm > 1.0:
		parts.append(("Taş gücü x%.2f" % sm) if LanguageManager.lang == "tr" else ("Stone power x%.2f" % sm))
	if sp > 1.0:
		parts.append(("Hız x%.2f" % sp) if LanguageManager.lang == "tr" else ("Speed x%.2f" % sp))
	if money > 0:
		parts.append(("+%d altın" % money) if LanguageManager.lang == "tr" else ("+%d coins" % money))
	return ", ".join(parts)

func _apply_level_from_score(show_notice: bool = true) -> void:
	var new_level = _level_for_score(gen.score)
	if new_level == gen.player_level:
		_sync_bag_capacity_for_level()
		_sync_level_player_stats(false)
		return
	var old_level = gen.player_level
	gen.player_level = new_level
	_sync_bag_capacity_for_level()
	_sync_level_player_stats(show_notice)
	if show_notice and gen.player_level > old_level:
		# Seviye atlama: büyük bildirim + zil + altın parlama + ödül kıvılcımı
		_show_notice(gen._tr("notice.level_up") % [gen.player_level, _bag_capacity_for_level(gen.player_level)], true)
		var p = gen.get_node_or_null("Player")
		if p is Node3D:
			SFX.spawn_sparkle_particles((p as Node3D).global_position + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.9, 0.4), 30)

## Seviye ve ev yükseltmesi bonuslarını tek noktadan hesaplar.
## Daha önce iki sistem aynı alanları farklı formüllerle yazıyordu; son
## çağrılan kazanıyordu ve diğer yükseltmenin bonusu kayboluyordu.
func _sync_player_stats() -> void:
	var p = gen.get_node_or_null("Player")
	if p == null:
		return
	var def = _level_reward_def(gen.player_level) if gen.player_level >= 2 else {"stone_mult": 1.0, "speed_mult": 1.0, "money": 0}
	var house := maxi(gen.house_level, 0)
	if "bag_capacity" in p:
		p.bag_capacity = _bag_capacity_for_level(gen.player_level) + house * 5
		if p.has_method("_update_bag_ui"):
			p._update_bag_ui()
	if "stone_power_mult" in p:
		p.stone_power_mult = float(def.get("stone_mult", 1.0)) + (0.15 if house >= 3 else 0.0)
	if "move_speed_mult" in p:
		p.move_speed_mult = float(def.get("speed_mult", 1.0)) + house * 0.05

func _sync_bag_capacity_for_level() -> void:
	_sync_player_stats()

func _sync_level_player_stats(grant_rewards: bool) -> void:
	var p = gen.get_node_or_null("Player")
	if p == null:
		return
	_sync_player_stats()
	# Para ödülleri tek seferlik
	if not grant_rewards:
		return
	for lvl in range(2, gen.player_level + 1):
		if gen.claimed_level_rewards.has(lvl):
			continue
		var d = _level_reward_def(lvl)
		var money = int(d.get("money", 0))
		if money > 0 and "money" in p:
			p.money = int(p.money) + money
		gen.claimed_level_rewards.append(lvl)
		if money > 0:
			if p.has_method("_show_toast"):
				p._show_toast(gen._tr("world.level_reward") % [lvl, money])
	if p.has_method("refresh_hud"):
		p.refresh_hud()

func _update_score_label() -> void:
	_apply_level_from_score()
	# Puan kazancı: oyuncunun üstünde "+N" uçan yazı + sayaç "punch"ı.
	# İlk çağrıda mevcut puan taban alınır (kayıttan gelen puan pop yapmasın).
	var gained: int = gen.score - _last_score if _last_score >= 0 else 0
	_last_score = gen.score
	if gained > 0:
		_score_popup(gained)
	if gen.score_label:
		gen.score_label.pivot_offset = gen.score_label.size * 0.5
		gen.score_label.scale = Vector2(1.28, 1.28)
		var stw: Tween = gen.score_label.create_tween()
		stw.tween_property(gen.score_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if gen.score_label:
		var lvl_txt = "Sv.%d" % gen.player_level if LanguageManager.lang == "tr" else "Lv.%d" % gen.player_level
		gen.score_label.text = (gen._tr("hud.score") % gen.score) + "  |  " + lvl_txt
	while gen._score_milestone_idx < gen.SCORE_MILESTONES.size() and gen.score >= int(gen.SCORE_MILESTONES[gen._score_milestone_idx]):
		_show_notice(gen._tr("notice.score_milestone") % int(gen.SCORE_MILESTONES[gen._score_milestone_idx]))
		gen._score_milestone_idx += 1

func _score_milestone_index_for(sv: int) -> int:
	var i = 0
	while i < gen.SCORE_MILESTONES.size() and sv >= int(gen.SCORE_MILESTONES[i]):
		i += 1
	return i

func _notice_color(text: String) -> Color:
	var lower := text.to_lower()
	if lower.contains("error") or lower.contains("fail"):
		return Color(1.0, 0.45, 0.4)
	if lower.contains("warn") or lower.contains("warning"):
		return Color(1.0, 0.72, 0.85)
	if lower.contains("success") or lower.contains("done"):
		return Color(1.0, 0.85, 0.3)
	return Color(0.95, 0.95, 1.0)

## Oyuncunun HUD'unda tam ekran parlama (varsa). Ses/parlama geri bildirimleri
## tek yerden yönetilir ki tüm ödüller aynı dili konuşsun.
func _hud_flash(color: Color, alpha: float, duration: float = 0.4) -> void:
	var p = gen.get_node_or_null("Player")
	if p and "hud" in p and p.hud:
		p.hud.flash_screen(color, alpha, duration)

## Kazanılan puanı oyuncunun üstünde uçan yazı olarak gösterir.
func _score_popup(amount: int) -> void:
	var p = gen.get_node_or_null("Player")
	if p == null or not p.has_method("_show_floating_text"):
		return
	p._show_floating_text("+%d" % amount, p.global_position + Vector3(0.0, 1.9, 0.0), Color(1.0, 0.9, 0.45), 24, 54.0)

## big=true: seviye atlama gibi önemli bildirimler (zil sesi + altın parlama).
func _show_notice(text: String, big: bool = false) -> void:
	if gen.notice_box == null:
		return
	if big:
		SFX.play_2d(SFX.make_ding())
		_hud_flash(Color(1.0, 0.85, 0.3), 0.3, 0.5)
	var lbl := RichTextLabel.new()
	lbl.fit_content = true
	lbl.scroll_active = false
	UIIcons.set_rich_text(lbl, text, 20)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(760, 0)
	lbl.add_theme_font_size_override("font_size", 24 if big else 20)
	lbl.add_theme_color_override("default_color", Color(1.0, 0.88, 0.35) if big else _notice_color(text))
	gen.notice_box.add_child(lbl)
	gen.notice_box.move_child(lbl, 0)
	while gen.notice_box.get_child_count() > 3:
		var old = gen.notice_box.get_child(gen.notice_box.get_child_count() - 1)
		gen.notice_box.remove_child(old)
		old.queue_free()
	# Bildirim yandan kayarak ve büyüyerek girer: statik metin yerine "pop".
	lbl.pivot_offset = Vector2(380.0, 14.0)
	lbl.modulate.a = 0.0
	lbl.scale = Vector2(0.85, 0.85)
	var tw = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.18)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(2.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)

func _show_quest_done(text: String) -> void:
	if gen.quest_done_label == null:
		return
	if gen._quest_done_tween and gen._quest_done_tween.is_valid():
		gen._quest_done_tween.kill()
	gen.quest_done_label.text = text
	gen.quest_done_label.visible = true
	gen.quest_done_label.modulate.a = 1.0
	# Görev tamamlama: zil sesi, yeşil parlama ve büyüyerek gelen banner.
	SFX.play_2d(SFX.make_ding())
	_hud_flash(Color(0.35, 1.0, 0.5), 0.22, 0.5)
	gen.quest_done_label.pivot_offset = gen.quest_done_label.size * 0.5
	gen.quest_done_label.scale = Vector2(0.7, 0.7)
	gen._quest_done_tween = gen.create_tween()
	gen._quest_done_tween.tween_property(gen.quest_done_label, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gen._quest_done_tween.tween_interval(5.4)
	gen._quest_done_tween.tween_property(gen.quest_done_label, "modulate:a", 0.0, 1.0)
	gen._quest_done_tween.tween_callback(func() -> void:
		if is_instance_valid(gen.quest_done_label):
			gen.quest_done_label.visible = false
	)

func _start_tutorial() -> void:
	var hud = gen.get_node_or_null("HUD")
	if hud == null or gen._tut_idx >= 0:
		return
	var lbl = Label.new()
	lbl.name = "TutorialLabel"
	lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl.offset_left = -340.0
	lbl.offset_right = 340.0
	lbl.offset_top = -180.0
	lbl.offset_bottom = -140.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 8)
	lbl.visible = false
	lbl.modulate.a = 0.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(lbl)
	gen._tut_idx = 0
	_tutorial_step(lbl)

func _tutorial_step(lbl: Label) -> void:
	if not is_instance_valid(lbl):
		return
	if gen._tut_idx >= gen.TUTORIAL_KEYS.size():
		var tw_out = gen.create_tween()
		tw_out.tween_property(lbl, "modulate:a", 0.0, 0.6)
		tw_out.tween_callback(func() -> void:
			lbl.queue_free()
			_start_story_intro()
		)
		return
	lbl.text = gen._tr(gen.TUTORIAL_KEYS[gen._tut_idx])
	lbl.visible = true
	var tw = gen.create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.3)
	tw.tween_interval(2.1)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		gen._tut_idx += 1
		_tutorial_step(lbl)
	)

func _start_story_intro() -> void:
	if gen.story_intro_done:
		return
	gen.story_intro_done = true
	var hud = gen.get_node_or_null("HUD")
	if hud == null:
		return
	var lbl = Label.new()
	lbl.name = "StoryIntroLabel"
	lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl.offset_left = -380.0
	lbl.offset_right = 380.0
	lbl.offset_top = -230.0
	lbl.offset_bottom = -185.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8, 0.98))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 8)
	lbl.visible = false
	lbl.modulate.a = 0.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(lbl)
	gen._story_idx = 0
	_story_step(lbl)

func _story_step(lbl: Label) -> void:
	if not is_instance_valid(lbl):
		return
	if gen._story_idx >= gen.INTRO_KEYS.size():
		var tw_out = gen.create_tween()
		tw_out.tween_property(lbl, "modulate:a", 0.0, 0.6)
		tw_out.tween_callback(lbl.queue_free)
		return
	lbl.text = gen._tr(gen.INTRO_KEYS[gen._story_idx])
	lbl.visible = true
	var tw = gen.create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.4)
	tw.tween_interval(3.2)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		gen._story_idx += 1
		_story_step(lbl)
	)

func _spawn_lore_notes() -> void:
	var defs = [
		{"id": "welcome", "pos": Vector3(4.0, 0.0, -9.0), "rot": 0.6},
		{"id": "sirin", "pos": gen.cave_npc_home_pos + Vector3(3.4, 0.0, 2.8), "rot": -0.8},
		{"id": "gul", "pos": gen.gul_front_pos + Vector3(-1.6, 0.0, 2.4), "rot": 2.4},
		{"id": "eagle", "pos": gen.gul_pos + Vector3(-5.6, 0.0, 2.0), "rot": -2.2},
	]
	var script = load("res://scripts/lore_note.gd")
	for d in defs:
		var p: Vector3 = d.pos
		p.y = gen._get_height(p.x, p.z)
		var note: StaticBody3D = script.new()
		note.name = "LoreNote_" + str(d.id)
		note.set("note_id", str(d.id))
		note.set("note_title_key", "title_" + str(d.id))
		note.set("note_text_key", "text_" + str(d.id))
		note.position = p
		note.rotation.y = float(d.rot)
		gen.add_child(note)

func _lore_note_read(id: String) -> void:
	if gen.lore_notes.has(id):
		return
	gen.lore_notes[id] = true
	gen.score += 15
	_update_score_label()
	_show_notice(gen._tr("notice.lore_found"))
	# 3+ not okununca dağ geçidinde gizli hazine belirir
	if gen.lore_notes.size() >= 3 and not gen._lore_cache_spawned:
		gen._lore_cache_spawned = true
		var cp = gen.gul_pos + Vector3(-5.6, 0.0, 3.6)
		cp.y = gen._get_height(cp.x, cp.z)
		gen._spawn_arena_rewards(6, cp)
		_show_notice(gen._tr("notice.lore_cache"))

func _give_npc_rabbit_quest() -> void:
	if gen.cave_npc and gen.cave_npc.has_method("is_npc_alerted") and gen.cave_npc.is_npc_alerted():
		_show_notice(gen._tr("notice.npc_angry"))
		return
	if gen.spider_quest_done_day == gen.day_count or gen.spider_quest_day == gen.day_count:
		_show_notice(gen._tr("notice.npc_hello"))
		return
	gen.current_quest = {"id":"npc_spider","name_key":"quest.npc_spider","event":"spider_kill","target":3,"reward":80}
	gen.quest_progress = 0
	gen.spider_quest_day = gen.day_count
	gen.spider_quest_given = true
	_update_quest_label()
	_show_notice(gen._tr("notice.npc_spider_quest"))

## Pusula ve ekran yon gostergeleri (dron/portal okları). world_gen._process'ten çağrılır.
## İlk 10 dakikada oyuncuyu bir sonraki adımda yönlendiren ipucu.
## update_direction_hud içinden her karede çağrılır.
func _tick_guide(delta: float) -> void:
	if gen.day_count > 1:
		_guide_elapsed = GUIDE_SECONDS
	if _guide_elapsed >= GUIDE_SECONDS:
		_hide_guide()
		return
	_guide_elapsed += delta
	_guide_timer += delta
	if _guide_timer < GUIDE_ROTATE:
		return
	_guide_timer = 0.0
	var hints := _guide_hints()
	if hints.is_empty():
		_hide_guide()
		return
	_guide_idx = (_guide_idx + 1) % hints.size()
	_show_guide(hints[_guide_idx])

## Oyuncu durumuna göre uygun ipucu anahtarları (öncelik sırasıyla).
func _guide_hints() -> Array:
	var p = gen.get_node_or_null("Player")
	if p == null:
		return []
	var hints: Array = []
	if int(p.get("wood_count")) <= 0:
		hints.append("guide.wood")
	if int(p.get("arrow_count")) <= 0 and int(p.get("wood_count")) > 0:
		hints.append("guide.arrows")
	var has_food := false
	for v in p.HOTBAR_EDIBLE.keys():
		if int(p.get(v)) > 0:
			has_food = true
			break
	if not has_food:
		hints.append("guide.food")
	elif float(p.get("hunger")) < 55.0:
		hints.append("guide.eat")
	if float(p.get("thirst")) < 55.0:
		hints.append("guide.drink")
	if int(p.get("stone_count")) <= 0:
		hints.append("guide.stone")
	if not bool(p.get("has_crossbow")):
		hints.append("guide.crossbow")
	if hints.is_empty():
		hints = ["guide.tip1", "guide.tip2", "guide.tip3"]
	return hints

func _show_guide(key: String) -> void:
	var hud: Node = gen.get_node_or_null("HUD")
	if hud == null:
		return
	if _guide_label == null or not is_instance_valid(_guide_label):
		_guide_label = Label.new()
		_guide_label.name = "GuideLabel"
		_guide_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_guide_label.offset_left = -360.0
		_guide_label.offset_right = 360.0
		_guide_label.offset_top = -132.0
		_guide_label.offset_bottom = -104.0
		_guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_guide_label.add_theme_font_size_override("font_size", 15)
		_guide_label.add_theme_color_override("font_color", Color(0.65, 0.9, 1.0, 0.95))
		_guide_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		_guide_label.add_theme_constant_override("outline_size", 6)
		_guide_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_guide_label.modulate.a = 0.0
		hud.add_child(_guide_label)
	_guide_label.text = "💡 " + gen._tr(key)
	_guide_label.visible = true
	if _guide_tween and _guide_tween.is_valid():
		_guide_tween.kill()
	_guide_tween = _guide_label.create_tween()
	_guide_tween.tween_property(_guide_label, "modulate:a", 1.0, 0.4)
	_guide_tween.tween_interval(GUIDE_ROTATE - 1.2)
	_guide_tween.tween_property(_guide_label, "modulate:a", 0.0, 0.8)

func _hide_guide() -> void:
	if _guide_label and is_instance_valid(_guide_label):
		_guide_label.visible = false

func update_direction_hud(delta: float, cam: Camera3D, in_drone: bool) -> void:
	_tick_guide(delta)
	if gen.compass_dial:
		gen._compass_timer -= delta
		if gen._compass_timer <= 0.0:
			gen._compass_timer = 0.1
			if cam:
				var hd := fposmod(-cam.global_rotation_degrees.y, 360.0)
				gen.compass_dial.heading_deg = hd
				gen.compass_dial.queue_redraw()
				if gen.compass_label:
					gen.compass_label.visible = false
					gen.compass_label.text = ""
	if gen.drone_arrow:
		if gen._drone == null or not is_instance_valid(gen._drone):
			gen._drone = gen.get_node_or_null("Drone") as Node3D
		var drone: Node3D = gen._drone as Node3D
		# Boss arenalarında dron işareti gösterilmez
		var in_boss_zone: bool = cam != null and gen._cam_in_boss_zone(cam)
		if drone and cam and drone.get("is_controlled") != true and not in_boss_zone:
			gen.drone_arrow.visible = true
			var target: Vector3 = drone.global_position + Vector3(0.0, 0.8, 0.0)
			var dist := int(round(cam.global_position.distance_to(drone.global_position)))
			var vp_size: Vector2 = gen.get_viewport().get_visible_rect().size
			var screen_pos := cam.unproject_position(target)
			if cam.is_position_behind(target):
				screen_pos = vp_size - screen_pos
				screen_pos.y = vp_size.y - 40.0
			screen_pos.x = clampf(screen_pos.x, 40.0, vp_size.x - 120.0)
			screen_pos.y = clampf(screen_pos.y, 40.0, vp_size.y - 40.0)
			gen.drone_arrow.position = screen_pos
			gen.drone_arrow.text = gen._tr("hud.drone") % dist
		else:
			gen.drone_arrow.visible = false
	if gen.portal_arrow:
		# Hem ayı hem kartal arenasında dönüş portalı gösterilmelidir.
		var ptarget := Vector3.ZERO
		if cam and not in_drone:
			var flat_bear := Vector2(cam.global_position.x - gen.ARENA_POS.x, cam.global_position.z - gen.ARENA_POS.z)
			if gen.return_portal_visual and flat_bear.length() < 48.0:
				ptarget = gen.return_portal_pos if gen.return_portal_pos != Vector3.ZERO else gen.ARENA_POS + Vector3(0.0, 2.4, 20.0)
			var flat_eagle := Vector2(cam.global_position.x - gen.EAGLE_ARENA_POS.x, cam.global_position.z - gen.EAGLE_ARENA_POS.z)
			if gen.eagle_return_portal_visual and flat_eagle.length() < 48.0:
				ptarget = gen.eagle_return_portal_pos if gen.eagle_return_portal_pos != Vector3.ZERO else gen.EAGLE_ARENA_POS + Vector3(0.0, 2.4, 20.0)
		if ptarget != Vector3.ZERO:
			gen.portal_arrow.visible = true
			var pdist := int(round(cam.global_position.distance_to(ptarget)))
			var pvp: Vector2 = gen.get_viewport().get_visible_rect().size
			var pscreen := cam.unproject_position(ptarget)
			if cam.is_position_behind(ptarget):
				pscreen = pvp - pscreen
				pscreen.y = pvp.y - 40.0
			pscreen.x = clampf(pscreen.x, 40.0, pvp.x - 120.0)
			pscreen.y = clampf(pscreen.y, 40.0, pvp.y - 40.0)
			gen.portal_arrow.position = pscreen
			gen.portal_arrow.text = gen._tr("hud.portal") % pdist
		else:
			gen.portal_arrow.visible = false
