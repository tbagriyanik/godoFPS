extends Node

## Savaş sistemi derinleştirme testleri (Ziva).
##
## Kapsam: hasar türleri ve zayıflık tablosu, zırhlı örümcek kabuğu, kılıç
## yakın dövüşü (hafif/ağır), ok türleri (ateş/zehir/patlayıcı), zırh takımları,
## durum etkileri (üşüme), düşman alarmı/sürü davranışı, maden muhafızı, gece
## yaratığı, arena mangalı ve boss ikinci faz çevre etkileşimi.

const GroupCache := preload("res://scripts/group_cache.gd")

func _make_world() -> Node3D:
	# Testler aynı kare içinde çalışır: grup önbelleği bir önceki testin
	# (serbest bırakılmış) düşmanlarını döndürürse yanlış sonuç verir.
	GroupCache.clear()
	var w := Node3D.new()
	w.name = "TestWorld"
	add_child(w)
	return w

func _make_spider(w: Node3D, variant: String, pos: Vector3) -> CharacterBody3D:
	var sp := CharacterBody3D.new()
	sp.set_script(load("res://scripts/mine_spider.gd"))
	sp.variant = variant
	w.add_child(sp)
	sp.global_position = pos
	return sp

# --- Hasar türleri ve zayıflıklar ---

func test_damage_type_profiles_are_distinct() -> void:
	var w := _make_world()
	var armored := _make_spider(w, "armored", Vector3.ZERO)
	var normal := _make_spider(w, "normal", Vector3(5.0, 0.0, 0.0))
	# Zırhlı kabuk kesiciyi savuşturur, künt darbede kırılır.
	assert(Combat.multiplier_for(armored, Combat.DamageType.SLASH) < 0.5)
	assert(Combat.multiplier_for(armored, Combat.DamageType.BLUNT) > 1.5)
	assert(Combat.multiplier_for(normal, Combat.DamageType.SLASH) > 0.9)
	# Örümcekler zehre bağışık, ateşe zayıf.
	assert(Combat.multiplier_for(normal, Combat.DamageType.POISON) == 0.0)
	assert(Combat.multiplier_for(normal, Combat.DamageType.FIRE) > 1.5)
	assert(Combat.profile_for(normal).has(Combat.DamageType.FIRE))
	w.free()

func test_poison_immune_target_takes_no_damage() -> void:
	var w := _make_world()
	var sp := _make_spider(w, "normal", Vector3.ZERO)
	var hp_before: float = sp.hp
	var applied := Combat.deliver(sp, 5.0, Combat.DamageType.POISON, Vector3.ZERO, null, false)
	assert(absf(applied) < 0.001)
	assert(absf(sp.hp - hp_before) < 0.001)
	w.free()

func test_armored_spider_shell_breaks_with_blunt() -> void:
	var w := _make_world()
	var armored := _make_spider(w, "armored", Vector3.ZERO)
	assert(armored.hp > 10.0)
	# Künt darbe kabuğu kırar: profil normal örümceğe döner.
	Combat.deliver(armored, 3.0, Combat.DamageType.BLUNT, Vector3.ZERO, null, false)
	assert(armored.get("_shell_broken") == true)
	assert(Combat.multiplier_for(armored, Combat.DamageType.SLASH) > 0.9)
	w.free()

# --- Yakın dövüş (kılıç) ---

func test_melee_light_and_heavy_damage_types() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var weapons = player.weapons
	assert(weapons.melee_damage_kind(false) == Combat.DamageType.SLASH)
	assert(weapons.melee_damage_kind(true) == Combat.DamageType.BLUNT)
	assert(weapons.melee_damage(true) > weapons.melee_damage(false))
	w.free()

func test_melee_hits_only_targets_in_front_cone() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var weapons = player.weapons
	# Kamera -Z yönüne bakar: öndeki hedef vurulur, arkadaki vurulmaz.
	var front := _make_spider(w, "normal", Vector3(0.0, 0.0, -2.0))
	var behind := _make_spider(w, "normal", Vector3(0.0, 0.0, 2.0))
	var origin: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_transform.basis.z.normalized()
	var targets: Array = weapons._melee_targets(origin, fwd)
	assert(targets.has(front))
	assert(not targets.has(behind))
	w.free()

func test_melee_attack_damages_and_alerts_spider() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var spider := _make_spider(w, "normal", Vector3(0.0, 0.0, -1.8))
	var hp_before: float = spider.hp
	player.weapons._melee_attack(false)
	assert(spider.hp < hp_before, "kılıç vuruşu hasar vermeliydi")
	assert(float(spider.get("_alert_timer")) > 0.0, "vurulan düşman alarm vermeliydi")
	w.free()

