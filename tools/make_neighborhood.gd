extends SceneTree
## Builds the default neighborhood, scenes/neighborhood.tscn: winding
## streets over real hills, cul-de-sacs, houses, street trees, a park with
## a pond and playground, a skate park, BMX jumps, the corner store, the
## school, woods all around the edge, the neighbors, kids and pets, and
## Hardhat Hollow: the new part east of the woods that is still being built.
##
## Run it from the project folder (it overwrites the level!):
##     godot --headless -s tools/make_neighborhood.gd
##
## It starts from scenes/test_street.tscn for the sky, sun, season, day and
## night and the bike, and throws away that level's roads and props. The
## same seed always gives the same neighborhood. After it runs, open the
## level in the editor and change anything you like with the Builder panel.

const OUT := "res://scenes/neighborhood.tscn"
const SEED := 20261214
## Half the size of the ground (it's 600 x 600 m).
const HALF := 300.0
## Houses and props stay inside this (the woods start past it).
const PLAY := 232.0
## Invisible walls keep the bike in, this far from the middle.
const WALL := 262.0
## The ground reaches farther east (to here), for Hardhat Hollow, the
## construction site past the woods.
const EAST := 470.0
## The construction site's houses and props stay inside this.
const SITE := Rect2(240.0, -95.0, 172.0, 150.0)
## The east wall.
const WALL_EAST := EAST - 38.0

const WALK := StreetNetwork.WALK
const ROAD := StreetNetwork.ROAD
const RAISE := StreetNetwork.RAISE
## Middle of the grass strip, where street trees, lamps and hydrants go.
const STRIP_MID := 5.8

var rng := RandomNumberGenerator.new()
var level: Node3D
var terrain: Terrain
var net: StreetNetwork
var streets := {}  # name -> Street
var groups := {}   # name -> Node3D
var scenes := {}   # path -> PackedScene
## Space already used: Array of [center (Vector2), yaw, half size (Vector2)].
var taken: Array = []
## Space kept free of houses only (the park): same form as `taken`.
var no_houses: Array = []
## Front-yard spots for leaf piles, pets and people: [position, facing].
var yards: Array = []
## Street-tree spots (for squirrels).
var street_trees: Array[Vector3] = []


## Hardhat Hollow, the construction site.
var site: ConstructionSite


var _done := false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_build()
	return true


