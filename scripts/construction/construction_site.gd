class_name ConstructionSite
extends RefCounted
## Builds Hardhat Hollow, the part of the neighborhood that is still being
## built: past the woods east of Acorn Loop. Hardhat Lane is paved as far
## as the trees; then it carries on as a dirt road (the first stretch has its
## gravel and curbs down) with a dirt loop, Cement Circle. Houses stand along
## them at every stage of being built, with the machines, dirt piles to
## jump, a big pipe to ride through, cones and the builder's office.
##
## Used by tools/make_neighborhood.gd (a whole new neighborhood) and
## tools/add_hardhat_hollow.gd (adds it to the neighborhood you have). Its
## own random numbers, so the rest of the neighborhood stays the same.
##
## Everything it makes goes under a "Construction" node: move things, add
## more from the Builder's Construction group, or drag the dirt roads'
## points (see DirtRoad).

const SEED := 20261215
const WALK := StreetNetwork.WALK

## Where Hardhat Lane leaves Acorn Loop, and where its paving stops (x, z).
const LANE := [Vector2(186.0, 8.0), Vector2(212.0, 6.0), Vector2(238.0, 4.0), Vector2(262.0, 3.0)]
## The dirt road on from the paving, then the loop's ends are found on it.
## It starts a little under the end of the paving, so the dirt carries straight on.
const SPINE := [Vector2(258.0, 3.1), Vector2(266.0, 3.2), Vector2(290.0, 7.0), Vector2(320.0, 5.0), Vector2(350.0, -1.0), Vector2(378.0, -4.0), Vector2(396.0, -4.0)]

## Lots: [road, meters along it, side (1 right, -1 left), what's there].
const LOTS := [
	["HardhatLaneDirt", 19.0, 1.0, "wrapped"],
	["HardhatLaneDirt", 49.0, 1.0, "roof"],
	["HardhatLaneDirt", 79.0, 1.0, "walls"],
	["HardhatLaneDirt", 109.0, 1.0, "foundation"],
	["HardhatLaneDirt", 137.0, 1.0, "dug"],
	["HardhatLaneDirt", 138.0, -1.0, "staked"],
	["CementCircle", 34.0, -1.0, "roof"],
	["CementCircle", 64.0, -1.0, "walls"],
	["CementCircle", 94.0, -1.0, "foundation"],
	["CementCircle", 124.0, -1.0, "staked"],
]
const FRAMES := {"wrapped": "house_frame_wrapped", "roof": "house_frame_roof",
	"walls": "house_frame_walls", "foundation": "house_frame_foundation"}
## From the middle of a dirt road to the middle of a lot.
const LOT_BACK := 23.0

var level: Node3D
var terrain: Terrain
var net: StreetNetwork
var group: Node3D
var lane: Street
var dirt_roads: Array[DirtRoad] = []
## Space used here: Array of [center (Vector2), yaw, half size (Vector2)].
var taken: Array = []
var rng := RandomNumberGenerator.new()
var _scenes := {}
var _footprints := {}


