class_name ExplorationManager
extends RefCounted

const TREASURE := preload("res://scripts/mine_treasure.gd")
## Keşif noktaları şimdilik haritadan kaldırıldı; tekrar açmak için true yap.
const DISCOVERIES_ENABLED := false
## Harabe evler ve terk edilmiş arabalar geçici olarak gizlendi.
const RUINS_AND_WAGONS_ENABLED := false

var world
var _encounter_timer := 45.0

## Keşfedilen konumlar: {konum_id: {pos: Vector3, discovered: bool, looted: bool}}
var discovered_locations: Dictionary = {}

## Kilitli alanlar ve anahtarlar: {alan_id: {pos: Vector3, key_item: str, unlocked: bool}}
var locked_areas: Dictionary = {}

## Harita koleksiyonları: {koleksiyon_id: {pos: Vector3, kind: str, collected: bool}}
var map_collectibles: Dictionary = {}

## Hazine haritası durumu: {harita_id: {revealed: bool, treasure_pos: Vector3, claimed: bool}}
var treasure_maps: Dictionary = {}

## Zaman bazlı alan erişimi: {alan_id: {pos: Vector3, open_hour: float, close_hour: float, unlocked: bool}}
var time_gated_areas: Dictionary = {}

## Drone-only alanlar: {alan_id: {pos: Vector3, reached: bool}}
var drone_only_areas: Dictionary = {}

func _init(owner: Node) -> void:
	world = owner

func tick(delta: float) -> void:
	if world == null:
		return
	_encounter_timer -= delta
	if _encounter_timer > 0.0:
		return
	_encounter_timer = 75.0
	var hour = float((world.get("time_of_day") if "time_of_day" in world else 0.0)) * 24.0
	if hour >= 20.0 or hour < 5.0:
		var player = world.get_node_or_null("Player")
		if player and player.has_method("_show_toast"):
			player._show_toast(world._tr("explore.night_encounter"))
	_try_random_encounter()

## Tüm keşif yapılarını dünya kurulumunda çağır.
func spawn_discoveries() -> void:
	if world == null:
		return
	var discoveries := [] if not DISCOVERIES_ENABLED else [
		{"id": "ruins", "pos": Vector3(-42.0, 0.0, -34.0), "reward": 45},
		{"id": "outpost", "pos": Vector3(38.0, 0.0, -28.0), "reward": 70},
		{"id": "hidden_cave", "pos": Vector3(-48.0, 0.0, 32.0), "reward": 90},
		{"id": "treasure_map", "pos": Vector3(18.0, 0.0, -40.0), "reward": 30},
		{"id": "ancient_relic", "pos": Vector3(-22.0, 0.0, 44.0), "reward": 120},
		{"id": "moon_shrine", "pos": Vector3(30.0, 0.0, 12.0), "reward": 110, "night_only": true},
	]
	for entry in discoveries:
		var claimed = (world.get("discovery_claims") if "discovery_claims" in world else {}).get(entry["id"], false)
		var marker := Node3D.new()
		marker.name = "Discovery_" + str(entry["id"])
		marker.position = entry["pos"]
		marker.set_meta("discovery_id", entry["id"])
		marker.set_meta("reward", entry["reward"])
		if entry.get("night_only", false):
			marker.set_meta("night_only", true)
		marker.set_script(load("res://scripts/discovery_site.gd"))
		world.add_child(marker)
		if claimed:
			marker.set("claimed", true)
	# NOT (Ziva): _add_drone_treasure() ve _add_locked_ruin() henuz yazilmamis;
	# cagrilari kapatildi, aksi halde betik derlenmiyor ve ana sahne yuklenemiyor.
	# _add_drone_treasure()
	# _add_locked_ruin()
	if RUINS_AND_WAGONS_ENABLED:
		_build_ruined_houses()
		_build_abandoned_wagons()
	_build_map_collectibles()
	_build_time_gated_areas()
	_build_drone_only_areas()

## --- Harabe Evler ---

