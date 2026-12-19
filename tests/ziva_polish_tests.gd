extends Node

## Grafik + oynanış iyileştirme turunun birim testleri:
## 1) Zemin dokusunun kare döşenmesi (değer gürültüsü) ve gren/normal haritası,
## 2) Dinamik çapraz işaret yayılma mantığı (saf fonksiyon) ve sönme davranışı,
## 3) Çim MultiMesh'inin örnek rengi kullanımı (use_colors sırası kuralı),
## 4) Kalite ön ayarı / FOV kablolaması.
##
## Çalıştır: run_tests( res://tests/ziva_polish_tests.gd )

const WorldBuilderScript := preload("res://scripts/world/world_builder.gd")
const NatureModelsScript := preload("res://scripts/nature_models.gd")

var _errors: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)

func _check_close(actual: float, expected: float, eps: float, msg: String) -> void:
	_check(absf(actual - expected) <= eps, "%s (beklenen %.4f, gelen %.4f)" % [msg, expected, actual])

func _finish() -> void:
	var errs := _errors.duplicate()
	_errors.clear()
	assert(errs.is_empty(), " | ".join(errs))

# --- 1) Zemin dokusu ---------------------------------------------------------

func test_value_noise_tiles_seamlessly() -> void:
	var wb: WorldBuilder = WorldBuilderScript.new(null)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var grid: PackedFloat32Array = wb._value_grid(4, 4, rng)
	_check(grid.size() == 16, "ızgara 4x4 olmalı")
	# u veya v 1.0'a ulaştığında 0.0 ile aynı değer okunmalı: aksi halde
	# doku kareleri arasında görünür dikiş çizgileri oluşur.
	for k in [0.0, 0.2, 0.5, 0.8, 0.95]:
		_check_close(wb._value_noise(grid, 4, 4, 0.0, k), wb._value_noise(grid, 4, 4, 1.0, k), 0.0001, "u kenarı döşenmiyor (v=%.2f)" % k)
		_check_close(wb._value_noise(grid, 4, 4, k, 0.0), wb._value_noise(grid, 4, 4, k, 1.0), 0.0001, "v kenarı döşenmiyor (u=%.2f)" % k)
	_finish()

func test_ground_detail_texture_has_contrast() -> void:
	var wb: WorldBuilder = WorldBuilderScript.new(null)
	var tex: ImageTexture = wb._create_ground_detail_texture()
	_check(tex != null, "zemin gren dokusu üretilmeli")
	if tex == null:
		_finish()
		return
	_check(tex.get_size() == Vector2(256, 256), "gren dokusu 256x256 olmalı")
	var img: Image = tex.get_image()
	var total := 0.0
	var minv := 2.0
	var maxv := -1.0
	for y in 64:
		for x in 64:
			var v := (img.get_pixel(x * 4, y * 4) as Color).r
			total += v
			minv = minf(minv, v)
			maxv = maxf(maxv, v)
	var mean := total / 4096.0
	# Ortalama, zemin vertex renklerinin varsaydığı aralıkta kalsın (çok
	# koyu/açık olursa zemini karartır veya ağartır).
	_check(mean > 0.75, "gren dokusu ortalaması çok koyu (%.3f)" % mean)
	_check(mean < 1.0, "gren dokusu ortalaması 1.0'ı aşmamalı (%.3f)" % mean)
	# Düz boya görünümünü kıran yeterli kontrast olmalı.
	_check(maxv - minv > 0.15, "gren dokusu kontrastsız (%.3f)" % (maxv - minv))
	_finish()

func test_ground_normal_texture_points_up() -> void:
	var wb: WorldBuilder = WorldBuilderScript.new(null)
	var tex: ImageTexture = wb._create_ground_normal_texture()
	_check(tex != null, "normal haritası üretilmeli")
	if tex == null:
		_finish()
		return
	_check(tex.get_size() == Vector2(128, 128), "normal haritası 128x128 olmalı")
	var img: Image = tex.get_image()
	var upward := 0
	var total := 0
	for y in 128:
		for x in 128:
			var c := img.get_pixel(x, y) as Color
			total += 1
			if c.b > 0.5:
				upward += 1
	# Normal haritası tanjant uzayında yukarı bakmalı (mavi baskın).
	_check(float(upward) / float(total) > 0.95, "normal haritası yukarı bakmıyor (%.3f)" % (float(upward) / float(total)))
	# Aşırı dik normaller yüzeyde siyah/gürültülü görünür; Z bileşeni makul olmalı.
	_check((img.get_pixel(64, 64) as Color).b > 0.55, "normal haritası çok dik: mikro kabartma abartılı")
	_finish()

