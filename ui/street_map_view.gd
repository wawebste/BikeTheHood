class_name StreetMapView
extends Control
## The neighborhood from above: streets, houses, the way to ride (a thick
## orange line), home, the place to go and you. Used small in the corner while
## riding (round, turning with the bike so "up" is always ahead) and big when
## the map is open (all of it, not turning).
##
## The streets and houses are drawn once, in meters, and then only moved,
## turned and scaled, so it costs next to nothing while you ride.

const GRASS := Color("a9c77e")
const ROAD := Color("6d6a68")
const WALK := Color("ddd6c8")
const DIRT := Color("b08a5c")
const HOUSE := Color("f6ead2")
const HOUSE_EDGE := Color("a8794f")
const WATER := Color("6fb4dc")
const WAY := Color("ff8a1f")
## Places with their name on the big map: prop file -> words.
const PLACES := {
	"corner_store": "Store", "school": "School", "pond": "Pond", "skate_park": "Skate Park",
	"playground_ground": "Playground", "treehouse": "Treehouse", "bmx_dirt_jumps": "Jumps",
	"hardhat_hollow_sign": "Hardhat Hollow",
}

var quests: Quests
## Round, zoomed in and turning with the bike.
var small := true
## Small map: pixels per meter.
var zoom := 1.7

var _clip: Control
var _land: Node2D
var _way: Node2D
var _top: Control
var _route := PackedVector2Array()
var _route_wait := 0.0
var _turn := 0.0
var _focus := Vector2.ZERO
var _scale := 1.0
var _bounds := Rect2()
var _places: Array = []  # [Vector2, words]
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_find_bounds()
	_clip = Control.new()
	_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_clip.draw.connect(func(): _shape(_clip, 0.0, GRASS))
	add_child(_clip)
	_land = Node2D.new()
	_land.draw.connect(_draw_land)
	_clip.add_child(_land)
	_way = Node2D.new()
	_way.draw.connect(_draw_way)
	_land.add_child(_way)
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_top)
	add_child(_top)
	quests.changed.connect(func(): _route_wait = 0.0)
	_turn = _heading()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_route_wait -= delta
	if _route_wait <= 0.0:
		_route_wait = 0.4
		_find_way()
	if small:
		_focus = _flat(quests.player.global_position)
		_turn = lerp_angle(_turn, _heading(), 1.0 - exp(-8.0 * delta))
		_scale = zoom
	else:
		_focus = _bounds.get_center()
		_turn = 0.0
		_scale = minf(size.x / _bounds.size.x, size.y / _bounds.size.y)
	_land.transform = Transform2D(_turn, Vector2.ONE * _scale, 0.0, Vector2.ZERO)
	_land.position = _middle() - _land.transform.basis_xform(_focus)
	_top.queue_redraw()


## The small map keeps the bike a bit below the middle, to see more ahead.
func _middle() -> Vector2:
	return size * (Vector2(0.5, 0.62) if small else Vector2(0.5, 0.5))


## How far to turn the map so the way the bike points is up.
func _heading() -> float:
	var f := -quests.player.global_basis.z
	return -PI * 0.5 - atan2(f.z, f.x)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _find_way() -> void:
	_route = PackedVector2Array()
	if quests.on_a_job():
		for p in quests.map.route(quests.player.global_position, quests.target().stop):
			_route.append(_flat(p))
	_way.queue_redraw()


func _find_bounds() -> void:
	var first := true
	var points: Array[Vector2] = []
	for line in quests.map.lines:
		for p: Vector3 in line.pts:
			points.append(_flat(p))
	for a in quests.book.addresses:
		points.append(_flat(a.house.global_position))
	for p in points:
		_bounds = Rect2(p, Vector2.ZERO) if first else _bounds.expand(p)
		first = false
	_bounds = _bounds.grow(22.0)
	for n in quests.life.level().find_children("*", "Node3D", true, false):
		if not n.scene_file_path.ends_with(".tscn"):
			continue
		var file: String = n.scene_file_path.get_file().get_basename()
		if PLACES.has(file) and not _places.any(func(p): return p[1] == PLACES[file]):
			_places.append([_flat(n.global_position), PLACES[file]])


# --- Drawing ----------------------------------------------------------------------

func _shape(on: Control, grow: float, color: Color) -> void:
	if small:
		on.draw_circle(size * 0.5, size.x * 0.5 + grow, color, true, -1.0, true)
	else:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(22)
		on.draw_style_box(box, Rect2(Vector2.ZERO, size).grow(grow))


