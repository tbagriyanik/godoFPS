extends RefCounted
## NPC'ler için yumuşak yerel hareket yardımcıları.
## Hedefe anında dönmek yerine yönü sınırlı dönüş hızıyla çevirir ve
## hızı ivme/ivmeli yavaşlama ile hedef hıza yaklaştırır; böylece
## karar değişimleri (yeni hedef, durma, koşuya geçme) doğal bir
## yay çizerek görünür, ani sıçrama olmaz.

## Hızı hedefe doğru yaklaştırır: yükselirken accel, alçalırken decel (m/s²).
static func ease_speed(current: float, target: float, accel: float, decel: float, delta: float) -> float:
	if target > current:
		return minf(current + accel * delta, target)
	return maxf(current - decel * delta, target)

## Yaw'ı hedef yöne en fazla rate*delta kadar çevirir (radyan/sn).
static func turn(current_yaw: float, target_yaw: float, rate: float, delta: float) -> float:
	return lerp_angle(current_yaw, target_yaw, clampf(rate * delta, 0.0, 1.0))

## Yumuşatılmış heading + speed çiftinden yatay hız vektörü üretir.
## heading, atan2(dir.x, dir.z) ile aynı konvansiyonu kullanır (rotation.y ile uyumlu).
static func velocity(heading: float, speed: float) -> Vector3:
	return Vector3(sin(heading), 0.0, cos(heading)) * speed

const HOP_SPEED := 4.5
const HOP_GRAVITY := 16.0

## Kısa zıplama: (yükseklik ofseti, dikey hız) çiftini bir kare ilerletir.
## start=true ve yerdeyken zıplamayı başlatır; yere inince (0, 0) döner.
static func hop(offset: float, vy: float, delta: float, start: bool) -> Vector2:
	if start and offset <= 0.0:
		vy = HOP_SPEED
	vy -= HOP_GRAVITY * delta
	offset += vy * delta
	if offset <= 0.0:
		return Vector2.ZERO
	return Vector2(offset, vy)
