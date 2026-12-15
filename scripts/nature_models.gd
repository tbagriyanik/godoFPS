class_name NatureModels
extends RefCounted
## İndirilen ücretsiz düşük poli doğa/meyve GLB'leri için yükleyici.
## Kaynaklar: poly.pizza (çoğu Quaternius CC0; bazıları CC-BY — bkz. CREDITS.md).

const DIR := "res://assets/models/nature/"
const FOOD_DIR := "res://assets/models/food/"

static var _cache: Dictionary = {}

static func _ps(path: String) -> PackedScene:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

static func instantiate(file: String, food: bool = false) -> Node3D:
	var ps := _ps((FOOD_DIR if food else DIR) + file)
	if ps == null:
		return null
	return ps.instantiate() as Node3D

## GLB sahnesindeki ilk MeshInstance3D'nin mesh'ini döndürür (MultiMesh için).
static func mesh_of(file: String, food: bool = false) -> Mesh:
	var inst := instantiate(file, food)
	if inst == null:
		return null
	var found: Mesh = null
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m != null:
			found = m
			break
	inst.free()
	return found

static func aabb_of(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a := m.mesh.get_aabb()
		var xf := _xform_to(m, node)
		var corners := [
			a.position,
			a.position + Vector3(a.size.x, 0, 0),
			a.position + Vector3(0, a.size.y, 0),
			a.position + Vector3(0, 0, a.size.z),
			a.position + Vector3(a.size.x, a.size.y, 0),
			a.position + Vector3(a.size.x, 0, a.size.z),
			a.position + Vector3(0, a.size.y, a.size.z),
			a.end,
		]
		for c in corners:
			var p: Vector3 = xf * c
			if first:
				out = AABB(p, Vector3.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out

static func _xform_to(node: Node3D, stop_at: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != stop_at and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

## Örneği hedef yüksekliğe (metre).uniform ölçekler.
static func fit_height(inst: Node3D, target_h: float) -> void:
	var a := aabb_of(inst)
	if a.size.y > 0.001:
		inst.scale = Vector3.ONE * (target_h / a.size.y)

## Modelin alt yüzeyini inst.origin'e oturtmak için gereken y ofsetini döndürür.
## Sonuç position'a eklenmek üzere döner (ör. inst.position.y += ground_lift(inst)).
static func ground_lift(inst: Node3D) -> float:
	var a := aabb_of(inst)
	return -a.position.y * inst.scale.y

## Tüm MeshInstance3D torunlarına görüş mesafesi uygular.
static func set_fade(inst: Node, end_dist: float, fade_start: float = 0.0) -> void:
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.visibility_range_end = end_dist
		if fade_start > 0.0:
			m.visibility_range_begin = fade_start
		m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