func _build() -> void:
	rng.seed = SEED
	var t0 := Time.get_ticks_msec()
	_start_from_test_street()
	_make_ground()
	_make_streets()
	print("streets built")
	_places()
	_houses()
	net.carve_again()
	_construction_site()
	_settle_everything()
	_street_details()
	_yard_trees()
	_woods()
	_walls()
	_people()
	_traffic()
	_player()
	_yard_life()
	_save()
	print("Neighborhood built in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))


# --- Setup ------------------------------------------------------------------------

func _start_from_test_street() -> void:
	level = load("res://scenes/test_street.tscn").instantiate()
	level.name = "Neighborhood"
	for n in ["RoadGrid", "Houses", "Trees", "Plants", "Props", "People"]:
		var old := level.get_node_or_null(n)
		if old:
			level.remove_child(old)
			old.free()
	terrain = level.get_node("Terrain")
	get_root().add_child(level)
	for n in ["Places", "Houses", "Trees", "Plants", "Props", "People", "Routes"]:
		var g := Node3D.new()
		g.name = n
		level.add_child(g)
		g.owner = level
		groups[n] = g
	var dd := DrawDistance.new()
	dd.name = "DrawDistance"
	level.add_child(dd)
	dd.owner = level


func _scene(path: String) -> PackedScene:
	if not scenes.has(path):
		scenes[path] = load(path)
	return scenes[path]


func _add(prop: String, group: String, xf: Transform3D, node_name := "") -> Node3D:
	var n: Node3D = _scene("res://props/%s.tscn" % prop).instantiate()
	if node_name != "":
		n.name = node_name
	groups[group].add_child(n, true)
	n.owner = level
	n.global_transform = xf
	return n


# --- The ground -------------------------------------------------------------------

static func _bump(x: float, z: float, cx: float, cz: float, height: float, radius: float) -> float:
	var d2 := ((x - cx) * (x - cx) + (z - cz) * (z - cz)) / (radius * radius)
	return height * exp(-d2)


## The hills before any streets are cut in.
static func natural_height(x: float, z: float) -> float:
	var h := 2.5 * sin(x / 61.0 + 0.7) * cos(z / 83.0 - 0.4) + 1.2 * sin((x + z) / 37.0)
	h += _bump(x, z, 185.0, -175.0, 17.0, 75.0)   # the big hill (Hilltop Court)
	h += _bump(x, z, -195.0, 75.0, 9.0, 55.0)     # west hill
	h += _bump(x, z, 60.0, 225.0, 8.0, 60.0)      # south ridge
	h += _bump(x, z, -150.0, -200.0, 7.0, 50.0)   # Pine Court's hill
	h += _bump(x, z, 95.0, -70.0, -4.5, 38.0)     # the park dips down to the pond
	h += _bump(x, z, -40.0, 90.0, 3.5, 45.0)      # a gentle bump in the south
	# The woods around the edge rise up into hills.
	var edge := minf(minf(x + HALF, EAST - x), HALF - absf(z))
	if edge < 75.0:
		h += pow(75.0 - edge, 2.0) * 0.0045
	return h


func _make_ground() -> void:
	# 770 x 600 m: from 300 m west of the middle to EAST.
	terrain.cells = Vector2i(int((EAST + HALF) / 2.0), 300)
	terrain.cell_size = 2.0
	terrain.position = Vector3((EAST - HALF) * 0.5, 0.0, 0.0)
	var w := terrain.cells.x + 1
	var h := PackedFloat32Array()
	h.resize(w * (terrain.cells.y + 1))
	var g := terrain.grid_origin() + Vector2(terrain.position.x, terrain.position.z)
	for z in terrain.cells.y + 1:
		for x in w:
			h[z * w + x] = natural_height(g.x + x * 2.0, g.y + z * 2.0)
	terrain.heights = h
	terrain.rebuild(true)


# --- Streets ----------------------------------------------------------------------

## Acorn Loop goes all the way around the neighborhood. It's two streets
## (north and south) that meet at the west and east ends.
const LOOP := [
	Vector2(-175, 20), Vector2(-168, -55), Vector2(-128, -135), Vector2(-40, -172),
	Vector2(60, -165), Vector2(140, -118), Vector2(182, -40), Vector2(185, 30),
	Vector2(160, 110), Vector2(92, 162), Vector2(0, 178), Vector2(-92, 160),
	Vector2(-152, 108),
]


func _make_streets() -> void:
	net = StreetNetwork.new()
	net.name = "Streets"
	net.auto_rebuild = false
	net.field_reach = 40.0
	level.add_child(net)
	level.move_child(net, terrain.get_index() + 1)
	net.owner = level
	# The loop, with smooth bends all the way round.
	var n := LOOP.size()
	var tangents := []
	for i in n:
		tangents.append((LOOP[(i + 1) % n] - LOOP[(i - 1 + n) % n]) * 0.5)
	var north := []
	var north_t := []
	for i in range(0, 8):
		north.append(LOOP[i])
		north_t.append(tangents[i])
	var south := []
	var south_t := []
	for i in range(7, n + 1):
		south.append(LOOP[i % n])
		south_t.append(tangents[i % n])
	_street("AcornLoopNorth", north, north_t)
	_street("AcornLoopSouth", south, south_t)
	# Maple Way winds through the middle, from one end of the loop to the other.
	_street("MapleWay", [LOOP[0], Vector2(-110, 45), Vector2(-40, 8), Vector2(35, 25), Vector2(112, -5), LOOP[7]])
	# Cul-de-sacs.
	_court("HilltopCourt", "AcornLoopNorth", Vector2(140, -118), [Vector2(172, -158), Vector2(196, -196)])
	_court("PineCourt", "AcornLoopNorth", Vector2(-128, -135), [Vector2(-152, -176), Vector2(-142, -212)])
	_court("FoxCourt", "AcornLoopSouth", Vector2(92, 162), [Vector2(106, 198), Vector2(94, 226)])
	_court("BirchCourt", "AcornLoopSouth", Vector2(-152, 108), [Vector2(-190, 130), Vector2(-216, 122)])
	_court("OwlCourt", "MapleWay", Vector2(-76, 27), [Vector2(-86, -30), Vector2(-72, -78)])
	_court("AcornCourt", "MapleWay", Vector2(35, 25), [Vector2(28, 78), Vector2(48, 112)])
	_court("SchoolLane", "AcornLoopSouth", Vector2(160, 110), [Vector2(196, 128)], 15.0, false)
	net.rebuild()


## A street through 2D points (x, z), with smooth bends.
func _street(street_name: String, pts: Array, tangents: Array = []) -> Street:
	var st := Street.new()
	st.name = street_name
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in pts.size():
		var t: Vector2
		if i < tangents.size():
			t = tangents[i]
		elif i == 0:
			t = pts[1] - pts[0]
		elif i == pts.size() - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = (pts[i + 1] - pts[i - 1]) * 0.5
		var p := Vector3(pts[i].x, natural_height(pts[i].x, pts[i].y), pts[i].y)
		var h := Vector3(t.x, 0.0, t.y) / 3.0
		c.add_point(p, -h, h)
	st.curve = c
	net.add_child(st, true)
	st.owner = level
	streets[street_name] = st
	return st


## A cul-de-sac that starts on another street.
func _court(street_name: String, parent: String, near: Vector2, pts: Array, radius := 13.0, island := true) -> void:
	var p: Street = streets[parent]
	var on := p.curve.get_closest_point(Vector3(near.x, 0.0, near.y))
	var start := Vector2(on.x, on.z)
	var all := [start]
	all.append_array(pts)
	var st := _street(street_name, all)
	st.finish_end = Street.End.CUL_DE_SAC
	st.culdesac_radius = radius
	st.culdesac_island = island


# --- Asking about streets ---------------------------------------------------------

func _d(p: Vector3) -> float:
	return net.distance_at(p)


func _road_h(p: Vector3) -> float:
	return net.road_height_at(p)


## Ground height (terrain, or the street surface if that's higher).
func _ground(p: Vector3) -> float:
	var g := terrain.height_at(p)
	if _d(p) <= WALK:
		g = maxf(g, net.surface_height_at(p))
	return g


## Which way is away from the nearest road (flat, normalized).
func _away_from_road(p: Vector3) -> Vector3:
	var e := 0.5
	var gx := _d(p + Vector3(e, 0, 0)) - _d(p - Vector3(e, 0, 0))
	var gz := _d(p + Vector3(0, 0, e)) - _d(p - Vector3(0, 0, e))
	var v := Vector3(gx, 0.0, gz)
	return v.normalized() if v.length() > 0.0001 else Vector3.FORWARD


## Walks along a street's middle line: calls f(center, tangent, s) every `step` m.
func _walk_street(line: Dictionary, step: float, start: float, f: Callable) -> void:
	var pts: PackedVector3Array = line.pts
	var s: PackedFloat32Array = line.s
	var total: float = s[s.size() - 1]
	var at := start
	var seg := 0
	while at < total:
		while seg < pts.size() - 2 and s[seg + 1] < at:
			seg += 1
		var t := (at - s[seg]) / maxf(s[seg + 1] - s[seg], 0.001)
		var c := pts[seg].lerp(pts[seg + 1], t)
		var dir := Vector3(pts[seg + 1].x - pts[seg].x, 0.0, pts[seg + 1].z - pts[seg].z).normalized()
		var r = f.call(c, dir, at)
		at += step if r == null else float(r)


## Distance from a point to the nearest *other* street's middle line.
func _other_street_distance(line: Dictionary, p: Vector3) -> float:
	var best := 1.0e5
	for other in net.lines:
		if other == line:
			continue
		best = minf(best, StreetNetwork._nearest_on(other.pts, p).x)
		for b in other.bulbs:
			best = minf(best, Vector2(p.x - b.c.x, p.z - b.c.z).length() - b.r + ROAD)
	return best


func _line(street_name: String) -> Dictionary:
	for l in net.lines:
		if l.street == streets[street_name]:
			return l
	return {}


# --- Room for things --------------------------------------------------------------

static func _corners(c: Vector2, yaw: float, half: Vector2) -> Array:
	var ax := Vector2(cos(yaw), -sin(yaw))  # the box's own x axis, flat
	var az := Vector2(sin(yaw), cos(yaw))   # its own z axis
	return [c + ax * half.x + az * half.y, c - ax * half.x + az * half.y,
		c - ax * half.x - az * half.y, c + ax * half.x - az * half.y]


static func _overlap(a: Array, b: Array) -> bool:
	var ca := _corners(a[0], a[1], a[2])
	var cb := _corners(b[0], b[1], b[2])
	for yaw in [a[1], b[1]]:
		for axis in [Vector2(cos(yaw), -sin(yaw)), Vector2(sin(yaw), cos(yaw))]:
			var amin := 1.0e9
			var amax := -1.0e9
			var bmin := 1.0e9
			var bmax := -1.0e9
			for p in ca:
				var v: float = axis.dot(p)
				amin = minf(amin, v)
				amax = maxf(amax, v)
			for p in cb:
				var v: float = axis.dot(p)
				bmin = minf(bmin, v)
				bmax = maxf(bmax, v)
			if amax < bmin or bmax < amin:
				return false
	return true


var why := {}
func _free(box: Array, from_road := WALK + 0.4) -> bool:
	for p in _corners(box[0], box[1], box[2]) + [box[0]]:
		if absf(p.x) > PLAY or absf(p.y) > PLAY:
			why["edge"] = why.get("edge", 0) + 1
			return false
		if from_road > 0.0 and _d(Vector3(p.x, 0, p.y)) < from_road:
			why["road"] = why.get("road", 0) + 1
			return false
	for t in taken:
		if _overlap(box, t):
			why["taken"] = why.get("taken", 0) + 1
			return false
	return true


## Footprint of a prop: [center offset (Vector2, own space), half size (Vector2)].
var _footprints := {}
func _footprint(prop: String) -> Array:
	if not _footprints.has(prop):
		var n: Node3D = _scene("res://props/%s.tscn" % prop).instantiate()
		var box := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = mi.transform
			var p: Node = mi.get_parent()
			while p != n:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var b: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		n.free()
		var c := box.get_center()
		_footprints[prop] = [Vector2(c.x, c.z), Vector2(box.size.x, box.size.z) * 0.5, box.end.z]
	return _footprints[prop]


## A box for a prop placed at `xf` (with a little extra room around it).
func _box_for(prop: String, xf: Transform3D, extra := 1.0) -> Array:
	var fp := _footprint(prop)
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	var off: Vector2 = fp[0]
	var center := xf * Vector3(off.x, 0.0, off.y)
	return [Vector2(center.x, center.z), yaw, fp[1] + Vector2(extra, extra)]


## Puts a building facing the nearest street, its front `gap` meters past
## the sidewalk, near `near`. Returns the node, or null if it didn't fit.
func _place_facing_road(prop: String, group: String, near: Vector2, gap: float, check := true) -> Node3D:
	var p := Vector3(near.x, 0.0, near.y)
	var away := _away_from_road(p)
	var front: float = _footprint(prop)[2]
	# Slide it so its front is exactly gap meters past the sidewalk.
	for _i in 6:
		var want := WALK + gap + front
		p += away * (want - _d(p))
		away = _away_from_road(p)
	var yaw := atan2(-away.x, -away.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), p)
	var box := _box_for(prop, xf)
	if check and not _free(_box_for(prop, xf, 0.0), WALK + 0.3):
		return null
	if check and not _free(box, 0.0):
		return null
	if check:
		for t in no_houses:
			if _overlap(box, t):
				return null
	var front_pt := p - away * front
	xf.origin.y = _road_h(front_pt - away * 1.0) + RAISE
	taken.append(box)
	var n := _add(prop, group, xf)
	# Its yard is graded (and its height set) by HouseLots when the streets
	# are cut in again, after all the houses are placed.
	return n


