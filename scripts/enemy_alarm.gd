class_name EnemyAlarm
extends RefCounted

## Düşman alarmı ve sürü davranışı.
##
## Bir düşman oyuncuyu gördüğünde, ısırıldığında veya bir arkadaşı öldüğünde
## çığlık atar; çevredeki aynı tür düşmanlar alarma geçer (hızlanır ve oyuncunun
## son bilinen konumuna yönelir). Alarmdaki her üye oyuncunun çevresinde farklı
## bir açıdan yaklaşır, böylece hepsi tek noktada üst üste yığılmaz (kuşatma).

const DEFAULT_RADIUS := 16.0
const FLANK_RADIUS := 3.4
const FLANK_SLOTS := 8

## Çevredeki (alarm grubundaki) düşmanları uyandırır; uyanan sayısını döner.
## exclude: alarmı çıkaran düğüm (kendisi tekrar uyanmasın).
static func broadcast(alarm_pos: Vector3, radius: float = DEFAULT_RADIUS,
		exclude: Node = null, groups: Array = ["mine_spiders"]) -> int:
	var count := 0
	var seen := {}
	for g in groups:
		for n in GroupCache.nodes_in_group(_tree_of(exclude), str(g), 0.2):
			if n == exclude or not is_instance_valid(n) or not (n is Node3D):
				continue
			var id: int = int(n.get_instance_id())
			if seen.has(id):
				continue
			seen[id] = true
			var nd := n as Node3D
			if nd.global_position.distance_to(alarm_pos) > radius:
				continue
			if nd.has_method("receive_alarm"):
				nd.call("receive_alarm", alarm_pos, exclude)
				count += 1
	return count

## Düğümün üzerinde çalıştığı sahne ağacı (grup araması için).
static func _tree_of(node: Node) -> SceneTree:
	if node != null and is_instance_valid(node):
		return node.get_tree()
	return null

## Kuşatma açısı: her düşman kimliğinden türetilen sabit bir dilime düşer.
static func flank_slot(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return 0
	var h := int(node.get_instance_id()) >> 4
	return absi(h) % FLANK_SLOTS

## Kuşatma hedefi: oyuncunun çevresinde düğüme atanmış dilimin noktası.
static func flank_target(node: Node, target_pos: Vector3, radius: float = FLANK_RADIUS) -> Vector3:
	var a := float(flank_slot(node)) / float(FLANK_SLOTS) * TAU
	var r := radius + float(flank_slot(node) % 3) * 0.5
	return target_pos + Vector3(cos(a) * r, 0.0, sin(a) * r)