## Adds the site to a level. `taken` is space already used (same form as
## ours); things here won't go on top of it.
func build(level_node: Node3D, taken_already: Array = []) -> void:
	level = level_node
	rng.seed = SEED
	taken = taken_already.duplicate()
	for c in level.get_children():
		if c is Terrain:
			terrain = c
		elif c is StreetNetwork:
			net = c
	group = Node3D.new()
	group.name = "Construction"
	level.add_child(group)
	var places := level.get_node_or_null("Places")
	if places:
		level.move_child(group, places.get_index() + 1)
	group.owner = level
	# The paved start of Hardhat Lane, off the east side of Acorn Loop.
	var loop: Street = net.get_node("AcornLoopNorth")
	var on := loop.curve.get_closest_point(Vector3(LANE[0].x, 0.0, LANE[0].y))
	var pts := [Vector2(on.x, on.z)]
	pts.append_array(LANE.slice(1))
	lane = _street("HardhatLane", pts)
	lane.finish_end = Street.End.PAVING_STOPS
	_clear_houses_near(lane)
	net.rebuild()
	# Where the paving stops, the dirt road starts.
	var end3 := Vector3(SPINE[0].x, 0.0, SPINE[0].y)
	var spine := _dirt_road("HardhatLaneDirt", SPINE, 44.0, 34.0)
	var keep := func(x: float, z: float) -> bool: return net.distance_at(Vector3(x, 0.0, z)) < WALK + 0.5
	spine.grade(terrain, net.road_height_at(end3), NAN, keep)
	var a := _on_dirt(spine, 46.0)
	var b := _on_dirt(spine, 116.0)
	var circle := _dirt_road("CementCircle", [Vector2(a.x, a.z), Vector2(a.x + 2.0, a.z - 30.0), Vector2(a.x + 24.0, a.z - 60.0),
		Vector2(b.x - 18.0, b.z - 58.0), Vector2(b.x + 2.0, b.z - 28.0), Vector2(b.x, b.z)], 0.0, 0.0)
	circle.grade(terrain, terrain.height_at(a), terrain.height_at(b), keep)
	# Keep the roads clear of everything else.
	for r in dirt_roads:
		var cl: PackedVector3Array = r.centerline()
		for i in range(0, cl.size() - 1, 2):
			var p0 := cl[i]
			var p1 := cl[mini(i + 2, cl.size() - 1)]
			var c := (p0 + p1) * 0.5
			var d := p1 - p0
			taken.append([Vector2(c.x, c.z), atan2(d.x, d.z), Vector2(r.width * 0.5 + 1.5, d.length() * 0.5 + 1.0)])
	_entrance()
	_road_things(spine, circle)
	for lot in LOTS:
		_lot(lot[0], lot[1], lot[2], lot[3])
	_office(spine)
	_inside_the_circle(circle)
	_ground_done()
	print("Hardhat Hollow: ", group.get_child_count(), " things")


## True if a point is on or right beside one of the site's dirt roads.
func near_dirt_road(p: Vector3, margin: float) -> bool:
	for r in dirt_roads:
		if DirtRoad.nearest(r.centerline(), p.x, p.z).x < r.width * 0.5 + r.shoulder + margin:
			return true
	return false


# --- Making things ------------------------------------------------------------------

## Takes away any house that's in the way of a new street.
func _clear_houses_near(st: Street) -> void:
	var houses := level.get_node_or_null("Houses")
	if houses == null:
		return
	var cl := st.centerline(2.0)
	for h in houses.get_children():
		var prop := String(h.scene_file_path).get_file().get_basename()
		if prop == "" or not ResourceLoader.exists("res://props/%s.tscn" % prop):
			continue
		var fp := _footprint(prop)
		var yaw: float = h.global_rotation.y
		var off: Vector2 = fp[0]
		var c: Vector3 = h.global_position + Basis(Vector3.UP, yaw) * Vector3(off.x, 0.0, off.y)
		for k in _corners(Vector2(c.x, c.z), yaw, fp[1]) + [Vector2(c.x, c.z)]:
			if DirtRoad.nearest(cl, k.x, k.y).x < WALK + 3.0:
				print("  (took away the house at %s: it was in Hardhat Lane's way)" % [Vector2(c.x, c.z).round()])
				houses.remove_child(h)
				h.free()
				break

func _street(street_name: String, pts: Array) -> Street:
	var st := Street.new()
	st.name = street_name
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in pts.size():
		var t: Vector2 = (pts[1] - pts[0]) if i == 0 else ((pts[i] - pts[i - 1]) if i == pts.size() - 1 else (pts[i + 1] - pts[i - 1]) * 0.5)
		var p := Vector3(pts[i].x, terrain.height_at(Vector3(pts[i].x, 0.0, pts[i].y)), pts[i].y)
		var h := Vector3(t.x, 0.0, t.y) / 3.0
		c.add_point(p, -h, h)
	st.curve = c
	net.add_child(st, true)
	st.owner = level
	return st


