class_name Logo
extends Control
## The wordmark: chunky letters with a hard shadow, and a packet running along the cable below.

var _t := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(560, 178)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(d: float) -> void:
	_t += d
	queue_redraw()


func _draw() -> void:
	var f := Look.pixel_bold
	for row in [["PACKET", Vector2(0, 66), Look.TEXT], ["WORKS", Vector2(0, 142), Look.CYAN]]:
		for i in range(6, 0, -2):
			draw_string(f, row[1] + Vector2(i, i), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 88, Color("0A3A40") if i > 2 else Color("1D6C76"))
		draw_string(f, row[1], row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 88, row[2])
	var y := 164.0
	draw_line(Vector2(6, y), Vector2(420, y), Look.AMBER.darkened(0.45), 6)
	draw_line(Vector2(6, y - 1), Vector2(420, y - 1), Look.AMBER.darkened(0.15), 2)
	for x in [0.0, 414.0]:
		draw_rect(Rect2(x, y - 9, 14, 18), Look.PAPER)
		draw_rect(Rect2(x + 3, y - 3, 8, 6), Look.INK)
	var k := 0.5 if Game.settings.reduced_motion else fmod(_t * 0.35, 1.0)
	var x := 22 + k * 370.0
	draw_rect(Rect2(x, y - 9, 24, 18), Look.BG)
	draw_rect(Rect2(x + 2, y - 7, 20, 14), Look.GREEN)
	draw_polyline(PackedVector2Array([Vector2(x + 2, y - 7), Vector2(x + 12, y + 1), Vector2(x + 22, y - 7)]), Look.BG, 2)
