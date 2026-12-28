@tool
class_name YardDresser
extends RefCounted
## Dresses a level's yards and streets so they look lived in. Used by the
## Builder's "Dress the yards" button and by tools/make_neighborhood.gd.
##
## It looks at the streets, houses and trees already in the level and adds
## (as PropScatter batches under one YardLife node):
## * mulch around the street trees and many yard trees,
## * flower beds along the front of houses, bushes, hostas, ferns and fall mums,
## * concrete joining driveways and front walks to the sidewalk (plants,
##   mailboxes and bins standing there move onto the grass beside it),
## * fall leaves in the gutters, over the grass strips and on the sidewalks,
## * at some houses, the things kids leave out: bikes dropped in the grass or
##   on a kickstand, a scooter, a wagon, a trike, balls, a skateboard, and
##   chalk drawings on the driveway or the sidewalk,
## * decorations for each season (see season_decor.gd): pumpkins on porches
##   and steps in the fall, blow-up Santas and snowmen in winter, and tulips
##   and daffodils around the houses in spring.
##
## Running it again throws away the old YardLife batches and makes new
## ones (the same seed gives the same result for the same level).

const SEED := 20261215
const ALL := 15        # every season
const AUTUMN := 2      # fall only
const NOT_WINTER := 7  # not under the snow
const SPRING := 4      # spring only
const WINTER := 8      # winter only
const WALK := StreetNetwork.WALK
const ROAD := StreetNetwork.ROAD
const RAISE := StreetNetwork.RAISE
## Middle of the grass strip and of the sidewalk.
const STRIP_MID := (StreetNetwork.CURB + StreetNetwork.STRIP) * 0.5
const WALK_MID := (StreetNetwork.STRIP + StreetNetwork.WALK) * 0.5

## Driveways and walks stay this far above the ground (meters).
const CLEAR := 0.04
## Things that get moved off driveways and front walks: props whose file
## names start with these.
const OFF_DRIVEWAYS := ["shrub_", "bush_", "hedge_", "flower_bed", "mailbox", "trash_bin"]

## Prop -> [seasons, draw distance, shadows, batch size, (wobble, night glow)].
const KINDS := {
	"mulch_ring": [ALL, 110.0, false, 64.0],
	"mulch_ring_hostas": [ALL, 110.0, false, 64.0],
	"mulch_strip_bed": [ALL, 120.0, false, 64.0],
	"mulch_strip_bed_liriope": [ALL, 110.0, false, 64.0],
	"foundation_bed": [ALL, 120.0, true, 96.0],
	"foundation_bed_small": [ALL, 110.0, true, 96.0],
	"hydrangea_bush": [ALL, 120.0, true, 96.0],
	"azalea_bush": [ALL, 120.0, true, 96.0],
	"boxwood_ball": [ALL, 100.0, true, 96.0],
	"ornamental_grass": [ALL, 100.0, true, 96.0],
	"hosta_clump": [ALL, 70.0, false, 96.0],
	"fern_clump": [ALL, 70.0, false, 96.0],
	"pachysandra_patch": [ALL, 80.0, false, 96.0],
	"mums_fall": [AUTUMN, 90.0, true, 96.0],
	"leaf_strip_cover": [AUTUMN, 100.0, false, 64.0],
	"leaf_gutter": [AUTUMN, 110.0, false, 64.0],
	"leaf_sidewalk": [AUTUMN, 80.0, false, 64.0],
	"leaf_lawn_drift": [AUTUMN, 90.0, false, 96.0],
	"concrete_slab": [ALL, 160.0, false, 96.0],
	"chalk_hopscotch": [NOT_WINTER, 70.0, false, 96.0],
	"chalk_sun_flowers": [NOT_WINTER, 70.0, false, 96.0],
	"chalk_rainbow": [NOT_WINTER, 70.0, false, 96.0],
	"chalk_bike_track": [NOT_WINTER, 80.0, false, 96.0],
	"chalk_doodles": [NOT_WINTER, 60.0, false, 96.0],
	"bike_lying_green": [NOT_WINTER, 90.0, true, 128.0],
	"bike_lying_purple": [NOT_WINTER, 90.0, true, 128.0],
	"bike_kickstand_blue": [NOT_WINTER, 90.0, true, 128.0],
	"scooter_lying_pink": [NOT_WINTER, 80.0, true, 128.0],
	"pull_cart_red": [NOT_WINTER, 80.0, true, 128.0],
	"trike_bigwheel": [NOT_WINTER, 80.0, true, 128.0],
	"skateboard": [NOT_WINTER, 60.0, false, 128.0],
	"ball_kick_red": [NOT_WINTER, 60.0, false, 128.0],
	"ball_soccer": [NOT_WINTER, 60.0, false, 128.0],
	"chalk_bucket": [NOT_WINTER, 50.0, false, 128.0],
	# Seasonal decorations (season_decor.gd)
	"pumpkin_big": [AUTUMN, 90.0, true, 96.0],
	"pumpkin_small": [AUTUMN, 70.0, false, 96.0],
	"pumpkin_trio": [AUTUMN, 90.0, true, 96.0],
	"pumpkin_stack": [AUTUMN, 100.0, true, 96.0],
	"jack_o_lantern": [AUTUMN, 100.0, true, 96.0],
	"hay_bale_pumpkins": [AUTUMN, 110.0, true, 96.0],
	"corn_stalks": [AUTUMN, 110.0, true, 96.0],
	"scarecrow": [AUTUMN, 130.0, true, 128.0],
	"wreath_fall": [AUTUMN, 80.0, false, 96.0],
	"inflatable_santa": [WINTER, 160.0, true, 128.0, 0.07, 0.8],
	"inflatable_snowman": [WINTER, 160.0, true, 128.0, 0.07, 0.8],
	"inflatable_gingerbread": [WINTER, 160.0, true, 128.0, 0.07, 0.8],
	"spring_flower_bed": [SPRING, 100.0, false, 96.0],
	"tulip_row": [SPRING, 90.0, false, 96.0],
	"daffodil_clump": [SPRING, 80.0, false, 96.0],
	"spring_pots": [SPRING, 80.0, true, 96.0],
}

