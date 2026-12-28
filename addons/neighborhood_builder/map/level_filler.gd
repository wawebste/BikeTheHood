@tool
extends RefCounted
## Fills in a neighborhood drawn on the map, so it doesn't have to be placed
## by hand: street trees and lamps, mailboxes, parked cars, back-yard trees,
## the woods round the edge, neighbors, kids and pets, driving cars, and the
## lived-in yards.
##
## Everything it adds is marked, so building again replaces it. A piece you
## moved by hand afterwards loses its mark and stays where you put it. It
## works around whatever is already in the level.

const Catalog := preload("../catalog.gd")
const Placement := preload("../placement.gd")
const Lots := preload("lots.gd")

## [name, label, what it does]
const OPTIONS := [
	["street", "Street trees, lamps and signs", "Trees and lamps in the grass strip, stop signs and hydrants."],
	["yards", "Mailboxes and yard trees", "A mailbox at every house, some bins and bushes, leaf piles, and trees behind the houses."],
	["parked", "Parked cars", "Cars parked along the curb."],
	["people", "Neighbors, kids and pets", "Kids riding the sidewalks, neighbors out walking and raking, dogs, cats and squirrels."],
	["traffic", "Driving cars", "Cars driving around the streets."],
	["woods", "Woods around the edge", "Thick woods all the way around, with a wall in them so the bike can't leave."],
	["dress", "Dress the yards", "Mulch, flower beds, fall leaves, toys and seasonal decorations."],
]
## Marks a filled-in piece. The value is where it was put, as Vector2(x, z).
const MARK := &"auto_fill"

const WALK := StreetNetwork.WALK
const ROAD := StreetNetwork.ROAD
const RAISE := StreetNetwork.RAISE
const STRIP_MID := 5.8
const STREET_TREES := ["tree_street_oak", "tree_street_oak", "tree_street_oak", "tree_street_oak_lights", "tree_street_oak_bare", "tree_red_maple"]
const YARD_TREES := ["tree_red_oak", "tree_white_oak", "tree_red_maple", "oak_tree", "tree_dogwood", "tree_crepe_myrtle", "tree_loblolly_pine", "tree_arborvitae"]
const CARS := ["car_sedan_white", "station_wagon", "car_pickup_red", "car_pickup_black", "car_minivan_blue", "car_hatchback_yellow", "car_suv_green"]

var level: Node3D
var terrain: Terrain
var net: StreetNetwork
var rng := RandomNumberGenerator.new()
var ground: Rect2
var play: Rect2
## Boxes that are in use (see lots.gd).
var taken: Array = []
## Front yards: [middle of the front (Vector3), the way it faces (Vector3)].
var yards: Array = []
var street_trees: Array[Vector3] = []
var counts := {}


static func fill(lvl: Node3D, options: Dictionary) -> String:
	var f: RefCounted = new()
	return f._run(lvl, options)


## Takes out everything filled in before, apart from pieces moved by hand.
static func clear(lvl: Node) -> void:
	for n in lvl.find_children("*", "", true, false):
		if not is_instance_valid(n) or not n.has_meta(MARK) or n.owner != lvl:
			continue
		if n is Node3D:
			var at: Vector2 = n.get_meta(MARK)
			if at.distance_to(Vector2(n.position.x, n.position.z)) > 0.05:
				n.remove_meta(MARK)
				continue
		n.get_parent().remove_child(n)
		n.free()


## True if a piece was filled in, not placed.
static func is_filled(n: Node) -> bool:
	return n.has_meta(MARK)