func _build_ruined_houses() -> void:
	var ts = world.terrain_size if world and "terrain_size" in world else 140.0
	var positions = [
		Vector3(-ts * 0.45, 0.0, ts * 0.10),
		Vector3(ts * 0.40, 0.0, ts * 0.20),
		Vector3(-ts * 0.10, 0.0, -ts * 0.45),
	]
	for i in range(positions.size()):
		var loc_id := "ruined_house_%d" % i
		var pos = positions[i]
		pos.y = world._get_height(pos.x, pos.z) + 0.3 if world and world.has_method("_get_height") else 0.3
		var house = _make_ruined_house(loc_id, pos)
		world.add_child(house)
		discovered_locations[loc_id] = {
			"pos": pos,
			"discovered": false,
			"looted": false,
			"kind": "ruined_house",
		}

func _make_ruined_house(loc_id: String, pos: Vector3) -> Node3D:
	var house := Node3D.new()
	house.name = loc_id
	house.position = pos

	var body := StaticBody3D.new()
	body.name = "HouseBody"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 2.0, 3.0)
	col.shape = shape
	body.add_child(col)
	house.add_child(body)

	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(3.0, 2.0, 0.2)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.35, 0.30, 0.25)
	wmat.roughness = 1.0
	wall.mesh = wm
	wall.material_override = wmat
	wall.position = Vector3(0.0, 1.0, 1.1)
	house.add_child(wall)

	var wall2 := wall.duplicate()
	wall2.position = Vector3(0.0, 1.0, -1.1)
	wall2.rotation.y = deg_to_rad(180.0)
	house.add_child(wall2)

	var wall3 := wall.duplicate()
	wall3.position = Vector3(1.1, 1.0, 0.0)
	wall3.rotation.y = deg_to_rad(90.0)
	house.add_child(wall3)

	var wall4 := wall.duplicate()
	wall4.position = Vector3(-1.1, 1.0, 0.0)
	wall4.rotation.y = deg_to_rad(270.0)
	house.add_child(wall4)

	var area := Area3D.new()
	area.name = "HouseArea"
	var acol := CollisionShape3D.new()
	var ash := BoxShape3D.new()
	ash.size = Vector3(4.0, 3.0, 4.0)
	acol.shape = ash
	area.add_child(acol)
	area.monitoring = true
	area.body_entered.connect(func(body):
		if body.name == "Player" or body.has_method("take_damage"):
			world._show_notice(world._tr("explore.ruined_house") % [loc_id])
			_mark_discovered(loc_id)
	)
	house.add_child(area)

	return house

## --- Terk Edilmiş Karakollar ---

func _build_abandoned_wagons() -> void:
	var ts = world.terrain_size if world and "terrain_size" in world else 140.0
	var positions = [
		Vector3(-ts * 0.25, 0.0, -ts * 0.35),
		Vector3(ts * 0.35, 0.0, ts * 0.30),
		Vector3(ts * 0.10, 0.0, -ts * 0.45),
	]
	for i in range(positions.size()):
		var loc_id := "abandoned_wagon_%d" % i
		var pos = positions[i]
		pos.y = world._get_height(pos.x, pos.z) + 0.2 if world and world.has_method("_get_height") else 0.2
		var wagon = _make_abandoned_wagon(loc_id, pos)
		world.add_child(wagon)
		discovered_locations[loc_id] = {
			"pos": pos,
			"discovered": false,
			"looted": false,
			"kind": "abandoned_wagon",
		}

