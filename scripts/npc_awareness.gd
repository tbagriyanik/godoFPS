## NPC çevre farkındalığı: yakındaki tehlikeleri (araç, ateş, vahşi yırtıcı) bulur.
## Yaya davranışı (kaçış) ve diyalog bağlamı bu tek kaynağı kullanır; böylece
## NPC'ler çevrede gerçekten var olmayan bir tehlikeden söz etmez.
class_name NpcAwareness
extends RefCounted

const GroupCache := preload("res://scripts/group_cache.gd")

const PREDATOR_TYPES := ["wolf", "wild_dog"]

## Tehlike türüne göre kaçış mesafesi (metre).
const FLEE_RANGE := {"vehicle": 6.5, "predator": 9.0, "fire": 3.0}

## origin'e radius içindeki tehlikeleri en yakından uzağa sıralı döndürür.
## Her giriş: {"kind": String, "node": Node3D, "dist": float}
static func hazards_near(tree: SceneTree, origin: Vector3, radius: float) -> Array:
	var found: Array = []
	for node in GroupCache.nodes_in_group(tree, "city_vehicles", 0.2):
		_add_hazard(found, "vehicle", node, origin, radius)
	for node in GroupCache.nodes_in_group(tree, "fires", 0.2):
		_add_hazard(found, "fire", node, origin, radius)
	for node in GroupCache.nodes_in_group(tree, "animals", 0.2):
		if _is_active_predator(node):
			_add_hazard(found, "predator", node, origin, radius)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["dist"] < b["dist"])
	return found

## Kaçış mesafesi içindeki en yakın tehlikeyi döndürür; yoksa boş sözlük.
static func nearest_threat(tree: SceneTree, origin: Vector3) -> Dictionary:
	for hazard in hazards_near(tree, origin, 9.0):
		if float(hazard["dist"]) <= float(FLEE_RANGE[hazard["kind"]]):
			return hazard
	return {}

static func _is_active_predator(node: Node) -> bool:
	if not is_instance_valid(node) or not (node is Node3D) or not (node as Node3D).visible:
		return false
	return str(node.get("animal_type")) in PREDATOR_TYPES and int(node.get("predator_hp")) > 0

static func _add_hazard(found: Array, kind: String, node: Node, origin: Vector3, radius: float) -> void:
	if not is_instance_valid(node) or not (node is Node3D):
		return
	var offset := (node as Node3D).global_position - origin
	offset.y = 0.0
	var dist := offset.length()
	if dist <= radius:
		found.append({"kind": kind, "node": node, "dist": dist})