func _run(lvl: Node3D, options: Dictionary) -> String:
	level = lvl
	terrain = Placement.find_terrain(level) as Terrain
	net = load("res://addons/neighborhood_builder/map/street_plan.gd").find_network(level)
	var builder := load("res://addons/neighborhood_builder/map/level_builder.gd")
	ground = builder.ground_rect(level)
	play = builder.play_area(level)
	rng.seed = 20261228
	_note_what_is_there()
	var has_streets := net != null and not net.lines.is_empty()
	# Each part has its own dice, so turning one off doesn't move the others.
	if has_streets and options.street:
		_dice(1)
		_along_the_streets()
	if has_streets and options.parked:
		_dice(2)
		_parked_cars()
	if options.yards:
		_dice(3)
		_yard_things()
		_yard_trees()
	if options.woods:
		_dice(4)
		_woods()
		_walls()
	if has_streets and options.people:
		_dice(5)
		_people()
	if has_streets and options.traffic and not _has(func(n): return n is Traffic):
		_add_node(Traffic.new(), "Traffic", level)
	if not _has(func(n): return n is DrawDistance):
		_add_node(DrawDistance.new(), "DrawDistance", level)
	_yard_life(options.dress)
	var bike := level.get_node_or_null("BikePlayer")
	if bike:
		level.move_child(bike, level.get_child_count() - 1)
	var houses := level.get_node_or_null("Houses")
	var said := PackedStringArray(["%d houses" % (houses.get_child_count() if houses else 0)])
	for k in counts:
		said.append("%d %s" % [counts[k], k])
	return ", ".join(said) + "."


func _dice(part: int) -> void:
	rng.seed = 20261228 + part * 7919


func _has(test: Callable) -> bool:
	return level.get_children().any(test)


func _count(what: String) -> void:
	counts[what] = counts.get(what, 0) + 1


# --- Adding things --------------------------------------------------------------

func _group(group_name: String) -> Node3D:
	var g := level.get_node_or_null(group_name) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = group_name
		level.add_child(g, true)
		g.owner = level
	return g


func _add_node(n: Node, node_name: String, parent: Node) -> Node:
	n.name = node_name
	n.set_meta(MARK, Vector2.ZERO)
	parent.add_child(n, true)
	n.owner = level
	return n


func _add(prop: String, group: String, xf: Transform3D) -> Node3D:
	var scene: PackedScene = load("res://props/%s.tscn" % prop)
	var n: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	n.name = prop
	var g := _group(group)
	g.add_child(n, true)
	n.owner = level
	n.global_transform = xf
	n.set_meta(MARK, Vector2(n.position.x, n.position.z))
	return n


## Boxes for the buildings, places and anything placed by hand.
func _note_what_is_there() -> void:
	for g in ["Houses", "Places", "Construction", "Props", "Trees", "Plants"]:
		var group := level.get_node_or_null(g)
		if group == null:
			continue
		for c in group.get_children():
			if not c is Node3D or c.scene_file_path == "":
				continue
			taken.append(Lots.box_of(c, 1.0 if g in ["Houses", "Places"] else 0.0))
			if g == "Houses" and c.scene_file_path.get_file().begins_with("house_"):
				var facing: Vector3 = c.global_basis.z.normalized()
				yards.append([c.global_position + facing * float(Lots.footprint(c.scene_file_path).front), facing])
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike:
		taken.append([Vector2(bike.global_position.x, bike.global_position.z), 0.0, Vector2(1.5, 1.5)])


func _free_at(p: Vector3, room: float) -> bool:
	var box := [Vector2(p.x, p.z), 0.0, Vector2(room, room)]
	for t in taken:
		if Lots.overlap(box, t):
			return false
	return true


func _take(p: Vector3, room: float) -> void:
	taken.append([Vector2(p.x, p.z), 0.0, Vector2(room, room)])


func _d(p: Vector3) -> float:
	return net.distance_at(p) if net else StreetNetwork.FAR


func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Placement.ground_y(terrain, p), p.z)


func _turned() -> Basis:
	return Basis(Vector3.UP, rng.randf() * TAU)


## Looking along `dir` with the front (+Z).
static func _facing(dir: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(dir.x, dir.z))


# --- Along the streets ------------------------------------------------------------

## Walks along a street: calls f(middle, direction, s), which returns how far
## to go before the next call.
func _walk(line: Dictionary, start: float, f: Callable) -> void:
	var pts: PackedVector3Array = line.pts
	var s: PackedFloat32Array = line.s
	var total := s[s.size() - 1]
	var at := start
	var seg := 0
	while at < total:
		while seg < pts.size() - 2 and s[seg + 1] < at:
			seg += 1
		var t := (at - s[seg]) / maxf(s[seg + 1] - s[seg], 0.001)
		var dir := pts[seg + 1] - pts[seg]
		dir.y = 0.0
		at += maxf(f.call(pts[seg].lerp(pts[seg + 1], t), dir.normalized(), at), 1.0)