## How likely a house is to have kids (and their stuff out front).
var kid_houses := 0.5
## Near where the bike starts, more houses have kids (so you see them right away).
var kid_houses_near_start := 0.9
## How likely a yard tree is to get a mulch ring.
var tree_mulch := 0.75

var level: Node3D
var net: StreetNetwork
var terrain: Terrain
var rng := RandomNumberGenerator.new()
var life: YardLife
var counts := {}
## The things _clear_driveways() moved.
var moved: Array[Node3D] = []
var _tree_spots: Array[Vector3] = []
var _scatters := {}
## Spots already used: [Vector2 center, radius].
var _used: Array = []
## Houses: [Node3D, info].
var _houses: Array = []
var _house_info := {}


## Dresses `lvl` (which must be in the scene tree). Returns the YardLife
## node (new, or the old one emptied and filled again).
static func dress(lvl: Node3D) -> YardLife:
	var d := YardDresser.new()
	return d.run(lvl)


func run(lvl: Node3D) -> YardLife:
	level = lvl
	rng.seed = SEED
	for n in level.find_children("*", "", true, false):
		if n is StreetNetwork and net == null:
			net = n
		elif n is Terrain and terrain == null:
			terrain = n
	if net != null:
		net.ensure_field()
	_make_node()
	for t: Node3D in _trees():
		_tree_spots.append(t.global_position)
	_clear_driveways()
	_note_what_is_there()
	if net != null:
		_street_trees()
		_along_streets()
	_yard_trees()
	for h in _houses:
		_dress_house(h[0], h[1])
	if net != null:
		_sidewalk_chalk()
	# Its own dice, so the rest of the yards stay as they were.
	SeasonDecor.new(self).run()
	print("YardDresser: ", counts, ", moved off driveways: ", moved.size())
	return life


# --- Setup ------------------------------------------------------------------------

func _make_node() -> void:
	for n in level.get_children():
		if n is YardLife:
			life = n
	if life == null:
		life = YardLife.new()
		life.name = "YardLife"
		level.add_child(life, true)
		life.owner = level
	for c in life.get_children():
		life.remove_child(c)
		c.free()
	life.clear_paving()


func _scatter(prop: String) -> PropScatter:
	if _scatters.has(prop):
		return _scatters[prop]
	var k: Array = KINDS[prop]
	var sc := PropScatter.new()
	sc.name = prop.to_pascal_case()
	sc.prop = load("res://props/%s.tscn" % prop)
	sc.seasons = k[0]
	sc.draw_distance = k[1]
	sc.shadows = k[2]
	sc.batch_size = k[3]
	if k.size() > 5:
		sc.wobble = k[4]
		sc.night_glow = k[5]
	life.add_child(sc, true)
	sc.owner = level
	_scatters[prop] = sc
	return sc


func _put(prop: String, xf: Transform3D, radius := 0.0) -> void:
	_scatter(prop).add(xf)
	counts[prop] = counts.get(prop, 0) + 1
	if radius > 0.0:
		_used.append([Vector2(xf.origin.x, xf.origin.z), radius])


## True if nothing is placed within `radius` and it's not inside a house
## (houses count as `house_margin` bigger; -1 means 0.7 x radius).
func _free_at(p: Vector3, radius: float, house_margin := -1.0) -> bool:
	var q := Vector2(p.x, p.z)
	for u in _used:
		if q.distance_to(u[0]) < radius + float(u[1]):
			return false
	for h in _houses:
		var house: Node3D = h[0]
		if house.global_position.distance_to(p) > 25.0:
			continue
		var local := house.global_transform.affine_inverse() * p
		var box: AABB = h[1].box
		if box.grow(radius * 0.7 if house_margin < 0.0 else house_margin).has_point(Vector3(local.x, box.get_center().y, local.z)):
			return false
	return true