# --- Places -----------------------------------------------------------------------

func _reserve(c: Vector2, half: Vector2, yaw := 0.0) -> void:
	taken.append([c, yaw, half])


func _on_ground(x: float, z: float) -> Vector3:
	var p := Vector3(x, 0.0, z)
	p.y = terrain.height_at(p)
	return p


func _places() -> void:
	# The park: no houses here.
	no_houses.append([Vector2(80, -88), 0.12, Vector2(62, 52)])
	# Pond, in the dip.
	var pond := _on_ground(96, -70)
	terrain.flatten_area(pond, 0.0, Vector2(17, 16), 6.0)
	var pn := _add("pond", "Places", Transform3D(Basis().scaled(Vector3(3.0, 1.0, 3.0)), _on_ground(96, -70)))
	pn.name = "Pond"
	_reserve(Vector2(96, -70), Vector2(19, 18))
	_reserve(Vector2(32, -98), Vector2(12, 12), 0.3)
	_reserve(Vector2(62, -128), Vector2(11, 9), 0.15)
	_reserve(Vector2(136, -50), Vector2(5, 22), -0.35)
	# Playground.
	var pg := _on_ground(32, -98)
	terrain.flatten_area(pg, 0.3, Vector2(9, 8), 5.0)
	pg.y = terrain.height_at(pg)
	var pg_basis := Basis(Vector3.UP, 0.3)
	_add("playground_ground", "Places", Transform3D(pg_basis.scaled(Vector3(1.6, 1, 1.6)), pg))
	_add("swing_set", "Places", Transform3D(pg_basis, pg + pg_basis * Vector3(-3.5, 0, -3.5)))
	_add("slide", "Places", Transform3D(pg_basis.rotated(Vector3.UP, PI * 0.5), pg + pg_basis * Vector3(3.8, 0, -1.5)))
	_add("sandbox", "Places", Transform3D(pg_basis, pg + pg_basis * Vector3(-2.5, 0, 3.5)))
	for k in 3:
		var bp := pg + pg_basis * Vector3(-9.5 + k * 7.0, 0, 9.5)
		bp.y = terrain.height_at(bp)
		_add("bench", "Places", Transform3D(pg_basis.rotated(Vector3.UP, PI), bp))
	for q in [Vector2(50, -70), Vector2(58, -78), Vector2(120, -92)]:
		_add("picnic_table", "Places", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _on_ground(q.x, q.y)))
	# Skate park.
	var sk := _on_ground(62, -128)
	terrain.flatten_area(sk, 0.15, Vector2(10, 8), 5.0)
	sk.y = terrain.height_at(sk)
	_add("skate_park", "Places", Transform3D(Basis(Vector3.UP, 0.15), sk))
	# BMX dirt jumps, a long row down the slope.
	var bmx := _on_ground(140, -62)
	_add("bmx_dirt_jumps", "Places", Transform3D(Basis(Vector3.UP, -0.35), bmx))
	_add("bmx_dirt_jumps", "Places", Transform3D(Basis(Vector3.UP, -0.35 + PI), _on_ground(132, -38)))
	# The corner store, by the west end of Maple Way.
	var store := _place_facing_road("corner_store", "Places", Vector2(-206, 2), 5.0, false)
	if store:
		store.name = "CornerStore"
		var front := store.global_position + store.global_basis.z * 7.5
		_add("lemonade_stand", "Places", Transform3D(store.global_basis, front + store.global_basis.x * 3.0 + Vector3.UP * 0.0))
		_add("bench", "Places", Transform3D(store.global_basis, front - store.global_basis.x * 2.5))
	# The school, at the end of School Lane.
	var school := _place_facing_road("school", "Places", Vector2(214, 160), 6.0, false)
	if school:
		school.name = "School"
		var front := school.global_position + school.global_basis.z * 13.0
		_add("basketball_hoop", "Places", Transform3D(school.global_basis.rotated(Vector3.UP, PI * 0.5), front + school.global_basis.x * 13.0))
		_add("bench", "Places", Transform3D(school.global_basis, front - school.global_basis.x * 8.0))
	# A treehouse in the woods behind Pine Court, and a fort in a back yard.
	var th := _on_ground(-180, -226)
	_add("treehouse", "Places", Transform3D(Basis(Vector3.UP, 0.6), th))
	_reserve(Vector2(th.x, th.z), Vector2(6, 6))