static func _length(line: Dictionary) -> float:
	return line.s[line.s.size() - 1]


## Which way is right, going along `dir`.
static func _right(dir: Vector3) -> Vector3:
	return Vector3(-dir.z, 0.0, dir.x)


func _other_street(line: Dictionary, p: Vector3) -> float:
	var best := StreetNetwork.FAR
	for other in net.lines:
		if is_same(other, line):
			continue
		best = minf(best, StreetNetwork._nearest_on(other.pts, p).x)
		for b in other.bulbs:
			best = minf(best, Vector2(p.x - b.c.x, p.z - b.c.z).length() - b.r + ROAD)
	return best


func _strip_ok(line: Dictionary, p: Vector3, from_corner: float) -> bool:
	return absf(_d(p) - STRIP_MID) < 0.35 and _other_street(line, p) > from_corner


func _on_strip(p: Vector3) -> Vector3:
	return Vector3(p.x, net.road_height_at(p) + RAISE, p.z)


func _along_the_streets() -> void:
	for line in net.lines:
		var flip := [1.0]
		_walk(line, 12.0, func(c: Vector3, dir: Vector3, _s: float) -> float:
			var n: Vector3 = _right(dir) * flip[0]
			var p := c + n * STRIP_MID
			if not _strip_ok(line, p, 12.0) or not _free_at(p, 0.8):
				return 6.0
			flip[0] = -flip[0]
			_add("lamp_post", "Props", Transform3D(_facing(-n), _on_strip(p)))
			_take(p, 2.5)
			return 45.0)
		_walk(line, 30.0, func(c: Vector3, dir: Vector3, _s: float) -> float:
			var n := _right(dir) * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := c + n * 5.5
			if not _strip_ok(line, c + n * STRIP_MID, 10.0) or not _free_at(p, 0.8):
				return 8.0
			_add("fire_hydrant", "Props", Transform3D(_turned(), _on_strip(p)))
			_take(p, 1.2)
			return 110.0)
		_stop_signs(line)
		for side: float in [-1.0, 1.0]:
			_walk(line, 6.0 + rng.randf() * 6.0, func(c: Vector3, dir: Vector3, _s: float) -> float:
				var p := c + _right(dir) * side * STRIP_MID
				if not _strip_ok(line, p, 16.0) or not _free_at(p, 1.0):
					return 4.0
				p = _on_strip(p)
				_add(STREET_TREES[rng.randi() % STREET_TREES.size()], "Trees",
					Transform3D(_turned().scaled(Vector3.ONE * rng.randf_range(0.85, 1.1)), p))
				_take(p, 1.0)
				street_trees.append(p)
				_count("trees")
				if rng.randf() < 0.35:
					_add("leaf_litter", "Plants", Transform3D(_turned(), p + Vector3.UP * 0.01))
				return rng.randf_range(11.0, 16.0))
			_walk(line, rng.randf() * 10.0, func(c: Vector3, dir: Vector3, _s: float) -> float:
				var p := c + _right(dir) * side * 4.55
				if rng.randf() < 0.45 or absf(_d(p) - 4.55) > 0.25:
					return 17.0
				p.y = net.road_height_at(p) + 0.01
				_add("leaf_drift", "Plants", Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z) + PI * 0.5 * side), p))
				return 17.0)


## A stop sign where a street ends on another one.
func _stop_signs(line: Dictionary) -> void:
	var st: Street = line.street
	var total := _length(line)
	for at_start: bool in [true, false]:
		if (st.start_end if at_start else st.finish_end) != Street.End.OPEN or total < 34.0:
			continue
		if _other_street(line, line.pts[0 if at_start else line.pts.size() - 1]) > ROAD:
			continue
		_walk(line, 15.0 if at_start else total - 15.0, func(c: Vector3, dir: Vector3, _s: float) -> float:
			# Traffic heads for the crossing, with the sign on its right.
			var travel := -dir if at_start else dir
			var p := c + _right(travel) * STRIP_MID
			if absf(_d(p) - STRIP_MID) < 0.6:
				_add("stop_sign", "Props", Transform3D(_facing(-travel), _on_strip(p)))
				_take(p, 1.0)
			return INF)


