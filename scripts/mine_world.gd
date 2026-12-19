extends Node3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Güneydeki mağara girişinden girilen labirent altın madeni.

const CELL_SIZE := 4.0
const WALL_H := 3.6
const MAZE_W := 11
const MAZE_H := 11

var mined_gold := 0
var _gold_counter_label: RichTextLabel = null
## Hazine hücresi (meşale yerleşimi için) ve son yerleştirilen meşale yönü.
var _end_cell := Vector2i(1, 1)
var _last_wall_dir := Vector3.ZERO

# Mine örümcekleri kill'i ana dünyaya iletir; burada kuyruğa alınır.
func report_event(event: String) -> void:
	if event == "spider_kill":
		GameSession.pending_spider_kills += 1
const SkySystemScript := preload("res://scripts/world/sky_system.gd")
const MapLookScript := preload("res://scripts/world/map_look.gd")
const UIIcons := preload("res://scripts/ui_icons.gd")

func _ready() -> void:
	_setup_environment()
	GameSettings.ensure_loaded()
	GraphicsQuality.apply(GameSettings.quality, self)
	var grid := _generate_maze(MAZE_W, MAZE_H)
	_build_maze_geometry(grid)
	_build_corridor_details(grid)
	_spawn_exit()
	_spawn_gold_ores(grid)
	_spawn_end_treasure(grid)
	_light_landmarks(grid)
	_spawn_spiders(grid)
	_spawn_guardians(grid)
	_build_mine_hud()
	_spawn_player()
	var session := get_node_or_null("/root/GameSession")
	if session:
		session.set("world_load_progress", 1.0)
		session.set("world_ready", true)
		if session.has_method("hide_loading"):
			session.call_deferred("hide_loading")
		if session.has_method("preload_game_scenes"):
			session.call_deferred("preload_game_scenes")

func _build_mine_hud() -> void:
	var cl := get_node_or_null("HUD") as CanvasLayer
	if cl == null:
		cl = CanvasLayer.new()
		cl.name = "HUD"
		add_child(cl)
	cl.layer = 2
	_gold_counter_label = RichTextLabel.new()
	_gold_counter_label.fit_content = true
	_gold_counter_label.scroll_active = false
	UIIcons.set_rich_text(_gold_counter_label, _tr("mine.gold_counter") % 0, 20)
	_gold_counter_label.add_theme_font_size_override("font_size", 20)
	_gold_counter_label.add_theme_color_override("default_color", Color(1.0, 0.85, 0.25))
	_gold_counter_label.position = Vector2(20, 20)
	cl.add_child(_gold_counter_label)