# --- Houses -----------------------------------------------------------------------

const HOUSES := [
	["house_craftsman_blue", 3, 1.8], ["house_craftsman_sage", 3, 1.8],
	["house_2story_garage_left", 2, 4.5], ["house_2story_garage_right", 2, 4.5],
	["house_3story_garage_right", 1, 4.5], ["house_ranch", 2, 4.5],
	["house_suburban", 1, 5.0],
]


func _pick_house() -> Array:
	var total := 0
	for h in HOUSES:
		total += h[1]
	var r := rng.randi() % total
	for h in HOUSES:
		r -= h[1]
		if r < 0:
			return h
	return HOUSES[0]


func _houses() -> void:
	var count := 0
	for line in net.lines:
		for side: float in [-1.0, 1.0]:
			_walk_street(line, 4.0, 10.0, func(c: Vector3, dir: Vector3, _s: float):
				var n := Vector3(-dir.z, 0.0, dir.x) * side
				if _other_street_distance(line, c) < 26.0:
					return null
				var pick := _pick_house()
				var prop: String = pick[0]
				var gap: float = pick[2] + rng.randf_range(0.0, 1.5)
				var spot := c + n * 20.0
				var house := _place_facing_road(prop, "Houses", Vector2(spot.x, spot.z), gap)
				if house == null:
					return null
				count += 1
				var fp := _footprint(prop)
				var front: Vector3 = house.global_position + house.global_basis.z * float(fp[2])
				yards.append([front + house.global_basis.z * (gap * 0.5), house.global_basis.z, house])
				return 2.0 * (fp[1] as Vector2).x + rng.randf_range(3.0, 9.0))
			# Around the cul-de-sac.
			if side > 0.0:
				for b in line.bulbs:
					var steps := 5
					for k in steps:
						var ang := TAU * (k + 0.5) / steps + rng.randf_range(-0.15, 0.15)
						var spot: Vector3 = b.c + Vector3(cos(ang), 0, sin(ang)) * (b.r + 22.0)
						var pick := _pick_house()
						var house: Node3D = _place_facing_road(pick[0], "Houses", Vector2(spot.x, spot.z), pick[2])
						if house:
							count += 1
							var front: Vector3 = house.global_position + house.global_basis.z * float(_footprint(pick[0])[2])
							yards.append([front + house.global_basis.z * (pick[2] * 0.5), house.global_basis.z, house])
	print("houses: ", groups["Houses"].get_child_count())