func _parked_cars() -> void:
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	for line in net.lines:
		_walk(line, 20.0, func(c: Vector3, dir: Vector3, s: float) -> float:
			var p := c + _right(dir) * 3.55
			if rng.randf() < 0.55:
				return 30.0
			if _other_street(line, p) < 24.0 or absf(_d(p) - 3.55) > 0.2 or not _free_at(p, 1.5):
				return 8.0
			if bike and bike.global_position.distance_to(p) < 30.0:
				return 10.0
			if not line.bulbs.is_empty() and (s > _length(line) - 24.0 or s < 24.0):
				return 10.0
			p.y = net.road_height_at(p)
			_add(CARS[rng.randi() % CARS.size()], "Props", Transform3D(_facing(dir), p))
			taken.append([Vector2(p.x, p.z), atan2(dir.x, dir.z), Vector2(1.6, 3.6)])
			_count("parked cars")
			return rng.randf_range(45.0, 80.0))


# --- Yards -------------------------------------------------------------------------

func _yard_things() -> void:
	for y in yards:
		var front: Vector3 = y[0]
		var facing: Vector3 = y[1]
		var side := facing.cross(Vector3.UP).normalized()
		if _d(front) < WALK + 14.0:
			# The mailbox stands by the sidewalk.
			var m := front + side * 3.5
			for _i in 4:
				m += facing * (_d(m) - (WALK + 0.45))
			if absf(_d(m) - WALK - 0.45) < 0.3 and m.distance_to(front) < 20.0 and _free_at(m, 0.3):
				_add("mailbox_black" if rng.randf() < 0.5 else "mailbox", "Props", Transform3D(_facing(facing), _on_ground(m)))
				_take(m, 0.5)
				if rng.randf() < 0.3:
					var bins := ["trash_bin_blue", "trash_bin_green", "trash_bin_brown"]
					_add(bins[rng.randi() % 3], "Props", Transform3D(_facing(facing), _on_ground(m + side * 1.2)))
		if rng.randf() < 0.5:
			var shrubs := ["bush_round", "shrub_cluster", "shrub_cone_evergreen", "hedge_trimmed", "flower_bed"]
			for k: float in [5.5, -5.5]:
				var p := front - facing * 0.5 + side * k
				if _d(p) > WALK + 0.8:
					_add(shrubs[rng.randi() % shrubs.size()], "Plants", Transform3D(_facing(facing), _on_ground(p)))
		if rng.randf() < 0.25:
			var p := front + side * rng.randf_range(-3.0, 3.0) + facing * 1.2
			if _d(p) > WALK + 0.8:
				_add("leaf_pile", "Props", Transform3D(_turned(), _on_ground(p)))


func _yard_trees() -> void:
	var area := play.get_area()
	var spot := func(from_road: float, room: float) -> Variant:
		var p := Vector3(rng.randf_range(play.position.x, play.end.x), 0.0, rng.randf_range(play.position.y, play.end.y))
		return _on_ground(p) if _d(p) > from_road and _free_at(p, room) else null
	# Separate trees, that squirrels climb...
	for i in int(area * 0.0016):
		var p: Variant = spot.call(13.0, 2.5)
		if p == null:
			continue
		_add(YARD_TREES[rng.randi() % YARD_TREES.size()], "Trees", Transform3D(_turned().scaled(Vector3.ONE * rng.randf_range(0.8, 1.15)), p))
		_take(p, 2.0)
		_count("trees")
	# ...and cheap batches of them farther from the road.
	var fill_in := [_batch("YardOaks", "tree_red_oak", 300.0), _batch("YardWhiteOaks", "tree_white_oak", 300.0), _batch("YardMaples", "tree_red_maple", 300.0)]
	for i in int(area * 0.0025):
		var p: Variant = spot.call(21.5, 3.5)
		if p == null:
			continue
		fill_in[rng.randi() % 3].add_tree(p, rng.randf() * TAU, rng.randf_range(0.8, 1.2))
		_take(p, 3.0)
		_count("trees")


