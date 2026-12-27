class_name BaseBuilding
extends RefCounted

## Üs kurma, yapı yerleştirme, üretim tarifeleri, gece saldırısı ve
## kamp ateşi güvenli bölgesi yöneticisi. WorldGen tarafından oluşturulur.

const GroupCache := preload("res://scripts/group_cache.gd")
const UIIcons := preload("res://scripts/ui_icons.gd")

# --- Yapı tanımları -------------------------------------------------------
# Her yapı: {scene: yol, cost: {kaynak: miktar}, level_value: üs katkısı,
#            interact: etkileşimli mi, category: üretim kategorisi veya ""}
const STRUCTURES: Dictionary = {
	"wall": {
		"scene": "res://scripts/base/wall.gd",
		"cost": {"wood": 5},
		"level_value": 1,
		"interact": false,
		"category": "",
		"hint_key": "build.hint.wall",
	},
	"floor": {
		"scene": "res://scripts/base/floor.gd",
		"cost": {"wood": 4, "stone": 2},
		"level_value": 1,
		"interact": false,
		"category": "",
		"hint_key": "build.hint.floor",
	},
	"door": {
		"scene": "res://scripts/base/door.gd",
		"cost": {"wood": 6},
		"level_value": 1,
		"interact": false,
		"category": "",
		"hint_key": "build.hint.door",
	},
	"window": {
		"scene": "res://scripts/base/window.gd",
		"cost": {"wood": 4, "stone": 2},
		"level_value": 1,
		"interact": false,
		"category": "",
		"hint_key": "build.hint.window",
	},
	"roof": {
		"scene": "res://scripts/base/roof.gd",
		"cost": {"wood": 8},
		"level_value": 1,
		"interact": false,
		"category": "",
		"hint_key": "build.hint.roof",
	},
	"chest": {
		"scene": "res://scripts/chest.gd",
		"cost": {"wood": 10},
		"level_value": 2,
		"interact": true,
		"category": "",
		"hint_key": "build.hint.chest",
	},
	"bed": {
		"scene": "res://scripts/bed.gd",
		"cost": {"wood": 12},
		"level_value": 2,
		"interact": true,
		"category": "",
		"hint_key": "build.hint.bed",
	},
	"defense_tower": {
		"scene": "res://scripts/base/defense_tower.gd",
		"cost": {"wood": 15, "stone": 10},
		"level_value": 3,
		"interact": false,
		"category": "",
		"hint_key": "build.hint.defense_tower",
	},
	"workbench": {
		"scene": "res://scripts/base/workbench.gd",
		"cost": {"wood": 10, "stone": 5},
		"level_value": 3,
		"interact": true,
		"category": "workbench",
		"hint_key": "build.hint.workbench",
	},
	"furnace": {
		"scene": "res://scripts/base/furnace.gd",
		"cost": {"stone": 15, "wood": 10},
		"level_value": 3,
		"interact": true,
		"category": "furnace",
		"hint_key": "build.hint.furnace",
	},
	"blacksmith": {
		"scene": "res://scripts/base/blacksmith.gd",
		"cost": {"stone": 20, "wood": 10},
		"level_value": 4,
		"interact": true,
		"category": "blacksmith",
		"hint_key": "build.hint.blacksmith",
	},
}

# Üs seviye eşikleri (toplam level_value puanı)
const LEVEL_THRESHOLDS := [0, 4, 10, 18, 28, 40]

# Kamp ateşi güvenli alanı yarıçapı: bu mesafe içinde düşman spawn olmaz
# ve düşman ateşe girdiğinde hasar alır.
const SAFE_ZONE_RADIUS := 12.0

# Gece saldırısı ayarları
const NIGHT_ATTACK_MIN_INTERVAL := 120.0  # saldırılar arası minimum saniye
const NIGHT_ATTACK_BASE_CHANCE := 0.002   # her saniye temel saldırı ihtimali

# Duvar ölçüleri (scripts/base/wall.gd ile aynı) ve snap ayarları
const WALL_WIDTH := 3.0
const WALL_THICKNESS := 0.5
const WALL_SNAP_DISTANCE := 1.8
const WALL_GRID := 0.5
# Duvar dışı yapılar için snap ayarları
const NON_WALL_GRID := 0.5
const OPENING_SNAP_DISTANCE := 2.4   # kapı/pencere → duvar açıklığına snap
const SLAB_SNAP_DISTANCE := 2.4      # yer/çatı → duvar/yer kenarına snap
const SLAB_HALF := 1.5               # 3x3 platformun yarı kenarı

var world
var player

# Yerleştirilmiş yapılar: [{id, type, pos, rot_y}]
var structures: Array[Dictionary] = []
var _next_structure_id: int = 0

# Üs seviyesi
var base_level: int = 0

# Build modu durumu
var build_mode: bool = false
var selected_type: String = ""
var ghost: Node3D = null
var ghost_valid: bool = false
var _ghost_rotation: float = 0.0
var _place_timer: float = 0.0
var _editing_structure: Dictionary = {}
# Fare ışınının son frame'de çarptığı mevcut yapı (dönüşüm için)
var _ray_hit_structure: Node3D = null
# Snap sonucunda gelen rot_y (NAN = snap yok, _ghost_rotation kullanılır)
var _snap_rot_override := NAN

# Tarifler: recipe_id -> tanım
var recipes: Dictionary = {}
var unlocked_recipes: Array = []
var _craft_station: Node = null  # şu an açık üretim istasyonu

# Gece saldırısı
var night_attack_timer: float = 0.0
var night_attack_wave: int = 0
var attack_active: bool = false
var _next_attack_time: float = 0.0
var _attack_warned: bool = false

func _init(w, p) -> void:
	world = w
	player = p
	_register_recipes()
	_recalculate_level()

## RefCounted'da get_tree() yok; dünya düğümü üzerinden erişilir.
func _scene_tree() -> SceneTree:
	return world.get_tree() if world is Node else null

func _viewport() -> Viewport:
	return world.get_viewport() if world is Node else null