# --- Hardhat Hollow, the construction site ------------------------------------------

## The new part past the woods east of Acorn Loop (see ConstructionSite).
func _construction_site() -> void:
	site = ConstructionSite.new()
	site.build(level, taken)
	taken = site.taken
	yards = yards.filter(func(y): return is_instance_valid(y[2]))


# --- After the ground changed ------------------------------------------------------

## Puts everything back on the ground after the yards were flattened.
func _settle_everything() -> void:
	for g in ["Places"]:
		for n in groups[g].get_children():
			if HouseLots.is_building(n):
				continue  # already on its own graded pad
			var p: Vector3 = n.global_position
			p.y = _ground(p)
			n.global_position = p


# --- Street details -----------------------------------------------------------------

const STREET_TREES := ["tree_street_oak", "tree_street_oak", "tree_street_oak", "tree_street_oak_lights", "tree_street_oak_bare", "tree_red_maple"]


func _strip_spot_ok(line: Dictionary, p: Vector3, from_junction := 16.0) -> bool:
	if absf(_d(p) - STRIP_MID) > 0.3:
		return false
	if _other_street_distance(line, p) < from_junction:
		return false
	return absf(p.x) < PLAY and absf(p.z) < PLAY


func _street_details() -> void:
	var lamp_spots: Array[Vector3] = []
	for line in net.lines:
		# Lamps, every 45 m or so, switching sides.
		var flip := [1.0]
		_walk_street(line, 45.0, 12.0, func(c: Vector3, dir: Vector3, _s: float):
			var n: Vector3 = Vector3(-dir.z, 0, dir.x) * float(flip[0])
			flip[0] = -flip[0]
			var p := c + n * STRIP_MID
			if not _strip_spot_ok(line, p, 12.0):
				return 6.0
			p.y = _road_h(p) + RAISE
			_add("lamp_post", "Props", Transform3D(Basis.looking_at(-n, Vector3.UP, true), p))
			lamp_spots.append(p)
			return null)
		# Street trees in the grass strip, about one every 13 m each side.
		for side: float in [-1.0, 1.0]:
			_walk_street(line, 13.0, 6.0 + rng.randf() * 6.0, func(c: Vector3, dir: Vector3, _s: float):
				var n := Vector3(-dir.z, 0, dir.x) * side
				var p := c + n * STRIP_MID
				if not _strip_spot_ok(line, p):
					return 4.0
				for l in lamp_spots:
					if l.distance_to(p) < 5.0:
						return 3.0
				p.y = _road_h(p) + RAISE
				var kind: String = STREET_TREES[rng.randi() % STREET_TREES.size()]
				var t := _add(kind, "Trees", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.1)), p))
				street_trees.append(p)
				if rng.randf() < 0.35:
					_add("leaf_litter", "Plants", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3.UP * 0.01))
				return rng.randf_range(11.0, 16.0))
		# Leaves piled against the curb.
		for side: float in [-1.0, 1.0]:
			_walk_street(line, 17.0, rng.randf() * 10.0, func(c: Vector3, dir: Vector3, _s: float):
				if rng.randf() < 0.45:
					return null
				var n := Vector3(-dir.z, 0, dir.x) * side
				var p := c + n * 4.55
				if absf(_d(p) - 4.55) > 0.25:
					return null
				p.y = _road_h(p) + 0.01
				_add("leaf_drift", "Plants", Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z) + PI * 0.5) if side > 0.0 else Basis(Vector3.UP, atan2(dir.x, dir.z) - PI * 0.5), p))
				return null)
		# Cars parked along the right-hand curb.
		_walk_street(line, 30.0, 20.0, func(c: Vector3, dir: Vector3, s: float):
			if rng.randf() < 0.55:
				return null
			var n := Vector3(-dir.z, 0, dir.x)
			var p := c + n * 3.55
			if _other_street_distance(line, p) < 24.0 or absf(_d(p) - 3.55) > 0.2:
				return null
			if line.street == streets[START_STREET] and absf(s - START_S) < 45.0:
				return null
			var total: float = line.s[line.s.size() - 1]
			if not line.bulbs.is_empty() and s > total - 20.0:
				return null
			p.y = _road_h(p)
			var cars := ["car_sedan_white", "station_wagon", "car_pickup_red", "car_pickup_black",
				"car_minivan_blue", "car_hatchback_yellow", "car_suv_green"]
			var yaw := atan2(dir.x, dir.z)
			var car_box := _box_for(cars[0], Transform3D(Basis(Vector3.UP, yaw), p), 0.3)
			_add(cars[rng.randi() % cars.size()], "Props", Transform3D(Basis(Vector3.UP, yaw), p))
			taken.append(car_box)
			return rng.randf_range(45.0, 80.0))
		# Fire hydrants.
		_walk_street(line, 110.0, 30.0, func(c: Vector3, dir: Vector3, _s: float):
			var n := Vector3(-dir.z, 0, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := c + n * 5.5
			if not _strip_spot_ok(line, c + n * STRIP_MID, 10.0):
				return 8.0
			p.y = _road_h(p) + RAISE
			_add("fire_hydrant", "Props", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
			return null)
		# Stop signs where a street ends on another one.
		var st: Street = line.street
		var pts: PackedVector3Array = line.pts
		for end in [0, pts.size() - 1]:
			if (end == 0 and st.start_end != Street.End.OPEN) or (end != 0 and st.finish_end != Street.End.OPEN):
				continue
			if _other_street_distance(line, pts[end]) > ROAD:
				continue
			var s_at: float = 15.0 if end == 0 else line.s[line.s.size() - 1] - 15.0
			_walk_street(line, 1.0e6, s_at, func(c: Vector3, dir: Vector3, _s: float):
				# Traffic heads toward the crossing; the sign is on its right.
				var travel := dir if end != 0 else -dir
				var right := Vector3(-travel.z, 0, travel.x)
				var p := c + right * STRIP_MID
				if absf(_d(p) - STRIP_MID) > 0.6:
					return null
				p.y = _road_h(p) + RAISE
				_add("stop_sign", "Props", Transform3D(Basis(Vector3.UP, atan2(-travel.x, -travel.z)), p))
				return null)
	# Mailboxes, bins, bushes and leaf piles in the front yards.
	for y in yards:
		var front: Vector3 = y[0]
		var facing: Vector3 = y[1]
		var side := facing.cross(Vector3.UP).normalized()
		# Mailbox at the sidewalk's edge.
		var mp := front + side * 3.5
		for _i in 4:
			mp += facing * (_d(mp) - (WALK + 0.45))
		mp.y = _ground(mp)
		_add("mailbox_black" if rng.randf() < 0.5 else "mailbox", "Props", Transform3D(Basis.looking_at(facing, Vector3.UP, true), mp))
		if rng.randf() < 0.3:
			var bp := mp + side * 1.2
			bp.y = _ground(bp)
			var bins := ["trash_bin_blue", "trash_bin_green", "trash_bin_brown"]
			_add(bins[rng.randi() % 3], "Props", Transform3D(Basis.looking_at(facing, Vector3.UP, true), bp))
		if rng.randf() < 0.5:
			var shrubs := ["bush_round", "shrub_cluster", "shrub_cone_evergreen", "hedge_trimmed", "flower_bed"]
			for k in 2:
				var sp := front - facing * 0.5 + side * (5.5 if k == 0 else -5.5)
				sp.y = _ground(sp)
				_add(shrubs[rng.randi() % shrubs.size()], "Plants", Transform3D(Basis.looking_at(facing, Vector3.UP, true), sp))
	# Leaf piles to ride through, in some front yards.
	var piles := 0
	for y in yards:
		if rng.randf() < 0.25:
			var front: Vector3 = y[0]
			var facing: Vector3 = y[1]
			var p := front + facing.cross(Vector3.UP) * rng.randf_range(-3.0, 3.0)
			if _d(p) < WALK + 0.8:
				p += facing * (WALK + 1.2 - _d(p))
			p.y = _ground(p)
			_add("leaf_pile", "Props", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
			piles += 1
	print("leaf piles: ", piles)


# --- Trees in yards and the park, and the woods ---------------------------------------

func _tree_spot_ok(p: Vector3, from_road: float, room: float) -> bool:
	if absf(p.x) > PLAY or absf(p.z) > PLAY:
		return false
	if _d(p) < from_road:
		return false
	var box := [Vector2(p.x, p.z), 0.0, Vector2(room, room)]
	for t in taken:
		if _overlap(box, t):
			return false
	return true


func _yard_trees() -> void:
	# Big trees between and behind the houses and around the park, as
	# separate trees (squirrels climb these).
	var kinds := ["tree_red_oak", "tree_white_oak", "tree_red_maple", "oak_tree", "tree_dogwood", "tree_crepe_myrtle", "tree_loblolly_pine", "tree_arborvitae"]
	var placed := 0
	var tries := 0
	while placed < 170 and tries < 6000:
		tries += 1
		var p := Vector3(rng.randf_range(-PLAY, PLAY), 0, rng.randf_range(-PLAY, PLAY))
		if not _tree_spot_ok(p, 13.0, 2.5):
			continue
		p.y = terrain.height_at(p)
		var kind: String = kinds[rng.randi() % kinds.size()]
		_add(kind, "Trees", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.15)), p))
		taken.append([Vector2(p.x, p.z), 0.0, Vector2(2.0, 2.0)])
		placed += 1
	print("yard trees: ", placed)
	# Lots more trees as batches (cheap): fill the open spaces.
	var fill := {
		"tree_red_oak": _scatter_node("YardOaks", "tree_red_oak"),
		"tree_white_oak": _scatter_node("YardWhiteOaks", "tree_white_oak"),
		"tree_red_maple": _scatter_node("YardMaples", "tree_red_maple"),
	}
	var keys := fill.keys()
	var count := 0
	tries = 0
	while count < 220 and tries < 9000:
		tries += 1
		var p := Vector3(rng.randf_range(-PLAY, PLAY), 0, rng.randf_range(-PLAY, PLAY))
		if not _tree_spot_ok(p, 30.0, 3.5):
			continue
		p.y = terrain.height_at(p)
		var sc: TreeScatter = fill[keys[rng.randi() % keys.size()]]
		sc.add_tree(p, rng.randf() * TAU, rng.randf_range(0.8, 1.2))
		taken.append([Vector2(p.x, p.z), 0.0, Vector2(3.0, 3.0)])
		count += 1
	print("filler trees: ", count)