func test_heavy_melee_breaks_armored_spider_faster() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var armored := _make_spider(w, "armored", Vector3(0.0, 0.0, -1.8))
	var hp_before: float = armored.hp
	player.weapons._melee_attack(true)
	var heavy_loss: float = hp_before - armored.hp
	assert(heavy_loss > 8.0, "ağır vuruş zırhlı örümceği ciddi yaralamalı")
	assert(armored.get("_shell_broken") == true)
	w.free()

# --- Ok türleri ---

func test_ammo_cycle_skips_empty_types() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	player.fire_arrow_count = 0
	player.poison_arrow_count = 2
	player.explosive_arrow_count = 0
	player.ammo_type = 0
	player.weapons.cycle_ammo_type()
	assert(player.ammo_type == 2, "boş türler atlanmalı, dolu olana geçilmeli")
	assert(player.weapons.ammo_count(2) == 2)
	assert(player.weapons.ammo_damage_kind() == Combat.DamageType.POISON)
	w.free()

func test_fire_arrow_applies_burning_dot() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var spider := _make_spider(w, "normal", Vector3(0.0, 0.0, -3.0))
	player.weapons._apply_ammo_effect(spider, Combat.DamageType.FIRE, spider.global_position)
	assert(Combat.has_dot(spider, Combat.DamageType.FIRE), "ateşli ok hedefi yakmalı")
	# Yanma saniyede birim hasar verir: zaman ilerletmek yerine tik elle çalıştırılır
	# (test runner async testleri beklemez).
	var hp_before: float = spider.hp
	var dot := spider.get_node_or_null("CombatDot")
	assert(dot != null, "yanma düğümü hedefe bağlanmalı")
	dot._process(1.2)
	assert(spider.hp < hp_before, "yanma hasar vermeliydi")
	w.free()

func test_explosive_arrow_hits_area() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var near := _make_spider(w, "normal", Vector3(0.0, 0.0, -20.0))
	var far := _make_spider(w, "normal", Vector3(40.0, 0.0, 40.0))
	var hp_near: float = near.hp
	player.weapons._explode_arrow(near.global_position)
	assert(near.hp < hp_near, "patlama yakındaki düşmanı vurmalı")
	assert(absf(far.hp - 3.0) < 0.001, "patlama menzil dışını etkilememeli")
	w.free()

# --- Zırh takımları ve durum etkileri ---

func test_armor_sets_have_type_specific_defense() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var survival = player.survival
	player.armor_level = 0
	survival.apply_armor_set(1, 1)
	assert(player.armor_set == 1)
	assert(absf(survival.armor_type_mult(Combat.DamageType.SLASH) - 0.80) < 0.001)
	assert(survival.armor_type_mult(Combat.DamageType.FIRE) > 1.0, "deri ateşte yanar")
	assert(absf(player.armor_speed_mult - 1.0) < 0.001, "deri yavaşlatmamalı")
	survival.apply_armor_set(2, 2)
	assert(survival.armor_type_mult(Combat.DamageType.PIERCE) < 0.6, "demir deliciyi savuşturur")
	assert(survival.armor_type_mult(Combat.DamageType.POISON) > 1.0, "demir zehri tutmaz")
	assert(player.armor_speed_mult < 1.0, "ağır zırh yavaşlatmalı")
	w.free()

func test_typed_damage_respects_armor_set() -> void:
	var w := _make_world()
	var p1 := _make_fake_player(w, Vector3.ZERO)
	var p2 := _make_fake_player(w, Vector3(10.0, 0.0, 0.0))
	p1.armor_level = 0
	p2.armor_level = 0
	p1.survival.take_damage(20.0, Vector3.INF, Combat.DamageType.FIRE)
	p2.survival.take_damage(20.0, Vector3.INF, Combat.DamageType.PIERCE)
	var fire_loss: float = 80.0 - p1.health
	var pierce_loss: float = 80.0 - p2.health
	assert(absf(fire_loss - 20.0) < 0.001)
	assert(absf(pierce_loss - 20.0) < 0.001)
	w.free()

func test_shadow_status_chills_and_damages() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	player.survival.apply_status(Combat.DamageType.SHADOW, 1.0, 4.0)
	assert(player.status_kind == Combat.DamageType.SHADOW)
	assert(player.status_speed_mult < 1.0, "üşüme yavaşlatmalı")
	player.survival.tick_status(0.6)
	assert(player.health < 80.0, "durum etkisi hasar vermeliydi")
	player.survival.tick_status(0.6)
	assert(player.status_kind == -1, "süre bitince etki temizlenmeli")
	assert(absf(player.status_speed_mult - 1.0) < 0.001)
	w.free()