## Tarif defterini kaydeder. Her tarif: üretilen eşya, maliyet, kilit şartı.
func _register_recipes() -> void:
	recipes = {
		# Çalışma masası tarifleri
		"arrow_craft": {
			"name_key": "craft.arrow", "category": "workbench",
			"cost": {"wood": 2, "stone": 1},
			"result": {"arrow_count": 4},
			"unlock": {"base_level": 1},
			"work_time": 1.0,
		},
		"bolt_craft": {
			"name_key": "craft.bolt", "category": "workbench",
			"cost": {"wood": 1, "stone": 2},
			"result": {"bolt_count": 3},
			"unlock": {"base_level": 2},
			"work_time": 1.0,
		},
		"wooden_sword": {
			"name_key": "craft.wooden_sword", "category": "workbench",
			"cost": {"wood": 8},
			"result": {"item": "wooden_sword"},
			"unlock": {"base_level": 1},
			"work_time": 2.0,
		},
		# Fırın tarifleri (pişirme / eritme)
		"cook_meat_furnace": {
			"name_key": "craft.cook_meat", "category": "furnace",
			"cost": {"meat_count": 1},
			"result": {"cooked_meat_count": 1},
			"unlock": {"base_level": 1},
			"work_time": 4.0,
		},
		# Demirci tarifleri (silah ve zırh)
		"stone_sword": {
			"name_key": "craft.stone_sword", "category": "blacksmith",
			"cost": {"stone": 10, "wood": 5},
			"result": {"item": "stone_sword"},
			"unlock": {"base_level": 2},
			"work_time": 3.0,
		},
		"iron_sword": {
			"name_key": "craft.iron_sword", "category": "blacksmith",
			"cost": {"stone": 20, "wood": 10},
			"result": {"item": "iron_sword"},
			"unlock": {"base_level": 4},
			"work_time": 5.0,
		},
		"armor_upgrade_1": {
			"name_key": "craft.armor_1", "category": "blacksmith",
			"cost": {"stone": 15, "wood": 10},
			"result": {"armor": 1},
			"unlock": {"base_level": 2},
			"work_time": 4.0,
		},
		"armor_upgrade_2": {
			"name_key": "craft.armor_2", "category": "blacksmith",
			"cost": {"stone": 30, "wood": 20},
			"result": {"armor": 2},
			"unlock": {"base_level": 4},
			"work_time": 6.0,
		},
		"armor_upgrade_3": {
			"name_key": "craft.armor_3", "category": "blacksmith",
			"cost": {"stone": 50, "wood": 30},
			"result": {"armor": 3},
			"unlock": {"base_level": 5},
			"work_time": 8.0,
		},
	}
	_unlocked_recipes_recalc()

## Belirli bir tarifin tanımını döndürür (UI için).
func get_recipe_def(rid: String) -> Dictionary:
	return recipes.get(rid, {})

## Belirli bir üretim istasyonunun kategorisine göre kilitli olmayan tarifleri döndürür.
func get_available_recipes(category: String) -> Array:
	var out: Array = []
	for rid in recipes.keys():
		var r: Dictionary = recipes[rid]
		if r.category != category:
			continue
		if not _is_recipe_unlocked(rid):
			continue
		out.append(rid)
	out.sort()
	return out

func _is_recipe_unlocked(rid: String) -> bool:
	return unlocked_recipes.has(rid)

## Kilitli olmayan tarifleri yeniden hesaplar (üs seviye değiştiğinde çağrılır).
func _unlocked_recipes_recalc() -> void:
	unlocked_recipes.clear()
	for rid in recipes.keys():
		var r: Dictionary = recipes[rid]
		var unlock: Dictionary = r.get("unlock", {})
		var ok := true
		if unlock.has("base_level") and base_level < int(unlock["base_level"]):
			ok = false
		if ok:
			unlocked_recipes.append(rid)

## Üs seviyesini yerleştirilmiş yapılara göre yeniden hesaplar.
func _recalculate_level() -> int:
	var total := 0
	for s in structures:
		var def: Dictionary = STRUCTURES.get(s.get("type", ""), {})
		total += int(def.get("level_value", 0))
	var new_level := 0
	for i in range(LEVEL_THRESHOLDS.size()):
		if total >= LEVEL_THRESHOLDS[i]:
			new_level = i
	base_level = new_level
	_unlocked_recipes_recalc()
	return base_level

## Toplam yapı sayısı.
func _get_structure_count() -> int:
	return structures.size()

## Belirli bir yapının maliyetini döndürür.
func get_structure_cost(type_name: String) -> Dictionary:
	var def: Dictionary = STRUCTURES.get(type_name, {})
	return def.get("cost", {})

## Oyuncunun kaynak miktarını döndürür (UI için).
func resource_amount(key: String) -> int:
	return _resource_amount(key)

## Seçili yapının maliyetine göre oyuncu yeterli kaynağa sahip mi?
func can_afford(type_name: String) -> bool:
	var cost: Dictionary = get_structure_cost(type_name)
	for key in cost.keys():
		if _resource_amount(str(key)) < int(cost[key]):
			return false
	return true

## Eksik kaynakları döndürür: {resource_key: missing_amount}
func get_missing_resources(type_name: String) -> Dictionary:
	var out: Dictionary = {}
	var cost: Dictionary = get_structure_cost(type_name)
	for key in cost.keys():
		var need := int(cost[key])
		var have := _resource_amount(str(key))
		if have < need:
			out[key] = need - have
	return out

## Belirli bir yapı türünden kaç tane var.
func count_of_type(type_name: String) -> int:
	var c := 0
	for s in structures:
		if s.get("type", "") == type_name:
			c += 1
	return c

## Güvenli bölge: aktif kamp ateşinin yakını VEYA oyuncunun inşa ettiği
## dinamik yapıların (zemin, çatı, duvar, kapı, pencere, yatak) içi/yakını.
func is_in_safe_zone(pos: Vector3) -> bool:
	var tree := _scene_tree()
	if tree == null:
		return false
	for n in GroupCache.nodes_in_group(tree, "fires", 0.3):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if bool(n.get("is_extinguished")):
			continue
		if pos.distance_to(n.global_position) <= SAFE_ZONE_RADIUS:
			return true
	for s in structures:
		var t := str(s.get("type", ""))
		if t not in ["floor", "roof", "wall", "door", "window", "bed"]:
			continue
		var sp: Vector3 = s.get("pos", Vector3.ZERO)
		if Vector2(pos.x - sp.x, pos.z - sp.z).length() <= 4.5:
			return true
	return false

## Güvenli bölgedeki en yakın aktif ateşi döner (yoksa null).
func get_nearest_fire(pos: Vector3) -> Node:
	var tree := _scene_tree()
	if tree == null:
		return null
	var best: Node = null
	var best_d := 1e9
	for n in GroupCache.nodes_in_group(tree, "fires", 0.3):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if bool(n.get("is_extinguished")):
			continue
		var d := pos.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best if best_d <= SAFE_ZONE_RADIUS else null