func _scatter_node(node_name: String, prop: String) -> TreeScatter:
	var sc := TreeScatter.new()
	sc.name = node_name
	sc.tree = _scene("res://props/%s.tscn" % prop)
	sc.draw_distance = 300.0
	groups["Trees"].add_child(sc)
	sc.owner = level
	return sc


func _woods() -> void:
	var pines := _scatter_node("WoodsPines", "tree_loblolly_pine")
	var oaks := _scatter_node("WoodsOaks", "tree_red_oak")
	var maples := _scatter_node("WoodsMaples", "tree_red_maple")
	for sc in [pines, oaks, maples]:
		sc.draw_distance = 340.0
	var count := 0
	var x := -HALF + 4.0
	while x < EAST - 4.0:
		var z := -HALF + 4.0
		while z < HALF - 4.0:
			var p := Vector3(x + rng.randf_range(-4.5, 4.5), 0, z + rng.randf_range(-4.5, 4.5))
			var inside := _inside_play(p)
			z += 11.0
			# Thick woods at the edge, thinning out toward the houses.
			if inside > 14.0:
				continue
			if inside > 0.0 and rng.randf() < inside / 14.0:
				continue
			if _d(p) < WALK + 4.0 or site.near_dirt_road(p, 4.0):
				continue
			var blocked := false
			for t in taken:
				if t[0].distance_to(Vector2(p.x, p.z)) < (t[2] as Vector2).length() + 2.0:
					blocked = true
					break
			if blocked:
				continue
			p.y = terrain.height_at(p) - 0.1
			var r := rng.randf()
			var sc: TreeScatter = pines if r < 0.5 else (oaks if r < 0.75 else maples)
			sc.add_tree(p, rng.randf() * TAU, rng.randf_range(0.85, 1.3))
			count += 1
		x += 11.0
	print("woods trees: ", count)