func add_mined_gold(amount: int) -> void:
	mined_gold += amount
	if _gold_counter_label:
		UIIcons.set_rich_text(_gold_counter_label, _tr("mine.gold_counter") % mined_gold, 20)
		# Sayaç her kazanımda kısa süre büyür: ilerleme "hissedilir".
		_gold_counter_label.pivot_offset = _gold_counter_label.size * 0.5
		_gold_counter_label.scale = Vector2(1.3, 1.3)
		var tw: Tween = _gold_counter_label.create_tween()
		tw.tween_property(_gold_counter_label, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _setup_environment() -> void:
	var env := Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	SkySystemScript.new().setup_cave(env)
	# Mağara karanlığı ve sis aralığı korunur; tonemap/renk/bloom ayarları ana haritayla ortak.
	MapLookScript.apply_post_look(env)

func _generate_maze(w: int, h: int) -> Array:
	var grid: Array = []
	for y in h:
		var row: Array = []
		for x in w:
			row.append(1) # 1 = duvar, 0 = yol
		grid.append(row)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var stack: Array[Vector2i] = [Vector2i(1, 1)]
	grid[1][1] = 0
	var dirs := [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var shuffled := dirs.duplicate()
		shuffled.shuffle()
		var moved := false
		for d in shuffled:
			var nx: int = cur.x + d.x
			var ny: int = cur.y + d.y
			if nx > 0 and nx < w - 1 and ny > 0 and ny < h - 1 and grid[ny][nx] == 1:
				grid[cur.y + d.y / 2][cur.x + d.x / 2] = 0
				grid[ny][nx] = 0
				stack.append(Vector2i(nx, ny))
				moved = true
				break
		if not moved:
			stack.pop_back()
	return grid

func _build_maze_geometry(grid: Array) -> void:
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/rock.gdshader")

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.12, 0.11, 0.1)
	floor_mat.roughness = 0.98

	var total_w := float(MAZE_W) * CELL_SIZE
	var total_h := float(MAZE_H) * CELL_SIZE

	# Zemin
	var floor_body := StaticBody3D.new()
	var fcol := CollisionShape3D.new()
	var fsh := BoxShape3D.new(); fsh.size = Vector3(total_w, 0.5, total_h)
	fcol.shape = fsh; fcol.position = Vector3(total_w * 0.5 - CELL_SIZE * 0.5, -0.25, total_h * 0.5 - CELL_SIZE * 0.5)
	floor_body.add_child(fcol)
	var fmi := MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = fsh.size; fm.material = floor_mat
	fmi.mesh = fm; fmi.position = fcol.position
	floor_body.add_child(fmi)
	add_child(floor_body)

	# Tavan
	var ceil_mi := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(total_w, 0.4, total_h); cm.material = wall_mat
	ceil_mi.mesh = cm
	ceil_mi.position = Vector3(total_w * 0.5 - CELL_SIZE * 0.5, WALL_H + 0.2, total_h * 0.5 - CELL_SIZE * 0.5)
	add_child(ceil_mi)

	# Duvarlar
	for y in MAZE_H:
		for x in MAZE_W:
			if grid[y][x] == 1:
				var wb := StaticBody3D.new()
				wb.position = Vector3(float(x) * CELL_SIZE, WALL_H * 0.5, float(y) * CELL_SIZE)
				var wc := CollisionShape3D.new()
				var ws := BoxShape3D.new(); ws.size = Vector3(CELL_SIZE, WALL_H, CELL_SIZE)
				wc.shape = ws
				wb.add_child(wc)
				var wm := MeshInstance3D.new()
				var wmesh := BoxMesh.new(); wmesh.size = ws.size; wmesh.material = wall_mat
				wm.mesh = wmesh
				wb.add_child(wm)
				add_child(wb)

func _build_corridor_details(grid: Array) -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.24, 0.12, 0.055)
	wood_mat.roughness = 0.9
	for y in range(1, MAZE_H - 1):
		for x in range(1, MAZE_W - 1):
			if grid[y][x] != 0 or (x + y) % 2 != 0:
				continue
			var center := Vector3(float(x) * CELL_SIZE, 0.0, float(y) * CELL_SIZE)
			var horizontal: bool = grid[y][x - 1] == 0 or grid[y][x + 1] == 0
			var post_axis := Vector3(0.0, 0.0, 1.0) if horizontal else Vector3(1.0, 0.0, 0.0)
			var beam_size := Vector3(0.22, 0.2, 3.1) if horizontal else Vector3(3.1, 0.2, 0.22)
			for side in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.18, WALL_H - 0.2, 0.18)
				pm.material = wood_mat
				post.mesh = pm
				post.position = center + post_axis * side * 1.45 + Vector3(0.0, (WALL_H - 0.2) * 0.5, 0.0)
				add_child(post)
			var beam := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = beam_size
			bm.material = wood_mat
			beam.mesh = bm
			beam.position = center + Vector3(0.0, WALL_H - 0.2, 0.0)
			add_child(beam)
			# Her 4. koridor hücresi: görünür duvar meşalesi (eskiden yalnızca
			# görünmez bir ışık vardı, mağara "ışıksız" gibi duruyordu).
			if (x + y) % 4 == 0:
				_add_wall_torch(grid, x, y)

## Meşaleyi verilen hücrede, duvar yönüne bakan duvara monte eder.
func _place_torch(x: int, y: int, wall_dir: Vector3, energy: float = 1.45, radius: float = 6.8) -> void:
	var torch := Torch.new()
	# Duvarın 0.3 m önünde, oyuncunun göz hizasının biraz üstünde
	torch.position = Vector3(float(x) * CELL_SIZE, 2.05, float(y) * CELL_SIZE) + wall_dir * (CELL_SIZE * 0.5 - 0.3)
	# Duvardan içeri doğru eğik: +Y ekseni koridora yaslanır
	var tilt := deg_to_rad(30.0)
	var up := (Vector3.UP * cos(tilt) - wall_dir * sin(tilt)).normalized()
	var right := Vector3.UP.cross(up)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	right = right.normalized()
	var fwd := right.cross(up).normalized()
	torch.basis = Basis(right, up, fwd)
	add_child(torch)
	torch.setup(energy, radius)