func _make_abandoned_wagon(loc_id: String, pos: Vector3) -> Node3D:
	var wagon := Node3D.new()
	wagon.name = loc_id
	wagon.position = pos

	var body := StaticBody3D.new()
	body.name = "WagonBody"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 1.0, 2.6)
	col.shape = shape
	body.add_child(col)
	wagon.add_child(body)

	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.9, 2.4)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.45, 0.35, 0.25)
	bmat.roughness = 1.0
	box.mesh = bm
	box.material_override = bmat
	box.position = Vector3(0.0, 0.55, 0.0)
	wagon.add_child(box)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			# NOT (Ziva): CylinderMesh'te "radius" yok; top_radius/bottom_radius kullanilir.
			wm.top_radius = 0.25
			wm.bottom_radius = 0.25
			wm.height = 0.12
			wm.radial_segments = 8
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(0.15, 0.12, 0.10)
			wmat.roughness = 1.0
			wheel.mesh = wm
			wheel.material_override = wmat
			wheel.position = Vector3(sx * 0.85, 0.25, sz * 1.15)
			wheel.rotation.z = deg_to_rad(90.0)
			wagon.add_child(wheel)

	var area := Area3D.new()
	area.name = "WagonArea"
	var acol := CollisionShape3D.new()
	var ash := BoxShape3D.new()
	ash.size = Vector3(2.6, 2.0, 3.6)
	acol.shape = ash
	area.add_child(acol)
	area.monitoring = true
	area.body_entered.connect(func(body):
		if body.name == "Player" or body.has_method("take_damage"):
			world._show_notice(world._tr("explore.abandoned_wagon") % [loc_id])
			_mark_discovered(loc_id)
	)
	wagon.add_child(area)

	return wagon

## --- Harita Koleksiyon Eşyaları ---

func _build_map_collectibles() -> void:
	var ts = world.terrain_size if world and "terrain_size" in world else 140.0
	var positions = [
		Vector3(-ts * 0.50, 0.0, 0.0),
		Vector3(ts * 0.50, 0.0, 0.0),
		Vector3(0.0, 0.0, -ts * 0.50),
		Vector3(0.0, 0.0, ts * 0.50),
		Vector3(-ts * 0.35, 0.0, ts * 0.35),
		Vector3(ts * 0.35, 0.0, -ts * 0.35),
	]
	var kinds = ["ancient_coin", "old_ring", "broken_compass", "rusted_key", "weathered_map", "strange_amulet"]
	for i in range(positions.size()):
		var coll_id := "collectible_%d" % i
		var pos = positions[i]
		pos.y = world._get_height(pos.x, pos.z) + 0.4 if world and world.has_method("_get_height") else 0.4
		var kind = kinds[i % kinds.size()]
		var coll = _make_collectible(coll_id, pos, kind)
		world.add_child(coll)
		map_collectibles[coll_id] = {
			"pos": pos,
			"kind": kind,
			"collected": false,
		}

func _make_collectible(coll_id: String, pos: Vector3, kind: String) -> Node3D:
	var coll := Node3D.new()
	coll.name = coll_id
	coll.position = pos

	var area := Area3D.new()
	area.name = "CollectibleArea"
	var acol := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = 0.6
	acol.shape = ash
	area.add_child(acol)
	area.monitoring = true
	area.body_entered.connect(func(body):
		if body.name == "Player" or body.has_method("take_damage"):
			_collect_map_item(coll_id, kind, body)
	)
	coll.add_child(area)

	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.15
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.85, 0.2)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.8, 0.1)
	gmat.emission_energy_multiplier = 2.0
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.mesh = gm
	glow.material_override = gmat
	glow.position = Vector3(0.0, 0.5, 0.0)
	coll.add_child(glow)

	return coll

func _collect_map_item(coll_id: String, kind: String, body: Node) -> void:
	if not map_collectibles.has(coll_id):
		return
	var entry = map_collectibles[coll_id]
	if entry.collected:
		return
	entry.collected = true
	world._show_notice(world._tr("explore.collectible") % [world._tr("item." + kind)])
	SFX.play_2d(SFX.make_coin_sound())
	SFX.spawn_sparkle_particles(body.global_position + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.85, 0.2), 12)
	if body.has_method("add_item"):
		body.add_item(kind, 1)

## --- Kilitli Bölgeler ve Anahtarlar ---