# --- 2) Dinamik çapraz işaret ------------------------------------------------

func test_crosshair_spread_for_state() -> void:
	var idle := HudCrosshair.spread_for_state(0.0, 6.0, true, false, 0.0, false)
	_check_close(idle, 0.0, 0.001, "dururken işaret kapalı olmalı")
	var walk := HudCrosshair.spread_for_state(6.0, 6.0, true, false, 0.0, false)
	_check(walk > 2.0, "yürürken işaret açılmalı (%.3f)" % walk)
	var sprint := HudCrosshair.spread_for_state(10.8, 6.0, true, false, 0.0, false)
	_check(sprint > walk, "koşarken yürümeden daha açık olmalı")
	var air := HudCrosshair.spread_for_state(0.0, 6.0, false, false, 0.0, false)
	_check(air > sprint, "havadayken işaret daha da açık olmalı")
	var partial := HudCrosshair.spread_for_state(0.0, 6.0, true, true, 0.0, false)
	var full := HudCrosshair.spread_for_state(0.0, 6.0, true, true, 1.0, false)
	_check(partial > full, "yay gerildikçe nişan toparlanmalı")
	_check_close(full, 0.0, 0.001, "tam çekişte işaret kapanmalı")
	var zoomed := HudCrosshair.spread_for_state(10.8, 6.0, true, false, 0.0, true)
	_check(sprint > zoomed, "zoomda yayılma küçülmeli")
	_check(zoomed >= 0.0, "zoomda yayılma negatif olmamalı")
	_finish()

func test_crosshair_clamp_decay_and_hit_flash() -> void:
	var cross := HudCrosshair.new()
	add_child(cross)
	cross.set_spread(999.0)
	_check_close(cross.spread, HudCrosshair.MAX_SPREAD, 0.001, "yayılma üst sınırı aşmamalı")
	cross.add_kick(999.0)
	_check_close(cross.kick, HudCrosshair.MAX_SPREAD, 0.001, "ateş açılması da sınırlı olmalı")
	var before := cross.kick
	cross._process(0.05)
	_check(cross.kick < before, "ateş açılması zamanla sönmeli")
	cross._process(1.0)
	_check_close(cross.kick, 0.0, 0.001, "ateş açılması tamamen sönmeli")
	cross.register_hit()
	_check_close(cross.hit_flash, HudCrosshair.HIT_FLASH_TIME, 0.0001, "isabet işareti yanmalı")
	cross._process(1.0)
	_check_close(cross.hit_flash, 0.0, 0.0001, "isabet işareti sönmeli")
	cross.queue_free()
	_finish()

# --- 3) Çim MultiMesh --------------------------------------------------------

func test_grass_multimesh_instance_colors() -> void:
	var mesh: Mesh = NatureModelsScript.mesh_of("Grass.glb")
	_check(mesh != null, "Grass.glb yüklenebilmeli")
	if mesh == null:
		_finish()
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	# Godot kuralı: use_colors yalnızca instance_count 0 iken ayarlanabilir.
	mm.use_colors = true
	mm.instance_count = 4
	_check(mm.use_colors, "örnek renkleri etkin olmalı (use_colors sırası)")
	# Not: örnek renklerinin geri okunması headless (dummy) renderer'da boş
	# döndüğü için burada doğrulanamıyor; kural (use_colors sırası) ve
	# malzemenin vertex rengini albedo kabul etmesi kontrol edilir.
	var tint := Color(0.9, 1.0, 0.8, 1.0)
	mm.set_instance_color(0, tint)
	# Renklerin gerçekten görünmesi için malzeme vertex rengini albedo kabul etmeli.
	var mat: Material = mesh.surface_get_material(0)
	_check(mat is StandardMaterial3D, "çim malzemesi Standart malzeme olmalı")
	if mat is StandardMaterial3D:
		_check((mat as StandardMaterial3D).vertex_color_use_as_albedo, "çim malzemesi vertex rengini albedo olarak kullanmalı")
	_finish()

# --- 4) Mağara meşaleleri ---------------------------------------------------