## Güvenli bölgedeki bir düşmana hasar verir (ateşe yaklaştığında çağrılır).
func damage_in_safe_zone(target: Node3D, damage: float) -> bool:
	if not is_in_safe_zone(target.global_position):
		return false
	if target.has_method("take_damage"):
		target.take_damage(damage)
	elif target.has_method("hit_by_projectile"):
		target.hit_by_projectile(target.global_position)
	return true

# --- Yapı yerleştirme ------------------------------------------------------

func enter_build_mode(type_name: String) -> void:
	if not STRUCTURES.has(type_name):
		return
	exit_build_mode(false)
	build_mode = true
	selected_type = type_name
	_ghost_rotation = 0.0
	_place_timer = 0.0
	_spawn_ghost()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Seren, oyuncu üs kurmaya başladığında çiftliğe yardım etmeye gider.
	# Düzenleme modunda da bu davranışın çalışması istenir; NPC kendi içinde
	# zaten devam eden işi tekrar başlatmayacak şekilde korunur.
	var world_scene: Node = world if world and is_instance_valid(world) else (_scene_tree().current_scene if _scene_tree() else null)
	if world_scene:
		var seren: Node = world_scene.get_node_or_null("GirlNPC")
		if seren and seren.has_method("start_farm_work"):
			seren.start_farm_work()
	# İnşaat arayüzünü güncelle
	var world := _scene_tree().current_scene if _scene_tree() else null
	var build_ui = world.get_node_or_null("BuildUI") if world else null
	if build_ui == null and world:
		build_ui = world.get_meta("BuildUI", null)
	if build_ui and build_ui.has_method("set_type"):
		build_ui.set_type(type_name)
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("build.mode_entered") % _tr("build.name." + type_name))

func exit_build_mode(recapture_mouse: bool = true) -> void:
	build_mode = false
	selected_type = ""
	_ray_hit_structure = null
	_snap_rot_override = NAN
	if ghost and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	ghost_valid = false
	# İnşaat arayüzünü gizle
	var world := _scene_tree().current_scene if _scene_tree() else null
	var build_ui = world.get_node_or_null("BuildUI") if world else null
	if build_ui == null and world:
		build_ui = world.get_meta("BuildUI", null)
	if build_ui and build_ui.has_method("hide_ui"):
		build_ui.hide_ui()
	# Düzenleme iptal edildiyse eski yapıyı geri kur.
	if not _editing_structure.is_empty():
		_rebuild_structure(_editing_structure)
		_editing_structure.clear()
	if recapture_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Build modundan çıkarır; düzenleme modundaysa yapıyı eski yerine geri koyar.
func cancel_build_mode() -> void:
	if not build_mode:
		return
	var was_editing := not _editing_structure.is_empty()
	exit_build_mode()
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("build.edit_canceled" if was_editing else "build.mode_canceled"))

## Seçili (düzenlenen veya nişan alınan) yapıyı kalıcı olarak siler.
func destroy_selected_structure() -> bool:
	if not build_mode:
		return false
	var destroyed_type := ""
	if not _editing_structure.is_empty():
		destroyed_type = str(_editing_structure.get("type", ""))
		_editing_structure.clear()
	elif _ray_hit_structure != null and is_instance_valid(_ray_hit_structure):
		var idx := _structure_index_for(_ray_hit_structure)
		if idx < 0:
			return false
		destroyed_type = str(structures[idx].get("type", ""))
		var node = structures[idx].get("node")
		if node and is_instance_valid(node):
			node.queue_free()
		structures.remove_at(idx)
	else:
		return false
	var def: Dictionary = STRUCTURES.get(destroyed_type, {})
	var cost: Dictionary = def.get("cost", {})
	for key in cost.keys():
		_resource_add(str(key), int(cost[key]))
	_recalculate_level()
	SFX.play_2d(SFX.make_craft_sound())
	var menu: Node = world.get_node_or_null("Menu") if world else null
	if menu and menu.has_method("_save_all"):
		menu.call_deferred("_save_all")
	exit_build_mode()
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("build.destroyed") % _tr("build.name." + destroyed_type))
	return true

func _cycle_build_type(step: int) -> void:
	var types: Array = STRUCTURES.keys()
	if types.is_empty():
		return
	var idx := types.find(selected_type)
	if idx < 0:
		idx = 0
	var next_type: String = str(types[posmod(idx + step, types.size())])
	enter_build_mode(next_type)

## Build modundayken girdi işler. Tüketilen girdi için true döner.
## Kontroller: Enter onaylar/yerleştirir, Esc ve sol-sağ fare iptal eder,
## Q/E (ve tekerlek) döndürür, Z/C tür değiştirir, B moddan çıkar.
## Panel açıkken fare yalnızca menü seçimindedir.
func handle_build_input(event: InputEvent) -> bool:
	if not build_mode:
		return false
	# Tekerlek her zaman ghost'u döndürür (menü açıkken de).
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			rotate_ghost(1)
			return true
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rotate_ghost(-1)
			return true
	# Tür seçim paneli açıkken fare "menü modu"ndadır: tıklamalar yalnızca
	# menüye gider; sol tık yerleştirmez, sağ tık iptal eder.
	if _build_ui_visible():
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				cancel_build_mode()
			return true
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_Z, KEY_C, KEY_ESCAPE, KEY_B:
					return false  # BuildUI ve B-toggle yönetsin
				KEY_DELETE:
					destroy_selected_structure()
					return true
				KEY_ENTER, KEY_KP_ENTER:
					# Panelde Enter: nişan bir yapıdaysa onu kaldırıp taşıma
					# moduna al; değilse paneli onaylayıp yerleştirme moduna geç
					if _ray_hit_structure != null and is_instance_valid(_ray_hit_structure) \
							and _structure_index_for(_ray_hit_structure) >= 0:
						begin_edit_structure(_ray_hit_structure)
					else:
						var ui := _get_build_ui()
						if ui and ui.has_method("hide_ui"):
							ui.hide_ui()
					return true
				_:
					return true  # oyun tuşları build moduna sızmasın
		if event is InputEventAction and event.pressed and event.action == "interact":
			return true
		if event is InputEventJoypadButton and event.pressed:
			if InputBindings.event_is("build", event):
				return false
			return true
		return false
	# Panel kapalı: sol ve sağ fare tuşu iptal eder, Enter onaylar.
	if event is InputEventMouseButton and event.pressed:
		cancel_build_mode()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				rotate_ghost(-1)
				return true
			KEY_Z:
				_cycle_build_type(-1)
				return true
			KEY_C:
				_cycle_build_type(1)
				return true
			KEY_E, KEY_R:
				rotate_ghost(1)
				return true
			KEY_ENTER, KEY_KP_ENTER:
				if _place_timer <= 0.0:
					_try_place()
					_place_timer = 0.35
				return true
			KEY_B:
				return false  # _toggle_build_mode çıkış yapsın
			KEY_ESCAPE:
				cancel_build_mode()
				return true
			KEY_DELETE:
				destroy_selected_structure()
				return true
			_:
				return true  # oyun tuşları build moduna sızmasın
	if event is InputEventAction and event.pressed and event.action == "interact":
		# Build modunda E etkileşim değil döndürme olarak kullanılır.
		return true
	if event is InputEventJoypadButton and event.pressed:
		if InputBindings.event_is("build", event):
			return false
		return true
	return false

