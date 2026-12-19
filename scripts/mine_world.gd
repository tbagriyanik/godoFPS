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
	_spawn_spiders(grid)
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
			if (x + y) % 4 == 0:
				var lamp := OmniLight3D.new()
				lamp.light_color = Color(1.0, 0.58, 0.22)
				lamp.light_energy = 1.0
				lamp.omni_range = 5.5
				lamp.position = center + Vector3(0.0, 2.45, 0.0)
				add_child(lamp)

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
	# Varyant karışımı: çoğunluk normal, birkaçı hızlı, biri iri.
	var variants := ["normal", "fast", "normal", "brute", "fast", "bombardier", "normal"]
	for i in count:
		var c := open_cells[i]
		var sp := CharacterBody3D.new()
		sp.name = "MineSpider_%d" % i
		sp.set_script(spider_script)
		sp.variant = variants[i % variants.size()]
		sp.position = Vector3(float(c.x) * CELL_SIZE, 0.0, float(c.y) * CELL_SIZE)
		add_child(sp)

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