func _dirt_road(road_name: String, pts: Array, gravel: float, curbs: float) -> DirtRoad:
	var r := DirtRoad.new()
	r.name = road_name
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in pts.size():
		var t: Vector2 = (pts[1] - pts[0]) if i == 0 else ((pts[i] - pts[i - 1]) if i == pts.size() - 1 else (pts[i + 1] - pts[i - 1]) * 0.5)
		var hh := Vector3(t.x, 0.0, t.y) / 3.0
		c.add_point(Vector3(pts[i].x, 0.0, pts[i].y), -hh, hh)
	r.curve = c
	r.gravel_length = gravel
	r.curb_length = curbs
	group.add_child(r)
	r.owner = level
	dirt_roads.append(r)
	return r


## A point on a dirt road, s meters along (on the ground).
func _on_dirt(r: DirtRoad, s: float) -> Vector3:
	var p := r.global_transform * r.curve.sample_baked(clampf(s, 0.0, r.curve.get_baked_length()))
	p.y = terrain.height_at(p)
	return p


## [point on the ground, along (flat unit), right (flat unit)] s meters along a dirt road.
func _frame(r: DirtRoad, s: float) -> Array:
	var length := r.curve.get_baked_length()
	var p := _on_dirt(r, s)
	var q := _on_dirt(r, minf(s + 1.0, length))
	var o := _on_dirt(r, maxf(s - 1.0, 0.0))
	var along := Vector3(q.x - o.x, 0.0, q.z - o.z).normalized()
	return [p, along, Vector3(-along.z, 0.0, along.x)]


func _scene(prop: String) -> PackedScene:
	if not _scenes.has(prop):
		_scenes[prop] = load("res://props/%s.tscn" % prop)
	return _scenes[prop]


## [center offset (Vector2, own space), half size (Vector2)] of a prop.
func _footprint(prop: String) -> Array:
	if not _footprints.has(prop):
		var n: Node3D = _scene(prop).instantiate()
		var box := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = mi.transform
			var p: Node = mi.get_parent()
			while p != n:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var bb: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		n.free()
		var c := box.get_center()
		_footprints[prop] = [Vector2(c.x, c.z), Vector2(box.size.x, box.size.z) * 0.5]
	return _footprints[prop]


static func _corners(c: Vector2, yaw: float, half: Vector2) -> Array:
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	return [c + ax * half.x + az * half.y, c - ax * half.x + az * half.y,
		c - ax * half.x - az * half.y, c + ax * half.x - az * half.y]


static func overlap(a: Array, b: Array) -> bool:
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


## Puts a construction prop on the ground, its front looking along `facing`.
## Returns null if something is already there.
func _put(prop: String, pos: Vector3, facing: Vector3, extra := 0.5, check := true) -> Node3D:
	var yaw := atan2(facing.x, facing.z)
	var fp := _footprint(prop)
	var off: Vector2 = fp[0]
	var center := pos + Basis(Vector3.UP, yaw) * Vector3(off.x, 0.0, off.y)
	var box := [Vector2(center.x, center.z), yaw, (fp[1] as Vector2) + Vector2(extra, extra)]
	if check:
		for t in taken:
			if overlap(box, t):
				if OS.is_debug_build() and prop.begins_with("house"):
					print("  %s at %s is blocked by %s" % [prop, box[0].round(), t])
				return null
	taken.append(box)
	var n: Node3D = _scene(prop).instantiate()
	group.add_child(n, true)
	n.owner = level
	n.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, terrain.height_at(pos), pos.z))
	return n


# --- The site ---------------------------------------------------------------------

## The welcome sign, and barrels where the paving stops.
func _entrance() -> void:
	var cl := lane.centerline(1.0)
	var i := maxi(0, cl.size() - 30)
	var c := cl[i]
	var dir := Vector3(cl[i + 1].x - c.x, 0.0, cl[i + 1].z - c.z).normalized()
	var left := Vector3(dir.z, 0.0, -dir.x)
	# Facing the kids riding in, turned a little toward the road.
	_put("hardhat_hollow_sign", c + left * (WALK + 4.0), (-dir * 0.85 - left * 0.5).normalized(), 0.5, false)
	for side: float in [-1.0, 1.0]:
		for s: float in [11.0, 14.0]:
			var f := _frame(dirt_roads[0], s)
			_put("construction_barrel", f[0] + f[2] * side * (4.0 + (s - 11.0) * 0.2), -f[1], 0.2, false)


