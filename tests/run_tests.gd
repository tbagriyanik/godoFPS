extends SceneTree
const Models := preload("res://scripts/models.gd")
## Headless test altyapısı. GUT gerekmez; dogrudan calistirilir:
##   Godot --headless --path <proje> -s res://tests/run_tests.gd
## Cikis kodu: 0 = tum testler gecti, 1 = en az bir hata.
## Kapsam: dil anahtari butunlugu, GameSession kayit/geri yukleme round-trip,
## GameSettings ConfigFile round-trip, player.gd state anahtarlarinin varligi.

var _failures: Array[String] = []
var _checks := 0
var _ran := false
var _mushroom_body: StaticBody3D = null
var _mushroom_layer := 0
var _mushroom_frames := 0

func _process(_delta: float) -> bool:
	# _initialize'da root henuz agac icinde degil; ilk process karesinde calistir.
	if _ran:
		# Mantar testi fizik alanının bir kare işlenmesini bekler.
		if _mushroom_body != null:
			_mushroom_frames += 1
			if _mushroom_frames < 2:
				return false
			_finish_mushroom_test()
		_report()
		return true
	_ran = true
	_run_all()
	return false

func _run_all() -> void:
	_test_language_keys()
	_test_game_session_player_roundtrip()
	_test_game_session_world_roundtrip()
	_test_game_settings_roundtrip()
	_test_player_state_keys_declared()
	_test_world_gen_smoke()
	_test_improved_animal_models()
	_test_enemy_variants()
	_test_weapon_upgrades()
	_test_dog_call_and_flee()
	_test_procedural_animal_sizes()
	_test_input_bindings_labels()
	_begin_mushroom_test()