## BuildUI düğümünü döndürür (yoksa null).
func _get_build_ui() -> Node:
	var world := _scene_tree().current_scene if _scene_tree() else null
	var ui = world.get_node_or_null("BuildUI") if world else null
	if ui == null and world:
		ui = world.get_meta("BuildUI", null)
	return ui

## Tür seçim paneli (BuildUI) şu an görünür mü? Panel açıkken fare menü
## seçimindedir; yerleştirme girdileri beklemeye alınır.
func _build_ui_visible() -> bool:
	var ui := _get_build_ui()
	return ui != null and bool(ui.get("visible"))

## Ghost'u 45 derecelik adımlarla döndürür.
func rotate_ghost(step: int) -> void:
	_ghost_rotation = wrapf(_ghost_rotation + float(step) * deg_to_rad(45.0), 0.0, TAU)
	if ghost and is_instance_valid(ghost):
		ghost.rotation.y = _ghost_rotation

## Mevcut bir yapıyı E ile düzenleme moduna alır.
## Düzenleme sırasında kaynak harcanmaz; iptal edilirse yapı geri gelir.
func begin_edit_structure(node: Node3D) -> void:
	if node == null or not is_instance_valid(node):
		return
	var index := -1
	for i in structures.size():
		if structures[i].get("node") == node:
			index = i
			break
	if index < 0:
		return
	if build_mode:
		exit_build_mode(false)
	var old: Dictionary = structures[index].duplicate()
	old.erase("node")
	_editing_structure = old
	structures.remove_at(index)
	node.queue_free()
	build_mode = true
	selected_type = str(old.get("type", "wall"))
	_ghost_rotation = float(old.get("rot_y", 0.0))
	_place_timer = 0.0
	_spawn_ghost()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if ghost and is_instance_valid(ghost):
		var edit_pos: Vector3 = old.get("pos", Vector3.ZERO)
		if str(old.get("type", "")) == "wall":
			edit_pos.y = _ground_y_at(edit_pos.x, edit_pos.z)
		ghost.global_position = edit_pos
	var world_node := _scene_tree().current_scene if _scene_tree() else null
	var build_ui = world_node.get_node_or_null("BuildUI") if world_node else null
	if build_ui == null and world_node:
		build_ui = world_node.get_meta("BuildUI", null)
	if build_ui and build_ui.has_method("set_type"):
		build_ui.set_type(selected_type)
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("build.edit_mode"))

func select_edit_type(type_name: String) -> void:
	if _editing_structure.is_empty() or not STRUCTURES.has(type_name):
		enter_build_mode(type_name)
		return
	selected_type = type_name
	_spawn_ghost()
	_ghost_rotation = float(_editing_structure.get("rot_y", 0.0))
	if ghost and is_instance_valid(ghost):
		var edit_pos: Vector3 = _editing_structure.get("pos", Vector3.ZERO)
		ghost.global_position = edit_pos

## B tuşu için: nişangâh/fare altında duran mevcut üs yapısını seçer.
## Yapı yoksa çağıran taraf normal inşa modunu açabilir.
func edit_structure_under_cursor() -> bool:
	if build_mode:
		return false
	var cam: Camera3D = null
	var camera_nodes := _scene_tree().get_nodes_in_group("player_camera") if _scene_tree() else []
	if not camera_nodes.is_empty():
		cam = camera_nodes[0] as Camera3D
	if cam == null:
		cam = _scene_tree().current_scene.get_viewport().get_camera_3d() if _scene_tree() and _scene_tree().current_scene else null
	if not (cam is Camera3D):
		return false
	var viewport := cam.get_viewport()
	var aim := viewport.get_visible_rect().size * 0.5 if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else viewport.get_mouse_position()
	var ray_from := cam.project_ray_origin(aim)
	var ray_dir := cam.project_ray_normal(aim).normalized()
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_from + ray_dir * 20.0)
	query.collide_with_areas = false
	var result := cam.get_world_3d().direct_space_state.intersect_ray(query)
	var target := _structure_node_from_collider(result.get("collider")) if result else null
	if target != null and _structure_index_for(target) >= 0:
		begin_edit_structure(target)
		return true
	return false

func _spawn_ghost() -> void:
	if ghost and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = Node3D.new()
	ghost.name = "BuildGhost"
	# Şeffaf bir kutu izi: gerçek yapı boyutuyla aynı
	var def: Dictionary = STRUCTURES.get(selected_type, {})
	var size := Vector3(2.0, 2.5, 2.0)
	match selected_type:
		"wall", "roof":
			size = Vector3(3.0, 3.0, 0.5)
		"chest":
			size = Vector3(1.0, 0.6, 0.6)
		"bed":
			size = Vector3(1.2, 0.65, 2.2)
		"defense_tower":
			size = Vector3(1.6, 3.0, 1.6)
		"workbench", "furnace", "blacksmith":
			size = Vector3(1.2, 1.2, 1.2)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _ghost_material(ghost_valid)
	mi.mesh = bm
	mi.name = "GhostMesh"
	mi.visible = true
	# Yapıların çoğunun odağı tabanda; duvar ghost'u da tabandan yukarı dursun.
	if selected_type == "wall":
		mi.position.y = size.y * 0.5
	ghost.add_child(mi)
	ghost.rotation.y = _ghost_rotation
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = size
	col.shape = cs
	if selected_type == "wall":
		col.position.y = size.y * 0.5
	ghost.add_child(col)
	if world and is_instance_valid(world):
		world.add_child(ghost)

func _ghost_material(valid: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.2, 0.8, 1.0, 0.35) if valid else Color(1.0, 0.2, 0.2, 0.45)
	m.emission_enabled = true
	m.emission = Color(0.2, 0.8, 1.0, 0.5) if valid else Color(1.0, 0.2, 0.2, 0.6)
	m.emission_energy_multiplier = 1.5
	return m