## Cones, manholes, the road-closed barricade at the end, the trucks.
func _road_things(spine: DirtRoad, circle: DirtRoad) -> void:
	# Cones along the gravel.
	var s := 17.0
	var side := 1.0
	while s < spine.gravel_length:
		var f := _frame(spine, s)
		_put("traffic_cone", f[0] + f[2] * side * 4.4, f[1], 0.1, false)
		s += 7.0
		side = -side
	# Manholes stick up out of the dirt (the road gets built up to them later).
	for m in [[spine, 66.0], [spine, 124.0], [circle, 80.0]]:
		var f := _frame(m[0], m[1])
		_put("manhole_riser", f[0] + f[2] * 1.5, f[1], 0.0, false)
	# The end of the road.
	var length := spine.curve.get_baked_length()
	var f := _frame(spine, length - 2.0)
	_put("road_closed_barricade", f[0], -f[1], 0.0, false)
	for k: float in [-1.0, 1.0]:
		_put("sawhorse_barrier", f[0] + f[2] * k * 3.6 - f[1] * 1.0, -f[1], 0.0, false)
	# Trucks parked on the side of the dirt road.
	f = _frame(spine, 94.0)
	_put("cement_mixer_truck", f[0] + f[2] * 3.2, -f[1], 0.3, false)
	f = _frame(spine, 132.0)
	_put("dump_truck", f[0] - f[2] * 3.2, f[1], 0.3, false)


## One building lot: graded flat, bare dirt, and the house at its stage.
func _lot(road_name: String, s: float, side: float, stage: String) -> void:
	var r: DirtRoad = group.get_node(road_name)
	var f := _frame(r, s)
	var to_road: Vector3 = -f[2] * side
	var c: Vector3 = f[0] + f[2] * side * LOT_BACK
	var yaw := atan2(to_road.x, to_road.z)
	var pad: float = f[0].y + 0.15
	c.y = pad
	var basis := Basis(Vector3.UP, yaw)
	terrain.flatten_area(c, yaw, Vector2(12.0, 9.0), 7.0)
	# The front yard down to the road, graded too.
	terrain.flatten_area(Vector3((c.x + f[0].x) * 0.5, pad, (c.z + f[0].z) * 0.5), yaw, Vector2(10.0, 6.0), 4.0)
	if stage == "dug":
		# The hole for the basement (you can ride down into it).
		terrain.flatten_area(Vector3(c.x, pad - 1.8, c.z), yaw, Vector2(7.0, 4.5), 3.5)
	terrain.paint_bare_area(c - to_road * 1.0, yaw, Vector2(13.0, 12.5), 4.0)
	var local := func(x: float, z: float) -> Vector3: return c + basis * Vector3(x, 0.0, z)
	var front := to_road
	var along := basis * Vector3.RIGHT
	if FRAMES.has(stage):
		if _put(FRAMES[stage], c, front, 0.5) == null:
			print("  (no room for the %s house at %s)" % [stage, Vector2(c.x, c.z).round()])
			return
	var lot_box := [Vector2(c.x, c.z), yaw, Vector2(15.0, 12.0)]
	match stage:
		"wrapped":
			_put("lot_sign_sold", local.call(-9.0, 10.5), front, 0.1)
			_put("dumpster_rolloff", local.call(14.5, 2.0), along, 0.2)
		"roof":
			_put("lumber_stack", local.call(-13.0, 9.5), along, 0.2)
			_put("porta_potty", local.call(14.0, -4.0), -along, 0.2)
		"walls":
			_put("lumber_stack", local.call(13.5, 9.0), along, 0.2)
			_put("sawhorse_barrier", local.call(-13.0, 9.0), front, 0.1)
		"foundation":
			_put("block_pallet", local.call(13.0, 8.0), front, 0.2)
			_put("gravel_pile", local.call(-14.5, -4.0), front, 0.2)
		"dug":
			# The excavator digging the hole, and the dirt piled up behind.
			_put("excavator", local.call(-3.0, 9.0), -front.rotated(Vector3.UP, 0.4), 0.3)
			_put("dirt_mound", local.call(12.0, -9.5), front, 0.2)
			_put("dirt_mound_small", local.call(-12.0, -10.0), along, 0.2)
			for k in 2:
				_put("safety_fence", local.call(3.5 + k * 6.0, 11.5), front, 0.0, false)
		"staked":
			_put("lot_stakes", local.call(0.0, -1.0), front, 0.0)
			_put("lot_sign_sold", local.call(8.0, 10.5), front, 0.1)
	# Keep the woods off the lot.
	taken.append(lot_box)