func _report() -> void:
	if _failures.is_empty():
		print("TESTS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		printerr("TESTS FAILED: %d failure(s) / %d checks" % [_failures.size(), _checks])
		quit(1)

func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(label)

func _eq(a: Variant, b: Variant, label: String) -> void:
	_checks += 1
	if a != b:
		_failures.append("%s (expected %s, got %s)" % [label, str(b), str(a)])

# ---------------------------------------------------------------------------
# 1) LanguageManager: kodda kullanilan tum _tr("...") / LanguageManager.t("...")
#    anahtarlari TEXTS icinde ve tr+en cevirileri dolu olmali.
#    "item." gibi dinamik onekler ("_tr(\"item.\" + id)" kalibi) atlanir.
# ---------------------------------------------------------------------------
func _test_language_keys() -> void:
	var re := RegEx.new()
	re.compile("_tr\\(\"([^\"]+)\"\\)|LanguageManager\\.t\\(\"([^\"]+)\"\\)")
	var keys := {}
	_collect_gd_files("res://scripts", keys, re)
	# Bazı anahtarlar .tscn veya sahne dışı dosyalarda da geçebilir; scripts yeterli.
	for k in keys.keys():
		var key := str(k)
		if key.ends_with(".") or key.is_empty():
			continue # dinamik onek birlesimi: "_tr(\"item.\" + id)"
		_ok(LanguageManager.TEXTS.has(key), "missing lang key: " + key)
		if LanguageManager.TEXTS.has(key):
			var entry: Dictionary = LanguageManager.TEXTS[key]
			_ok(str(entry.get("tr", "")).length() > 0, "empty tr for key: " + key)
			_ok(str(entry.get("en", "")).length() > 0, "empty en for key: " + key)

func _collect_gd_files(dir_path: String, out: Dictionary, re: RegEx) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for fname in dir.get_files():
		if not fname.ends_with(".gd"):
			continue
		var path := dir_path.path_join(fname)
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var text := f.get_as_text()
		f.close()
		# Yorum satirlarini at (or. dokumantasyondaki ornek _tr("key") cagrilari)
		var code := ""
		for line in text.split("\n"):
			var hash := line.find("#")
			code += (line.substr(0, hash) if hash >= 0 else line) + "\n"
		for m in re.search_all(code):
			var key := m.get_string(1) if m.get_string(1) != "" else m.get_string(2)
			out[key] = true
	for sub in dir.get_directories():
		_collect_gd_files(dir_path.path_join(sub), out, re)

# ---------------------------------------------------------------------------
# 1b) Gelistirilmis hayvan modelleri ve koruyucu kopek sinirlari.
# ---------------------------------------------------------------------------
func _test_improved_animal_models() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var snake: Node3D = Models.build_snake(rng)
	var turtle: Node3D = Models.build_turtle(rng)
	var dog: Node3D = Models.build_dog(rng)
	_ok(snake != null and snake.get_node_or_null("Body/Head") != null, "snake head model exists")
	_ok(snake.get_node_or_null("Body/LegFL") != null and snake.get_node_or_null("Body/Tail/TailTip") != null, "lizard limbs and tail model exist")
	_ok(turtle != null and turtle.get_node_or_null("Body/Head") != null, "turtle head model exists")
	_ok(turtle.get_node_or_null("Body/ScuteMid4") != null, "turtle scute model exists")
	_ok(dog != null and dog.get_node_or_null("Body/Head") != null, "dog head model exists")
	_ok(dog.get_node_or_null("Body/LegFL") != null and dog.get_node_or_null("Body/LegBR") != null, "dog limbs model exists")
	snake.free()
	turtle.free()
	dog.free()

# ---------------------------------------------------------------------------
# 1c) Düşman varyantları: kurt, yaban köpeği ve örümcek türleri.
# ---------------------------------------------------------------------------
class StubNightWorld extends Node3D:
	var time_of_day: float = 0.9

func _test_enemy_variants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var wolf_model: Node3D = Models.build_wolf(rng)
	_ok(wolf_model != null and wolf_model.get_node_or_null("Body/Head") != null, "kurt kafası modeli var")
	_ok(wolf_model.get_node_or_null("Body/LegFL") != null and wolf_model.get_node_or_null("Body/Tail") != null, "kurt bacak/kuyruk modeli var")
	wolf_model.free()
	var dog_model: Node3D = Models.build_wild_dog(rng)
	_ok(dog_model != null and dog_model.get_node_or_null("Body/Head") != null, "yaban köpeği modeli var")
	dog_model.free()

	var spider_script: GDScript = load("res://scripts/mine_spider.gd")
	var expected := {"normal": 3, "fast": 2, "brute": 8}
	for v in expected:
		var sp := CharacterBody3D.new()
		sp.set_script(spider_script)
		sp.set("variant", v)
		root.add_child(sp)
		_eq(int(sp.get("hp")), int(expected[v]), "örümcek canı (%s)" % v)
		sp.queue_free()

	var holder := StubNightWorld.new()
	root.add_child(holder)
	var wolf := CharacterBody3D.new()
	wolf.set_script(load("res://scripts/animal.gd"))
	wolf.set("animal_type", "wolf")
	holder.add_child(wolf)
	_eq(int(wolf.get("predator_hp")), 5, "kurt 5 canla doğar")
	_ok(bool(wolf.call("_is_night_predator")), "kurt gece avcısı olarak etkin")
	wolf.call("hit_by_projectile", Vector3.ZERO, true)
	_eq(int(wolf.get("predator_hp")), 4, "kurt tek isabette ölmez")
	_ok(not bool(wolf.get("is_meat")), "kurt ilk isabette et olmaz")
	wolf.queue_free()
	holder.queue_free()

# ---------------------------------------------------------------------------
# 1f) Her yeniden atanabilir tuş eylemi Kontroller sekmesinde etiketli olmalı.
# ---------------------------------------------------------------------------
func _test_input_bindings_labels() -> void:
	for action in InputBindings.DEFAULT_BINDS.keys():
		_ok(InputBindings.ACTION_LABELS.has(action), "tuş etiketi eksik: " + action)

# ---------------------------------------------------------------------------
# 1e) Köpek çağırma (R), yakın tehlikeden daha uzun kaçış, örümcek hışırtısı.
# ---------------------------------------------------------------------------
func _test_dog_call_and_flee() -> void:
	_eq(InputBindings.key_for("dog_call"), KEY_R, "köpek çağırma tuşu R")
	var rustle := SFX.make_spider_rustle()
	_ok(rustle != null and rustle.data.size() > 0, "örümcek hışırtısı üretilir")

	var holder := StubNightWorld.new()
	root.add_child(holder)
	var dog := CharacterBody3D.new()
	dog.set_script(load("res://scripts/animal.gd"))
	dog.set("animal_type", "dog")
	dog.set("is_guard_dog", true)
	holder.add_child(dog)
	dog.set("follow_mode", false)
	dog.set("_threat_target", holder)
	dog.call("call_to_player")
	_ok(bool(dog.get("follow_mode")), "çağrılan köpek takip moduna geçer")
	_ok(dog.get("_threat_target") == null, "çağrılan köpek tehdidi bırakır")

	var near_r := CharacterBody3D.new()
	near_r.set_script(load("res://scripts/animal.gd"))
	near_r.set("animal_type", "rabbit")
	holder.add_child(near_r)
	near_r.global_position = Vector3(0, 0, 0)
	var far_r := CharacterBody3D.new()
	far_r.set_script(load("res://scripts/animal.gd"))
	far_r.set("animal_type", "rabbit")
	holder.add_child(far_r)
	far_r.global_position = Vector3(50, 0, 0)
	near_r.flee_from(Vector3(1, 0, 0))
	far_r.flee_from(Vector3(40, 0, 0))
	_ok(float(near_r.get("flee_timer")) > float(far_r.get("flee_timer")), "yakın tehlikeden kaçış daha uzun")
	holder.queue_free()

# ---------------------------------------------------------------------------
# 1f) Prosedürel sincap/kirpi/tavşan: tablo yüksekliğine ölçeklenince hedef boyu tutar.
# ---------------------------------------------------------------------------
func _test_procedural_animal_sizes() -> void:
	var AnimalModels := preload("res://scripts/animal_models.gd")
	var builders := {"rabbit": Models.build_rabbit, "squirrel": Models.build_squirrel, "hedgehog": Models.build_hedgehog}
	for t in builders:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var m: Node3D = builders[t].call(rng)
		root.add_child(m)
		AnimalModels.fit_height(m, float(AnimalModels.MODELS[t]["h"]))
		var size_y := AnimalModels._aabb_of(m).size.y * m.scale.y
		_ok(absf(size_y - float(AnimalModels.MODELS[t]["h"])) < 0.01, "%s hedef boyda (%.3f)" % [t, size_y])
		m.queue_free()

# ---------------------------------------------------------------------------
# 1e) Mantarlar oyuncu gövdesine çarpmamalı; etkileşim ray'i yine vurmalı.
# ---------------------------------------------------------------------------
func _begin_mushroom_test() -> void:
	var WB = load("res://scripts/world/world_builder.gd")
	var layer: int = int(WB.get("MUSHROOM_LAYER"))
	_ok(layer != 0 and layer != 1, "mantar katmanı oyuncu katmanından ayrı")
	_mushroom_layer = layer
	_mushroom_body = StaticBody3D.new()
	_mushroom_body.collision_layer = layer
	_mushroom_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.35
	cs.shape = sph
	_mushroom_body.add_child(cs)
	root.add_child(_mushroom_body)
	_mushroom_body.global_position = Vector3(0.0, 50.0, 0.0)

func _finish_mushroom_test() -> void:
	var body := _mushroom_body
	var space := root.get_world_3d().direct_space_state
	var from := Vector3(-2.0, 50.0, 0.0)
	var to := Vector3(2.0, 50.0, 0.0)
	var player_q := PhysicsRayQueryParameters3D.create(from, to)
	player_q.collision_mask = 1
	var player_hit := space.intersect_ray(player_q)
	_ok(player_hit.is_empty() or player_hit.collider != body, "mantar gövde (katman 1) ile çarpışmaz")
	var interact_q := PhysicsRayQueryParameters3D.create(from, to)
	interact_q.collision_mask = 1 | _mushroom_layer
	var interact_hit := space.intersect_ray(interact_q)
	_ok(not interact_hit.is_empty() and interact_hit.collider == body, "etkileşim ray'i mantarı görür")
	body.queue_free()
	_mushroom_body = null

# ---------------------------------------------------------------------------
# 1d) Silah yükseltmeleri: seviye, hasar çarpanı ve fiyat tablosu.
# ---------------------------------------------------------------------------
func _test_weapon_upgrades() -> void:
	var p := Player.new()
	_eq(str(p.weapon_upgrade_key(1)), "stone", "taş yükseltme anahtarı")
	_eq(str(p.weapon_upgrade_key(2)), "arrow", "ok yükseltme anahtarı")
	_eq(str(p.weapon_upgrade_key(3)), "crossbow", "arbalet yükseltme anahtarı")
	_eq(p.WEAPON_UPGRADE_PRICES.size(), p.WEAPON_UPGRADE_MAX, "yükseltme fiyatları seviye sayısıyla uyumlu")
	p.weapon_upgrades = {"stone": 0, "arrow": 3, "crossbow": 5}
	_eq(int(p.weapon_upgrade_level(2)), 3, "ok yükseltme seviyesi okunur")
	_ok(absf(p.weapon_damage_mult(1) - 1.0) < 0.001, "yükseltmesiz silah x1 hasar")
	_ok(absf(p.weapon_damage_mult(2) - 1.36) < 0.001, "3. seviye ok x1.36 hasar")
	_ok(absf(p.weapon_damage_mult(3) - 1.60) < 0.001, "5. seviye arbalet x1.60 hasar")
	p.free()

# ---------------------------------------------------------------------------
# 2-3) GameSession save/restore round-trip (stub dugumlerle)
# ---------------------------------------------------------------------------
class StubPlayer extends Node:
	var health := 100.0
	var stamina := 80.0
	var max_stamina := 100.0
	var meat_count := 3
	var cooked_meat_count := 1
	var dried_meat_count := 0
	var fruit_count := 5
	var apple_count := 1
	var potato_count := 2
	var corn_count := 0
	var meal_count := 1
	var wood_count := 7
	var arrow_count := 12
	var bolt_count := 6
	var money := 250
	var armor_level := 1
	var armor_durability := 40.0
	var has_crossbow := true
	var weapon_mode := 3
	var bag_capacity := 60.0
	var move_speed_mult := 1.0
	var stone_power_mult := 1.0
	var mouse_sensitivity := 0.5
	var colorblind_mode := false
	var hotbar_assign := {"meat_count": 4}
	var meat_spoil_queue: Array = [12.0, 34.0]
	var hunger := 90.0
	var thirst := 85.0
	var mushroom_poisoned := true
	var poison_timer := 42.0
	var in_drone := false

class StubWorld extends Node3D:
	var time_of_day := 0.3
	var day_count := 2
	var score := 640
	var player_level := 3
	var claimed_level_rewards: Array = [1, 2]
	var current_quest := {"id": "chain_fruit", "next": {"id": "chain_cooked"}}
	var quest_progress := 2
	var last_quest_idx := 4
	var npc_quest_day := 2
	var npc_quest_done_day := -1
	var rabbit_kills := 9
	var boss_unlocked := true
	var boss_defeated := false
	var eagle_unlocked := false
	var eagle_defeated := false
	var gul_quest_given := true
	var house_level := 1
	var story_intro_done := true
	var lore_notes := {"welcome": true, "sirin": true}
	var _lore_cache_spawned := true
	var _gift_day := 0 # girl stub'i için değil; world'de yok
	func _get_height(_x: float, _z: float) -> float:
		return 0.0
	func _update_quest_label() -> void:
		pass
	func _update_score_label() -> void:
		pass
	func _apply_level_from_score(_grant: bool) -> void:
		pass
	func _apply_house_level() -> void:
		pass
	func _refresh_gul_portal() -> void:
		pass

func _test_game_session_player_roundtrip() -> void:
	var gs: Node = load("res://scripts/game_session.gd").new()
	root.add_child(gs)
	var p := StubPlayer.new()
	root.add_child(p)
	gs.save_player(p)
	_ok(gs.has_state, "save_player sets has_state")
	_eq(int(gs.player_state.get("bolt_count", -1)), 6, "bolt_count saved")
	_eq(int(gs.player_state.get("wood_count", -1)), 7, "wood_count saved")
	_eq(bool(gs.player_state.get("mushroom_poisoned", false)), true, "mushroom_poisoned saved")
	_eq(float(gs.player_state.get("poison_timer", -1.0)), 42.0, "poison_timer saved")

	# Değerleri boz, geri yükle
	p.health = 1.0
	p.bolt_count = 0
	p.hotbar_assign = {}
	p.mushroom_poisoned = false
	p.poison_timer = 0.0
	gs.restore_player(p)
	_eq(p.health, 100.0, "health restored")
	_eq(p.bolt_count, 6, "bolt_count restored")
	_eq(int((p.hotbar_assign as Dictionary).get("meat_count", -1)), 4, "hotbar_assign deep-copied")
	_eq(bool(p.mushroom_poisoned), true, "mushroom_poisoned restored")
	_eq(float(p.poison_timer), 42.0, "poison_timer restored")
	gs.queue_free()
	p.queue_free()

func _test_game_session_world_roundtrip() -> void:
	var gs: Node = load("res://scripts/game_session.gd").new()
	root.add_child(gs)
	var w := StubWorld.new()
	root.add_child(w)
	var drone := Node3D.new()
	drone.name = "Drone"
	drone.position = Vector3(10, 5, -3)
	w.add_child(drone)
	var pl := Node3D.new()
	pl.name = "Player"
	pl.position = Vector3(1, 2, 3)
	w.add_child(pl)

	gs.save_world(w)
	_ok(gs.has_world_state, "save_world sets has_world_state")
	_eq(int(gs.world_state.get("score", -1)), 640, "score saved")
	_eq(bool(gs.world_state.get("story_intro_done", false)), true, "story_intro_done saved")
	_eq(bool(gs.world_state.get("_lore_cache_spawned", false)), true, "_lore_cache_spawned saved")
	_eq((gs.world_state.get("lore_notes", {}) as Dictionary).size(), 2, "lore_notes deep-copied")

	# Değerleri boz, yeni bir stub'a geri yükle
	w.score = 0
	w.lore_notes = {}
	w.time_of_day = 0.9
	gs.restore_world(w)
	_eq(w.score, 640, "score restored")
	_eq((w.lore_notes as Dictionary).size(), 2, "lore_notes restored")
	_eq(w.time_of_day, 0.3, "time_of_day restored")
	_ok(drone.global_position.distance_to(Vector3(10, 5, -3)) < 0.01, "drone position restored")
	gs.queue_free()
	w.queue_free()

# ---------------------------------------------------------------------------
# 4) GameSettings: store_to/load_from ConfigFile round-trip
# ---------------------------------------------------------------------------
func _test_game_settings_roundtrip() -> void:
	# Gerçek user://save.cfg'den etkilenmemesi için statik onbellegi kapat
	GameSettings._loaded = true
	GameSettings.fov = 95.0
	GameSettings.ui_scale = 125.0
	GameSettings.camera_shake = false
	GameSettings.colorblind = true
	GameSettings.touch_controls = 1
	GameSettings.quality = 4

	var cfg := ConfigFile.new()
	GameSettings.store_to(cfg)
	_eq(float(cfg.get_value("settings", "fov", -1.0)), 95.0, "settings fov stored")
	_eq(int(cfg.get_value("settings", "quality", -1)), 4, "settings quality stored")

	GameSettings.fov = 70.0
	GameSettings.quality = 0
	GameSettings.load_from(cfg)
	_eq(GameSettings.fov, 95.0, "settings fov restored")
	_eq(GameSettings.quality, 4, "settings quality restored")
	_eq(GameSettings.colorblind, true, "settings colorblind restored")

# ---------------------------------------------------------------------------
# 5) player.gd: PLAYER_STATE_KEYS'teki her anahtar oyuncuda tanimli olmali.
#    Yoksa save_player sessizce atlar (veri kaybi).
# ---------------------------------------------------------------------------
func _test_player_state_keys_declared() -> void:
	var src := _read_text("res://scripts/player.gd")
	for extra_path in ["res://scripts/player/player_interaction.gd", "res://scripts/player/player_inventory.gd", "res://scripts/player/weapon_system.gd"]:
		var extra := _read_text(extra_path)
		if extra != "":
			src += "\n" + extra
	var gs_src := _read_text("res://scripts/game_session.gd")
	var re := RegEx.new()
	re.compile("PLAYER_STATE_KEYS[\\s\\S]*?\\]")
	var m := re.search(gs_src)
	_ok(m != null, "PLAYER_STATE_KEYS found in game_session.gd")
	if m == null:
		return
	var key_re := RegEx.new()
	key_re.compile("\\\"([a-zA-Z_]+)\\\"")
	for km in key_re.search_all(m.get_string()):
		var key := km.get_string(1)
		var var_re := RegEx.new()
		var_re.compile("var\\s+" + key + "\\b|" + key + "\\s*[:=]")
		_ok(var_re.search(src) != null, "player state key missing on player: " + key)

# ---------------------------------------------------------------------------
# 6) world_gen smoke test: sahneyi kurmadan Node'u instantiate edip _ready'nin
#    dunya agacini (terrain, atesler, NPC'ler) hatasiz uretebildigini dogrular.
# ---------------------------------------------------------------------------
func _test_world_gen_smoke() -> void:
	var script: GDScript = load("res://scripts/world_gen.gd")
	_ok(script != null, "world_gen.gd script loads")
	if script == null:
		return
	var w: Node = script.new()
	_ok(w != null, "world_gen instance created")
	if w == null:
		return
	root.add_child(w)
	# _ready add_child sirasinda senkron calisir
	_ok(w.get_node_or_null("Terrain") != null, "Terrain uretildi")
	_ok(w.get_children().size() > 5, "dunya cocuklari uretildi (%d)" % w.get_children().size())
	w.queue_free()

func _read_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t