## Remembers where the houses, trees and props already are.
func _note_what_is_there() -> void:
	for n in level.find_children("*", "Node3D", true, false):
		if n == life or life.is_ancestor_of(n) or n.scene_file_path == "":
			continue
		var file := n.scene_file_path.get_file().get_basename()
		if file.begins_with("house_"):
			var info := _info_for(n.scene_file_path)
			if not info.is_empty():
				_houses.append([n, info])
			continue
		var r := 0.7
		if Catalog.guess_category(file) == "Trees":
			r = 1.0
		elif file.begins_with("leaf_pile"):
			r = 1.6
		elif file.begins_with("leaf_") or file.begins_with("lawn_") or file.begins_with("dirt_"):
			continue  # flat things on the ground: fine to overlap
		elif file.begins_with("car_") or file == "station_wagon":
			r = 2.5
		elif file in ["corner_store", "school", "skate_park", "playground_ground", "pond", "bmx_dirt_jumps", "treehouse", "backyard_fort"]:
			r = 14.0
		_used.append([Vector2(n.global_position.x, n.global_position.z), r])


const Catalog := preload("res://addons/neighborhood_builder/catalog.gd")


## What a house model has on the ground in front of it (in the house's own
## space, with the 1.3x size): its box, driveway and front walk.
func _info_for(path: String) -> Dictionary:
	if _house_info.has(path):
		return _house_info[path]
	var info := {}
	var inst: Node3D = load(path).instantiate()
	var col := inst.get_node_or_null("Collision") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var size: Vector3 = (col.shape as BoxShape3D).size
		info.box = AABB(col.position - size * 0.5, size)
		info.front = col.position.z + size.z * 0.5
		info.raised_yard = false
		var paved := []
		var drive := AABB()
		var walk := AABB()
		var tops := []  # [walk or drive, triangle's street end z, top y]
		var has_drive := false
		var has_walk := false
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = mi.transform
			var p: Node = mi.get_parent()
			while p != inst and p is Node3D:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var mesh: Mesh = mi.mesh
			for s in mesh.get_surface_count():
				var mat := mesh.surface_get_material(s)
				var mat_name := mat.resource_name if mat != null else ""
				if mat_name == "LawnRaised":
					info.raised_yard = true
				var arrays := mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx = arrays[Mesh.ARRAY_INDEX]
				var count: int = v.size() if idx == null else (idx as PackedInt32Array).size()
				for t in range(0, count, 3):
					var a := xf * v[t if idx == null else idx[t]]
					var b := xf * v[t + 1 if idx == null else idx[t + 1]]
					var c := xf * v[t + 2 if idx == null else idx[t + 2]]
					if maxf(a.y, maxf(b.y, c.y)) > 0.8 or absf((b - a).cross(c - a).normalized().y) < 0.9:
						continue
					var tri_box := AABB(a, Vector3.ZERO).expand(b).expand(c)
					if mat_name == "DrivewayConcrete":
						drive = tri_box if not has_drive else drive.merge(tri_box)
						has_drive = true
						tops.append(["drive", tri_box.end.z, tri_box.end.y])
					elif mat_name == "Concrete" and (a.z + b.z + c.z) / 3.0 > info.front:
						walk = tri_box if not has_walk else walk.merge(tri_box)
						has_walk = true
						tops.append(["walk", tri_box.end.z, tri_box.end.y])
					if mat_name != "LawnRaised":
						paved.append(PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)]))
		info.paved = paved
		info.drive = drive if has_drive else null
		info.walk = walk if has_walk else null
		# How high each one is at its street end (a walk can start with steps).
		info.drive_y = -1.0e9
		info.walk_y = -1.0e9
		for t in tops:
			if t[1] > (info[t[0]] as AABB).end.z - 0.15:
				info[t[0] + "_y"] = maxf(info[t[0] + "_y"], t[2])
	inst.free()
	_house_info[path] = info
	return info


# --- Heights and the ground -----------------------------------------------------------

func _d(p: Vector3) -> float:
	return net.distance_at(p) if net != null else 1.0e5


func _ground(p: Vector3) -> float:
	var g := terrain.height_at(p) if terrain != null else 0.0
	if net != null and _d(p) <= WALK:
		g = maxf(g, net.surface_height_at(p))
	return g


func _normal(p: Vector3) -> Vector3:
	if terrain == null:
		return Vector3.UP
	var e := 0.6
	var hx := terrain.height_at(p + Vector3(e, 0, 0)) - terrain.height_at(p - Vector3(e, 0, 0))
	var hz := terrain.height_at(p + Vector3(0, 0, e)) - terrain.height_at(p - Vector3(0, 0, e))
	return Vector3(-hx, 2.0 * e, -hz).normalized()


## A turn around up, tilted to lie on the ground.
func _on_ground(p: Vector3, yaw: float, sink := 0.0) -> Transform3D:
	var n := _normal(p)
	var tilt := Basis(Quaternion(Vector3.UP, n)) if n.dot(Vector3.UP) < 0.9999 else Basis()
	p.y = _ground(p) - sink
	return Transform3D(tilt * Basis(Vector3.UP, yaw), p)


