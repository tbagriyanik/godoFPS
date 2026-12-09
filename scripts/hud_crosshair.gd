class_name HudCrosshair
extends Control

const SIZE := 26.0
const ARM_IN := 5.0
const ARM_OUT := 11.0
const LINE_W := 2.0
const DOT_R := 1.6
const HIT_FLASH_TIME := 0.15

var hit_flash := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -SIZE * 0.5
	offset_top = -SIZE * 0.5
	offset_right = SIZE * 0.5
	offset_bottom = SIZE * 0.5

func register_hit() -> void:
	hit_flash = HIT_FLASH_TIME
	queue_redraw()

func _process(delta: float) -> void:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var col := Color(0.25, 1.0, 0.45, 0.95)
	var outline := Color(0.0, 0.0, 0.0, 0.85)
	if hit_flash > 0.0:
		var k := minf(hit_flash / HIT_FLASH_TIME, 1.0)
		col = col.lerp(Color(1.0, 0.15, 0.15, 1.0), k)
	var dirs := [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]
	for d in dirs:
		var a: Vector2 = c + d * ARM_IN
		var b: Vector2 = c + d * ARM_OUT
		draw_line(a, b, outline, LINE_W + 2.5)
		draw_line(a, b, col, LINE_W)
	draw_circle(c, DOT_R + 1.2, outline)
	draw_circle(c, DOT_R, col)