## Build modunda her frame çağrılır: fareyle hedeflenen yere ghost'u taşır,
## geçerliliği kontrol eder ve sol tık ile yerleştirir.
func _process_build(delta: float, cam: Camera3D) -> void:
	_place_timer_update(delta)
	if not build_mode or ghost == null:
		return
	var viewport := _viewport()
	var aim := viewport.get_mouse_position()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		aim = viewport.get_visible_rect().size / 2.0
	var ray_from := cam.project_ray_origin(aim)
	var ray_dir := cam.project_ray_normal(aim).normalized()
	var to := ray_from + ray_dir * 60.0

	var space_state: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_from, to)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var result: Dictionary = space_state.intersect_ray(query)
	_ray_hit_structure = _structure_node_from_collider(result.get("collider")) if result else null

	var target_pos: Vector3
	if result:
		target_pos = result.position
	else:
		target_pos = ray_from + ray_dir * 12.0

	# Yere veya mevcut bir yapının üstüne oturt (duvarlar her zaman zemine basar)
	var ground_y := _ground_y_at(target_pos.x, target_pos.z)
	var base_y := ground_y
	var place_on_surface := selected_type in ["chest", "bed", "workbench", "furnace", "blacksmith"]
	# Yalnızca "floor" gibi alçak platformların üstüne çıkılabilir; duvar/çatı
	# gibi yüksek yüzeylere konursa yapı havada kalır.
	var support_is_floor := false
	if _ray_hit_structure != null:
		var si := _structure_index_for(_ray_hit_structure)
		support_is_floor = si >= 0 and str(structures[si].get("type", "")) == "floor"
	if place_on_surface and support_is_floor and result and result.normal.y > 0.7 and result.position.y > ground_y:
		base_y = result.position.y
	target_pos.y = base_y + _ghost_height_offset()

	_snap_rot_override = NAN
	if selected_type == "wall":
		# Duvarları zemine oturt ve diğer duvarların kenar uçlarına otomatik snap'le
		target_pos = _snap_wall_position(target_pos)
	else:
		target_pos = _snap_non_wall_position(target_pos)

	# Mesafe sınırı
	var dist := cam.global_position.distance_to(target_pos)
	var max_dist := 10.0
	var affordable := not _editing_structure.is_empty() or can_afford(selected_type)
	# Düzenleme modunda değilse, ışının çarptığı yapıyı çakışma kontrolünden muaf tut:
	# sol tık o yapıyı seçili türe dönüştürür.
	var overlap_exclude: Node = _ray_hit_structure if _editing_structure.is_empty() else null
	ghost_valid = dist <= max_dist and not _overlaps_existing(target_pos, overlap_exclude) and affordable

	# Renk güncelle
	var gm := ghost.get_node_or_null("GhostMesh")
	if gm and is_instance_valid(gm):
		gm.material_override = _ghost_material(ghost_valid)
	ghost.rotation.y = _snap_rot_override if not is_nan(_snap_rot_override) else _ghost_rotation
	ghost.global_position = target_pos

	# Girdi: yerleştirme Onay (Enter) ile yapılır; fare yalnızca iptal eder.
	# Panel açıkken sol tık menüye aittir; sağ tık ve Esc her durumda iptal eder.
	var ui_open := _build_ui_visible()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_key_pressed(KEY_ESCAPE) \
			or (not ui_open and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		cancel_build_mode()

func _place_timer_update(delta: float) -> void:
	if _place_timer > 0.0:
		_place_timer -= delta

func _ground_y_at(x: float, z: float) -> float:
	if world and world.has_method("_get_height"):
		return float(world._get_height(x, z))
	return -0.35

## Duvarı zemine oturtur; yakında başka bir duvar varsa uçlarını (kenarlarını)
## o duvarın uçlarına otomatik hizalar.
func _snap_wall_position(raw_pos: Vector3) -> Vector3:
	var base := Vector3(raw_pos.x, _ground_y_at(raw_pos.x, raw_pos.z), raw_pos.z)
	var dir := Vector3(cos(_ghost_rotation), 0.0, -sin(_ghost_rotation))
	var half_w := WALL_WIDTH * 0.5
	var best := base
	var best_dist := WALL_SNAP_DISTANCE
	for s in structures:
		var t := str(s.get("type", ""))
		if t != "wall" and t != "door" and t != "window":
			continue
		var epos: Vector3 = s.get("pos", Vector3.ZERO)
		var erot := float(s.get("rot_y", 0.0))
		var edir := Vector3(cos(erot), 0.0, -sin(erot))
		for sign_e in [-1.0, 1.0]:
			var e_end: Vector3 = epos + edir * (float(sign_e) * half_w)
			for sign_n in [-1.0, 1.0]:
				var cand: Vector3 = e_end + dir * (float(sign_n) * half_w)
				cand.y = _ground_y_at(cand.x, cand.z)
				var d := Vector2(cand.x - base.x, cand.z - base.z).length()
				if d < best_dist and not _overlaps_existing(cand):
					best_dist = d
					best = cand
	if best_dist < WALL_SNAP_DISTANCE:
		return best
	# Snap yoksa 0.5 m ızgarasına yuvarla
	var gx := roundf(base.x / WALL_GRID) * WALL_GRID
	var gz := roundf(base.z / WALL_GRID) * WALL_GRID
	return Vector3(gx, _ground_y_at(gx, gz), gz)

## Duvar dışı yapılar için snap yönlendirmesi.
func _snap_non_wall_position(raw_pos: Vector3) -> Vector3:
	match selected_type:
		"door", "window":
			return _snap_opening_position(raw_pos)
		"floor", "roof":
			return _snap_slab_position(raw_pos)
		_:
			return _grid_pos_2d(raw_pos, NON_WALL_GRID)

func _grid_pos_2d(pos: Vector3, grid: float) -> Vector3:
	return Vector3(roundf(pos.x / grid) * grid, pos.y, roundf(pos.z / grid) * grid)

## Kapı/pencere: en yakın duvar (veya mevcut kapı/pencere) açıklığına tam
## oturur — konum ve yön alınır; yerleştirme sırasında o duvar kaldırılır.
func _snap_opening_position(raw_pos: Vector3) -> Vector3:
	var best: Dictionary = {}
	var best_d := OPENING_SNAP_DISTANCE
	for s in structures:
		var t := str(s.get("type", ""))
		if t != "wall" and t != "door" and t != "window":
			continue
		var sp: Vector3 = s.get("pos", Vector3.ZERO)
		var d := Vector2(sp.x - raw_pos.x, sp.z - raw_pos.z).length()
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty():
		return _grid_pos_2d(raw_pos, NON_WALL_GRID)
	var sp: Vector3 = best.get("pos", Vector3.ZERO)
	_snap_rot_override = float(best.get("rot_y", 0.0))
	return Vector3(sp.x, _ground_y_at(sp.x, sp.z), sp.z)

## Yer/çatı: yakında duvar varsa kenarı duvar yüzüne dayanacak şekilde
## merkez kayar; yakında başka bir yer varsa kenar kenara dizilir.
## Hiçbiri yoksa 0.5 m ızgaraya yuvarlanır.
func _snap_slab_position(raw_pos: Vector3) -> Vector3:
	var best := raw_pos
	var best_d := SLAB_SNAP_DISTANCE
	var found := false
	var edge := WALL_THICKNESS * 0.5 + SLAB_HALF
	for s in structures:
		var t := str(s.get("type", ""))
		var sp: Vector3 = s.get("pos", Vector3.ZERO)
		var candidates: Array[Vector3] = []
		if t == "wall" or t == "door" or t == "window":
			var wrot := float(s.get("rot_y", 0.0))
			# Duvar yönü (cos,0,-sin); normali (sin,0,cos)
			var perp := Vector3(sin(wrot), 0.0, cos(wrot))
			candidates.append(sp + perp * edge)
			candidates.append(sp - perp * edge)
		elif t == "floor" or t == "roof":
			# Diğer yerin/çatının kenarına kenar dayayacak adaylar (3 m aralık)
			candidates.append(sp + Vector3(SLAB_HALF * 2.0, 0.0, 0.0))
			candidates.append(sp - Vector3(SLAB_HALF * 2.0, 0.0, 0.0))
			candidates.append(sp + Vector3(0.0, 0.0, SLAB_HALF * 2.0))
			candidates.append(sp - Vector3(0.0, 0.0, SLAB_HALF * 2.0))
		else:
			continue
		for cand in candidates:
			cand.y = raw_pos.y
			var d := Vector2(cand.x - raw_pos.x, cand.z - raw_pos.z).length()
			# Snap'lenen kaynağın kendisi çakışma sayılmasın (kenar temasında
			# daire yarıçapı yanlış pozitif verir)
			var src: Variant = s.get("node")
			var exclude: Node = src if src is Node and is_instance_valid(src) else null
			if d < best_d and not _overlaps_existing(cand, exclude):
				best_d = d
				best = cand
				found = true
	if found:
		return best
	return _grid_pos_2d(raw_pos, NON_WALL_GRID)

func _ghost_height_offset() -> float:
	match selected_type:
		"wall": return 0.0
		"roof": return 0.0
		"bed": return 0.0
		"chest": return 0.3
		"workbench": return 0.12
		_: return 0.0

## Işının çarptığı collider'dan ait olduğu yapıyı bulur (kapı kanadı gibi
## iç içe collider'lar için üst düğümlere tırmanır).
func _structure_node_from_collider(collider: Object) -> Node3D:
	var n := collider as Node
	while n != null:
		if n is Node3D and n.is_in_group("base_structure"):
			return n
		n = n.get_parent()
	return null

## structures listesinde düğüme karşılık gelen indeksi döndürür (-1 = yok).
func _structure_index_for(node: Node) -> int:
	for i in structures.size():
		if structures[i].get("node") == node:
			return i
	return -1

## Mevcut yapılarla çakışıp çakışmadığını kontrol eder.
func _overlaps_existing(pos: Vector3, exclude: Node = null) -> bool:
	var def: Dictionary = STRUCTURES.get(selected_type, {})
	var radius := 2.0
	match selected_type:
		"wall", "roof", "floor", "door", "window": radius = 1.8
		"chest": radius = 0.8
		"bed": radius = 1.4
		"defense_tower": radius = 1.2
		"workbench", "furnace", "blacksmith": radius = 1.0
	for s in structures:
		if exclude != null and s.get("node") == exclude:
			continue
		if selected_type in ["door", "window"] and str(s.get("type")) == "wall":
			continue
		var spos: Vector3 = s.get("pos", Vector3.ZERO)
		if pos.distance_to(spos) < radius:
			return true
	return false

## Kaynakları kontrol eder ve yapıyı yerleştirir (Enter/Onay ile çağrılır).
## Nişan bir yapıya denk gelirse (kapı, pencere, duvar vb.) o yapı seçili
## türe dönüştürülür; boşluğa denk gelirse normal yerleştirme yapılır.
func _try_place() -> void:
	# Dönüşüm hedefi: ışının çarptığı mevcut yapı (düzenleme modunda kapalı)
	var convert_index := -1
	if _editing_structure.is_empty() and _ray_hit_structure != null and is_instance_valid(_ray_hit_structure):
		convert_index = _structure_index_for(_ray_hit_structure)
		if convert_index >= 0 and str(structures[convert_index].get("type", "")) == selected_type:
			# Aynı türe onay: yapıyı kaldırıp taşıma/döndürme için düzenleme
			# moduna geç (B ile açılan build modunun parçası; E değil).
			begin_edit_structure(_ray_hit_structure)
			return
		if convert_index < 0:
			convert_index = -1

	var place_pos: Vector3
	var place_rot: float = _ghost_rotation
	if convert_index >= 0:
		# Dönüşüm: eski yapının konum ve yönü korunur
		place_pos = structures[convert_index].get("pos", Vector3.ZERO)
		place_rot = float(structures[convert_index].get("rot_y", 0.0))
		if selected_type == "wall":
			place_pos.y = _ground_y_at(place_pos.x, place_pos.z)
		# Menzil kontrolü: ghost ile aynı sınır
		if player and player.global_position.distance_to(place_pos) > 14.0:
			return
		if _overlaps_existing(place_pos, _ray_hit_structure):
			return
	else:
		if not ghost_valid:
			if _editing_structure.is_empty() and not can_afford(selected_type) and player and player.has_method("_show_toast"):
				var missing := get_missing_resources(selected_type)
				var parts: Array[String] = []
				for key in missing.keys():
					parts.append(_tr("res." + str(key)) + " " + str(missing[key]))
				if not parts.is_empty():
					player._show_toast(_tr("build.missing_resources") + ": " + ", ".join(parts))
			return
		place_pos = ghost.global_position

	var def: Dictionary = STRUCTURES.get(selected_type, {})
	var cost: Dictionary = def.get("cost", {})
	# Yeni yapıda kaynakları kontrol et/çıkar. Düzenleme ücretsizdir.
	if _editing_structure.is_empty():
		for key in cost.keys():
			var need := int(cost[key])
			var have := _resource_amount(key)
			if have < need:
				if player and player.has_method("_show_toast"):
					player._show_toast(_tr("build.insufficient_resources") % [_tr("res." + key), str(need)])
				return
		for key in cost.keys():
			_resource_add(key, -int(cost[key]))
	# Dönüşümde eski yapı kaldırılır
	if convert_index >= 0:
		var old_node = structures[convert_index].get("node")
		if old_node and is_instance_valid(old_node):
			old_node.queue_free()
		structures.remove_at(convert_index)
	# Kapı veya pencere mevcut bir duvarın yerine konuyorsa o duvarı kaldır
	var pos := place_pos
	if selected_type in ["door", "window"]:
		for i in range(structures.size() - 1, -1, -1):
			var s: Dictionary = structures[i]
			if str(s.get("type")) == "wall" and pos.distance_to(s.get("pos", Vector3.ZERO)) < 1.8:
				var old_node = s.get("node")
				if old_node and is_instance_valid(old_node):
					old_node.queue_free()
				structures.remove_at(i)
				break
	# Yapıyı oluştur
	if selected_type in ["wall", "floor", "door", "window"]:
		pos.y = _ground_y_at(pos.x, pos.z)
	var rot_y := place_rot
	# Snap ile gelen yön (kapı/pencere duvar açıklığına oturuyorsa)
	if convert_index < 0 and not is_nan(_snap_rot_override):
		rot_y = _snap_rot_override
	var script := load(def["scene"])
	var body = script.new()
	body.name = selected_type + "_" + str(_next_structure_id)
	_next_structure_id += 1
	if world and is_instance_valid(world):
		world.add_child(body)
	if body is Node3D:
		body.add_to_group("base_structure")
		body.global_position = pos
		body.rotation.y = rot_y
	structures.append({
		"id": body.name,
		"type": selected_type,
		"pos": pos,
		"rot_y": rot_y,
		"node": body,
	})
	_editing_structure.clear()
	_recalculate_level()
	SFX.play_2d(SFX.make_craft_sound())
	# İnşa edilen yapı, otomatik kayıt aralığını beklemeden kalıcı olsun.
	var menu: Node = world.get_node_or_null("Menu") if world else null
	if menu and menu.has_method("_save_all"):
		menu.call_deferred("_save_all")
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("build.placed") % _tr("build.name." + selected_type))
	# İnşaat bittiğinde modu kapat (tekrar seçebilir)
	exit_build_mode()

