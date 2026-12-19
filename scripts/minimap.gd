extends Control
## Köşe minimap: sol altta, pusulanın üzerinde sürekli görünen küçük radar.
## Oyuncu noktası ortada, POI işaretleri çevrede. M tuşu tam ekran harita
## (map_overlay.gd) ile birlikte çalışır; bu dosya sadece köşe göstergesi sağlar.

const RADIUS := 70.0          # Minimap daire yarıçapı (piksel)
const WORLD_HALF := 60.0      # Harita kapsadığı dünya birimi (her yönde)
const PLAYER_COLOR := Color(0.35, 0.75, 1.0)
const POI_COLOR := Color(1.0, 0.55, 0.1)
const BOSS_COLOR := Color(1.0, 0.2, 0.2)
const BG_COLOR := Color(0.07, 0.09, 0.13, 0.85)
const BORDER_COLOR := Color(0.5, 0.6, 0.7, 0.6)
const MARKER_REFRESH := 0.4

var _open := false
var _world: Node = null
var _player: Node3D = null
var _markers: Array[Dictionary] = []
var _refresh_t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = _open
	_apply_layout()
	get_viewport().size_changed.connect(_apply_layout)
	_collect_markers.call_deferred()

func _apply_layout() -> void:
	var vp_size: Vector2i = get_viewport().size
	# Sol alt köşe, pusulanın (CompassDial) hemen üzerinde.
	position = Vector2(16.0, vp_size.y - RADIUS * 2.0 - 16.0)
	size = Vector2(RADIUS * 2.0, RADIUS * 2.0)

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _resolve_world() -> Node:
	if _world != null and is_instance_valid(_world):
		return _world
	var scene := get_tree().current_scene
	if scene != null:
		_world = scene
	else:
		var p := get_parent()
		while p != null and not p.has_method("map_markers") and p.get_node_or_null("Player") == null:
			p = p.get_parent()
		_world = p
	return _world

func _collect_markers() -> void:
	var world := _resolve_world()
	if world == null:
		return
	_player = world.get_node_or_null("Player") as Node3D
	_markers.clear()

	# Dünya kendi POI listesini sağlıyorsa onu kullan (ör. şehir)
	if world.has_method("map_markers"):
		for m in world.map_markers():
			if m is Dictionary:
				_markers.append(m)
	else:
		if "farm_center" in world and world.farm_center != Vector3.ZERO:
			_markers.append({"pos": world.farm_center, "text": _tr("map.farm"), "color": POI_COLOR, "kind": "resource"})
		if "gul_pos" in world and world.gul_pos != Vector3.ZERO:
			_markers.append({"pos": world.gul_pos, "text": _tr("map.gul"), "color": POI_COLOR, "kind": "npc"})
		var merchant := world.get_node_or_null("Merchant") as Node3D
		if merchant:
			_markers.append({"pos": merchant.global_position, "text": _tr("map.merchant"), "color": POI_COLOR, "kind": "npc"})
		if "gul_portal" in world and world.gul_portal is Node3D:
			_markers.append({"pos": (world.gul_portal as Node3D).global_position, "text": _tr("map.portal"), "color": POI_COLOR, "kind": "quest"})
		for discovery in get_tree().get_nodes_in_group("discovery_sites"):
			if discovery is Node3D and not bool(discovery.get("claimed")):
				_markers.append({"pos": discovery.global_position, "text": "Keşif", "color": Color(0.25, 0.8, 1.0), "icon": "◆", "kind": "resource"})
		# Keşif konumları (harabe evler, terk edilmiş arabalar, koleksiyonlar, kilitli alanlar, drone-only)
		var exp = world.get("exploration_manager")
		if exp:
			# Keşfedilen konumlar
			for loc_id in exp.discovered_locations.keys():
				var entry = exp.discovered_locations[loc_id]
				if entry.discovered:
					var col := Color(0.25, 0.8, 1.0)
					var icon := "◆"
					var txt := "Keşif"
					match entry.kind:
						"ruined_house":
							col = Color(0.8, 0.5, 0.2)
							icon = "♠"
							txt = "Harabe"
						"abandoned_wagon":
							col = Color(0.6, 0.4, 0.2)
							icon = "♣"
							txt = "Araba"
						"hidden_cave":
							col = Color(0.4, 0.6, 0.8)
							icon = "◆"
							txt = "Mağara"
					_markers.append({"pos": entry.pos, "text": txt, "color": col, "icon": icon, "kind": "resource"})
			# Koleksiyon eşyaları (henüz toplanmamış)
			for coll_id in exp.map_collectibles.keys():
				var entry = exp.map_collectibles[coll_id]
				if not entry.collected:
					_markers.append({"pos": entry.pos, "text": "Eşya", "color": Color(1.0, 0.85, 0.2), "icon": "●", "kind": "resource"})
			# Kilitli alanlar (henüz açılmamış)
			for area_id in exp.locked_areas.keys():
				var entry = exp.locked_areas[area_id]
				if not entry.unlocked:
					_markers.append({"pos": entry.pos, "text": "Kilitli", "color": Color(0.8, 0.2, 0.2), "icon": "◈", "kind": "poi"})
		# Boss arenaları (boss canlıyken kırmızı)
		var bear := world.get_node_or_null("BossBear") as Node3D
		if bear and not bool(bear.get("_dead")):
			_markers.append({"pos": bear.global_position, "text": "Barbar", "color": BOSS_COLOR, "kind": "quest"})
		var eagle := world.get_node_or_null("EagleBoss") as Node3D
		if eagle and not bool(eagle.get("_dead")):
			_markers.append({"pos": eagle.global_position, "text": "Kardo", "color": BOSS_COLOR, "kind": "quest"})

