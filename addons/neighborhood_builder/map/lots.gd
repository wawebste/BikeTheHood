@tool
extends RefCounted
## Works out where houses go on the map: facing the street, back from the
## sidewalk, and not on top of each other.
##
## A box is [center (Vector2), turn (radians), half size (Vector2)].

const Catalog := preload("../catalog.gd")
const StreetPlan := preload("street_plan.gd")
const WALK := StreetNetwork.WALK

## How far back from the sidewalk a house stands (its porch or driveway end),
## in meters. The craftsman houses are deep, so they stand closer.
const GAPS := {
	"house_craftsman_blue": 1.8, "house_craftsman_sage": 1.8,
	"house_suburban": 5.0, "corner_store": 5.0, "school": 6.0,
}
const DEFAULT_GAP := 4.5
## How often each house turns up in a mixed row.
const MIX := {
	"house_craftsman_blue": 3, "house_craftsman_sage": 3,
	"house_2story_garage_left": 2, "house_2story_garage_right": 2,
	"house_3story_garage_right": 1, "house_ranch": 2, "house_suburban": 1,
}
## A house within this far of a street (to its middle) turns to face it.
const SNAP_REACH := 45.0

static var _footprints := {}


## A prop's size on the ground, in its own space: { center, half, front }.
static func footprint(path: String) -> Dictionary:
	if not _footprints.has(path):
		var out := {"center": Vector2.ZERO, "half": Vector2.ONE, "front": 1.0}
		var scene := load(path) as PackedScene
		if scene:
			var node := scene.instantiate()
			var box := Catalog.compute_aabb(node)
			node.free()
			var c := box.get_center()
			out = {"center": Vector2(c.x, c.z), "half": Vector2(box.size.x, box.size.z) * 0.5, "front": box.end.z}
		_footprints[path] = out
	return _footprints[path]


## The box a prop covers when it stands at `pos`, with `extra` room around it.
static func box_at(path: String, pos: Vector2, yaw: float, extra := 0.0, scale := Vector2.ONE) -> Array:
	var fp := footprint(path)
	var off: Vector2 = fp.center * scale
	return [pos + to_map(off, yaw), yaw, (fp.half as Vector2) * scale + Vector2(extra, extra)]


static func box_of(node: Node3D, extra := 0.0) -> Array:
	var b := node.global_basis
	var s := b.get_scale()
	return box_at(node.scene_file_path, StreetPlan.flat(node.global_position), atan2(b.z.x, b.z.z), extra, Vector2(s.x, s.z))


## Turns an offset in a prop's own space (x, z) into one on the map.
static func to_map(v: Vector2, yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw)) * v.x + Vector2(sin(yaw), cos(yaw)) * v.y


static func corners(box: Array) -> PackedVector2Array:
	var h: Vector2 = box[2]
	var out := PackedVector2Array()
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(box[0] + to_map(h * c, box[1]))
	return out


static func box_has(box: Array, p: Vector2) -> bool:
	var rel: Vector2 = p - box[0]
	var h: Vector2 = box[2]
	return absf(rel.dot(to_map(Vector2(1, 0), box[1]))) <= h.x and absf(rel.dot(to_map(Vector2(0, 1), box[1]))) <= h.y


static func overlap(a: Array, b: Array) -> bool:
	if (a[0] as Vector2).distance_to(b[0]) > (a[2] as Vector2).length() + (b[2] as Vector2).length():
		return false
	var ca := corners(a)
	var cb := corners(b)
	for yaw: float in [a[1], b[1]]:
		for axis: Vector2 in [to_map(Vector2(1, 0), yaw), to_map(Vector2(0, 1), yaw)]:
			var amin := INF
			var amax := -INF
			var bmin := INF
			var bmax := -INF
			for p in ca:
				amin = minf(amin, axis.dot(p))
				amax = maxf(amax, axis.dot(p))
			for p in cb:
				bmin = minf(bmin, axis.dot(p))
				bmax = maxf(bmax, axis.dot(p))
			if amax < bmin or bmax < amin:
				return false
	return true