## Kaynak miktarını döndürür (oyuncu üzerinden).
func _resource_amount(key: String) -> int:
	if player == null:
		return 0
	if key == "wood":
		var wv = player.get("wood_count")
		return int(wv if wv != null else 0)
	if key == "stone":
		var sv = player.get("stone_count")
		return int(sv if sv != null else 0)
	if key == "meat_count":
		var mv = player.get("meat_count")
		return int(mv if mv != null else 0)
	return 0

## Kaynak ekler/çıkarır (negatif = çıkarma).
func _resource_add(key: String, amount: int) -> void:
	if player == null:
		return
	if key == "wood":
		player.wood_count = maxi(0, int(player.wood_count) + amount)
	elif key == "stone":
		player.stone_count = maxi(0, int(player.stone_count) + amount)
	elif key == "meat_count":
		player.meat_count = maxi(0, int(player.meat_count) + amount)
	if player.has_method("refresh_hud"):
		player.refresh_hud()

# --- Üretim ----------------------------------------------------------------

## Oyuncu bir üretim istasyonuyla etkileşime girdiğinde çağrılır.
func open_crafting(station: Node) -> void:
	_craft_station = station
	var category := ""
	if station.has_method("craft_category"):
		category = station.craft_category()
	var world := _scene_tree().current_scene if _scene_tree() else null
	var ui := world.get_node_or_null("CraftingUI") if world else null
	if ui and ui.has_method("open"):
		ui.open(category, station)
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("craft.station_opened"))

