extends RefCounted

const GroupCache := preload("res://scripts/group_cache.gd")

static func steer(walker: Node3D, desired: Vector3, radius: float, group: String = "city_walkers") -> Vector3:
	if desired.length_squared() < 0.0001:
		return Vector3.ZERO
	var forward := desired.normalized()
	var right := forward.cross(Vector3.UP)
	var correction := Vector3.ZERO
	for other in GroupCache.nodes_in_group(walker.get_tree(), group, 0.25):
		if other == walker or not is_instance_valid(other):
			continue
		var away: Vector3 = walker.global_position - other.global_position
		if absf(away.y) > radius:
			continue
		away.y = 0.0
		var distance := away.length()
		if distance >= radius:
			continue
		var strength := (radius - distance) / radius
		if distance < 0.01:
			correction += right * (1.0 if walker.get_instance_id() < other.get_instance_id() else -1.0)
		else:
			correction += away / distance * strength
			if absf(away.normalized().dot(right)) < 0.35:
				correction += right * strength
	var result := forward + correction * 1.4
	return result.normalized() if result.length_squared() > 0.0001 else right

static func constrain_to_segment(point: Vector3, start: Vector3, end: Vector3, margin: float) -> Vector3:
	var segment := Vector2(end.x - start.x, end.z - start.z)
	if segment.length_squared() < 0.0001:
		return point
	var start_2d := Vector2(start.x, start.z)
	var pos := Vector2(point.x, point.z)
	var t := clampf((pos - start_2d).dot(segment) / segment.length_squared(), 0.0, 1.0)
	var closest := start_2d + segment * t
	var offset := pos - closest
	if offset.length() > margin:
		pos = closest + offset.normalized() * margin
	return Vector3(pos.x, point.y, pos.y)
