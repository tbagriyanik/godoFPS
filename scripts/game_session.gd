extends Node

const UIIcons := preload("res://scripts/ui_icons.gd")

func _ready() -> void:
	# Ses kanallari (Music/SFX/Ambient) + kayitli ses ayarlari
	SFX.ensure_buses()
	SFX.apply_saved_volumes()
	# Uzun ambiyans/müzik loop'larını arka planda üret; sahne kurulumu
	# bunları hazır bulunca ~0.5 sn kazanç sağlar.
	SFX.warm_async()
	# Sahneye giren her butona (kodla sonradan üretilenler dahil) tıklama
	# sesi bağla; "no_click_sfx" meta'sı olan butonlar hariç tutulur.
	get_tree().node_added.connect(_on_tree_node_added)

func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		_wire_button_sfx(node as BaseButton)

func _wire_button_sfx(button: BaseButton) -> void:
	if button.has_meta("ui_click_sfx") or button.has_meta("no_click_sfx"):
		return
	button.set_meta("ui_click_sfx", true)
	# button_down fare/dokunmatikte "pressed" eyleminden önce tetiklenir;
	# böylece sahne değiştiren/çıkan butonlarda da ses çalar.
	button.button_down.connect(_on_button_down_sfx.bind(button))
	# Klavye/gamepad ile (button_down gelmeden) tetiklenen "pressed"i yakala.
	button.pressed.connect(_on_button_pressed_sfx.bind(button))

func _on_button_down_sfx(button: BaseButton) -> void:
	button.set_meta("ui_click_ms", Time.get_ticks_msec())
	_play_ui_click_sound()