## Which way is away from the nearest road (flat).
func _away(p: Vector3) -> Vector3:
	var e := 0.5
	var v := Vector3(_d(p + Vector3(e, 0, 0)) - _d(p - Vector3(e, 0, 0)), 0.0, _d(p + Vector3(0, 0, e)) - _d(p - Vector3(0, 0, e)))
	return v.normalized() if v.length() > 0.0001 else Vector3.FORWARD


## Basis whose -Z points along `dir` (flat).
static func _facing(dir: Vector3) -> Basis:
	return Basis.looking_at(Vector3(dir.x, 0.0, dir.z).normalized(), Vector3.UP)


func _near_junction(line: Dictionary, p: Vector3, reach: float) -> bool:
	for other in net.lines:
		if other == line:
			continue
		if StreetNetwork._nearest_on(other.pts, p).x < reach:
			return true
		for b in other.bulbs:
			if Vector2(p.x - b.c.x, p.z - b.c.z).length() - b.r + ROAD < reach:
				return true
	return false


## Calls f(center, direction, s) every `step` meters along a street's middle.
func _walk(line: Dictionary, step: float, start: float, f: Callable) -> void:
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
		f.call(c, dir, at)
		at += step


# --- Trees ----------------------------------------------------------------------------

func _trees() -> Array:
	var out := []
	for n in level.find_children("*", "Node3D", true, false):
		if n.scene_file_path != "" and Catalog.guess_category(n.scene_file_path.get_file().get_basename()) == "Trees":
			out.append(n)
	return out


func _street_trees() -> void:
	for t: Node3D in _trees():
		var p := t.global_position
		var d := _d(p)
		if d < StreetNetwork.CURB or d > StreetNetwork.STRIP:
			continue
		var along := _away(p).cross(Vector3.UP)
		var xf := Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), Vector3(p.x, net.road_height_at(p) + RAISE + 0.003, p.z))
		_put("mulch_strip_bed_liriope" if rng.randf() < 0.35 else "mulch_strip_bed", xf)


func _yard_trees() -> void:
	for t: Node3D in _trees():
		var p := t.global_position
		if _d(p) < WALK + 1.5:
			continue
		var ok := true
		for h in _houses:
			if (h[0] as Node3D).global_position.distance_to(p) < 6.0:
				ok = false
		if not ok:
			continue
		var r := rng.randf()
		if r < tree_mulch:
			var kind := "mulch_ring_hostas" if rng.randf() < 0.3 else "mulch_ring"
			_put(kind, _on_ground(p, rng.randf() * TAU, 0.01))
		elif r < tree_mulch + 0.1:
			_put("pachysandra_patch", _on_ground(p, rng.randf() * TAU, 0.01))
		if rng.randf() < 0.55:
			var off := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
			_put("leaf_lawn_drift", _on_ground(p + off, rng.randf() * TAU))


# --- Along the streets (fall leaves) -----------------------------------------------------

func _along_streets() -> void:
	for line in net.lines:
		for side: float in [-1.0, 1.0]:
			_walk(line, 4.0, rng.randf() * 3.0, func(c: Vector3, dir: Vector3, _s: float):
				var n := Vector3(-dir.z, 0, dir.x) * side
				if _near_junction(line, c + n * STRIP_MID, 9.0):
					return
				# Leaves packed against the curb, in the gutter.
				if rng.randf() < 0.7:
					var p := c + n * (ROAD - 0.2)
					if absf(_d(p) - (ROAD - 0.2)) < 0.3:
						_put("leaf_gutter", Transform3D(_facing(n), Vector3(p.x, net.road_height_at(p) + 0.004, p.z)))
				# A blanket of leaves over the grass strip, thickest by the curb.
				if rng.randf() < 0.75:
					var p := c + n * STRIP_MID
					if absf(_d(p) - STRIP_MID) < 0.3:
						_put("leaf_strip_cover", Transform3D(_facing(-n), Vector3(p.x, net.road_height_at(p) + RAISE + 0.004, p.z)))
				# Loose leaves blown over the sidewalk.
				if rng.randf() < 0.3:
					var p := c + n * WALK_MID
					if absf(_d(p) - WALK_MID) < 0.3:
						_put("leaf_sidewalk", Transform3D(_facing(-n) * Basis(Vector3.UP, PI if rng.randf() < 0.5 else 0.0), Vector3(p.x, net.surface_height_at(p) + 0.003, p.z))))


func _sidewalk_chalk() -> void:
	# A few chalk drawings along the sidewalks, away from the houses with kids too.
	var kinds := ["chalk_hopscotch", "chalk_sun_flowers", "chalk_rainbow", "chalk_doodles"]
	for line in net.lines:
		_walk(line, 37.0, rng.randf() * 30.0, func(c: Vector3, dir: Vector3, _s: float):
			if rng.randf() > 0.3:
				return
			var n := Vector3(-dir.z, 0, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			_sidewalk_drawing(line, c, dir, n, kinds[rng.randi() % kinds.size()]))


func _sidewalk_drawing(line: Dictionary, c: Vector3, dir: Vector3, n: Vector3, kind: String) -> bool:
	var p := c + n * WALK_MID
	if absf(_d(p) - WALK_MID) > 0.3 or _near_junction(line, p, 10.0) or not _free_at(p, 1.2):
		return false
	# Drawings run along the sidewalk (their long side is Z).
	var yaw := atan2(dir.x, dir.z) + (PI if rng.randf() < 0.5 else 0.0)
	_put(kind, Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, net.surface_height_at(p) + 0.002, p.z)), 1.2)
	return true