## Streets and houses, in meters.
func _draw_land() -> void:
	for t in quests.map.trails:
		_street(t, 6.0, DIRT)
	for step in [[StreetNetwork.WALK * 2.0, WALK, 3.0], [StreetNetwork.ROAD * 2.0, ROAD, 0.0]]:
		for b in quests.map.bulbs:
			_land.draw_circle(_flat(b[0]), float(b[1]) + float(step[2]), step[1])
		for line in quests.map.lines:
			_street(line.pts, step[0], step[1])
	for p in _places:
		if p[1] == "Pond":
			_land.draw_circle(p[0], 9.0, WATER)
	for a in quests.book.addresses:
		var node: Node3D = a.house
		var hm: HouseModel = a.model
		_land.draw_set_transform(_flat(node.global_position), -node.global_rotation.y)
		var wide := clampf(hm.half_width, 3.0, 9.0)
		var box := Rect2(-wide, -hm.front, wide * 2.0, hm.front * 2.0)
		_land.draw_rect(box, HOUSE_EDGE)
		_land.draw_rect(box.grow(-1.1), HOUSE)
	_land.draw_set_transform(Vector2.ZERO)


func _street(pts: PackedVector3Array, wide: float, color: Color) -> void:
	var line := PackedVector2Array()
	for p in pts:
		line.append(_flat(p))
	_land.draw_polyline(line, color, wide)
	_land.draw_circle(line[0], wide * 0.5, color)
	_land.draw_circle(line[line.size() - 1], wide * 0.5, color)


func _draw_way() -> void:
	if _route.size() < 2:
		return
	for step in [[6.4, Color.WHITE], [4.2, WAY]]:
		_way.draw_polyline(_route, step[1], step[0])
		for p in _route:
			_way.draw_circle(p, float(step[0]) * 0.5, step[1])


## Pins and you, in pixels, on top.
func _draw_top() -> void:
	# The frame
	if small:
		_top.draw_arc(size * 0.5, size.x * 0.5, 0.0, TAU, 72, KidTheme.CREAM, 8.0, true)
	else:
		var used: Array[Rect2] = []
		for p in _places:
			_words(_on_map(p[0]), p[1], used)
	var home := _on_map(_flat(quests.book.home.stop))
	_home(_keep_in(home))
	if quests.on_a_job() and quests.target() != quests.book.home:
		_pin(_keep_in(_on_map(_flat(quests.target().stop))))
	_you(_on_map(_flat(quests.player.global_position)))


func _on_map(p: Vector2) -> Vector2:
	return _land.transform * p


## Things past the small map's edge sit on its rim, on the side they're at.
func _keep_in(p: Vector2) -> Vector2:
	if not small:
		return p
	var c := size * 0.5
	var r := size.x * 0.5 - 10.0
	if p.distance_to(c) <= r:
		return p
	var from := _middle()
	var way := (p - from).normalized()
	# Where a line from the bike toward it crosses the rim.
	var b := (from - c).dot(way)
	return from + way * (-b + sqrt(maxf(b * b - (from - c).length_squared() + r * r, 0.0)))


func _you(at: Vector2) -> void:
	var up := Vector2.UP.rotated(_turn - _heading())
	var side := up.orthogonal()
	var s := 13.0 if small else 14.0
	for step in [[1.45, Color.WHITE], [1.0, KidTheme.LEAF_RED]]:
		var k: float = s * step[0]
		_top.draw_colored_polygon(PackedVector2Array([
			at + up * k * 1.1, at + side * k * 0.8 - up * k * 0.8, at - up * k * 0.4, at - side * k * 0.8 - up * k * 0.8]), step[1])


func _pin(at: Vector2) -> void:
	var bob := absf(sin(_time * 3.0)) * 4.0
	var c := at + Vector2(0, -20.0 - bob)
	for step in [[14.0, Color.WHITE], [11.0, WAY]]:
		var r: float = step[0]
		_top.draw_circle(c, r, step[1], true, -1.0, true)
		_top.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, r * 0.5), c + Vector2(r * 0.85, r * 0.5), c + Vector2(0, r * 1.75)]), step[1])
	_top.draw_circle(c, 4.5, Color.WHITE, true, -1.0, true)


func _home(at: Vector2) -> void:
	_top.draw_circle(at, 16.0, Color.WHITE, true, -1.0, true)
	_top.draw_circle(at, 13.5, QuestSpot.HOME_COLOR.darkened(0.1), true, -1.0, true)
	_top.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, 0), at + Vector2(0, -8.5), at + Vector2(9, 0)]), Color.WHITE)
	_top.draw_rect(Rect2(at + Vector2(-5.5, 0), Vector2(11, 7)), Color.WHITE)


## A name on the big map, moved down a bit if there's another one there.
func _words(at: Vector2, words: String, used: Array[Rect2]) -> void:
	var font := KidTheme.FONT
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	at.x = clampf(at.x, wide * 0.5 + 8.0, size.x - wide * 0.5 - 8.0)
	at.y = clampf(at.y, 18.0, size.y - 18.0)
	var box := Rect2(at - Vector2(wide * 0.5 + 4.0, 12.0), Vector2(wide + 8.0, 24.0))
	while used.any(func(u: Rect2): return u.intersects(box)):
		box.position.y += 6.0
	used.append(box)
	var from := Vector2(box.position.x + 4.0, box.get_center().y + 8.0)
	_top.draw_string_outline(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, Color.WHITE)
	_top.draw_string(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, KidTheme.BARK)