## The builder's office by the entrance, with its porta-potties.
func _office(spine: DirtRoad) -> void:
	var f := _frame(spine, 23.0)
	var c: Vector3 = f[0] - f[2] * 15.0
	c.y = f[0].y + 0.1
	var yaw := atan2(f[1].x, f[1].z)
	terrain.flatten_area(c, yaw, Vector2(9.0, 7.0), 5.0)
	terrain.paint_bare_area(c + f[2] * 3.0, yaw, Vector2(10.0, 10.0), 3.0)
	_put("site_office_trailer", c, f[2], 0.4)
	_put("porta_potty", c + f[1] * 9.0 + f[2] * 2.0, f[2], 0.2)
	_put("porta_potty", c + f[1] * 10.4 + f[2] * 2.0, f[2], 0.1)
	_put("dumpster_rolloff", c - f[1] * 10.0 + f[2] * 1.0, f[1], 0.2)


## Inside Cement Circle: a line of dirt jumps, gravel, the bulldozer, and a
## big pipe to ride through.
func _inside_the_circle(circle: DirtRoad) -> void:
	var pts := circle.centerline()
	var mid := Vector3.ZERO
	for p in pts:
		mid += p
	mid /= pts.size()
	mid.y = terrain.height_at(mid)
	terrain.flatten_area(mid, 0.0, Vector2(16.0, 11.0), 8.0)
	var inside_box := [Vector2(mid.x, mid.z), 0.0, Vector2(18.0, 13.0)]
	terrain.paint_bare_area(mid, 0.0, Vector2(18.0, 13.0), 6.0, 0.85)
	# A jump line, west to east.
	var dir := Vector3(1, 0, 0.12).normalized()
	_put("dirt_mound_small", mid - dir * 13.0 + Vector3(0, 0, 4.0), Vector3(0, 0, 1), 0.2)
	_put("dirt_mound_small", mid - dir * 4.0 + Vector3(0, 0, 4.0), Vector3(0, 0, 1), 0.2)
	_put("dirt_mound", mid + dir * 7.0 + Vector3(0, 0, 4.0), Vector3(0, 0, 1), 0.2)
	_put("gravel_pile", mid + Vector3(-13.0, 0, -9.0), Vector3(0, 0, 1), 0.2)
	_put("bulldozer", mid + Vector3(17.0, 0, -5.0), Vector3(-1, 0, 0.4).normalized(), 0.3)
	_put("concrete_pipe", mid + Vector3(-2.0, 0, -9.0), Vector3(1, 0, 0), 0.2)
	_put("concrete_pipe_stack", mid + Vector3(6.0, 0, -11.0), Vector3(1, 0, 0), 0.2)
	taken.append(inside_box)


## The digging changed the ground: remember it (so a street rebuild doesn't
## undo it) and set everything back down on it.
func _ground_done() -> void:
	terrain.rebuild(true)
	net.keep_ground_changes()
	for n in group.get_children():
		if n is DirtRoad or String(n.scene_file_path).contains("house_frame"):
			continue  # the houses sit on their own pads
		var p: Vector3 = n.global_position
		p.y = terrain.height_at(p)
		n.global_position = p
	for r in dirt_roads:
		r.build_meshes()