func set_open(on: bool) -> void:
	_open = on
	visible = on
	if on:
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		if InputBindings.event_is("minimap_toggle", event):
			set_open(not _open)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if InputBindings.event_is("minimap_toggle", event):
			set_open(not _open)
			get_viewport().set_input_as_handled()

func _world_to_px(p: Vector3) -> Vector2:
	var center := size * 0.5
	var origin := _player.global_position if _player and is_instance_valid(_player) else Vector3.ZERO
	var rel := p - origin
	return Vector2(
		center.x + rel.x / WORLD_HALF * RADIUS * 0.9,
		center.y + rel.z / WORLD_HALF * RADIUS * 0.9
	)

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var center := size * 0.5

	# Arka plan daire + ince kenarlık
	draw_circle(center, RADIUS, BG_COLOR)
	draw_arc(center, RADIUS, 0.0, TAU, 64, BORDER_COLOR, 2.0, true)

	# Kuzey işareti (üstte)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(center.x - 4.0, 6.0), "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.85, 0.3))

	# POI işaretleri
	var max_dist := WORLD_HALF * 1.1
	for m in _markers:
		var kind := str(m.get("kind", "poi"))
		if kind != "poi" and not bool(GameSettings.map_filters.get(kind, true)):
			continue
		var mp: Vector3 = m.get("pos", Vector3.ZERO)
		if _player and is_instance_valid(_player):
			var rel := mp - _player.global_position
			rel.y = 0.0
			if rel.length() > max_dist:
				continue
		var pp := _world_to_px(mp)
		if pp.distance_to(center) > RADIUS - 2.0:
			continue
		var col := POI_COLOR
		var raw_col: Variant = m.get("color")
		if raw_col is Color:
			col = raw_col
		var icon := str(m.get("icon", ""))
		draw_circle(pp, 3.5, col)
		draw_circle(pp, 3.5, Color(0, 0, 0, 0.5), false, 1.0)
		if not icon.is_empty():
			draw_string(font, pp + Vector2(-3.0, 3.0), icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)

	# Oyuncu noktası (merkez, ilerleme yönü ile ok)
	if _player and is_instance_valid(_player):
		draw_circle(center, 3.0, PLAYER_COLOR)
		draw_circle(center, 3.0, Color(1, 1, 1, 0.8), false, 1.0)
		var fwd3 := -_player.global_transform.basis.z
		fwd3.y = 0.0
		var fwd := Vector2(fwd3.x, fwd3.z)
		fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector2(0, -1)
		var tip := center + fwd * (RADIUS * 0.55)
		var side := Vector2(-fwd.y, fwd.x) * 4.0
		var base := center - fwd * 6.0
		draw_colored_polygon([tip, base + side, base - side], PLAYER_COLOR)

	# Köşe ipucu
	var hint := _tr("minimap.toggle")
	var hint_size := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
	draw_string(font, Vector2(center.x - hint_size.x * 0.5, size.y - 12.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1, 1, 1, 0.5))

func _process(delta: float) -> void:
	if not _open:
		return
	_refresh_t += delta
	if _refresh_t >= MARKER_REFRESH:
		_refresh_t = 0.0
		_collect_markers()
	queue_redraw()