func test_mine_torches_are_built_and_lit() -> void:
	var scene: PackedScene = load("res://mine.tscn")
	_check(scene != null, "mine.tscn yüklenebilmeli")
	if scene == null:
		_finish()
		return
	var mine: Node3D = scene.instantiate()
	add_child(mine)
	var torches: Array = []
	for c in mine.get_children():
		if c is Torch:
			torches.append(c)
	_check(torches.size() >= 4, "mağarada en az 4 meşale olmalı (gelen %d)" % torches.size())
	_check(torches.size() <= 40, "meşale sayısı makul olmalı (%d)" % torches.size())
	var lit := 0
	var flame_nodes := 0
	var positions_ok := true
	var shadows_off := true
	for t in torches:
		var torch := t as Torch
		if torch.flame_root != null:
			flame_nodes += 1
		if torch.light == null:
			continue
		if torch.light.light_energy > 0.5 and torch.light.omni_range >= 4.0:
			lit += 1
		if torch.light.shadow_enabled:
			shadows_off = false
		if torch.position.y < 1.0 or torch.position.y > 3.0:
			positions_ok = false
	_check(lit == torches.size() and lit > 0, "her meşalenin ışığı yanıyor olmalı (%d/%d)" % [lit, torches.size()])
	_check(flame_nodes == torches.size(), "her meşalede görünür alev olmalı (%d/%d)" % [flame_nodes, torches.size()])
	_check(positions_ok, "meşaleler duvar hizasında (y 1-3 m) olmalı")
	_check(shadows_off, "meşale ışıkları gölge üretmemeli (Forward+ maliyeti)")
	# Meşale seti önbelleğe alınmış olmalı: her meşale kendi ışığını taşır.
	var plain_lights := 0
	for c in mine.get_children():
		if c is OmniLight3D:
			plain_lights += 1
	_check(plain_lights == 0, "görünmez çıplak ışık kalmamalı (meşaleye taşındı)")
	mine.queue_free()
	_finish()

# --- 5) "Oyun hissi" geri bildirim kancaları --------------------------------

func test_feedback_hooks_exist() -> void:
	var checks := [
		["res://scripts/player.gd", "_show_floating_text"],
		["res://scripts/player.gd", "_impact_freeze"],
		["res://scripts/player/player_hud.gd", "func flash_screen("],
		["res://scripts/player/player_hud.gd", "func health_flash("],
		["res://scripts/player/player_hud.gd", "_update_bar_alerts("],
		["res://scripts/player/player_inventory.gd", "func _pulse_slot("],
		["res://scripts/gold_ore.gd", "_show_floating_text"],
		["res://scripts/gold_ore.gd", "spawn_sparkle_particles"],
		["res://scripts/world/quest_system.gd", "func _score_popup("],
		["res://scripts/world/quest_system.gd", "_hud_flash("],
		["res://scripts/sfx.gd", "static func spawn_sparkle_particles"],
	]
	for pair in checks:
		var f := FileAccess.open(str(pair[0]), FileAccess.READ)
		if f == null:
			_check(false, "%s okunamadı" % pair[0])
			continue
		var text := f.get_as_text()
		f.close()
		_check(text.find(str(pair[1])) != -1, "%s içinde '%s' bulunamadı" % [pair[0], pair[1]])
	_finish()

# --- 6) Kalite ön ayarı / FOV kablolaması -----------------------------------

func test_quality_preset_and_fov_are_wired() -> void:
	var preset: Dictionary = GraphicsQuality.preset(GraphicsQuality.Level.MEDIUM)
	_check(preset.has("shadows"), "orta kalite ön ayarında gölge anahtarı olmalı")
	_check(bool(preset.get("shadows", false)), "orta kalitede gölgeler açık olmalı")
	# FOV: player._ready menüdeki kayıtlı değeri uygular (kamera 90'da kalmaz).
	var f := FileAccess.open("res://scripts/player.gd", FileAccess.READ)
	_check(f != null, "player.gd okunabilmeli")
	if f != null:
		var text := f.get_as_text()
		f.close()
		_check(text.find("set_base_fov(GameSettings.fov)") != -1, "oyuncu FOV'u kayıttan uygulanmalı")
		_check(text.find("_crosshair_kick") != -1, "ateş açılması için çapraz işaret kancası olmalı")
		_check(text.find("cross.set_spread") != -1, "çapraz işaret yayılması her karede beslenmeli")
	_finish()
