extends RefCounted
## Şehir trafiğinin sürüş kuralları (sahne bağımsız, saf hesap).
## Gövde (city_vehicle.gd) algıladığı engelleri verir; bu sınıf takip ivmesini,
## durma çizgisi mesafesini, kavşak önceliğini ve bir sonraki düğümü hesaplar.

const EXPONENT := 4.0
const MIN_GAP := 2.0
const TIME_HEADWAY := 1.2
const MAX_DECEL := 9.0
## IDM rahat fren ivmesi (m/s²); takip fren/ivme yumuşaklığını belirler.
const COMFORT_DECEL := 3.0
## Kavşak merkezinden durma çizgisine (m).
const STOP_LINE_OFFSET := 6.5
## Kavşak kutusunun yarıçapı (yol genişliğinin yarısı + pay).
const BOX_RADIUS := 5.0
## Kavşak merkezine bu mesafeden itibaren çapraz trafik izlenir.
const CROSS_WATCH_RANGE := 14.0
## Kavşakta öncelik beklemesi bu süreyi aşarsa araç geçer (döngüsel kilitlenmeye karşı).
const ROW_MAX_WAIT := 8.0
## Bu süreden (sn) daha yakın gelen araçlar aynı anda gelmiş sayılır.
const SIMULTANEOUS_WINDOW := 0.4

## Intelligent Driver Model. v: hız, v0: hedef hız, gap: ön tampona olan boşluk
## (INF = önde engel yok), closing: v - v_lider (pozitif = yaklaşıyoruz).
## Dönüş m/s² cinsindendir; negatif değer fren demektir.
static func idm_accel(v: float, v0: float, gap: float, closing: float, a_max: float, b_comf: float) -> float:
	var free := 1.0 - pow(v / maxf(v0, 0.1), EXPONENT)
	if gap == INF:
		return a_max * free
	var s := maxf(gap, 0.01)
	var s_star := MIN_GAP + maxf(0.0, v * TIME_HEADWAY + v * closing / (2.0 * sqrt(a_max * b_comf)))
	return clampf(a_max * (free - pow(s_star / s, 2.0)), -MAX_DECEL, a_max)

## Durma çizgisine ön tampondan kalan boşluk. node_dist: kavşak merkezine ileri yöndeki mesafe.
static func stop_line_gap(node_dist: float, self_half: float) -> float:
	return node_dist - STOP_LINE_OFFSET - self_half

## Işıksız kavşakta sağ-öncelik: sağımızdaki araç bizden kavşağa daha yakınsa yol veririz.
## Eşit mesafede kararı kesin sıralama (other_wins_tie) verir; böylece kuyrukta döngüsel kilitlenme olmaz.
## Sirenli polis/ambulans her zaman önceliklidir (other_is_emergency).
static func must_yield_to(my_node_dist: float, other_node_dist: float, other_on_right: bool, other_wins_tie: bool, other_is_emergency: bool) -> bool:
	if other_is_emergency:
		return true
	if not other_on_right:
		return false
	if other_node_dist < my_node_dist - 0.5:
		return true
	return absf(other_node_dist - my_node_dist) <= 0.5 and other_wins_tie

## Işıksız kavşakta ilk gelen ilk geçer. Varış zamanları SIMULTANEOUS_WINDOW içindeyse
## aynı anda gelmiş sayılır ve sabit rastgele öncelik değeri (rank) küçük olan önce geçer.
static func first_come_yields(my_arrival: float, other_arrival: float, my_rank: float, other_rank: float, my_emergency: bool, other_emergency: bool) -> bool:
	if other_emergency != my_emergency:
		return other_emergency
	var diff := my_arrival - other_arrival
	if absf(diff) <= SIMULTANEOUS_WINDOW:
		return other_rank < my_rank
	return diff > 0.0

## Kavşaktan çıkış: geri gelinen düğüm hariç komşulardan rastgele seçilir (U dönüşü yok).
## Geri dönülen düğüm tek seçenek olarak kalsa bile U dönüşü yapılmaz; çıkmaz
## sinyali olarak (-1, -1) döner ve araç mevcut düğümde güvenli biçimde durur.
static func pick_next_node(options: Array[Vector2i], came_from: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	var pool: Array[Vector2i] = []
	for n in options:
		if n != came_from:
			pool.append(n)
	if pool.is_empty():
		return Vector2i(-1, -1)
	return pool[rng.randi_range(0, pool.size() - 1)]