func _batch(node_name: String, prop: String, seen_from: float) -> TreeScatter:
	var sc := TreeScatter.new()
	sc.tree = load("res://props/%s.tscn" % prop)
	sc.draw_distance = seen_from
	_add_node(sc, node_name, _group("Trees"))
	return sc


# --- The edge ----------------------------------------------------------------------

func _woods() -> void:
	if play == ground or _has(func(n): return n.name == "EdgeWalls"):
		return  # too small for woods, or it already has some
	var kinds := [_batch("WoodsPines", "tree_loblolly_pine", 340.0), _batch("WoodsOaks", "tree_red_oak", 340.0), _batch("WoodsMaples", "tree_red_maple", 340.0)]
	var x := ground.position.x + 4.0
	while x < ground.end.x - 4.0:
		var z := ground.position.y + 4.0
		while z < ground.end.y - 4.0:
			var p := Vector3(x + rng.randf_range(-4.5, 4.5), 0.0, z + rng.randf_range(-4.5, 4.5))
			z += 11.0
			# Thick at the edge, thinning out toward the houses.
			var inside := minf(minf(p.x - play.position.x, play.end.x - p.x), minf(p.z - play.position.y, play.end.y - p.z))
			if inside > 14.0 or (inside > 0.0 and rng.randf() < inside / 14.0):
				continue
			if _d(p) < WALK + 4.0 or not _free_at(p, 2.0):
				continue
			var r := rng.randf()
			kinds[0 if r < 0.5 else (1 if r < 0.75 else 2)].add_tree(_on_ground(p) - Vector3.UP * 0.1, rng.randf() * TAU, rng.randf_range(0.85, 1.3))
		x += 11.0


func _walls() -> void:
	if play == ground or _has(func(n): return n.name == "EdgeWalls"):
		return
	var inner := ground.grow(-load("res://addons/neighborhood_builder/map/level_builder.gd").WALL)
	var body := _add_node(StaticBody3D.new(), "EdgeWalls", level)
	var c := inner.get_center()
	for i in 4:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var across := i < 2
		box.size = Vector3(inner.size.x + 4.0, 100.0, 2.0) if across else Vector3(2.0, 100.0, inner.size.y + 4.0)
		col.shape = box
		col.position = [Vector3(c.x, 20.0, inner.position.y - 1.0), Vector3(c.x, 20.0, inner.end.y + 1.0),
			Vector3(inner.position.x - 1.0, 20.0, c.y), Vector3(inner.end.x + 1.0, 20.0, c.y)][i]
		body.add_child(col, true)
		col.owner = level


# --- People and pets ---------------------------------------------------------------

