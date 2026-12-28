class_name ScenicPicture
extends Control
## A neighborhood's picture, filling its box without stretching. A place
## with no picture yet gets a drawing of hills, a road and houses in its own
## colors.

const SKIES := [Color("f6c98b"), Color("a9d6e5"), Color("f4b6a6"), Color("c9d8a8"), Color("cfc0e6")]

var picture: Texture2D
var title := ""


static func make(place: Dictionary) -> ScenicPicture:
	var p := ScenicPicture.new()
	p.show_place(place)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	return p


func show_place(place: Dictionary) -> void:
	picture = place.picture
	title = place.title
	queue_redraw()


func _draw() -> void:
	if picture:
		var ts := picture.get_size()
		var s := maxf(size.x / ts.x, size.y / ts.y)
		var part := size / s
		draw_texture_rect_region(picture, Rect2(Vector2.ZERO, size), Rect2((ts - part) * 0.5, part))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = title.hash()
	var sky: Color = SKIES[rng.randi() % SKIES.size()]
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	draw_circle(Vector2(size.x * rng.randf_range(0.2, 0.8), size.y * 0.28), size.y * 0.11, Color("fff1c9"))
	_hill(size.y * 0.55, size.y * 0.10, rng.randf() * TAU, Color("8f9c5a"))
	for i in 3:
		_house(Vector2(size.x * (0.2 + 0.3 * i + rng.randf_range(-0.05, 0.05)), size.y * 0.68), size.y * 0.15,
			[Color("f3e3c7"), Color("b9cdd8"), Color("d9a58c")][rng.randi() % 3])
	_hill(size.y * 0.72, size.y * 0.05, rng.randf() * TAU, Color("6f8446"))
	var mid := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(mid - size.x * 0.03, size.y * 0.76), Vector2(mid + size.x * 0.03, size.y * 0.76),
		Vector2(mid + size.x * 0.2, size.y), Vector2(mid - size.x * 0.2, size.y)]), Color("6b6660"))


func _hill(y: float, bump: float, phase: float, color: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, size.y)])
	for i in 25:
		pts.append(Vector2(size.x * i / 24.0, y + sin(phase + i * 0.35) * bump))
	pts.append(Vector2(size.x, size.y))
	draw_colored_polygon(pts, color)


func _house(at: Vector2, s: float, wall: Color) -> void:
	draw_rect(Rect2(at + Vector2(-s * 0.6, -s), Vector2(s * 1.2, s * 1.4)), wall)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.8, -s), at + Vector2(0, -s * 1.7), at + Vector2(s * 0.8, -s)]), KidTheme.BARK)
	draw_rect(Rect2(at + Vector2(-s * 0.15, -s * 0.5), Vector2(s * 0.3, s * 0.6)), KidTheme.LEAF_RED)