func _build_locked_areas() -> void:
	var ts = world.terrain_size if world and "terrain_size" in world else 140.0
	var positions = [
		Vector3(-ts * 0.15, 0.0, ts * 0.45),
		Vector3(ts * 0.20, 0.0, -ts * 0.40),
	]
	var key_items = ["rusted_key", "weathered_key"]
	for i in range(positions.size()):
		var area_id := "locked_area_%d" % i
		var pos = positions[i]
		pos.y = world._get_height(pos.x, pos.z) + 0.5 if world and world.has_method("_get_height") else 0.5
		var area = _make_locked_area(area_id, pos, key_items[i % key_items.size()])
		world.add_child(area)
		locked_areas[area_id] = {
			"pos": pos,
			"key_item": key_items[i % key_items.size()],
			"unlocked": false,
		}

func _make_locked_area(area_id: String, pos: Vector3, key_item: String) -> Node3D:
	var area := Node3D.new()
	area.name = area_id
	area.position = pos

	var body := StaticBody3D.new()
	body.name = "LockBody"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 2.0, 2.0)
	col.shape = shape
	body.add_child(col)
	area.add_child(body)

	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.8, 2.2, 0.2)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.8, 0.2, 0.2, 0.7)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.emission_enabled = true
	dmat.emission = Color(0.8, 0.2, 0.2)
	dmat.emission_energy_multiplier = 1.5
	door.mesh = dm
	door.material_override = dmat
	door.position = Vector3(0.0, 1.1, 0.0)
	area.add_child(door)

	var trig := Area3D.new()
	trig.name = "LockArea"
	var tcol := CollisionShape3D.new()
	var tsh := BoxShape3D.new()
	tsh.size = Vector3(3.0, 3.0, 3.0)
	tcol.shape = tsh
	trig.add_child(tcol)
	trig.monitoring = true
	trig.body_entered.connect(func(body):
		if (body.name == "Player" or body.has_method("take_damage")) and not locked_areas[area_id].unlocked:
			world._show_notice(world._tr("explore.locked_area") % [world._tr("item." + key_item)])
	)
	area.add_child(trig)

	return area

func try_unlock_area(area_id: String, player: Node) -> bool:
	if not locked_areas.has(area_id):
		return false
	var entry = locked_areas[area_id]
	if entry.unlocked:
		return true
	var key_item = entry.key_item
	if player.has_method("get") and key_item in player and int(player.get(key_item)) > 0:
		entry.unlocked = true
		player.set(key_item, int(player.get(key_item)) - 1)
		world._show_notice(world._tr("explore.area_unlocked") % [area_id])
		SFX.play_2d(SFX.make_ding())
		SFX.spawn_sparkle_particles(entry.pos, Color(0.2, 0.8, 1.0), 15)
		return true
	return false

## --- Zaman Bazlı Alanlar ---

func _build_time_gated_areas() -> void:
	var ts = world.terrain_size if world and "terrain_size" in world else 140.0
	var positions = [
		Vector3(-ts * 0.40, 0.0, -ts * 0.10),
		Vector3(ts * 0.45, 0.0, ts * 0.15),
	]
	time_gated_areas["morning_grove"] = {
		"pos": positions[0],
		"open_hour": 6.0,
		"close_hour": 10.0,
		"unlocked": false,
	}
	time_gated_areas["night_clear"] = {
		"pos": positions[1],
		"open_hour": 22.0,
		"close_hour": 26.0,
		"unlocked": false,
	}
	for area_id in time_gated_areas.keys():
		var entry = time_gated_areas[area_id]
		var gate = _make_time_gate(area_id, entry.pos)
		world.add_child(gate)