## Belirli bir tarifi craft eder. Kaynakları kontrol eder, sonucu verir.
func craft_recipe(rid: String, station: Node) -> bool:
	if not recipes.has(rid):
		return false
	var r: Dictionary = recipes[rid]
	if r.category != "" and station and station.has_method("craft_category"):
		if station.craft_category() != r.category:
			return false
	if not _is_recipe_unlocked(rid):
		if player and player.has_method("_show_toast"):
			player._show_toast(_tr("craft.recipe_locked"))
		return false
	var cost: Dictionary = r.get("cost", {})
	# Kaynak yeterliliği
	for key in cost.keys():
		var need := int(cost[key])
		var have := _resource_amount(key)
		if have < need:
			if player and player.has_method("_show_toast"):
				player._show_toast(_tr("craft.insufficient_resources") % [_tr("res." + key), str(need)])
			return false
	# Kaynakları çıkar
	for key in cost.keys():
		_resource_add(key, -int(cost[key]))
	# Sonucu ver
	var result: Dictionary = r.get("result", {})
	if result.has("item"):
		_item_give(result["item"])
	if result.has("armor"):
		_armor_upgrade(int(result["armor"]))
	for key in result.keys():
		if key in ["item", "armor"]:
			continue
		var amt := int(result[key])
		if key == "arrow_count":
			player.arrow_count += amt
		elif key == "bolt_count":
			player.bolt_count += amt
		elif key == "cooked_meat_count":
			player.cooked_meat_count += amt
		elif key == "meat_count":
			player.meat_count += amt
	# HUD güncelle
	if player.has_method("refresh_hud"):
		player.refresh_hud()
	SFX.play_2d(SFX.make_craft_sound())
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("craft.crafted") % _tr(r.get("name_key", rid)))
	return true

func _item_give(item_key: String) -> void:
	# Üretilen eşya envantere eklenir (basit: hotbar/slot yok, sadece sayaç)
	match item_key:
		"wooden_sword":
			pass  # ileride silah envanteri eklenebilir
		"stone_sword":
			pass
		"iron_sword":
			pass

func _armor_upgrade(level: int) -> void:
	if player == null:
		return
	player.armor_level = maxi(int(player.armor_level), level)
	player.armor_durability = 100.0
	if player.has_method("refresh_hud"):
		player.refresh_hud()
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("craft.armor_upgraded") % str(level))

# --- Gece saldırısı --------------------------------------------------------