## How far inside the places you can ride a point is (meters; below 0 is
## out in the woods): the old neighborhood or the construction site.
static func _inside_play(p: Vector3) -> float:
	var old := minf(PLAY - absf(p.x), PLAY - absf(p.z))
	var site := minf(minf(p.x - SITE.position.x, SITE.end.x - p.x), minf(p.z - SITE.position.y, SITE.end.y - p.z))
	return maxf(old, site)


func _walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	level.add_child(body)
	body.owner = level
	var mid_x := (WALL_EAST - WALL) * 0.5
	var long := WALL_EAST + WALL + 2.0
	for i in 4:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(long if i < 2 else WALL * 2.0 + 2.0, 80.0, 2.0)
		col.shape = box
		col.position = [Vector3(mid_x, 0, -WALL - 1.0), Vector3(mid_x, 0, WALL + 1.0),
			Vector3(-WALL - 1.0, 0, 0), Vector3(WALL_EAST + 1.0, 0, 0)][i] + Vector3.UP * 20.0
		if i >= 2:
			col.rotation.y = PI * 0.5
		body.add_child(col)
		col.owner = level


# --- People -------------------------------------------------------------------------

## A route along a street's sidewalk (right side going along the street),
## from s0 to s1 meters.
func _route(route_name: String, street_name: String, s0: float, s1: float, side := 1.0) -> Path3D:
	var line := _line(street_name)
	var path := Path3D.new()
	path.name = route_name
	var c := Curve3D.new()
	_walk_street(line, 4.0, s0, func(p: Vector3, dir: Vector3, s: float):
		if s > s1:
			return 1.0e9
		var q := p + Vector3(-dir.z, 0, dir.x) * side * 7.2
		q.y = _road_h(q) + RAISE
		c.add_point(q)
		return null)
	path.curve = c
	groups["Routes"].add_child(path)
	path.owner = level
	return path


## A spot on a street's sidewalk: [position, along-the-street direction].
func _sidewalk(street_name: String, s: float, side := 1.0) -> Array:
	var out := []
	_walk_street(_line(street_name), 1.0e9, s, func(p: Vector3, dir: Vector3, _s: float):
		var q := p + Vector3(-dir.z, 0, dir.x) * side * 7.2
		q.y = _road_h(q) + RAISE
		out.append(q)
		out.append(dir)
		return null)
	return out


func _person(prop: String, pos: Vector3, facing: Vector3, props := {}) -> Node3D:
	var n := _add(prop, "People", Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)), pos))
	for k in props:
		n.set(k, props[k])
	return n