# --- Houses ---------------------------------------------------------------------------

func _dress_house(house: Node3D, info: Dictionary) -> void:
	var xf := house.global_transform
	var flat := Transform3D(Basis(Vector3.UP, house.global_rotation.y), xf.origin)
	var to_world := func(x: float, z: float) -> Vector3:
		return flat * Vector3(x, 0.0, z)
	var box: AABB = info.box
	var front: float = info.front
	var hw := box.size.x * 0.5
	var cx := box.get_center().x
	var chance := kid_houses
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike != null and bike.global_position.distance_to(house.global_position) < 90.0:
		chance = kid_houses_near_start
	var kids := rng.randf() < chance
	var drive_chalk := false

	# Concrete from the driveway and the front walk out to the sidewalk.
	for key in ["drive", "walk"]:
		if info[key] == null:
			continue
		_join_to_sidewalk(house, flat, info[key], info[key + "_y"])

	if info.raised_yard:
		# Craftsman houses have their own raised lawn with a wall: leaves on
		# it in the fall, mums on the sidewalk side of the stairs, kids'
		# stuff on the grass strip.
		for k in rng.randi_range(1, 2):
			var lp: Vector3 = to_world.call(rng.randf_range(-4.5, 4.5), rng.randf_range(4.0, 7.0))
			lp.y = xf.origin.y + 0.012
			_put("leaf_lawn_drift", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), lp))
		if rng.randf() < 0.5:
			var p: Vector3 = to_world.call(rng.randf_range(1.6, 2.4) * (1.0 if rng.randf() < 0.5 else -1.0), front + 0.35)
			if _d(p) > WALK + 0.3 and _free_at(p, 0.8):
				_put("mums_fall", Transform3D(flat.basis, Vector3(p.x, _ground(p), p.z)), 0.8)
		if kids:
			_kid_stuff_by_street(house, flat)
		return

	# Flower beds along the front of the house.
	if rng.randf() < 0.85:
		var spots := []
		var x := cx - hw + 1.1
		while x < cx + hw - 1.0:
			spots.append(x)
			x += 0.5
		spots.shuffle()
		var beds := 0
		for bx: float in spots:
			if beds >= 2:
				break
			var big := rng.randf() < 0.55
			var w := 4.0 if big else 2.0
			var d := 1.3 if big else 1.2
			if _bed_fits(info, flat, bx, front + d * 0.5 + 0.05, w, d):
				var p: Vector3 = to_world.call(bx, front + d * 0.5 + 0.05)
				# Back edge (model +Y = Godot -Z) against the house.
				var bxf := _on_ground(p, house.global_rotation.y, 0.02)
				_put("foundation_bed" if big else "foundation_bed_small", bxf, w * 0.5)
				beds += 1
	# A few bushes and plants by the corners of the house and along the lot.
	var plants := ["hydrangea_bush", "azalea_bush", "ornamental_grass", "boxwood_ball", "hosta_clump", "fern_clump", "hydrangea_bush", "ornamental_grass"]
	for k in rng.randi_range(1, 3):
		var sx := (1.0 if rng.randf() < 0.5 else -1.0)
		var px := cx + sx * (hw + rng.randf_range(-0.6, 0.9))
		var pz := front + rng.randf_range(-1.5, 2.5)
		var p: Vector3 = to_world.call(px, pz)
		if _lawn_ok(info, flat, p, 0.8):
			_put(plants[rng.randi() % plants.size()], _on_ground(p, rng.randf() * TAU, 0.02), 0.8)
	# Fall mums beside the front walk or driveway.
	if rng.randf() < 0.55:
		var r: AABB = info.walk if info.walk != null else info.drive if info.drive != null else AABB()
		if r.size != Vector3.ZERO:
			var sx := r.position.x - 0.85 if rng.randf() < 0.5 else r.end.x + 0.85
			var p: Vector3 = to_world.call(sx, r.position.z + rng.randf_range(0.6, 1.4))
			if _lawn_ok(info, flat, p, 0.7):
				_put("mums_fall", _on_ground(p, house.global_rotation.y + rng.randf_range(-0.3, 0.3)), 0.7)

	if not kids:
		return
	# Chalk on the driveway.
	if info.drive != null and rng.randf() < 0.6:
		var r: AABB = info.drive
		var kind: String = "chalk_bike_track" if r.size.x > 4.2 and r.size.z > 4.0 and rng.randf() < 0.5 else ["chalk_sun_flowers", "chalk_rainbow", "chalk_doodles"][rng.randi() % 3]
		var p: Vector3 = to_world.call(r.get_center().x + rng.randf_range(-0.4, 0.4), r.get_center().z + rng.randf_range(-0.3, 0.3))
		p.y = xf.origin.y + r.end.y + 0.003
		var yaw := house.global_rotation.y + (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.25, 0.25)
		_put(kind, Transform3D(Basis(Vector3.UP, yaw), p))
		drive_chalk = true
		if rng.randf() < 0.7:
			var bp: Vector3 = to_world.call(r.get_center().x + rng.randf_range(-1.5, 1.5), r.end.z - rng.randf_range(0.4, 1.0))
			bp.y = xf.origin.y + r.end.y
			_put("chalk_bucket", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), bp))
		# A bike on its kickstand on the driveway.
		if rng.randf() < 0.4:
			var kp: Vector3 = to_world.call(r.position.x + 0.6 if rng.randf() < 0.5 else r.end.x - 0.6, r.get_center().z + rng.randf_range(-1.0, 1.0))
			kp.y = xf.origin.y + r.end.y
			_put("bike_kickstand_blue", Transform3D(Basis(Vector3.UP, house.global_rotation.y + rng.randf_range(-0.4, 0.4) + (PI if rng.randf() < 0.5 else 0.0)), kp))
	# Bikes, scooters and toys dropped on the lawn, mostly near the sidewalk.
	var toys := ["bike_lying_green", "bike_lying_purple", "scooter_lying_pink", "ball_kick_red", "ball_soccer", "pull_cart_red", "trike_bigwheel", "skateboard", "bike_lying_green"]
	var n := rng.randi_range(2, 4)
	var placed := 0
	for tries in 16:
		if placed >= n:
			break
		var px := cx + rng.randf_range(-hw - 0.5, hw + 0.5)
		var p: Vector3 = to_world.call(px, front + rng.randf_range(0.8, 7.0))
		if _d(p) > WALK + 3.0:
			continue
		var kind: String = toys[rng.randi() % toys.size()]
		var big := kind.begins_with("bike") or kind.begins_with("pull") or kind.begins_with("trike") or kind.begins_with("scooter")
		if not _lawn_ok(info, flat, p, 0.8 if big else 0.4):
			continue
		_put(kind, _on_ground(p, rng.randf() * TAU), 0.8 if big else 0.4)
		placed += 1
	if not drive_chalk:
		_kid_stuff_by_street(house, flat)