## Hücreye komşu duvara meşale yerleştirir. Duvar yoksa (kavşak) meşale
## konmaz: boşluğa asılı görünmesin. exclude: bu yönler atlanır.
## Yerleştirilen yön _last_wall_dir'e yazılır (aynı duvara ikinci meşale için).
func _add_wall_torch(grid: Array, x: int, y: int, exclude: Array = [], energy: float = 1.45, radius: float = 6.8) -> bool:
	var dirs := [Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0)]
	var cells := [Vector2i(x + 1, y), Vector2i(x - 1, y), Vector2i(x, y + 1), Vector2i(x, y - 1)]
	for i in 4:
		var c: Vector2i = cells[i]
		if dirs[i] in exclude:
			continue
		if c.x >= 0 and c.x < MAZE_W and c.y >= 0 and c.y < MAZE_H and grid[c.y][c.x] == 1:
			_place_torch(x, y, dirs[i], energy, radius)
			_last_wall_dir = dirs[i]
			return true
	return false

## Giriş ve hazine odası gibi önemli noktaları meşalelerle aydınlatır:
## oyuncu mağaraya girdiğinde karanlığa düşmez, hazine de fark edilir.
func _light_landmarks(grid: Array) -> void:
	# Giriş: çıkış portalının yanındaki iki duvara birer meşale
	if _add_wall_torch(grid, 1, 1):
		_add_wall_torch(grid, 1, 1, [_last_wall_dir])
	# Hazine odası: karşılıklı iki duvara daha parlak meşale. Hücre kavşaksa
	# (komşu duvar yok) koridor komşuları denenir.
	if _add_wall_torch(grid, _end_cell.x, _end_cell.y, [], 1.9, 8.5):
		_add_wall_torch(grid, _end_cell.x, _end_cell.y, [_last_wall_dir], 1.9, 8.5)
	else:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c := Vector2i(_end_cell.x + d.x, _end_cell.y + d.y)
			if c.x < 0 or c.x >= MAZE_W or c.y < 0 or c.y >= MAZE_H:
				continue
			if grid[c.y][c.x] != 0:
				continue
			if _add_wall_torch(grid, c.x, c.y, [], 1.9, 8.5):
				break

func _spawn_exit() -> void:
	var exit_node := StaticBody3D.new()
	exit_node.name = "MineExit"
	exit_node.position = Vector3(CELL_SIZE * 1.0, 0.0, CELL_SIZE * 1.0 - 1.3)
	var sh := BoxShape3D.new(); sh.size = Vector3(1.4, 2.2, 0.6)
	var col := CollisionShape3D.new(); col.shape = sh; col.position.y = 1.1
	exit_node.add_child(col)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.75, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.6, 0.3)
	mat.emission_energy_multiplier = 0.8
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.2, 2.0, 0.3); bm.material = mat
	mi.mesh = bm; mi.position.y = 1.0
	exit_node.add_child(mi)
	exit_node.set_script(load("res://scripts/mine_exit.gd"))
	add_child(exit_node)

func _spawn_gold_ores(grid: Array) -> void:
	var open_cells: Array[Vector2i] = []
	for y in MAZE_H:
		for x in MAZE_W:
			if grid[y][x] == 0 and not (x == 1 and y == 1) and _has_adjacent_wall(grid, x, y):
				open_cells.append(Vector2i(x, y))
	open_cells.shuffle()
	var count := mini(18, open_cells.size())
	var ore_script := load("res://scripts/gold_ore.gd")
	for i in count:
		var c := open_cells[i]
		var ore := StaticBody3D.new()
		ore.name = "GoldOre_%d" % i
		ore.set_script(ore_script)
		ore.position = Vector3(float(c.x) * CELL_SIZE, 0.0, float(c.y) * CELL_SIZE) + _ore_wall_offset(grid, c.x, c.y)
		add_child(ore)

func _has_adjacent_wall(grid: Array, x: int, y: int) -> bool:
	return grid[y][x - 1] == 1 or grid[y][x + 1] == 1 or grid[y - 1][x] == 1 or grid[y + 1][x] == 1

