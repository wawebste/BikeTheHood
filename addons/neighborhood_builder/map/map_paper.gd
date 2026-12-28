@tool
extends Node2D
## Draws a level flat, seen from above, in meters (x, z). Zooming and
## scrolling only move this node, so it stays quick with hundreds of houses.

const Catalog := preload("../catalog.gd")
const StreetPlan := preload("street_plan.gd")
const Lots := preload("lots.gd")
const LevelBuilder := preload("level_builder.gd")
const LevelFiller := preload("level_filler.gd")
const TopPictures := preload("top_pictures.gd")

const GRASS := Color(0.64, 0.74, 0.46)
const WOODS := Color(0.24, 0.38, 0.22, 0.55)
const SIDEWALK := Color(0.86, 0.84, 0.79)
const STRIP := Color(0.55, 0.67, 0.38)
const CURB := Color(0.93, 0.92, 0.89)
const ASPHALT := Color(0.40, 0.41, 0.44)
const DIRT := Color(0.62, 0.5, 0.36)
const LINE := Color(1, 1, 1, 0.35)
const BAD := Color(0.93, 0.2, 0.15)
## Groups in the order they're drawn.
const GROUPS := ["RoadGrid", "Places", "Construction", "Plants", "Houses", "Props", "People", "Trees"]

var level: Node3D
var plan: StreetPlan
var pictures: TopPictures
## Draw the filled-in and small pieces too (trees, cars, mailboxes).
var show_small := true
## How solid filled-in trees look, so the streets show through them.
var tree_alpha := 0.45
## Buildings that stand on a street or on each other.
var trouble: Array[Node3D] = []

var _ground_picture: ImageTexture
var _ground_heights := PackedFloat32Array()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Looks at the level again and draws it.
func refresh(check_trouble := true) -> void:
	plan = StreetPlan.from_level(level)
	_shade_ground()
	if check_trouble:
		_find_trouble()
	queue_redraw()


func _find_trouble() -> void:
	trouble.clear()
	var boxes := []
	for b in HouseLots.buildings(level):
		if b.scene_file_path != "":
			boxes.append([b, Lots.box_of(b)])
	for i in boxes.size():
		var bad := Lots.on_street(boxes[i][1], plan, -0.4)
		for j in boxes.size():
			if bad:
				break
			bad = i != j and Lots.overlap(boxes[i][1], boxes[j][1])
		if bad:
			trouble.append(boxes[i][0])


## Shades the hills, with the light from the top left.
func _shade_ground() -> void:
	var terrain := LevelBuilder.Placement.find_terrain(level) as Terrain
	if terrain == null:
		_ground_picture = null
		return
	var h := terrain.heights
	if _ground_picture != null and h == _ground_heights:
		return
	_ground_heights = h
	var w := terrain.points_x()
	var d := terrain.points_z()
	var data := PackedByteArray()
	data.resize(w * d * 3)
	for z in d:
		for x in w:
			var i := z * w + x
			var dx := h[i] - h[i - 1] if x > 0 else 0.0
			var dz := h[i] - h[i - w] if z > 0 else 0.0
			# A step in the tint every 2 m up, like a hiking map.
			var tint := clampf(floorf(h[i] / 2.0) * 0.022, -0.12, 0.16)
			var c := GRASS * (1.0 + clampf((dx + dz) * 0.35 / terrain.cell_size, -0.22, 0.22) + tint)
			data[i * 3] = clampi(int(c.r * 255.0), 0, 255)
			data[i * 3 + 1] = clampi(int(c.g * 255.0), 0, 255)
			data[i * 3 + 2] = clampi(int(c.b * 255.0), 0, 255)
	_ground_picture = ImageTexture.create_from_image(Image.create_from_data(w, d, false, Image.FORMAT_RGB8, data))