## A sidewalk drawing in front of the house, and maybe a bike on the grass strip.
func _kid_stuff_by_street(house: Node3D, flat: Transform3D) -> void:
	if net == null:
		return
	var p := house.global_position
	var away := _away(p)
	var c := p - away * (_d(p))
	var dir := away.cross(Vector3.UP)
	var line = _line_near(c)
	if line == null:
		return
	var kinds := ["chalk_hopscotch", "chalk_sun_flowers", "chalk_rainbow", "chalk_doodles"]
	_sidewalk_drawing(line, c + dir * rng.randf_range(-3.0, 3.0), dir, away, kinds[rng.randi() % kinds.size()])
	if rng.randf() < 0.5:
		var b := c + away * STRIP_MID + dir * rng.randf_range(-4.0, 4.0)
		if absf(_d(b) - STRIP_MID) < 0.3 and _free_at(b, 0.8):
			var kind: String = ["bike_lying_green", "bike_lying_purple", "scooter_lying_pink"][rng.randi() % 3]
			_put(kind, Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z) + rng.randf_range(-0.5, 0.5)), Vector3(b.x, net.road_height_at(b) + RAISE, b.z)), 0.8)


func _line_near(p: Vector3):
	var best = null
	var best_d := 1.0e9
	for line in net.lines:
		var d: float = StreetNetwork._nearest_on(line.pts, p).x
		if d < best_d:
			best_d = d
			best = line
	return best


