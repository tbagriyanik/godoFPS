extends RefCounted

const GroupCache := preload("res://scripts/group_cache.gd")

## Yürüyen varlıklar (yaya, evcil hayvan, martı) için sosyal yönlendirme.
## Hedefe yönelen vektöre diğer varlıklardan kaçış, ileri bakış ve
## karşıdan gelenlere sağdan geçiş (kayma) eklenir. Ayrıca birbirini
## kilitleyen varlıklarda aynı yöne dönmek yerine sağdan/yandan geçmeye
## zorlar; böylece kalabalıkta yığılma oluşmaz.

## İleri bakış: hareket yönüne bakan dar koni içindeki varlıklara daha
## güçlü düzeltme uygulanır; yandan geçenlere dokunulmaz.
const LOOKAHEAD := 0.9
const LOOKAHEAD_FORWARD_WEIGHT := 1.0

static func steer(walker: Node3D, desired: Vector3, radius: float, group: String = "city_walkers") -> Vector3:
	if desired.length_squared() < 0.0001:
		return Vector3.ZERO
	var forward := desired.normalized()
	# Sağ yön (yukarı eksen etrafında): ilerlemeye göre sağ taraf.
	var right := forward.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var correction := Vector3.ZERO
	var self_id := walker.get_instance_id()
	var self_pos := walker.global_position
	var any_block := false
	for other in GroupCache.nodes_in_group(walker.get_tree(), group, 0.25):
		if other == walker or not is_instance_valid(other):
			continue
		if not (other is Node3D):
			continue
		var other_pos: Vector3 = (other as Node3D).global_position
		var away := self_pos - other_pos
		if absf(away.y) > radius:
			continue
		away.y = 0.0
		var distance := away.length()
		if distance >= radius:
			continue
		any_block = true
		var strength := (radius - distance) / radius
		var away_dir := away / distance if distance > 0.001 else -forward
		# Diğerinin bana göre konumu: >0 ise önümde, <0 ise arkamda.
		var to_other_dot := -away_dir.dot(forward)
		var in_front := to_other_dot > 0.15
		# Geçiş kuralı: herkes KENDİ sağına kayar (yaya trafiği kuralı).
		# Karşıdan gelen iki yaya böylece zıt yönlere açılır ve birbirini
		# kilitlemez; id sırasına göre seçim, zıt yönde yürüyenlerin aynı
		# dünya tarafına kaçıp sıkışmasına yol açıyordu.
		var side_pref := 1.0
		if distance < 0.05:
			# Tam çakışma: id ile deterministik seçimle yanlara ayrıl.
			correction += right * (1.0 if self_id >= other.get_instance_id() else -1.0) * 1.5
		elif in_front:
			# Önümdeki varlığı geri itip yavaşlamak yerine etrafından kay:
			# yanal kay güçlü, doğrudan itme zayıf. Karşıdan geliyorsa
			# (baş başa) kay daha da belirginleşir.
			var head_on := maxf(0.0, to_other_dot)
			correction += right * side_pref * strength * (0.95 + 0.9 * head_on)
			correction += away_dir * strength * 0.3
		else:
			# Arkamdaki varlık: öne doğru ilerlemeyi bozmadan hafifçe uzaklaş.
			correction += away_dir * strength * 0.45
			correction += right * side_pref * strength * 0.25
	# Sonuç: yönü koru; düzeltmeler yalnızca yanal/kaçış bileşeni ekler.
	# Ağır yavaşlama yerine yön değiştirerek akışı sürdür.
	var result := forward + correction * 1.15
	if result.length_squared() < 0.0001:
		return right if not any_block else right * 0.5
	return result.normalized()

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