func _make_time_gate(area_id: String, pos: Vector3) -> Node3D:
	var gate := Node3D.new()
	gate.name = area_id
	gate.position = pos

	var body := StaticBody3D.new()
	body.name = "GateBody"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.5, 2.0, 2.5)
	col.shape = shape
	body.add_child(col)
	gate.add_child(body)

	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(2.2, 2.0, 0.2)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.2, 0.4, 0.9, 0.6)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.emission_enabled = true
	dmat.emission = Color(0.2, 0.4, 0.9)
	dmat.emission_energy_multiplier = 1.2
	door.mesh = dm
	door.material_override = dmat
	door.position = Vector3(0.0, 1.0, 0.0)
	gate.add_child(door)

	var trig := Area3D.new()
	trig.name = "GateArea"
	var tcol := CollisionShape3D.new()
	var tsh := BoxShape3D.new()
	tsh.size = Vector3(3.5, 3.0, 3.5)
	tcol.shape = tsh
	trig.add_child(tcol)
	trig.monitoring = true
	trig.body_entered.connect(func(body):
		if (body.name == "Player" or body.has_method("take_damage")):
			var entry = time_gated_areas[area_id]
			var hour = float(world.time_of_day) * 24.0
			var open_h = entry.open_hour
			var close_h = entry.close_hour
			var is_open := false
			if close_h > 24.0:
				is_open = hour >= open_h or hour < (close_h - 24.0)
			else:
				is_open = hour >= open_h and hour < close_h
			if is_open:
				world._show_notice(world._tr("explore.time_area_open") % [area_id])
				entry.unlocked = true
			else:
				world._show_notice(world._tr("explore.time_area_closed") % [area_id])
	)
	gate.add_child(trig)

	return gate

## --- Drone-Only Alanlar ---

func _build_drone_only_areas() -> void:
	var ts = world.terrain_size if world and "terrain_size" in world else 140.0
	var positions = [
		Vector3(-ts * 0.60, 0.0, ts * 0.60),
		Vector3(ts * 0.60, 0.0, -ts * 0.60),
	]
	for i in range(positions.size()):
		var area_id := "drone_area_%d" % i
		var pos = positions[i]
		pos.y = world._get_height(pos.x, pos.z) + 1.0 if world and world.has_method("_get_height") else 1.0
		drone_only_areas[area_id] = {
			"pos": pos,
			"reached": false,
		}
		var area = _make_drone_area(area_id, pos)
		world.add_child(area)

func _make_drone_area(area_id: String, pos: Vector3) -> Node3D:
	var area := Node3D.new()
	area.name = area_id
	area.position = pos

	var trig := Area3D.new()
	trig.name = "DroneArea"
	var tcol := CollisionShape3D.new()
	var tsh := SphereShape3D.new()
	tsh.radius = 3.0
	tcol.shape = tsh
	trig.add_child(tcol)
	trig.monitoring = true
	trig.body_entered.connect(func(body):
		# NOT (Ziva): Object.get() tek argüman alir; once varligini kontrol et.
		if body.name == "Drone" or ("in_drone" in body and body.get("in_drone")):
			drone_only_areas[area_id].reached = true
			world._show_notice(world._tr("explore.drone_area_reached") % [area_id])
			SFX.play_2d(SFX.make_coin_sound())
			SFX.spawn_sparkle_particles(pos, Color(0.2, 1.0, 0.4), 15)
	)
	area.add_child(trig)

	var marker := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.4
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.2, 1.0, 0.4, 0.6)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.emission_enabled = true
	mmat.emission = Color(0.2, 1.0, 0.4)
	mmat.emission_energy_multiplier = 2.0
	marker.mesh = mm
	marker.material_override = mmat
	marker.position = Vector3(0.0, 2.0, 0.0)
	area.add_child(marker)

	return area

## --- Rastgele Karşılaşmalar ---

func _try_random_encounter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_ticks_msec() * 1000.0) % 1000000
	if rng.randf() < 0.3:
		return
	var encounter_type = ["supply_cache", "wild_animal", "ancient_ruin", "mysterious_light"][rng.randi_range(0, 3)]
	var player = world.get_node_or_null("Player")
	if player == null:
		return
	var ppos = player.global_position
	var offset := Vector3(rng.randf_range(-30.0, 30.0), 0.0, rng.randf_range(-30.0, 30.0))
	var epos = ppos + offset
	epos.y = world._get_height(epos.x, epos.z) + 0.5 if world and world.has_method("_get_height") else 0.5
	match encounter_type:
		"supply_cache":
			_spawn_supply_cache(epos)
		"wild_animal":
			world._show_notice(world._tr("explore.encounter_animal"))
			SFX.play_2d(SFX.make_animal_call("wolf"))
		"ancient_ruin":
			world._show_notice(world._tr("explore.encounter_ruin"))
			SFX.play_2d(SFX.make_ding())
		"mysterious_light":
			world._show_notice(world._tr("explore.encounter_light"))
			SFX.spawn_sparkle_particles(epos, Color(0.5, 0.5, 1.0), 20)

