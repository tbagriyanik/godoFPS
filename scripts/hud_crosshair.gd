class_name HudCrosshair
extends Control

## Dinamik çapraz işaret: hareket, zıplama, yay gerilimi ve ateş geri tepmesi
## ile açılır; durunca ve nişan alınca daralır. İsabet anında kırmızıya döner.
## Hedef yayılma Player._update_crosshair_feedback, ateş açılması ise
## WeaponSystem tarafından verilir.

const SIZE := 26.0
const ARM_IN := 5.0
const ARM_OUT := 11.0
const LINE_W := 2.0
const DOT_R := 1.6
const HIT_FLASH_TIME := 0.15
## Atış sonrası eklenen açılmanın sönme hızı (piksel/sn).
const KICK_DECAY := 34.0
## Yayılma çizimi için üst sınır: işaret ekranda dağılmasın.
const MAX_SPREAD := 22.0

## Yürüme/koşma/havada olma/çekiş durumlarının eklediği yayılma (piksel).
const SPREAD_WALK := 5.0
const SPREAD_SPRINT := 13.0
## Havada (zıplarken/düşerken) nişan en kötü durumdadır: koşmadan daha açık.
const SPREAD_AIR := 16.0
const SPREAD_DRAW := 9.0
## Zoom (arbalet dürbünü) yayılmayı bu oranla küçültür.
const SPREAD_ZOOM_MULT := 0.25

var hit_flash := 0.0
## Durum kaynaklı hedef yayılma (piksel).
var spread := 0.0
## Ateş anında eklenen, zamanla sönen yayılma (piksel).
var kick := 0.0

## Oyuncu durumundan hedef yayılmayı hesaplar. Saf fonksiyon: birim testi
## yapılabilir ve çizim tarafından bağımsız kalır.
## hspeed: yatay hız (m/s), walk_speed: temel yürüme hızı.
static func spread_for_state(hspeed: float, walk_speed: float, on_floor: bool, charging_bow: bool, bow_draw: float, zoomed: bool) -> float:
	var sp := maxf(walk_speed, 0.01)
	var target := 0.0
	if on_floor:
		target += SPREAD_WALK * clampf(hspeed / sp, 0.0, 1.0)
		# Sprint hızının üzerindeki kısım ek açıklık getirir.
		target += SPREAD_SPRINT * clampf((hspeed - sp * 1.15) / sp, 0.0, 1.0)
	else:
		target += SPREAD_AIR
	# Yay gerilirken nişan toparlanır: tam çekişte işaret en dar haline döner.
	if charging_bow:
		target += SPREAD_DRAW * (1.0 - clampf(bow_draw, 0.0, 1.0))
	if zoomed:
		target *= SPREAD_ZOOM_MULT
	return minf(target, MAX_SPREAD)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -SIZE * 0.5
	offset_top = -SIZE * 0.5
	offset_right = SIZE * 0.5
	offset_bottom = SIZE * 0.5

## Hedef yayılmayı ayarlar (piksel). Değişim yoksa yeniden çizmez.
func set_spread(px: float) -> void:
	var v := clampf(px, 0.0, MAX_SPREAD)
	if absf(v - spread) > 0.05:
		spread = v
		queue_redraw()

## Ateş/geri tepme anında çağrılır: işaret bir an için açılır.
func add_kick(px: float) -> void:
	var v := maxf(kick, minf(px, MAX_SPREAD))
	if v > kick:
		kick = v
		queue_redraw()

func register_hit() -> void:
	hit_flash = HIT_FLASH_TIME
	queue_redraw()

func _process(delta: float) -> void:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		queue_redraw()
	if kick > 0.0:
		kick = maxf(0.0, kick - KICK_DECAY * delta)
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var extra := spread + kick
	var col := Color(0.25, 1.0, 0.45, 0.95)
	var outline := Color(0.0, 0.0, 0.0, 0.85)
	if hit_flash > 0.0:
		var k := minf(hit_flash / HIT_FLASH_TIME, 1.0)
		col = col.lerp(Color(1.0, 0.15, 0.15, 1.0), k)
	var dirs := [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]
	for d in dirs:
		# İç uç yayılmanın yarısı, dış uç tamamı kadar dışarı kayar:
		# işaret açılırken çizgiler kısalıp seyrekleşir.
		var a: Vector2 = c + d * (ARM_IN + extra * 0.45)
		var b: Vector2 = c + d * (ARM_OUT + extra)
		draw_line(a, b, outline, LINE_W + 2.5)
		draw_line(a, b, col, LINE_W)
	draw_circle(c, DOT_R + 1.2, outline)
	draw_circle(c, DOT_R, col)
