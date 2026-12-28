@tool
extends RefCounted
## The streets as a flat plan: where they run, how far a spot is from the
## nearest one, and which way it is to it. The Map tab uses this while you
## draw, because it's instant. The real streets are only built afterwards.
##
## Points are Vector2(x, z), in meters. Distances work like
## StreetNetwork.distance_at(): 0 to 5 is road, up to 8 is the sidewalk.

const ROAD := StreetNetwork.ROAD
const WALK := StreetNetwork.WALK
const FAR := StreetNetwork.FAR
## Streets farther than this from a spot aren't measured.
const REACH := 70.0

## Array of { street, curve (Curve2D), length, box (Rect2), bulbs }, where a
## bulb is { c (Vector2), r, island }.
var lines: Array = []


static func from_level(level: Node) -> RefCounted:
	var plan: RefCounted = new()
	var net := find_network(level)
	if net:
		for st in net.get_children():
			if st is Street:
				plan.add_street(st)
	return plan


static func find_network(level: Node) -> StreetNetwork:
	if level == null:
		return null
	for c in level.get_children():
		if c is StreetNetwork:
			return c
	return null


func add_street(st: Street) -> void:
	if st.curve == null or st.curve.point_count < 2:
		return
	var xf := st.global_transform if st.is_inside_tree() else st.transform
	add_curve(flat_curve(st.curve, xf), st.start_end, st.finish_end, st.culdesac_radius, st.culdesac_island, st)


func add_curve(curve: Curve2D, start_end: int, finish_end: int, radius := 13.0, island := true, st: Street = null) -> Dictionary:
	var length := curve.get_baked_length()
	if length < 0.5:
		return {}
	var pts := curve.get_baked_points()
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var line := {"street": st, "curve": curve, "length": length, "box": box, "bulbs": []}
	if start_end == Street.End.CUL_DE_SAC:
		line.bulbs.append(_bulb(line, 0.0, radius, island))
	if finish_end == Street.End.CUL_DE_SAC:
		line.bulbs.append(_bulb(line, length, radius, island))
	for b in line.bulbs:
		line.box = line.box.merge(Rect2(b.c - Vector2(b.r, b.r), Vector2(b.r, b.r) * 2.0))
	lines.append(line)
	return line


## Same place as StreetNetwork puts it: a little past the street's end.
static func _bulb(line: Dictionary, at: float, radius: float, island: bool) -> Dictionary:
	var out := direction(line, at) * (1.0 if at > 0.0 else -1.0)
	return {"c": point(line, at) + out * (radius - ROAD) * 0.5, "r": radius, "island": island}


static func flat_curve(curve: Curve3D, xf: Transform3D) -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 2.0
	for i in curve.point_count:
		var p := flat(xf * curve.get_point_position(i))
		c.add_point(p, flat(xf.basis * curve.get_point_in(i)), flat(xf.basis * curve.get_point_out(i)))
	return c


## A curve that bends smoothly through some points. `loop` joins the last
## point back to the first.
static func smooth_curve(points: Array, loop := false) -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 2.0
	var n := points.size()
	for i in n:
		var t := smooth_tangent(points, i, loop)
		c.add_point(points[i], -t, t)
	if loop and n > 2:
		var t := smooth_tangent(points, 0, true)
		c.add_point(points[0], -t, t)
	return c


## How far the bend reaches out from point i (the handle on a smooth curve).
static func smooth_tangent(points: Array, i: int, loop := false) -> Vector2:
	var n := points.size()
	if n < 2:
		return Vector2.ZERO
	var before: Vector2 = points[(i - 1 + n) % n]
	var here: Vector2 = points[i]
	var after: Vector2 = points[(i + 1) % n]
	if not loop and i == 0:
		return (after - here) / 3.0
	if not loop and i == n - 1:
		return (here - before) / 3.0
	var t := after - before
	# No longer than the shorter side, so uneven points don't make a kink.
	var reach := minf(here.distance_to(before), here.distance_to(after)) / 3.0
	return t.limit_length(reach) if t.length() > 0.001 else Vector2.ZERO


static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func point(line: Dictionary, s: float) -> Vector2:
	return (line.curve as Curve2D).sample_baked(clampf(s, 0.0, line.length))


## The way a street runs at s meters along it.
static func direction(line: Dictionary, s: float) -> Vector2:
	var a := point(line, maxf(s - 0.75, 0.0))
	var b := point(line, minf(s + 0.75, line.length))
	var d := b - a
	return d.normalized() if d.length() > 0.0001 else Vector2.RIGHT


## Distance from the middle of one street (cul-de-sacs count as road).
static func line_distance(line: Dictionary, p: Vector2) -> float:
	if not (line.box as Rect2).grow(REACH).has_point(p):
		return FAR
	var d := (line.curve as Curve2D).get_closest_point(p).distance_to(p)
	for b in line.bulbs:
		d = minf(d, StreetNetwork._smin(p.distance_to(b.c) - (b.r - ROAD), d, 5.0))
	return d


## Distance from the middle of the nearest road, with the corners rounded
## off where streets meet, like the built streets.
func distance(p: Vector2) -> float:
	var out := FAR
	for line in lines:
		var d := line_distance(line, p)
		if d >= FAR:
			continue
		if out >= FAR:
			out = d
			continue
		var w := clampf(0.5 + 0.5 * (out - d) / StreetNetwork.CORNER, 0.0, 1.0)
		out = lerpf(out, d, w) - StreetNetwork.CORNER * w * (1.0 - w)
	return out


## Distance from every street but one.
func other_distance(skip: Dictionary, p: Vector2) -> float:
	var best := FAR
	for line in lines:
		if not is_same(line, skip):
			best = minf(best, line_distance(line, p))
	return best


## Which way is away from the nearest road.
func away(p: Vector2) -> Vector2:
	var e := 0.5
	var v := Vector2(
		distance(p + Vector2(e, 0)) - distance(p - Vector2(e, 0)),
		distance(p + Vector2(0, e)) - distance(p - Vector2(0, e)))
	return v.normalized() if v.length() > 0.0001 else Vector2.UP


## The street whose middle is nearest: { line, d, s, point }, or {} when there
## is none within `reach`. Leaves out the street `skip`.
func nearest(p: Vector2, reach := REACH, skip: Street = null) -> Dictionary:
	var best := {}
	for line in lines:
		if skip != null and line.street == skip:
			continue
		if not (line.box as Rect2).grow(reach).has_point(p):
			continue
		var on := (line.curve as Curve2D).get_closest_point(p)
		var d := on.distance_to(p)
		if d <= reach and (best.is_empty() or d < best.d):
			best = {"line": line, "d": d, "point": on, "s": (line.curve as Curve2D).get_closest_offset(p)}
	return best
