@tool
extends RefCounted
## Turns the plan drawn in the Map tab into the finished 3D level: cuts the
## streets into the hills, grades the yards, puts everything back on the
## ground, then (with LevelFiller) adds trees, mailboxes, neighbors and the
## rest. Also makes the ground for a new neighborhood.
##
## The level itself is the plan: streets are Street nodes, houses are the
## nodes under Houses. There's no separate map file to get out of step.

const Catalog := preload("../catalog.gd")
const Placement := preload("../placement.gd")
const StreetPlan := preload("street_plan.gd")
const Lots := preload("lots.gd")
const LevelFiller := preload("level_filler.gd")

## The outside edge of a neighborhood is woods, this wide.
const WOODS := 52.0
## The invisible wall that keeps the bike in, this far from the edge.
const WALL := 32.0
## Ground sizes to pick from for a new neighborhood, in meters.
const SIZES := {"Small": 320, "Medium": 440, "Large": 600}
const HILLS := ["Flat", "Gentle hills", "Big hills"]
## A place with this metadata still needs its ground made level.
const LEVEL_ME := &"map_level_ground"
## The level's choices for what gets filled in.
const OPTIONS_META := &"map_fill"


## Shapes the ground of a new neighborhood: `size` meters across, with one
## of the HILLS. The woods round the edge always rise, to hide the horizon.
static func shape_ground(terrain: Terrain, size: float, hills: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cells := int(size / terrain.cell_size)
	terrain.cells = Vector2i(cells, cells)
	var half := size * 0.5
	var shift := Vector2(rng.randf() * 500.0, rng.randf() * 500.0)
	var bumps := []
	if hills == 2:
		for i in int(size / 70.0):
			bumps.append([Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)),
				rng.randf_range(5.0, 14.0), rng.randf_range(45.0, 75.0)])
	var w := cells + 1
	var h := PackedFloat32Array()
	h.resize(w * w)
	for z in w:
		for x in w:
			var p := Vector2(x, z) * terrain.cell_size - Vector2(half, half)
			var y := 0.0
			if hills > 0:
				var q := p + shift
				y = 2.2 * sin(q.x / 61.0) * cos(q.y / 83.0) + 1.0 * sin((q.x + q.y) / 37.0)
			for b in bumps:
				y += b[1] * exp(-p.distance_squared_to(b[0]) / (b[2] * b[2]))
			var edge := half - maxf(absf(p.x), absf(p.y))
			if edge < WOODS:
				y += pow(WOODS - edge, 2.0) * 0.006
			h[z * w + x] = y
	terrain.heights = h


## Where streets and houses can go: the ground, without the woods.
static func play_area(level: Node) -> Rect2:
	var r := ground_rect(level)
	return r.grow(-WOODS) if minf(r.size.x, r.size.y) > WOODS * 3.0 else r


static func ground_rect(level: Node) -> Rect2:
	var terrain := Placement.find_terrain(level) as Terrain
	if terrain == null:
		return Rect2(-128, -128, 256, 256)
	var size := Vector2(terrain.cells) * terrain.cell_size
	return Rect2(Vector2(terrain.position.x, terrain.position.z) - size * 0.5, size)


## A number that changes whenever the plan does (streets, buildings, places,
## the start). Little things and filled-in things don't count.
static func plan_key(level: Node3D) -> int:
	var parts := []
	var net := StreetPlan.find_network(level)
	if net:
		parts.append(net.shape_key())
	for g in ["Houses", "Places"]:
		var group := level.get_node_or_null(g)
		if group:
			for c in group.get_children():
				if c is Node3D:
					var t: Transform3D = c.transform
					parts.append([c.scene_file_path, snappedf(t.origin.x, 0.01), snappedf(t.origin.z, 0.01), snappedf(atan2(t.basis.z.x, t.basis.z.z), 0.001)])
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike:
		parts.append([snappedf(bike.position.x, 0.01), snappedf(bike.position.z, 0.01), snappedf(bike.rotation.y, 0.001)])
	return hash(parts)