func _draw() -> void:
	if level == null or not is_instance_valid(level) or not level.is_inside_tree() or plan == null:
		return
	var ground := LevelBuilder.ground_rect(level)
	if _ground_picture:
		draw_texture_rect(_ground_picture, ground, false)
	else:
		draw_rect(ground, GRASS)
	var play := LevelBuilder.play_area(level)
	if play != ground:
		for r in [Rect2(ground.position, Vector2(ground.size.x, play.position.y - ground.position.y)),
				Rect2(ground.position.x, play.end.y, ground.size.x, ground.end.y - play.end.y),
				Rect2(ground.position.x, play.position.y, play.position.x - ground.position.x, play.size.y),
				Rect2(play.end.x, play.position.y, ground.end.x - play.end.x, play.size.y)]:
			draw_rect(r, WOODS)
	_draw_dirt_roads()
	draw_streets(self, plan.lines)
	for g in GROUPS:
		var group := level.get_node_or_null(g) as Node3D
		if group == null:
			continue
		if not show_small and g in ["Plants", "Props", "People", "Trees"]:
			continue
		for c in group.get_children():
			if c is TreeScatter:
				_draw_batch(c, Color(1, 1, 1, tree_alpha))
			elif c is Node3D and c.scene_file_path != "":
				draw_piece(self, pictures, c.scene_file_path, c.global_transform, Color(1, 1, 1, tree_alpha if LevelFiller.is_filled(c) else 0.95) if g == "Trees" else Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for b in trouble:
		if is_instance_valid(b) and b.is_inside_tree():
			var pts := Lots.corners(Lots.box_of(b))
			draw_colored_polygon(pts, Color(BAD, 0.3))
			pts.append(pts[0])
			draw_polyline(pts, BAD, 0.8)


func _draw_dirt_roads() -> void:
	var group := level.get_node_or_null("Construction")
	if group == null:
		return
	for c in group.get_children():
		if c is DirtRoad and c.curve and c.curve.point_count > 1:
			draw_polyline(StreetPlan.flat_curve(c.curve, c.global_transform).get_baked_points(), DIRT, StreetNetwork.ROAD * 2.0)


## Streets, one layer at a time, so they join up where they meet.
static func draw_streets(on: CanvasItem, lines: Array, alpha := 1.0) -> void:
	var layers := [[StreetNetwork.WALK, SIDEWALK], [StreetNetwork.STRIP, STRIP], [StreetNetwork.CURB, CURB], [StreetNetwork.ROAD, ASPHALT]]
	for layer in layers:
		var half: float = layer[0]
		var color := Color(layer[1], alpha)
		for line in lines:
			var pts: PackedVector2Array = line.curve.get_baked_points()
			on.draw_polyline(pts, color, half * 2.0)
			on.draw_circle(pts[0], half, color)
			on.draw_circle(pts[pts.size() - 1], half, color)
			for b in line.bulbs:
				on.draw_circle(b.c, b.r + half - StreetNetwork.ROAD, color)
	for line in lines:
		on.draw_polyline(line.curve.get_baked_points(), Color(LINE, LINE.a * alpha), 0.35)
		for b in line.bulbs:
			if b.island:
				on.draw_circle(b.c, StreetNetwork.ISLAND_RADIUS + 0.4, Color(CURB, alpha))
				on.draw_circle(b.c, StreetNetwork.ISLAND_RADIUS, Color(STRIP, alpha))


## Draws one prop from above, or a plain shape until its picture is ready.
static func draw_piece(on: CanvasItem, pics: TopPictures, path: String, xf: Transform3D, tint := Color.WHITE) -> void:
	var x := xf.basis.x
	var z := xf.basis.z
	on.draw_set_transform_matrix(Transform2D(Vector2(x.x, x.z), Vector2(z.x, z.z), Vector2(xf.origin.x, xf.origin.z)))
	var pic := pics.picture(path)
	if pic.is_empty():
		var fp := Lots.footprint(path)
		if Catalog.guess_category(path.get_file().get_basename()) == "Trees":
			on.draw_circle(fp.center, minf(fp.half.x, fp.half.y), Color(0.45, 0.6, 0.3, tint.a))
		else:
			on.draw_rect(Rect2(fp.center - fp.half, fp.half * 2.0), Color(0.7, 0.5, 0.42, tint.a * 0.8))
	else:
		on.draw_texture_rect(pic.tex, pic.rect, false, tint)


func _draw_batch(sc: TreeScatter, tint: Color) -> void:
	if sc.tree == null:
		return
	var path := sc.tree.resource_path
	for i in sc.tree_count():
		var k := i * 5
		var b := Basis(Vector3.UP, sc.spots[k + 3]).scaled(Vector3.ONE * sc.spots[k + 4])
		draw_piece(self, pictures, path, Transform3D(b, Vector3(sc.spots[k], 0, sc.spots[k + 2])), tint)