const START_STREET := "MapleWay"
const START_S := 150.0


func _people() -> void:
	# Kids riding the sidewalks.
	var r1 := _route("MapleWaySidewalk", START_STREET, 100.0, 260.0, 1.0)
	var r2 := _route("AcornLoopSidewalk", "AcornLoopSouth", 60.0, 330.0, -1.0)
	var r3 := _route("HilltopSidewalk", "HilltopCourt", 6.0, 70.0, 1.0)
	var r4 := _route("BirchSidewalk", "AcornLoopNorth", 30.0, 220.0, 1.0)
	var s := _sidewalk(START_STREET, START_S + 9.0, 1.0)
	var girl := _person("kid_scooter_pink", s[0], s[1])
	girl.route = girl.get_path_to(r1)
	s = _sidewalk(START_STREET, START_S + 40.0, 1.0)
	var k1 := _person("kid_bike_blue", s[0], -s[1])
	k1.route = k1.get_path_to(r1)
	s = _sidewalk("AcornLoopSouth", 120.0, -1.0)
	var k2 := _person("kid_bike_red", s[0], s[1])
	k2.route = k2.get_path_to(r2)
	s = _sidewalk("HilltopCourt", 20.0, 1.0)
	var k3 := _person("kid_scooter_orange", s[0], s[1])
	k3.route = k3.get_path_to(r3)
	s = _sidewalk("AcornLoopNorth", 80.0, 1.0)
	var k4 := _person("kid_bike_blue", s[0], s[1])
	k4.route = k4.get_path_to(r4)
	# Neighbors out for a walk on the sidewalks.
	var walkers := [["neighbor_mom", START_STREET, START_S - 25.0, -1.0], ["neighbor_grandpa", START_STREET, START_S + 70.0, -1.0],
		["neighbor_teen", "AcornLoopSouth", 200.0, 1.0], ["neighbor_dad", "OwlCourt", 25.0, 1.0],
		["neighbor_grandma", "AcornCourt", 20.0, -1.0], ["neighbor_mom", "AcornLoopNorth", 150.0, -1.0]]
	for w in walkers:
		s = _sidewalk(w[1], w[2], w[3])
		if not s.is_empty():
			_person(w[0], s[0], s[1], {"stroll_distance": 12.0})
	# Neighbors raking leaves and standing in their yards, near the start first.
	var near_start: Array = yards.duplicate()
	var start := _sidewalk(START_STREET, START_S, 1.0)[0] as Vector3
	near_start.sort_custom(func(a, b): return a[0].distance_to(start) < b[0].distance_to(start))
	var yard_people := [["neighbor_dad", 1], ["neighbor_grandma", 2], ["neighbor_grandpa", 1], ["neighbor_teen", 1], ["neighbor_mom", 2], ["neighbor_dad", 1]]
	var pets := [["dog_golden", 3.0], ["cat_orange", 1.5], ["dog_spotted", 2.5], ["cat_black", 1.2], ["dog_golden", 3.0], ["dog_spotted", 2.5], ["cat_orange", 1.5]]
	var i := 1
	for who in yard_people:
		if i >= near_start.size():
			break
		var y: Array = near_start[i]
		var p: Vector3 = y[0] + (y[1] as Vector3).cross(Vector3.UP) * -2.0
		p.y = _ground(p)
		_person(who[0], p, -(y[1] as Vector3).cross(Vector3.UP), {"activity": who[1]})
		i += 3
	i = 2
	for pet in pets:
		if i >= near_start.size():
			break
		var y: Array = near_start[i]
		var p: Vector3 = y[0] + (y[1] as Vector3).cross(Vector3.UP) * 2.5
		p.y = _ground(p)
		_person(pet[0], p, y[1], {"yard_radius": pet[1]})
		i += 3
	# Squirrels by the street trees near the start, and a few farther off.
	var trees_near: Array = street_trees.duplicate()
	trees_near.sort_custom(func(a, b): return a.distance_to(start) < b.distance_to(start))
	for k in [0, 2, 5, 9, 14, 30, 60]:
		if k < trees_near.size():
			var p: Vector3 = trees_near[k] + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
			p.y = _ground(p)
			_person("squirrel", p, Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)))


## Cars driving around the streets (they find the streets by themselves).
func _traffic() -> void:
	var t := Traffic.new()
	t.name = "Traffic"
	level.add_child(t)
	t.owner = level


func _player() -> void:
	var bike: Node3D = level.get_node("BikePlayer")
	level.move_child(bike, level.get_child_count() - 1)
	var line := _line(START_STREET)
	_walk_street(line, 1.0e9, START_S, func(c: Vector3, dir: Vector3, _s: float):
		var p := c + Vector3(-dir.z, 0, dir.x) * 0.6
		p.y = _road_h(p) + 0.04
		# The bike faces -Z.
		bike.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), p)
		return null)


# --- Lived-in yards ------------------------------------------------------------------

## Mulch, flower beds, fall leaves, kids' bikes and toys, chalk drawings.
## Uses its own random numbers, so the rest of the neighborhood is the same
## with or without it.
func _yard_life() -> void:
	var life := YardDresser.dress(level)
	level.move_child(life, level.get_node("BikePlayer").get_index())


# --- Saving -------------------------------------------------------------------------

func _save() -> void:
	net.save_bake(OUT)
	var packed := PackedScene.new()
	var err := packed.pack(level)
	if err != OK:
		push_error("pack failed: %d" % err)
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved ", OUT, " ", err)