## What gets filled in when this level is built. A level that already has
## its own trees (made by hand or by a script) starts with everything off.
static func fill_options(level: Node3D) -> Dictionary:
	var out := {}
	if level.has_meta(OPTIONS_META):
		var saved: Dictionary = level.get_meta(OPTIONS_META)
		for o in LevelFiller.OPTIONS:
			out[o[0]] = bool(saved.get(o[0], true))
		return out
	var trees := level.get_node_or_null("Trees")
	var by_hand := trees != null and trees.get_children().filter(func(n): return not LevelFiller.is_filled(n)).size() > 5
	for o in LevelFiller.OPTIONS:
		out[o[0]] = not by_hand
	return out


## Builds the level from the plan. Returns a line saying what it did.
static func build(level: Node3D) -> String:
	var t0 := Time.get_ticks_msec()
	var terrain := Placement.find_terrain(level) as Terrain
	if terrain == null:
		return "This level has flat ground. Click \"Make this level's ground hilly\" in the Builder panel first."
	var options := fill_options(level)
	level.set_meta(OPTIONS_META, options)
	var net := StreetPlan.find_network(level)
	LevelFiller.clear(level)
	var pieces := _loose_pieces(level)
	var before := {}
	for n: Node3D in pieces:
		before[n] = Placement.ground_y(terrain, n.global_position)
	_level_places(level, terrain)
	if net:
		net.rebuild()
	else:
		for house in HouseLots.buildings(level):
			house.global_position.y = terrain.height_at(house.global_position)
			Placement.flatten_under(terrain, null, house)
		terrain.rebuild(true)
	# Everything keeps its height above the ground.
	for n: Node3D in pieces:
		n.global_position.y += Placement.ground_y(terrain, n.global_position) - before[n]
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike:
		_settle_bike(level, bike, terrain, net)
	var what: String = LevelFiller.fill(level, options)
	return "Built in %.0f s. %s" % [maxf((Time.get_ticks_msec() - t0) / 1000.0, 1.0), what]


## Pieces that sit on the ground and aren't buildings or road tiles.
static func _loose_pieces(level: Node3D) -> Array:
	var out := []
	for g in ["Places", "Trees", "Plants", "Props", "People", "Construction"]:
		var group := level.get_node_or_null(g)
		if group == null:
			continue
		for c in group.get_children():
			if c is Node3D and c.scene_file_path != "" and not HouseLots.is_building(c):
				out.append(c)
	return out


## Makes level ground for ponds, playgrounds and other wide things put down
## on the map.
static func _level_places(level: Node3D, terrain: Terrain) -> void:
	var group := level.get_node_or_null("Places")
	if group == null:
		return
	for c in group.get_children():
		if not c is Node3D or not c.has_meta(LEVEL_ME):
			continue
		c.remove_meta(LEVEL_ME)
		var box := Lots.box_of(c, 1.0)
		var at := Vector3(box[0].x, 0.0, box[0].y)
		at.y = terrain.height_at(at)
		terrain.flatten_area(at, box[1], box[2], 6.0)


## Puts the bike on the road, or on the ground where it was put.
static func _settle_bike(level: Node3D, bike: Node3D, terrain: Terrain, net: StreetNetwork) -> void:
	var p := bike.global_position
	bike.global_position.y = Placement.ground_y(terrain, p) + 0.06
	if net and net.distance_at(p) <= StreetNetwork.ROAD:
		bike.global_position.y = net.road_height_at(p) + 0.06


## Where the bike starts on a street, `s` meters along it: { pos, yaw }.
## It stands a little right of the middle and looks along the street.
static func bike_spot(line: Dictionary, s: float, flip := false) -> Dictionary:
	var dir := StreetPlan.direction(line, s)
	if flip:
		dir = -dir
	return {"pos": StreetPlan.point(line, s) + Vector2(-dir.y, dir.x) * 0.6, "yaw": atan2(-dir.x, -dir.y)}