func _ore_wall_offset(grid: Array, x: int, y: int) -> Vector3:
	var choices: Array[Vector3] = []
	if grid[y][x - 1] == 1:
		choices.append(Vector3(-1.35, 0.0, 0.0))
	if grid[y][x + 1] == 1:
		choices.append(Vector3(1.35, 0.0, 0.0))
	if grid[y - 1][x] == 1:
		choices.append(Vector3(0.0, 0.0, -1.35))
	if grid[y + 1][x] == 1:
		choices.append(Vector3(0.0, 0.0, 1.35))
	return choices[randi() % choices.size()] if not choices.is_empty() else Vector3.ZERO

func _spawn_end_treasure(grid: Array) -> void:
	var end_cell := Vector2i(1, 1)
	var farthest := -1.0
	for y in MAZE_H:
		for x in MAZE_W:
			if grid[y][x] != 0:
				continue
			var distance := Vector2(x - 1, y - 1).length_squared()
			if distance > farthest:
				farthest = distance
				end_cell = Vector2i(x, y)
	_end_cell = end_cell
	var player := get_node_or_null("Player")
	if player and bool(player.get("mine_end_reward_claimed")):
		return
	var chest := StaticBody3D.new()
	chest.name = "MineEndTreasure"
	chest.set_script(load("res://scripts/mine_treasure.gd"))
	chest.set("gold_amount", 250)
	chest.position = Vector3(float(end_cell.x) * CELL_SIZE, 0.0, float(end_cell.y) * CELL_SIZE)
	add_child(chest)

func _spawn_spiders(grid: Array) -> void:
	var open_cells: Array[Vector2i] = []
	for y in MAZE_H:
		for x in MAZE_W:
			if grid[y][x] == 0 and (abs(x - 1) + abs(y - 1)) > 3:
				open_cells.append(Vector2i(x, y))
	open_cells.shuffle()
	var count := mini(6, open_cells.size())
	var spider_script := load("res://scripts/mine_spider.gd")
	# Varyant karışımı: çoğunluk normal, birkaçı hızlı, biri iri, biri zırhlı.
	var variants := ["normal", "fast", "normal", "brute", "fast", "armored", "bombardier", "normal"]
	for i in count:
		var c := open_cells[i]
		var sp := CharacterBody3D.new()
		sp.name = "MineSpider_%d" % i
		sp.set_script(spider_script)
		sp.variant = variants[i % variants.size()]
		sp.position = Vector3(float(c.x) * CELL_SIZE, 0.0, float(c.y) * CELL_SIZE)
		add_child(sp)

## Maden muhafızı: derin koridorlarda bekleyen ağır yaratık. Oyuncunun çıkışına
## yakın olmasın diye en uzak hücrelere yerleştirilir; ödülü de büyüktür.
func _spawn_guardians(grid: Array) -> void:
	var far_cells: Array[Vector2i] = []
	for y in MAZE_H:
		for x in MAZE_W:
			if grid[y][x] != 0:
				continue
			var d := Vector2(float(x - 1), float(y - 1)).length()
			if d > float(MAZE_W) * 0.45:
				far_cells.append(Vector2i(x, y))
	if far_cells.is_empty():
		return
	far_cells.shuffle()
	var guardian_script := load("res://scripts/mine_guardian.gd")
	var count := mini(2, far_cells.size())
	for i in count:
		var c := far_cells[i]
		var g := CharacterBody3D.new()
		g.name = "MineGuardian_%d" % i
		g.set_script(guardian_script)
		g.position = Vector3(float(c.x) * CELL_SIZE, 0.0, float(c.y) * CELL_SIZE)
		add_child(g)
		# Muhafızın dibinde bir meşale: silueti okunabilsin.
		_add_wall_torch(grid, c.x, c.y, [], 1.7, 7.5)

## Harita dışına düşen oyuncu için kurtarma noktası (maden giriş noktası).
func nearest_rescue_point(_from_pos: Vector3) -> Vector3:
	return Vector3(CELL_SIZE * 1.0, 0.2, CELL_SIZE * 1.0 + 0.5)

func _spawn_player() -> void:
	var player := get_node_or_null("Player")
	if player == null:
		return
	player.position = Vector3(CELL_SIZE * 1.0, 0.2, CELL_SIZE * 1.0 + 0.5)
	var session := get_node_or_null("/root/GameSession")
	if session and session.has_method("restore_player"):
		session.restore_player(player)
	if player.has_method("set_mine_mode"):
		player.set_mine_mode(true)
	if player.has_method("_show_toast"):
		player._show_toast(_tr("mine.entered"))