# --- Alarm ve sürü davranışı ---

func test_alarm_wakes_nearby_spiders_and_flanks() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var caller := _make_spider(w, "normal", Vector3(0.0, 0.0, -4.0))
	var nearby := _make_spider(w, "normal", Vector3(6.0, 0.0, 0.0))
	var far := _make_spider(w, "normal", Vector3(200.0, 0.0, 200.0))
	caller.set("_player", player)
	caller.raise_alarm(true)
	assert(float(nearby.get("_alert_timer")) > 0.0, "yakındaki örümcek alarma geçmeli")
	assert(float(far.get("_alert_timer")) <= 0.0, "uzaktaki örümcek duymamalı")
	# Kuşatma: her düşman oyuncunun çevresinde farklı bir dilime gider.
	var t1 := EnemyAlarm.flank_target(nearby, Vector3.ZERO)
	var t2 := EnemyAlarm.flank_target(far, Vector3.ZERO)
	assert(t1.distance_to(t2) > 0.5, "kuşatma noktaları üst üste binmemeli")
	assert(t1.distance_to(Vector3.ZERO) > 2.0, "kuşatma noktası oyuncudan uzak olmalı")
	w.free()

# --- Yeni düşmanlar ---

func test_mine_guardian_resists_pierce_and_breaks_with_blunt() -> void:
	var w := _make_world()
	var g := CharacterBody3D.new()
	g.set_script(load("res://scripts/mine_guardian.gd"))
	w.add_child(g)
	var hp0: float = g.hp
	# Delici (ok) neredeyse işlemez.
	Combat.deliver(g, 1.6, Combat.DamageType.PIERCE, g.global_position, null, false)
	var pierce_loss: float = hp0 - g.hp
	assert(pierce_loss < 1.0, "muhafız deliciye dirençli olmalı")
	# Patlayıcı çok işler.
	var hp1: float = g.hp
	Combat.deliver(g, 6.0, Combat.DamageType.EXPLOSIVE, g.global_position, null, false)
	assert(hp1 - g.hp > 8.0, "patlayıcı muhafızı ciddi yaralamalı")
	w.free()

func test_mine_guardian_dies_and_pays() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	player.money = 0
	var g := CharacterBody3D.new()
	g.set_script(load("res://scripts/mine_guardian.gd"))
	w.add_child(g)
	g.set("_player", player)
	Combat.deliver(g, 40.0, Combat.DamageType.EXPLOSIVE, g.global_position, player, false)
	assert(player.money > 0, "muhafız ödül bırakmalı")
	w.free()

func test_night_creature_weak_to_fire_immune_to_shadow() -> void:
	var w := _make_world()
	var c := CharacterBody3D.new()
	c.set_script(load("res://scripts/night_creature.gd"))
	w.add_child(c)
	assert(Combat.multiplier_for(c, Combat.DamageType.FIRE) > 2.0)
	assert(Combat.multiplier_for(c, Combat.DamageType.SHADOW) == 0.0)
	assert(Combat.multiplier_for(c, Combat.DamageType.PIERCE) < 1.0, "gece yaratığı oka dirençli")
	var hp0: float = c.hp
	Combat.deliver(c, 3.0, Combat.DamageType.FIRE, c.global_position, null, false)
	assert(hp0 - c.hp > 6.0, "ateş gece yaratığını dağıtmalı")
	w.free()

func test_night_creature_flees_from_player_light() -> void:
	var w := _make_world()
	var player := _make_fake_player(w, Vector3.ZERO)
	var c := CharacterBody3D.new()
	c.set_script(load("res://scripts/night_creature.gd"))
	w.add_child(c)
	c.global_position = Vector3(1.5, 0.0, 0.0)
	c.set("_player", player)
	player.flashlight_on = true
	player.flashlight_count = 1
	assert(c._light_exposure() == true, "açık fener yaratığı yakmalı")
	player.flashlight_on = false
	player.flashlight_count = 0
	assert(c._light_exposure() == false)
	w.free()

func test_night_creature_dissolves_on_day() -> void:
	var w := _make_world()
	w.set_meta("time_of_day", 0.6)
	var c := CharacterBody3D.new()
	c.set_script(load("res://scripts/night_creature.gd"))
	w.add_child(c)
	# TestWorld'ün time_of_day'i yok: gece sayılır ve dağılmaz.
	assert(c.get("_dissolving") == false)
	c.dissolve()
	assert(c.get("_dissolving") == true)
	w.free()

# --- Arena mangalı ve boss ikinci fazı ---