func _spawn_supply_cache(pos: Vector3) -> void:
	var cache := Node3D.new()
	cache.name = "SupplyCache"
	cache.position = pos
	var area := Area3D.new()
	area.name = "CacheArea"
	var acol := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = 1.0
	acol.shape = ash
	area.add_child(acol)
	area.monitoring = true
	area.body_entered.connect(func(body):
		if body.name == "Player" or body.has_method("take_damage"):
			world._show_notice(world._tr("explore.supply_found"))
			SFX.play_2d(SFX.make_coin_sound())
			SFX.spawn_sparkle_particles(pos, Color(1.0, 0.85, 0.2), 15)
			if body.has_method("add_item"):
				body.add_item("meat", 1)
				body.add_item("fruit", 1)
			cache.queue_free()
	)
	cache.add_child(area)
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.2
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.85, 0.2)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.8, 0.1)
	gmat.emission_energy_multiplier = 2.0
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.mesh = gm
	glow.material_override = gmat
	glow.position = Vector3(0.0, 0.8, 0.0)
	cache.add_child(glow)
	world.add_child(cache)
	# NOT (Ziva): Node3D'de create_timer yok; sahne agaci uzerinden alinir.
	if world.is_inside_tree():
		world.get_tree().create_timer(30.0).timeout.connect(cache.queue_free)

## --- Yardımcılar ---

func _mark_discovered(loc_id: String) -> void:
	if discovered_locations.has(loc_id):
		discovered_locations[loc_id].discovered = true
		SFX.play_2d(SFX.make_ding())

func get_discovered_count() -> int:
	var count := 0
	for loc in discovered_locations.values():
		if loc.discovered:
			count += 1
	return count

func get_collected_count() -> int:
	var count := 0
	for coll in map_collectibles.values():
		if coll.collected:
			count += 1
	return count

func get_total_collectibles() -> int:
	return map_collectibles.size()

func get_exploration_summary() -> Dictionary:
	return {
		"discovered": get_discovered_count(),
		"total_locations": discovered_locations.size(),
		"collected": get_collected_count(),
		"total_collectibles": get_total_collectibles(),
		"unlocked_areas": _count_unlocked(),
		"total_locked": locked_areas.size(),
		"drone_reached": _count_drone_reached(),
		"total_drone_areas": drone_only_areas.size(),
	}

func _count_unlocked() -> int:
	var count := 0
	for area in locked_areas.values():
		if area.unlocked:
			count += 1
	return count

func _count_drone_reached() -> int:
	var count := 0
	for area in drone_only_areas.values():
		if area.reached:
			count += 1
	return count

## --- Save / Load ---

func get_save_state() -> Dictionary:
	return {
		"discovered_locations": discovered_locations,
		"locked_areas": locked_areas,
		"map_collectibles": map_collectibles,
		"treasure_maps": treasure_maps,
		"time_gated_areas": time_gated_areas,
		"drone_only_areas": drone_only_areas,
	}

func set_save_state(state: Dictionary) -> void:
	if state.has("discovered_locations"):
		discovered_locations = state.discovered_locations
	if state.has("locked_areas"):
		locked_areas = state.locked_areas
	if state.has("map_collectibles"):
		map_collectibles = state.map_collectibles
	if state.has("treasure_maps"):
		treasure_maps = state.treasure_maps
	if state.has("time_gated_areas"):
		time_gated_areas = state.time_gated_areas
	if state.has("drone_only_areas"):
		drone_only_areas = state.drone_only_areas