## True if a box touches the road or the sidewalk.
static func on_street(box: Array, plan: StreetPlan, margin := 0.0) -> bool:
	var pts := corners(box)
	for i in 4:
		if plan.distance(pts[i]) < WALK + margin or plan.distance(pts[i].lerp(pts[(i + 1) % 4], 0.5)) < WALK + margin:
			return true
	return plan.distance(box[0]) < WALK + margin


## True if a box is clear of the streets, inside `area`, and not on any box
## in `taken`.
static func fits(box: Array, plan: StreetPlan, taken: Array, area: Rect2) -> bool:
	for p in corners(box):
		if area.has_area() and not area.has_point(p):
			return false
	for t in taken:
		if overlap(box, t):
			return false
	return not on_street(box, plan)


## Slides a building so it faces the nearest street and stands `gap` meters
## back from the sidewalk. Returns { pos, yaw }, or {} when no street is near.
static func face_street(path: String, near: Vector2, plan: StreetPlan, gap := -1.0) -> Dictionary:
	if plan.distance(near) > SNAP_REACH:
		return {}
	if gap < 0.0:
		gap = gap_for(path)
	var front: float = footprint(path).front
	var p := near
	var hit := plan.nearest(p)
	if not hit.is_empty() and hit.d < 0.3:
		# Right on the middle line, so neither side is "away" yet.
		p += StreetPlan.direction(hit.line, hit.s).orthogonal()
	var away := plan.away(p)
	for _i in 6:
		p += away * (WALK + gap + front - plan.distance(p))
		away = plan.away(p)
	return {"pos": p, "yaw": atan2(-away.x, -away.y)}


static func gap_for(path: String) -> float:
	return GAPS.get(path.get_file().get_basename(), DEFAULT_GAP)


static func pick_from_mix(rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in MIX:
		total += MIX[k]
	var r := rng.randi() % total
	for k in MIX:
		r -= MIX[k]
		if r < 0:
			return Catalog.PROPS_DIR.path_join(k + ".tscn")
	return ""


## A row of houses along a street: an Array of { path, pos, yaw }.
## `path` is the house to use, or "" for a mix. `side` is 1 (the right side,
## going along the street), -1 (the left) or 0 (both, and round the
## cul-de-sacs). `spacing` is the room between houses.
static func row(line: Dictionary, plan: StreetPlan, taken: Array, area: Rect2, path := "", side := 0, spacing := 6.0, seed_value := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, line.length, path])
	var out: Array = []
	var used := taken.duplicate()
	var try_house := func(near: Vector2) -> float:
		var kind := path if path != "" else pick_from_mix(rng)
		var at := face_street(kind, near, plan, gap_for(kind) + rng.randf_range(0.0, 1.5))
		if at.is_empty():
			return 0.0
		var box := box_at(kind, at.pos, at.yaw)
		if not fits(box, plan, used, area):
			return 0.0
		out.append({"path": kind, "pos": at.pos, "yaw": at.yaw})
		used.append([box[0], box[1], box[2] + Vector2(1, 1) * maxf(spacing * 0.5, 0.5)])
		return (box[2] as Vector2).x * 2.0
	for k: float in [1.0, -1.0]:
		if side != 0 and side != int(k):
			continue
		var s := 4.0
		while s < line.length:
			var c := StreetPlan.point(line, s)
			# No houses right in the middle of a crossing.
			if plan.other_distance(line, c) < 22.0:
				s += 4.0
				continue
			var dir := StreetPlan.direction(line, s)
			var width: float = try_house.call(c + Vector2(-dir.y, dir.x) * k * 20.0)
			s += width + spacing * rng.randf_range(0.7, 1.3) if width > 0.0 else 3.0
	if side == 0:
		for b in line.bulbs:
			var steps := 14
			for k in steps:
				var spot: Vector2 = b.c + Vector2.from_angle(TAU * k / steps) * (b.r + 20.0)
				try_house.call(spot)
	return out