func _on_button_pressed_sfx(button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	# button_down ile az önce çaldıysa tekrar çalma.
	if Time.get_ticks_msec() - int(button.get_meta("ui_click_ms", 0)) < 600:
		return
	_play_ui_click_sound()

func _play_ui_click_sound() -> void:
	SFX.play_2d(SFX.make_ui_click_sound())

const PLAYER_STATE_KEYS := [
	"health",
	"stamina",
	"max_stamina",
	"meat_count",
	"cooked_meat_count",
	"dried_meat_count",
	"fruit_count",
	"apple_count",
	"potato_count",
	"corn_count",
	"milk_count",
	"meal_count",
	"venom_count",
	"mine_end_reward_claimed",
	"wood_count",
	"stone_count",
	"tonic_count",
	"spice_count",
	"flashlight_count",
	"arrow_count",
	"bolt_count",
	"fire_arrow_count",
	"poison_arrow_count",
	"explosive_arrow_count",
	"ammo_type",
	"has_sword",
	"armor_set",
	"money",
	"armor_level",
	"armor_durability",
	"has_crossbow",
	"weapon_mode",
	"weapon_upgrades",
	"bag_capacity",
	"move_speed_mult",
	"stone_power_mult",
	"mouse_sensitivity",
	"colorblind_mode",
	# Keşif ve hazine eşyaları
	"treasure_map_count",
	"rusted_key_count",
	"weathered_key_count",
	"ancient_coin_count",
	"old_ring_count",
	"broken_compass_count",
	"strange_amulet_count",
	"hotbar_assign",
	"meat_spoil_queue",
	"hunger",
	"thirst",
	"mushroom_poisoned",
	"poison_timer",
]

var player_state: Dictionary = {}
var has_state := false
var world_state: Dictionary = {}
var has_world_state := false
# Madende öldürülen örümcekler; ana dünya geri yüklenince report_event ile uygulanır.
var pending_spider_kills := 0
var sirin_chat_idx := 0
var resume_main_scene_after_city := false
# Aktif sahnenin _ready kurulumu bitti mi; loading ekranı bunu bekler.
var world_ready := false
# Dünya kurulumunun gerçek ilerlemesi (0..1); loading çubuğunu besler.
var world_load_progress: float = 0.0
# Ölüm cezası: sahne yeniden yüklenirken _load_state tarafından bir kez uygulanır.
var pending_death_penalty := 0

func consume_death_penalty() -> int:
	var p := pending_death_penalty
	pending_death_penalty = 0
	return p

func request_main_scene_resume_after_city() -> void:
	resume_main_scene_after_city = true

func consume_main_scene_resume_after_city() -> bool:
	var should_resume: bool = resume_main_scene_after_city
	resume_main_scene_after_city = false
	return should_resume

func _safe_state_value_type(value: Variant) -> bool:
	if value == null:
		return true
	var t: int = typeof(value)
	match t:
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR, TYPE_RECT2, TYPE_TRANSFORM2D, TYPE_TRANSFORM3D, TYPE_QUATERNION, TYPE_BASIS, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			return true
		TYPE_ARRAY, TYPE_DICTIONARY:
			return true
		_:
			return false

func _clone_save_value(value: Variant, depth: int = 0) -> Variant:
	if value == null:
		return null
	if depth > 4:
		return null
	if value is Dictionary:
		var clone: Dictionary = {}
		for key in value.keys():
			var safe_key: Variant = key
			if not (safe_key is String or safe_key is int):
				continue
			var child: Variant = _clone_save_value(value[key], depth + 1)
			if child == null and value[key] != null:
				continue
			clone[safe_key] = child
		return clone
	if value is Array:
		# Kayıtlı tipli dizilerin (Array[float], Array[Dictionary], ...) tipini koru;
		# düz Array'e çevrilirse restore sırasında tipli özelliğe atanamaz.
		var clone: Array = value.duplicate()
		clone.clear()
		for item in value:
			var child: Variant = _clone_save_value(item, depth + 1)
			if child == null and item != null:
				continue
			clone.append(child)
		return clone
	if _safe_state_value_type(value):
		return value
	return null

func save_player(player: Node) -> void:
	if player == null:
		return
	for key in PLAYER_STATE_KEYS:
		if key in player:
			var value: Variant = player.get(key)
			var safe_value: Variant = _clone_save_value(value)
			if safe_value == null and value != null:
				continue
			player_state[key] = safe_value
	has_state = true

func restore_player(player: Node) -> void:
	if not has_state or player == null:
		return
	for key in player_state:
		if key in player:
			player.set(key, player_state[key])
	if "weapon_mode" in player and int(player.get("weapon_mode")) == 3 and not bool(player.get("has_crossbow")):
		player.set("weapon_mode", 2)
	if "weapon_mode" in player and int(player.get("weapon_mode")) == 4 and not bool(player.get("has_sword")):
		player.set("weapon_mode", 1)
	# Zırh takımı yüklendiyse ağırlık/savunma çarpanlarını tazele.
	if player.has_method("set_armor_set") and "armor_set" in player:
		player.call("set_armor_set", int(player.get("armor_set")), 0)
	if player.has_method("_sync_weapon_view"):
		player._sync_weapon_view()
	if player.has_method("apply_colorblind") and "colorblind_mode" in player:
		player.apply_colorblind(bool(player.get("colorblind_mode")))
	if player.has_method("refresh_hud"):
		player.refresh_hud()

func clear_state() -> void:
	pending_spider_kills = 0
	player_state.clear()
	has_state = false
	world_state.clear()
	has_world_state = false
	resume_main_scene_after_city = false
	pending_death_penalty = 0

func save_world(world: Node) -> void:
	if world == null:
		return
	var state: Dictionary = {}
	for key in ["world_seed", "time_of_day", "day_count", "rain_enabled", "rain_chance", "rain_timer", "score", "player_level", "claimed_level_rewards", "current_quest", "quest_progress", "last_quest_idx", "spider_quest_day", "spider_quest_done_day", "spider_kills", "spider_quest_given", "spider_quest_done", "spider_count", "rabbit_quest_day", "rabbit_quest_done_day", "rabbit_kills", "rabbit_quest_given", "rabbit_quest_done", "rabbit_count", "boss_unlocked", "boss_defeated", "eagle_unlocked", "eagle_defeated", "story_stage", "ending_choice", "secret_ending_unlocked", "discovery_claims", "exploration_keys", "gul_quest_given", "gul_story_seen", "house_level", "story_intro_done", "lore_notes", "seren_chain_done", 	"gul_favor", "boran_quest_given", "boran_stage", "boran_chain_done", "_lore_cache_spawned", "_score_milestone_idx", "_achievements", "completed_quests", "failed_quests", "discovery_claims", "exploration_keys"]:
		if key in world and key != "base_building":
			var value: Variant = world.get(key)
			var safe_value: Variant = _clone_save_value(value)
			if safe_value == null and value != null:
				continue
			state[key] = safe_value
	# Keşif yöneticisi durumu
	if world and world.get("exploration_manager") != null:
		var exploration = world.exploration_manager
		if exploration and exploration.has_method("get_save_state"):
			state["exploration_state"] = exploration.get_save_state()
	var base_building = world.get("base_building")
	if base_building != null and base_building.has_method("get_save_state"):
		state["base_building"] = base_building.get_save_state()
	var drone := world.get_node_or_null("Drone")
	if drone and drone is Node3D:
		state["drone_position"] = drone.global_position
		state["drone_visible"] = drone.visible
	var player := world.get_node_or_null("Player")
	if player and player is Node3D:
		state["player_position"] = player.global_position

	# Tarla durumları
	var plots_state: Dictionary = {}
	for n in world.get_tree().get_nodes_in_group("farm_plots"):
		if n == null or not is_instance_valid(n):
			continue
		# Tarla adı kontrolü (Plot_potato_0_0 veya Plot_corn_0_0 formatında olmalı)
		var plot_name: String = n.name
		if not plot_name.begins_with("Plot_"):
			continue
		plots_state[plot_name] = n.get_save_state() if n.has_method("get_save_state") else {
			"crop_type": str(n.get("crop_type")), "state": str(n.get("_state")), "growth": float(n.get("_growth"))
		}
	state["farm_plots"] = plots_state

	# Koyun durumları
	var sheep_state: Array = []
	for n in world.get_tree().get_nodes_in_group("farm_sheep"):
		if n == null or not is_instance_valid(n):
			continue
		sheep_state.append({
			"name": str(n.name),
			"pos": n.global_position,
		})
	state["farm_sheep"] = sheep_state

	# Sandık içerikleri (ana sandık, Sirin sandığı, Gül gardırobu)
	var chests_state: Dictionary = {}
	for n in world.get_tree().get_nodes_in_group("storage_chest"):
		if is_instance_valid(n) and "stored" in n:
			var stored_items: Dictionary = n.get("stored")
			chests_state[str(n.name)] = stored_items.duplicate(true)
	state["storage_chests"] = chests_state

	# Ev durumu: kapı, lambalar, ateşler ve dron pili (şehir/maden geçişinde de korunur)
	var house_state: Dictionary = {}
	var door_node := world.get_node_or_null("Building/DoorPivot/Door")
	var door_pivot_node := world.get_node_or_null("Building/DoorPivot") as Node3D
	if door_node and door_pivot_node:
		house_state["door_open"] = bool(door_node.get("is_open"))
		house_state["door_rot_y"] = door_pivot_node.rotation.y
	for light_name in ["RoomLight", "AtticLight"]:
		var light_node := world.get_node_or_null("Building/Lights/" + light_name) as Light3D
		if light_node:
			house_state[light_name] = light_node.light_energy
	if "managed_fires" in world:
		var fire_states: Array = []
		for f in world.managed_fires:
			if is_instance_valid(f):
				fire_states.append({"pos": f.position, "extinguished": f.is_extinguished, "intensity": float(f.intensity)})
		house_state["fires"] = fire_states
	var drone_node := world.get_node_or_null("Drone")
	if drone_node:
		if "battery" in drone_node:
			house_state["drone_battery"] = float(drone_node.get("battery"))
		if "water" in drone_node:
			house_state["drone_water"] = float(drone_node.get("water"))
	state["house_state"] = house_state

	# Kova dolulukları
	var task_state: Dictionary = {}
	for n in world.get_tree().get_nodes_in_group("farm_tasks"):
		if n == null or not is_instance_valid(n):
			continue
		task_state[str(n.name)] = float(n.get("fill_level"))
	state["farm_tasks"] = task_state

	# NPC durumları: Seren hediye sayaçları + öfke süreleri (şehir geçişinde de korunur)
	var girl := world.get_node_or_null("GirlNPC")
	if girl:
		state["girl_gift_day"] = int(girl.get("_gift_day"))
		state["girl_gift_count"] = int(girl.get("_gift_count"))
	var npc_alerts := {}
	for npc_name in ["Merchant", "GirlNPC", "CaveNPC", "GulAna"]:
		var npc := world.get_node_or_null(npc_name)
		if npc:
			npc_alerts[npc_name] = float(npc.get("_alert_timer"))
	state["npc_alerts"] = npc_alerts
	var merchant := world.get_node_or_null("Merchant")
	if merchant:
		state["merchant_hidden"] = bool(merchant.get("_is_hidden"))

	# NPC bellek durumlarını kaydet
	var npcs := ["GirlNPC", "Merchant", "CaveNPC", "GulAna"]
	for npc_name in npcs:
		var npc := world.get_node_or_null(npc_name)
		if npc and npc.has_method("get_memory_state"):
			state["npc_memory:" + npc_name] = npc.call("get_memory_state")

	world_state = state
	has_world_state = true

func _restore_house_state(world: Node, house_state: Dictionary) -> void:
	if house_state.is_empty():
		return
	var door_node := world.get_node_or_null("Building/DoorPivot/Door")
	var door_pivot_node := world.get_node_or_null("Building/DoorPivot") as Node3D
	if door_node and door_pivot_node and house_state.has("door_open"):
		var rot_y := float(house_state.get("door_rot_y", 0.0))
		door_node.set("is_open", bool(house_state["door_open"]))
		door_pivot_node.rotation.y = rot_y
		door_node.set("target_y", rot_y)
	for light_name in ["RoomLight", "AtticLight"]:
		var light_node := world.get_node_or_null("Building/Lights/" + light_name) as Light3D
		if light_node and house_state.has(light_name):
			light_node.light_energy = float(house_state[light_name])
	var fire_states: Array = house_state.get("fires", [])
	if not fire_states.is_empty() and "managed_fires" in world:
		for i in mini(fire_states.size(), world.managed_fires.size()):
			var f = world.managed_fires[i]
			var s = fire_states[i]
			if not is_instance_valid(f) or not (s is Dictionary):
				continue
			f.position = s.get("pos", f.position)
			var extinguished: bool = s.get("extinguished", false) == true
			f.is_extinguished = extinguished
			f.intensity = 0.0 if extinguished else clampf(float(s.get("intensity", 1.0)), 0.0, 1.0)
			if f.flame_mesh:
				f.flame_mesh.visible = not extinguished
			if f.fire_light:
				f.fire_light.visible = not extinguished
			f.collision_layer = 0 if extinguished else 1
		var remaining := 0
		for f in world.managed_fires:
			if is_instance_valid(f) and not f.is_extinguished:
				remaining += 1
		world.remaining_fires = remaining
		if world.has_method("_update_fire_label"):
			world._update_fire_label()
	var drone_node := world.get_node_or_null("Drone")
	if drone_node:
		if house_state.has("drone_battery"):
			drone_node.set("battery", float(house_state["drone_battery"]))
		if house_state.has("drone_water"):
			drone_node.set("water", float(house_state["drone_water"]))

func restore_world(world: Node) -> void:
	if not has_world_state or world == null:
		return
	for key in world_state:
		if key in world:
			world.set(key, world_state[key])
	var base_building = world.get("base_building")
	if base_building != null and world_state.get("base_building", {}) is Dictionary:
		base_building.apply_save_state(world_state["base_building"])
	var chests_saved: Dictionary = world_state.get("storage_chests", {})
	for n in world.get_tree().get_nodes_in_group("storage_chest"):
		if "stored" in n and chests_saved.has(str(n.name)):
			var saved_items: Dictionary = chests_saved[str(n.name)]
			n.set("stored", saved_items.duplicate(true))
	_restore_house_state(world, world_state.get("house_state", {}))
	var pending_kills := pending_spider_kills
	pending_spider_kills = 0
	for i in pending_kills:
		world.report_event("spider_kill")
	var drone := world.get_node_or_null("Drone")
	if drone and drone is Node3D:
		if world_state.has("drone_position"):
			var dpos: Vector3 = world_state["drone_position"]
			if world.has_method("_get_height"):
				var gy: float = float(world.call("_get_height", dpos.x, dpos.z))
				dpos.y = maxf(dpos.y, gy + 0.5)
			drone.global_position = dpos
		if world_state.has("drone_visible"):
			drone.visible = bool(world_state["drone_visible"])
	var player := world.get_node_or_null("Player")
	if player and player is Node3D and world_state.has("player_position"):
		player.global_position = world_state["player_position"]

	# Tarla durumlarını geri yükle
	var plots_state: Dictionary = world_state.get("farm_plots", {})
	if not plots_state.is_empty():
		for n in world.get_tree().get_nodes_in_group("farm_plots"):
			if n == null or not is_instance_valid(n):
				continue
			# Tarla adıyla eşleştirme
			var plot_name: String = n.name
			if not plot_name.begins_with("Plot_"):
				continue
			var s: Dictionary = plots_state.get(plot_name, {})
			if s.is_empty():
				continue
			if n.has_method("apply_save_state"):
				n.apply_save_state(s)

	# Koyun konumlarını geri yükle
	var sheep_state: Array = world_state.get("farm_sheep", [])
	if not sheep_state.is_empty():
		var sheep_nodes := world.get_tree().get_nodes_in_group("farm_sheep")
		for item in sheep_state:
			if not (item is Dictionary):
				continue
			var sname := str(item.get("name", ""))
			for n in sheep_nodes:
				if n != null and is_instance_valid(n) and str(n.name) == sname:
					if item.has("pos"):
						n.global_position = item["pos"]
					break

	# Kova doluluklarını geri yükle
	var task_state: Dictionary = world_state.get("farm_tasks", {})
	if not task_state.is_empty():
		for n in world.get_tree().get_nodes_in_group("farm_tasks"):
			if n == null or not is_instance_valid(n):
				continue
			var key := str(n.name)
			if task_state.has(key):
				n.fill_level = float(task_state[key])
				if n.has_method("_apply_fill_visual"):
					n._apply_fill_visual()

	# NPC durumlarını geri yükle
	var girl := world.get_node_or_null("GirlNPC")
	if girl and world_state.has("girl_gift_day"):
		girl.set("_gift_day", int(world_state["girl_gift_day"]))
		girl.set("_gift_count", int(world_state.get("girl_gift_count", 0)))
	var npc_alerts: Dictionary = world_state.get("npc_alerts", {})
	for npc_name in npc_alerts.keys():
		var npc := world.get_node_or_null(str(npc_name))
		if npc:
			npc.set("_alert_timer", float(npc_alerts[npc_name]))
	var merchant := world.get_node_or_null("Merchant")
	if merchant and world_state.has("merchant_hidden"):
		if merchant.has_method("_set_hidden"):
			merchant._set_hidden(bool(world_state["merchant_hidden"]))
		else:
			merchant.set("_is_hidden", bool(world_state["merchant_hidden"]))
			merchant.visible = not bool(world_state["merchant_hidden"])

	# NPC bellek durumlarını geri yükle
	var npc_names := ["GirlNPC", "Merchant", "CaveNPC", "GulAna"]
	for npc_name in npc_names:
		if world_state.has("npc_memory:" + npc_name):
			var npc := world.get_node_or_null(npc_name)
			if npc and npc.has_method("load_memory_state"):
				npc.call("load_memory_state", world_state["npc_memory:" + npc_name])

	# Keşif yöneticisi durumunu geri yükle
	if world and world.get("exploration_manager") != null and world_state.has("exploration_state"):
		var exploration = world.exploration_manager
		if exploration and exploration.has_method("set_save_state"):
			exploration.set_save_state(world_state["exploration_state"])

	if world.has_method("_update_quest_label"):
		world._update_quest_label()
	if world.has_method("_update_score_label"):
		world._update_score_label()
	if world.has_method("_apply_level_from_score"):
		world._apply_level_from_score(false)
	if world.has_method("_apply_house_level"):
		world._apply_house_level()

	# Kartal görevi durumu: portal görünürlüğü ve boss'un yenik hali geri yüklenir.
	# Sıra korunur: elma görevi -> kartal -> Seren (girl_npc eagle_defeated'a bakar).
	if world.get("eagle_unlocked") == true or world.get("eagle_defeated") == true:
		if world.has_method("_refresh_gul_portal"):
			world._refresh_gul_portal()
	if world.get("eagle_defeated") == true:
		var eagle := world.get("eagle_boss") as Node
		if eagle != null and is_instance_valid(eagle):
			eagle._die(true)
	# Ayı da sahne yeniden kurulduğunda sağlam spawn oluyor; yenik durumunu geri yükle.
	if world.get("boss_defeated") == true:
		var bear := world.get("boss_bear") as Node
		if bear != null and is_instance_valid(bear) and bear.has_method("_die"):
			bear._die(true)
	# Final seçimi henüz yapılmadıysa (şehir dönüşü/kayıt) tekrar göster.
	if world.get("secret_ending_unlocked") == true and str(world.get("ending_choice")) == "":
		world.call_deferred("show_ending_choices")

var _loading_layer: CanvasLayer = null
var _loading_label: RichTextLabel = null
var _preload_queue: Array[String] = []
var _preload_done: Dictionary = {}
var _preloaded_scenes: Dictionary = {}
var _preload_total: int = 0
var _preload_completed: int = 0
var _preload_warming: bool = false
var _transitioning: bool = false

const PRELOAD_SCENE_PATHS := ["res://city.tscn", "res://mine.tscn"]

## Diğer sahneleri (şehir/maden) oyun boşta kaldığında arka planda
## yükler; change_scene_to_file çağrıldığında ResourceLoader cache'i
## sayesinde sahne geçişi neredeyse anında olur.
##
## Neden threaded değil: Godot 4.8'de ana sahne çalışırken başlatılan
## load_threaded_request istekleri (şehir/maden gibi script+shader içeren
## sahnelerde) THREAD_LOAD_IN_PROGRESS durumunda takılı kalıyor; ölçümde
## 20 saniye boyunca ilerlemedi. Aynı sahnelerin senkron load() çağrısı
## önbellek sıcakken ~60 ms sürüyor. Bu yüzden hazırlık, kareyi bölmek
## için her karede tek sahne olacak şekilde deferred + senkron yapılır.
func preload_game_scenes() -> void:
	var current_path := ""
	var current_scene := get_tree().current_scene
	if current_scene != null:
		current_path = current_scene.scene_file_path
	for path in PRELOAD_SCENE_PATHS:
		if path == current_path:
			continue
		if _preload_done.has(path) or path in _preload_queue:
			continue
		if ResourceLoader.has_cached(path):
			_preload_done[path] = true
			continue
		_preload_queue.append(path)
	_preload_completed = _preload_done.size()
	_preload_total = _preload_done.size() + _preload_queue.size()
	if not _preload_queue.is_empty() and not _preload_warming:
		_preload_warming = true
		_warm_next_scene.call_deferred()

## Kuyruktaki bir sonraki sahneyi hazırlar. Her çağrı yalnızca tek sahne
## yüklediği için ana karede oluşan gecikme tek sahne süresiyle sınırlıdır.
func _warm_next_scene() -> void:
	if _preload_queue.is_empty():
		_preload_warming = false
		return
	var path: String = _preload_queue.pop_front()
	var res := load(path)
	if res != null:
		_preload_done[path] = true
		if res is PackedScene:
			_preloaded_scenes[path] = res
	else:
		push_warning("GameSession: sahne ön yüklemesi başarısız: " + path)
	_preload_completed = _preload_done.size()
	if _preload_queue.is_empty():
		_preload_warming = false
	else:
		_warm_next_scene.call_deferred()

## Loading ekranı için gerçek ön yükleme ilerlemesi (0..1).
func preload_progress() -> float:
	if _preload_total <= 0:
		return 1.0
	return clampf(float(_preload_completed) / float(_preload_total), 0.0, 1.0)

func preload_in_progress() -> bool:
	return _preload_warming or not _preload_queue.is_empty()

func show_loading(text: String = LanguageManager.t("loading.default")) -> void:
	world_ready = false
	world_load_progress = 0.0
	if _loading_layer == null:
		_loading_layer = CanvasLayer.new()
		_loading_layer.layer = 100
		var bg := ColorRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.05, 0.06, 0.08, 0.92)
		_loading_layer.add_child(bg)
		_loading_label = RichTextLabel.new()
		_loading_label.set_anchors_preset(Control.PRESET_CENTER)
		_loading_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_loading_label.grow_vertical = Control.GROW_DIRECTION_BOTH
		_loading_label.bbcode_enabled = true
		_loading_label.fit_content = true
		_loading_label.scroll_active = false
		_loading_label.add_theme_font_size_override("font_size", 26)
		_loading_label.add_theme_color_override("default_color", Color(1.0, 0.92, 0.7))
		_loading_layer.add_child(_loading_label)
		add_child(_loading_layer)
	UIIcons.set_rich_text(_loading_label, text, 24)
	_loading_layer.visible = true

func hide_loading() -> void:
	if _loading_layer:
		_loading_layer.visible = false

## Yükleme ekranını gösterip bir kare bekledikten sonra sahne değiştirir.
## Önceden yüklenmiş PackedScene varsa change_scene_to_packed kullanır.
func transition_to_scene(scene_path: String, loading_text: String = LanguageManager.t("loading.default")) -> void:
	if _transitioning:
		return
	_transitioning = true
	show_loading(loading_text)
	await get_tree().process_frame
	_transitioning = false
	var packed: PackedScene = _preloaded_scenes.get(scene_path) as PackedScene
	if packed != null:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(scene_path)
