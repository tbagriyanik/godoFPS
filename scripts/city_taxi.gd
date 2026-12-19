extends RefCounted
## Şehir taksi servisi: yaya uzak bir hedefe gitmek istediğinde taksi çağırır.
## Taksi, yayanın bulunduğu kavşaktan hedefe en yakın kavşağa yol ağı üzerinden gider.

const MIN_RIDE_DISTANCE := 40.0
const LANE_OFFSET := 2.2

var city

func _init(c) -> void:
	city = c

## Yaya [pedestrian] konumundan [drop_pos] hedefine taksi ile gider. Başarılıysa true.
func request_ride(pedestrian: Node3D, drop_pos: Vector3) -> bool:
	if pedestrian.global_position.distance_to(drop_pos) < MIN_RIDE_DISTANCE:
		return false
	var coords: Array = city.CITY_STREET_COORDS
	var pick := _nearest_node(pedestrian.global_position, coords)
	var drop := _nearest_node(drop_pos, coords)
	if pick == drop:
		return false
	var nodes := _grid_path(pick, drop, coords.size())
	if nodes.size() < 2:
		return false
	var points := _lane_points(nodes, coords)
	var taxi: Node3D = city.city_traffic.spawn_taxi(points, pedestrian.get_instance_id())
	pedestrian.call("start_taxi_ride")
	taxi.ride_finished.connect(func() -> void:
		if is_instance_valid(pedestrian):
			pedestrian.call("finish_taxi_ride", drop_pos))
	return true

func _nearest_node(pos: Vector3, coords: Array) -> Vector2i:
	var ix := 0
	var iz := 0
	for i in coords.size():
		if absf(pos.x - float(coords[i])) < absf(pos.x - float(coords[ix])):
			ix = i
		if absf(pos.z - float(coords[i])) < absf(pos.z - float(coords[iz])):
			iz = i
	return Vector2i(ix, iz)

func _world(node: Vector2i, coords: Array) -> Vector3:
	return Vector3(float(coords[node.x]), 0.0, float(coords[node.y]))

## Kavşak ağında (4 yönlü) en kısa yol; ulaşılamazsa boş dizi.
func _grid_path(from: Vector2i, to: Vector2i, n: int) -> Array[Vector2i]:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == to:
			break
		for off in offsets:
			var nxt: Vector2i = cur + off
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= n or nxt.y >= n or prev.has(nxt):
				continue
			prev[nxt] = cur
			queue.append(nxt)
	var path: Array[Vector2i] = []
	if not prev.has(to):
		return path
	var node := to
	while node != from:
		path.push_front(node)
		node = prev[node]
	path.push_front(from)
	return path

## Kavşak noktalarını sağ şeride kaydırır; yön, bir sonraki (son noktada önceki) kavşağa göre hesaplanır.
func _lane_points(nodes: Array[Vector2i], coords: Array) -> Array:
	var pts: Array = []
	for i in nodes.size():
		var cur := _world(nodes[i], coords)
		var d: Vector3
		if i < nodes.size() - 1:
			d = _world(nodes[i + 1], coords) - cur
		else:
			d = cur - _world(nodes[i - 1], coords)
		d.y = 0.0
		pts.append(cur + d.normalized().cross(Vector3.UP) * LANE_OFFSET)
	return pts