## Lays concrete from a driveway or walk (rect in the house's space) out to
## the sidewalk: one smooth strip that starts level with the driveway, stays
## just above the yard (sloping both ways with it) and meets the sidewalk
## flush. Grass banks soften the edges where it sits up above the lawn.
## `top_y` is how high the driveway or walk is at its street end.
func _join_to_sidewalk(house: Node3D, flat: Transform3D, r: AABB, top_y: float) -> void:
	if net == null or terrain == null:
		return
	var xc := r.get_center().x
	var half := r.size.x * 0.5 - 0.03
	var top := house.global_position.y + top_y
	# The model's own driveway or walk: something to ride on (the model has
	# none), and grass banks along its sides.
	var front: float = _house_info[house.scene_file_path].front
	var deck := []
	var z := maxf(r.position.z, front - 0.5)
	while z <= r.end.z + 0.001:
		var a := flat * Vector3(xc - half, 0.0, z)
		var b := flat * Vector3(xc + half, 0.0, z)
		a.y = top
		b.y = top
		deck.append(PackedVector3Array([a, b]))
		z += 0.5
	_add_banks(deck)
	# Its street end, and a ramp down to the ground there.
	for step: float in [0.0, 0.6]:
		var a := flat * Vector3(xc - half, 0.0, r.end.z + step)
		var b := flat * Vector3(xc + half, 0.0, r.end.z + step)
		a.y = top if step == 0.0 else minf(top, terrain.height_at(a) - 0.03)
		b.y = top if step == 0.0 else minf(top, terrain.height_at(b) - 0.03)
		deck.append(PackedVector3Array([a, b]))
	life.add_paving(YardLife.Paving.DECK, deck)
	var z0 := r.end.z - 0.08
	var end_z := _join_end(flat, r)
	if is_nan(end_z):
		return
	var length := end_z - z0
	# Points every half meter or so, along and across.
	var steps := maxi(2, ceili(length / 0.5))
	var across := maxi(2, ceili(half * 2.0 / 0.5) + 1)
	var rows := []
	for i in steps + 1:
		var t := float(i) / steps
		var along := length * t
		var row := PackedVector3Array()
		for j in across:
			var p := flat * Vector3(xc - half + half * 2.0 * j / (across - 1), 0.0, z0 + along)
			var walk_h := net.surface_height_at(p) + 0.003
			var h := terrain.height_at(p) + CLEAR
			# Ease in from the driveway and out onto the sidewalk.
			h = lerpf(top, h, smoothstep(0.0, 1.2, along))
			h = lerpf(h, walk_h, smoothstep(length - 1.0, length, along))
			if _d(p) < WALK:
				h = walk_h
			p.y = h
			row.append(p)
		rows.append(row)
	_lift_off_ground(rows)
	life.add_paving(YardLife.Paving.CONCRETE, rows)
	_add_banks(rows)
	var center := flat * Vector3(xc, 0.0, z0 + length * 0.5)
	_used.append([Vector2(center.x, center.z), minf(half * 2.0, length) * 0.5])


## How far the middle of a driveway or walk runs (its z in the house's space)
## before it reaches the sidewalk. NAN if there is no sidewalk in front.
func _join_end(flat: Transform3D, r: AABB) -> float:
	var xc := r.get_center().x
	var z := r.end.z - 0.08
	if net == null or _d(flat * Vector3(xc, 0.0, z)) < WALK:
		return NAN
	var stop := z + 14.0
	while z < stop:
		z += 0.1
		if _d(flat * Vector3(xc, 0.0, z)) < WALK - 0.08:
			return z
	return NAN


## Raises concrete wherever the ground would come up through it. The ground
## bends every 2 m, not where the concrete does, so this looks between the
## concrete's points too. The bumps that makes are smoothed out over the
## points around them.
func _lift_off_ground(rows: Array) -> void:
	var n := rows.size()
	var m: int = (rows[0] as PackedVector3Array).size()
	for pass_no in 5:
		if pass_no > 0:
			# Smooth, but only upward, so nothing sinks back into the ground.
			var old := rows.duplicate(true)
			for i in range(1, n - 1):
				for j in m:
					if _d(old[i][j]) < WALK:
						continue
					var side: float = (old[i][maxi(j - 1, 0)].y + old[i][mini(j + 1, m - 1)].y) * 0.5
					var ends: float = (old[i - 1][j].y + old[i + 1][j].y) * 0.5
					var row: PackedVector3Array = rows[i]
					row[j].y = maxf(row[j].y, (old[i][j].y * 2.0 + side + ends) * 0.25)
					rows[i] = row
		var need := {}
		for i in n - 1:
			for j in m - 1:
				var a: Vector3 = rows[i][j]
				var b: Vector3 = rows[i][j + 1]
				var c: Vector3 = rows[i + 1][j + 1]
				var d: Vector3 = rows[i + 1][j]
				var up := 0.0
				for u in 5:
					for v in 5:
						var p := a.lerp(b, u / 4.0).lerp(d.lerp(c, u / 4.0), v / 4.0)
						if _d(p) >= WALK - 0.05:
							up = maxf(up, terrain.height_at(p) + CLEAR - p.y)
				if up > 0.0:
					for at: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]:
						need[at] = maxf(need.get(at, 0.0), up)
		for at: Vector2i in need:
			var row: PackedVector3Array = rows[at.x]
			row[at.y].y += need[at]
			rows[at.x] = row


## Grass sloping down to the lawn from both sides of a strip of concrete.
func _add_banks(rows: Array) -> void:
	for right in [false, true]:
		var bank := []
		for row: PackedVector3Array in rows:
			var edge := row[row.size() - 1] if right else row[0]
			var other := row[0] if right else row[row.size() - 1]
			var out := edge - other
			out.y = 0.0
			var inner := edge - out.normalized() * 0.01 + Vector3.DOWN * 0.01
			var outer := edge + out.normalized() * 0.63
			if _d(edge) < WALK or _d(outer) < WALK:
				break  # the sidewalk's own edge from here on
			outer.y = terrain.height_at(outer) - 0.03
			bank.append(PackedVector3Array([inner, outer]))
		if bank.size() >= 2:
			life.add_paving(YardLife.Paving.GRASS, bank)