func _people() -> void:
	var old := level.get_node_or_null("People")
	if old and old.get_child_count() > 0:
		return  # somebody already lives here
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	var start := bike.global_position if bike else Vector3.ZERO
	# Streets nearest the start come first, so you meet people right away.
	var near: Array = net.lines.filter(func(l): return _length(l) > 45.0)
	near.sort_custom(func(a, b): return StreetNetwork._nearest_on(a.pts, start).x < StreetNetwork._nearest_on(b.pts, start).x)
	var total := 0.0
	for l in net.lines:
		total += _length(l)
	# Kids riding the sidewalks. The girl on the pink scooter is always first.
	var riders := ["kid_scooter_pink", "kid_bike_blue", "kid_bike_red", "kid_scooter_orange", "kid_bike_blue", "kid_bike_red"]
	var walkers := ["neighbor_mom", "neighbor_grandpa", "neighbor_teen", "neighbor_dad", "neighbor_grandma", "neighbor_mom", "neighbor_teen", "neighbor_dad"]
	if not near.is_empty():
		var rider_count := clampi(ceili(total / 130.0), 1, riders.size())
		for i in rider_count:
			var line: Dictionary = near[i % near.size()]
			var side := 1.0 if (i / near.size() + i) % 2 == 0 else -1.0
			var route := _route(line, side)
			var at := _sidewalk(line, side, clampf(_length(line) * rng.randf_range(0.3, 0.7), 14.0, _length(line) - 14.0))
			if at.is_empty():
				continue
			var kid := _person(riders[i], at[0], at[1])
			kid.route = kid.get_path_to(route)
		for i in clampi(ceili(total / 110.0), 1, walkers.size()):
			var line: Dictionary = near[(i * 2 + 1) % near.size()]
			var at := _sidewalk(line, -1.0 if i % 2 == 0 else 1.0, rng.randf_range(18.0, _length(line) - 18.0))
			if not at.is_empty():
				_person(walkers[i], at[0], at[1], {"stroll_distance": 12.0})
	# Neighbors raking or standing in their yards, and pets.
	var near_yards := yards.filter(func(y): return _d(y[0]) > WALK + 1.0)
	near_yards.sort_custom(func(a, b): return a[0].distance_to(start) < b[0].distance_to(start))
	var in_yards := [["neighbor_dad", {"activity": 1}], ["dog_golden", {"yard_radius": 3.0}], ["neighbor_grandma", {"activity": 2}],
		["cat_orange", {"yard_radius": 1.5}], ["neighbor_grandpa", {"activity": 1}], ["dog_spotted", {"yard_radius": 2.5}],
		["neighbor_teen", {"activity": 1}], ["cat_black", {"yard_radius": 1.2}], ["neighbor_mom", {"activity": 2}],
		["dog_golden", {"yard_radius": 3.0}], ["neighbor_dad", {"activity": 1}], ["cat_orange", {"yard_radius": 1.5}]]
	for i in mini(in_yards.size(), int(near_yards.size() * 0.6)):
		var y: Array = near_yards[mini(int(i * 1.6), near_yards.size() - 1)]
		var side: Vector3 = (y[1] as Vector3).cross(Vector3.UP)
		_person(in_yards[i][0], _on_ground(y[0] + side * (-2.0 if i % 2 == 0 else 2.5)), side if i % 2 == 0 else y[1], in_yards[i][1])
	street_trees.sort_custom(func(a, b): return a.distance_to(start) < b.distance_to(start))
	for k: int in [0, 2, 5, 9, 14, 30, 60]:
		if k < street_trees.size():
			var p := street_trees[k] + Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))
			_person("squirrel", _on_ground(p), Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)))


func _person(prop: String, at: Vector3, facing: Vector3, settings := {}) -> Node3D:
	var n := _add(prop, "People", Transform3D(_facing(facing), at))
	for k in settings:
		n.set(k, settings[k])
	_count("neighbors, kids and pets")
	return n


## A spot on a street's sidewalk: [position, direction], or [] if there
## isn't one there.
func _sidewalk(line: Dictionary, side: float, s: float) -> Array:
	var out := []
	_walk(line, s, func(c: Vector3, dir: Vector3, _s: float) -> float:
		var p := c + _right(dir) * side * 7.2
		if absf(_d(p) - 7.2) < 0.5:
			out.append_array([_on_strip(p), dir])
		return INF)
	return out


## A path along one side of a street for a kid to ride back and forth.
func _route(line: Dictionary, side: float) -> Path3D:
	var path := Path3D.new()
	var c := Curve3D.new()
	var end := _length(line) - (12.0 + StreetNetwork.WALK if not line.bulbs.is_empty() else 12.0)
	_walk(line, 12.0, func(p: Vector3, dir: Vector3, s: float) -> float:
		if s <= end and s < 220.0:
			c.add_point(_on_strip(p + _right(dir) * side * 7.2))
		return 4.0)
	path.curve = c
	_add_node(path, String(line.street.name) + "Sidewalk", _group("Routes"))
	return path


# --- Lived-in yards ----------------------------------------------------------------

func _yard_life(wanted: bool) -> void:
	var old: Node = null
	for n in level.get_children():
		if n is YardLife:
			old = n
	if wanted:
		YardDresser.dress(level).set_meta(MARK, Vector2.ZERO)
	elif old and is_filled(old):
		level.remove_child(old)
		old.free()