func _tick_night_attack(delta: float, is_night: bool) -> void:
	if not is_night:
		attack_active = false
		_attack_warned = false
		night_attack_timer = 0.0
		return
	if attack_active:
		# Güvenli bölgedeki düşmanlara ateş hasarı
		var tree := _scene_tree()
		if tree:
			for n in GroupCache.nodes_in_group(tree, "night_enemy", 0.2):
				if is_instance_valid(n) and n is Node3D:
					damage_in_safe_zone(n, 8.0 * delta)
		# Saldırı devam ediyor: tüm düşmanlar öldü mü?
		var remaining := 0
		if tree:
			for n in GroupCache.nodes_in_group(tree, "night_enemy", 0.2):
				if is_instance_valid(n):
					remaining += 1
		if remaining <= 0:
			attack_active = false
			night_attack_wave += 1
			_next_attack_time = time_from_now() + NIGHT_ATTACK_MIN_INTERVAL * (1.0 + 0.3 * float(night_attack_wave))
			_attack_warned = false
			if player and player.has_method("_show_toast"):
				player._show_toast(_tr("attack.wave_cleared") % str(night_attack_wave))
		return
	# Yeni saldırı zamanlaması
	if _next_attack_time <= 0.0:
		_next_attack_time = time_from_now() + randf_range(60.0, 180.0)
	var now := time_from_now()
	if now >= _next_attack_time:
		# Saldırı ihtimali: gün ve üs seviyesi arttıkça artar
		var chance := NIGHT_ATTACK_BASE_CHANCE * (1.0 + float(world.day_count) * 0.1 + float(base_level) * 0.15)
		if randf() < chance * delta:
			_start_night_attack()
			_next_attack_time = now + NIGHT_ATTACK_MIN_INTERVAL

func _start_night_attack() -> void:
	attack_active = true
	night_attack_timer = 0.0
	_attack_warned = true
	var center := _base_center()
	var count := clampi(2 + night_attack_wave, 2, 8)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(14.0, 22.0)
		var spawn_pos := center + Vector3(cos(a) * r, 0.0, sin(a) * r)
		# Güvenli bölge dışında spawn et
		var tries := 0
		while is_in_safe_zone(spawn_pos) and tries < 10:
			a = rng.randf_range(0.0, TAU)
			r = rng.randf_range(14.0, 22.0)
			spawn_pos = center + Vector3(cos(a) * r, 0.0, sin(a) * r)
			tries += 1
		spawn_pos.y = _ground_y_at(spawn_pos.x, spawn_pos.z) + 0.5
		var wolf = _spawn_night_enemy(spawn_pos)
		if wolf:
			wolf.add_to_group("night_enemy")
	if player and player.has_method("_show_toast"):
		player._show_toast(_tr("attack.starting") % (night_attack_wave + 1))

func _base_center() -> Vector3:
	# Yapıların ortalaması; yoksa oyuncu konumu
	if structures.is_empty():
		return player.global_position if player else Vector3.ZERO
	var sum := Vector3.ZERO
	var c := 0
	for s in structures:
		var p: Vector3 = s.get("pos", Vector3.ZERO)
		sum += p
		c += 1
	return sum / float(c)

func _spawn_night_enemy(pos: Vector3) -> Node3D:
	var animal_script := load("res://scripts/animal.gd")
	var wolf = animal_script.new()
	wolf.animal_type = "wolf"
	wolf.global_position = pos
	wolf.add_to_group("animals")
	if world and is_instance_valid(world):
		world.add_child(wolf)
	return wolf

func time_from_now() -> float:
	return Time.get_ticks_msec() * 0.001

# --- Kayıt / Yükleme -------------------------------------------------------

func get_save_state() -> Dictionary:
	var arr: Array = []
	for s in structures:
		arr.append({
			"id": s.get("id", ""),
			"type": s.get("type", ""),
			"pos": s.get("pos", Vector3.ZERO),
			"rot_y": float(s.get("rot_y", 0)),
		})
	# Oyuncu düzenleme modundayken otomatik kayıt gelirse yapı kaybolmasın.
	if not _editing_structure.is_empty():
		arr.append({
			"id": _editing_structure.get("id", ""),
			"type": _editing_structure.get("type", ""),
			"pos": _editing_structure.get("pos", Vector3.ZERO),
			"rot_y": float(_editing_structure.get("rot_y", 0)),
		})
	return {
		"structures": arr,
		"base_level": base_level,
		"next_id": _next_structure_id,
		"night_attack_wave": night_attack_wave,
	}

func apply_save_state(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	# Mevcut yapıları temizle
	for s in structures:
		var node = s.get("node")
		if node and is_instance_valid(node):
			node.queue_free()
	structures.clear()
	_next_structure_id = int(saved.get("next_id", 0))
	base_level = int(saved.get("base_level", 0))
	night_attack_wave = int(saved.get("night_attack_wave", 0))
	var arr = saved.get("structures", [])
	if arr is Array:
		for entry in arr:
			_rebuild_structure(entry)
	_recalculate_level()

func _rebuild_structure(entry: Dictionary) -> void:
	var type_name := str(entry.get("type", ""))
	var def: Dictionary = STRUCTURES.get(type_name, {})
	if def.is_empty():
		return
	var script := load(def["scene"])
	var body = script.new()
	body.name = str(entry.get("id", type_name + "_" + str(_next_structure_id)))
	_next_structure_id += 1
	if world and is_instance_valid(world):
		world.add_child(body)
	var pos: Vector3 = entry.get("pos", Vector3.ZERO)
	if type_name == "wall":
		# Eski kayıtlarda havada kalmış duvarları da zemine oturt.
		pos.y = _ground_y_at(pos.x, pos.z)
	if body is Node3D:
		body.add_to_group("base_structure")
		body.global_position = pos
		body.rotation.y = float(entry.get("rot_y", 0))
	structures.append({
		"id": body.name,
		"type": type_name,
		"pos": pos,
		"rot_y": float(entry.get("rot_y", 0)),
		"node": body,
	})

# --- Yardımcılar -----------------------------------------------------------

func _tr(key: String) -> String:
	var v = LanguageManager.t(key)
	if v == null:
		return key
	var s := str(v)
	if s == "" or s == key:
		match key:
			"build.missing_resources": return "Eksik kaynak"
			"build.ready_to_place": return "Yerleştirmeye hazır"
			_: return key
	return s

## Oyuncuya güvenli bölge uyarısı gösterilir (gece saldırısı sırasında).
func check_safe_zone_warning() -> void:
	if not attack_active:
		return
	if player == null:
		return
	if is_in_safe_zone(player.global_position):
		if not _attack_warned:
			_attack_warned = true
			if player.has_method("_show_toast"):
				player._show_toast(_tr("attack.safe_zone"))
	else:
		_attack_warned = false