## Moves plants, mailboxes and bins that stand on a driveway or front walk
## (or where one will be laid) onto the grass beside it.
func _clear_driveways() -> void:
	if net == null or terrain == null:
		return
	var lanes := []  # [house transform, x middle, half width, z start, z end]
	var boxes := []  # [house, box]
	var movable := []
	for n: Node3D in level.find_children("*", "Node3D", true, false):
		if n.scene_file_path == "" or (life != null and life.is_ancestor_of(n)):
			continue
		var file := n.scene_file_path.get_file().get_basename()
		if file.begins_with("house_"):
			var info := _info_for(n.scene_file_path)
			if info.is_empty():
				continue
			boxes.append([n, info.box])
			var flat := Transform3D(Basis(Vector3.UP, n.global_rotation.y), n.global_position)
			for key in ["drive", "walk"]:
				if info[key] != null:
					var r: AABB = info[key]
					var end := _join_end(flat, r)
					lanes.append([flat, r.get_center().x, r.size.x * 0.5, r.position.z, r.end.z if is_nan(end) else end])
		elif n.owner == level:
			for start in OFF_DRIVEWAYS:
				if file.begins_with(start):
					movable.append(n)
					break
	var taken := []  # every movable thing: [node, radius]
	for n: Node3D in movable:
		var half: Vector2 = HouseLots.footprint(n)[1]
		taken.append([n, maxf(half.x, half.y) * n.global_transform.basis.get_scale().x])
	for t in taken:
		var n: Node3D = t[0]
		var radius: float = t[1]
		var from := n.global_position
		var lane = _lane_at(lanes, from, radius * 0.7)
		if lane == null:
			continue
		var flat: Transform3D = lane[0]
		var local := flat.affine_inverse() * from
		var best := Vector3.INF
		for k in 14:
			for side: float in [-1.0, 1.0]:
				# Straight across if there's room, or a little up the yard.
				for back: float in [0.0, 1.0, 2.0, 3.5]:
					var p := flat * Vector3(float(lane[1]) + side * (float(lane[2]) + radius + 0.35 + k * 0.4), local.y, local.z - back)
					if p.distance_to(from) < best.distance_to(from) and _clear_spot(p, radius, n, lanes, boxes, taken):
						best = p
		if best == Vector3.INF:
			push_warning("YardDresser: no room beside the driveway for %s" % n.name)
			continue
		best.y = from.y + _ground(best) - _ground(from)
		n.global_position = best
		moved.append(n)


static func _lane_at(lanes: Array, p: Vector3, radius: float) -> Variant:
	for lane in lanes:
		var local: Vector3 = (lane[0] as Transform3D).affine_inverse() * p
		if absf(local.x - lane[1]) < lane[2] + radius and local.z > lane[3] - radius and local.z < lane[4] + 0.1:
			return lane
	return null


func _clear_spot(p: Vector3, radius: float, me: Node3D, lanes: Array, boxes: Array, taken: Array) -> bool:
	if _d(p) < WALK + minf(radius, 0.3) or _lane_at(lanes, p, radius) != null:
		return false
	for b in boxes:
		var local: Vector3 = (b[0] as Node3D).global_transform.affine_inverse() * p
		var box: AABB = b[1]
		if box.grow(radius * 0.8).has_point(Vector3(local.x, box.get_center().y, local.z)):
			return false
	for t in taken:
		var o: Node3D = t[0]
		if o != me and Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length() < (radius + float(t[1])) * 0.8:
			return false
	for t in _tree_spots:
		if Vector2(t.x - p.x, t.z - p.z).length() < radius + 0.5:
			return false
	return true


func _paved(info: Dictionary, local: Vector3, margin: float) -> bool:
	var q := Vector2(local.x, local.z)
	for key in ["drive", "walk"]:
		if info[key] != null:
			var r: AABB = info[key]
			if q.x > r.position.x - margin and q.x < r.end.x + margin and q.y > r.position.z - margin and q.y < r.end.z + 14.0:
				# (the joining concrete runs on out to the sidewalk)
				return true
	for tri: PackedVector2Array in info.paved:
		if Geometry2D.point_is_inside_triangle(q, tri[0], tri[1], tri[2]):
			return true
	return false


## True if a spot on the lawn in front of a house is clear.
func _lawn_ok(info: Dictionary, flat: Transform3D, p: Vector3, radius: float) -> bool:
	if _d(p) < WALK + radius * 0.7:
		return false
	var local := flat.affine_inverse() * p
	if _paved(info, local, radius * 0.6):
		return false
	return _free_at(p, radius)


func _bed_fits(info: Dictionary, flat: Transform3D, x: float, z: float, w: float, d: float) -> bool:
	for fx in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		for fz in [-0.5, 0.5]:
			var local := Vector3(x + fx * w, 0.0, z + fz * d)
			if _paved(info, local, 0.15):
				return false
			var p := flat * local
			if _d(p) < WALK + 0.5:
				return false
	return _free_at(flat * Vector3(x, 0.0, z), w * 0.45, 0.0)