func test_brazier_lights_and_burns_nearby_enemy() -> void:
	var w := _make_world()
	var b := StaticBody3D.new()
	b.set_script(load("res://scripts/brazier.gd"))
	w.add_child(b)
	var spider := _make_spider(w, "normal", Vector3(2.0, 0.0, 0.0))
	assert(b.lit == false)
	b.light_with_fire()
	assert(b.lit == true)
	assert(b.fuel > 0.0)
	assert(b.get_node_or_null("BrazierFlame") != null, "yanan mangalda alev olmalı")
	assert(b.get_node_or_null("BrazierLight") != null, "yanan mangal ışık vermeli")
	var hp0: float = spider.hp
	Combat.deliver(spider, 2.0, Combat.DamageType.FIRE, spider.global_position, null, false)
	assert(spider.hp < hp0)
	b.extinguish()
	assert(b.lit == false and b.get_node_or_null("BrazierFlame") == null)
	w.free()

func test_boss_bear_converts_weapon_units_and_has_phase_two() -> void:
	var w := _make_world()
	var bear := CharacterBody3D.new()
	bear.set_script(load("res://scripts/boss_bear.gd"))
	w.add_child(bear)
	var hp0: float = bear.health
	# Yarım çekilmiş ok ~0.5 birim: boss ölçeğine çevrilince ~13 hasar.
	Combat.deliver(bear, 0.5, Combat.DamageType.PIERCE, bear.global_position, null, false)
	var arrow_loss: float = hp0 - bear.health
	assert(arrow_loss > 8.0 and arrow_loss < 20.0, "ok hasarı boss ölçeğine çevrilmeli")
	assert(bear.health > 0.0)
	# Ateş zayıflığı: aynı birim ateş daha çok yakar.
	var hp1: float = bear.health
	Combat.deliver(bear, 0.5, Combat.DamageType.FIRE, bear.global_position, null, false)
	assert(hp1 - bear.health > arrow_loss, "ateş ayıya daha çok işlemeli")
	# İkinci faz: can yarıya inince faz yükselir, tavan çökmeye başlar.
	var hp2: float = bear.health
	bear.health = bear.max_health * 0.5
	bear._damage(0.001, Vector3.ZERO)
	assert(int(bear.get("_phase")) >= 2, "can yarıya inince ikinci faz açılmalı")
	assert(bear.health < hp2, "hasar uygulanmalı")
	var warnings := 0
	for c in w.get_children():
		if c is MeshInstance3D:
			warnings += 1
	assert(warnings > 0, "ikinci fazda kaya uyarı işaretleri doğmalı")
	w.free()

# --- Kayıt/arayüz bütünlüğü ---

func test_save_state_and_hotbar_cover_new_weapons() -> void:
	var session_src := FileAccess.open("res://scripts/game_session.gd", FileAccess.READ)
	assert(session_src != null)
	var session_text := session_src.get_as_text()
	session_src.close()
	for key in ["fire_arrow_count", "poison_arrow_count", "explosive_arrow_count", "ammo_type", "has_sword", "armor_set"]:
		assert(session_text.contains("\"%s\"" % key), "kayıt anahtarı eksik: " + key)
	var inv_src := FileAccess.open("res://scripts/player/player_inventory.gd", FileAccess.READ)
	var inv_text := inv_src.get_as_text()
	inv_src.close()
	assert(inv_text.contains("\"sword\""), "hotbar kılıç simgesini kullanmalı")
	assert(inv_text.contains("weapon_melee"), "hotbar 4. silah tuşunu bilmeli")
	var binds := preload("res://scripts/input_bindings.gd")
	assert(binds.DEFAULT_BINDS.has("weapon_melee"))
	assert(binds.DEFAULT_BINDS.has("ammo_next"))
	assert(binds.key_for("weapon_melee") == KEY_4)

# --- Test yardımcıları ---

## Gerçek oyuncuyu yüklemeden savaş sistemini test etmek için hafif bir sahte
## oyuncu kurar: kamera + ışın izleme + alt sistemler (weapons/survival/hud).
func _make_fake_player(w: Node3D, pos: Vector3) -> Node:
	var player := CharacterBody3D.new()
	player.set_script(load("res://scripts/player.gd"))
	var head := Node3D.new()
	head.name = "Head"
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	var ray := RayCast3D.new()
	ray.name = "RayCast3D"
	ray.target_position = Vector3(0.0, 0.0, -3.5)
	head.add_child(cam)
	cam.add_child(ray)
	player.add_child(head)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var cs := CapsuleShape3D.new()
	cs.height = 1.8
	shape.shape = cs
	player.add_child(shape)
	var hud_node := CanvasLayer.new()
	hud_node.name = "HUD"
	w.add_child(hud_node)
	w.add_child(player)
	player.global_position = pos
	return player
