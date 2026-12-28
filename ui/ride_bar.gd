class_name RideBar
extends Control
## The loading bar: a little bike, in the player's own color, riding along a
## road to a flag.

## 0 to 1.
var value := 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(760, 110)


func _draw() -> void:
	var road := size.y - 26.0
	var a := 40.0
	var b := size.x - 40.0
	draw_line(Vector2(a, road + 10), Vector2(b, road + 10), Color("5a5550"), 20.0)
	draw_circle(Vector2(a, road + 10), 10, Color("5a5550"))
	draw_circle(Vector2(b, road + 10), 10, Color("5a5550"))
	var x := a
	while x < b - 10.0:
		draw_line(Vector2(x, road + 10), Vector2(x + 18.0, road + 10), KidTheme.CREAM, 3.0)
		x += 38.0
	draw_line(Vector2(b, road), Vector2(b, road - 70), KidTheme.CREAM, 5.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(b, road - 70), Vector2(b - 36, road - 57), Vector2(b, road - 44)]), KidTheme.PUMPKIN)
	_bike(Vector2(lerpf(a + 30.0, b - 34.0, value), road - 15.0), value * (b - a) / 15.0)


func _bike(at: Vector2, turn: float) -> void:
	var back := at + Vector2(-23, 0)
	var front := at + Vector2(23, 0)
	for hub: Vector2 in [back, front]:
		draw_circle(hub, 15, Color("2b2725"))
		draw_circle(hub, 10.5, Color("d8d3cb"))
		for i in 3:
			var spoke := Vector2.from_angle(turn + i * PI / 3.0) * 11.0
			draw_line(hub - spoke, hub + spoke, Color("2b2725"), 1.5, true)
	var paint: Color = Game.bike_color_value()
	var pedal := at + Vector2(-3, 1)
	var seat := at + Vector2(-11, -25)
	var bars := at + Vector2(15, -27)
	for line in [[back, pedal], [back, seat], [pedal, seat], [pedal, bars], [seat + Vector2(1, 4), bars], [bars, front]]:
		draw_line(line[0], line[1], paint, 5.0, true)
	draw_line(seat + Vector2(-8, -3), seat + Vector2(7, -3), Color("2b2725"), 6.0, true)
	draw_line(bars, bars + Vector2(-2, -9), Color("2b2725"), 4.0, true)
	draw_line(bars + Vector2(-9, -11), bars + Vector2(3, -8), Color("2b2725"), 5.0, true)
