class_name HouseLots
extends RefCounted
## Sits houses (and the store and school) on the hills the way real houses
## sit: each one gets a flat pad at its floor height, the front yard slopes
## evenly from the sidewalk up (or down) to the house, and the side and back
## yards bank back into the hills.
##
## StreetNetwork calls grade() every time it cuts the streets into the
## ground, so houses always match the streets in front of them. The Builder
## calls it after you place or move a house. Houses don't need to face the
## street: whichever side of the lot is nearest the sidewalk gets the slope.

## Children of these groups get a yard.
const HOUSE_GROUPS := ["Houses"]
## Places (by their prop's file name) that get a yard like a house.
const PLACE_BUILDINGS := ["corner_store", "school"]
## Room left flat around a house's walls, in meters.
const EXTRA := 0.6
## Side and back yards bank back into the hills over at least this far...
const MARGIN_MIN := 5.0
## ...and at most this far (more when the house is far above or below the hill).
const MARGIN_MAX := 12.0
## Steepest a front yard slopes from the sidewalk to the house (rise / run).
const MAX_YARD_SLOPE := 0.4
## Past this far from the sidewalk, a yard stops sloping toward it.
const RAMP_REACH := 8.0
## The ground under a house sits this little bit below its floor.
const PAD_SINK := 0.03


## Every building in a level that gets a yard.
static func buildings(level: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if level == null:
		return out
	for g in HOUSE_GROUPS:
		var group := level.get_node_or_null(NodePath(g))
		if group:
			for c in group.get_children():
				if c is Node3D:
					out.append(c)
	var places := level.get_node_or_null("Places")
	if places:
		for c in places.get_children():
			if c is Node3D and is_building(c):
				out.append(c)
	return out


static func is_building(node: Node) -> bool:
	if node.get_parent() and String(node.get_parent().name) in HOUSE_GROUPS:
		return true
	var file := node.scene_file_path.get_file().get_basename()
	return file in PLACE_BUILDINGS


## The flat box a building stands on, in its own space: [center, half size]
## (x and z). It covers the whole model (porch steps and front walk too).
static func footprint(node: Node3D) -> Array:
	var box: Variant = _mesh_box(node, Transform3D.IDENTITY, [null])
	for c in node.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			var shape_box := AABB((c as CollisionShape3D).position - size * 0.5, size)
			box = shape_box if box == null else (box as AABB).merge(shape_box)
	if box == null:
		return [Vector2.ZERO, Vector2(2.0, 2.0)]
	var b: AABB = box
	var c3 := b.get_center()
	return [Vector2(c3.x, c3.z), Vector2(b.size.x, b.size.z) * 0.5]


static func _mesh_box(node: Node, xf: Transform3D, acc: Array) -> Variant:
	for c in node.get_children():
		var cxf := xf
		if c is Node3D:
			cxf = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var b: AABB = cxf * (c as MeshInstance3D).mesh.get_aabb()
			acc[0] = b if acc[0] == null else (acc[0] as AABB).merge(b)
		_mesh_box(c, cxf, acc)
	return acc[0]


## A building's lot: where its pad is (world space, flat) and how big.
static func _lot(node: Node3D) -> Dictionary:
	var fp := footprint(node)
	var xf := node.global_transform
	var s := xf.basis.get_scale()
	var off: Vector2 = fp[0]
	var c := xf * Vector3(off.x, 0.0, off.y)
	var z := xf.basis.z
	var yaw := atan2(z.x, z.z)
	var half: Vector2 = (fp[1] as Vector2) * Vector2(s.x, s.z) + Vector2(EXTRA, EXTRA)
	return {"node": node, "c": Vector2(c.x, c.z), "yaw": yaw, "half": half,
		"ax": Vector2(cos(yaw), -sin(yaw)), "az": Vector2(sin(yaw), cos(yaw))}


## Grades the yards of every building in the level (or only those within
## `radius` of `near`, when radius > 0), moves the buildings onto their
## pads, and rebuilds the ground.
static func grade(level: Node, terrain: Terrain, net: StreetNetwork, near := Vector3.ZERO, radius := 0.0) -> void:
	if terrain == null or level == null:
		return
	var lots: Array = []
	for b in buildings(level):
		if not b.is_inside_tree():
			continue
		if radius > 0.0 and Vector2(b.global_position.x - near.x, b.global_position.z - near.z).length() > radius:
			continue
		lots.append(_lot(b))
	if lots.is_empty():
		return
	var heights: PackedFloat32Array = terrain.heights.duplicate()
	for lot in lots:
		_pick_height(lot, terrain, net)
	_shape_ground(lots, terrain, net, heights)
	if net:
		net.fit_to_sidewalks(terrain, heights)
	terrain.heights = heights
	terrain.rebuild(true)
	for lot in lots:
		var n: Node3D = lot.node
		var p := n.global_position
		p.y = lot.y
		n.global_position = p


## The floor height: near the hill's own height, but never below the
## sidewalk in front, and not so high that the front yard gets too steep.
static func _pick_height(lot: Dictionary, terrain: Terrain, net: StreetNetwork) -> void:
	var c: Vector2 = lot.c
	var half: Vector2 = lot.half
	var ax: Vector2 = lot.ax
	var az: Vector2 = lot.az
	# The hill under the house (the middle counts most).
	var total := 0.0
	var weight := 0.0
	for i in 5:
		for j in 5:
			var u := (i / 2.0 - 1.0)
			var v := (j / 2.0 - 1.0)
			var p := c + ax * half.x * u * 0.9 + az * half.y * v * 0.9
			var w := 2.0 - absf(u) - absf(v) + 0.5
			total += terrain.height_at(Vector3(p.x, 0.0, p.y)) * w
			weight += w
	var natural := total / weight
	var lo := -1.0e9
	var hi := 1.0e9
	if net:
		# Walk round the pad's edge, looking at the sidewalk.
		var steps := 12
		for side in 4:
			for k in steps:
				var t := (k + 0.5) / steps * 2.0 - 1.0
				var e: Vector2
				match side:
					0: e = c + az * half.y + ax * half.x * t
					1: e = c - az * half.y + ax * half.x * t
					2: e = c + ax * half.x + az * half.y * t
					_: e = c - ax * half.x + az * half.y * t
				var p := Vector3(e.x, 0.0, e.y)
				var d := net.distance_at(p)
				var gap := d - StreetNetwork.WALK
				if gap > RAMP_REACH:
					continue
				var walk := net.road_height_at(p) + StreetNetwork.RAISE
				if gap < 6.0:
					lo = maxf(lo, walk - 0.15)
				hi = minf(hi, walk + 0.1 + MAX_YARD_SLOPE * maxf(gap, 0.0))
	var y := natural
	if hi < 1.0e8:
		y = minf(y, hi)
	if lo > -1.0e8:
		y = maxf(y, lo)  # wins over hi: better a steep yard than a buried porch
	lot.y = y
	lot.margin = clampf(absf(natural - y) * 2.5, MARGIN_MIN, MARGIN_MAX)


static func _shape_ground(lots: Array, terrain: Terrain, net: StreetNetwork, heights: PackedFloat32Array) -> void:
	var origin := terrain.global_position if terrain.is_inside_tree() else terrain.position
	var g := terrain.grid_origin()
	var cs: float = terrain.cell_size
	var w := terrain.points_x()
	# For each ground point near a lot: [hard pad height or NAN, sum w*L, sum w, max w]
	var acc := {}
	for lot in lots:
		var c: Vector2 = lot.c
		var half: Vector2 = lot.half
		var ax: Vector2 = lot.ax
		var az: Vector2 = lot.az
		var y: float = lot.y
		var margin: float = lot.margin
		var reach := half.length() + margin
		var x0 := maxi(0, floori((c.x - reach - origin.x - g.x) / cs))
		var x1 := mini(terrain.cells.x, ceili((c.x + reach - origin.x - g.x) / cs))
		var z0 := maxi(0, floori((c.y - reach - origin.z - g.y) / cs))
		var z1 := mini(terrain.cells.y, ceili((c.y + reach - origin.z - g.y) / cs))
		for zi in range(z0, z1 + 1):
			for xi in range(x0, x1 + 1):
				var wx := origin.x + g.x + xi * cs
				var wz := origin.z + g.y + zi * cs
				var rel := Vector2(wx, wz) - c
				var lx := rel.dot(ax)
				var lz := rel.dot(az)
				var ox := maxf(absf(lx) - half.x, 0.0)
				var oz := maxf(absf(lz) - half.y, 0.0)
				var o := Vector2(ox, oz).length()
				if o > margin:
					continue
				var p := Vector3(wx, 0.0, wz)
				var d := net.distance_at(p) if net else StreetNetwork.FAR
				if d <= StreetNetwork.WALK:
					continue  # the street's own ground
				var i := zi * w + xi
				var a: Array = acc.get(i, [NAN, 0.0, 0.0, 0.0])
				if o <= 0.0:
					a[0] = y - PAD_SINK if is_nan(a[0]) else maxf(a[0], y - PAD_SINK)
					acc[i] = a
					continue
				var target := y
				var wt := 1.0 - smoothstep(0.0, margin, o)
				var gap := d - StreetNetwork.WALK
				if gap < RAMP_REACH:
					# Nearest point of the pad, and is the street on this side?
					var q2 := c + ax * clampf(lx, -half.x, half.x) + az * clampf(lz, -half.y, half.y)
					var q := Vector3(q2.x, 0.0, q2.y)
					var dq := net.distance_at(q)
					if d < dq:
						var walk := net.road_height_at(p) + StreetNetwork.RAISE
						var ramp := lerpf(walk, y, gap / (gap + o))
						ramp = lerpf(ramp, y, smoothstep(RAMP_REACH * 0.5, RAMP_REACH, gap))
						# How far off to the side of the house this is (seen from the street).
						var n := _away(net, p)
						var v := Vector2(wx - q.x, wz - q.z)
						var lateral := (v - n * v.dot(n)).length()
						var wr := 1.0 - smoothstep(0.0, margin * 0.6, lateral)
						if wr > 0.0:
							var blend := wr / maxf(wr + wt * (1.0 - wr), 0.0001)
							target = lerpf(y, ramp, blend)
							wt = maxf(wt, wr)
				a[1] += target * wt
				a[2] += wt
				a[3] = maxf(a[3], wt)
				acc[i] = a
	for i in acc:
		var a: Array = acc[i]
		if not is_nan(a[0]):
			heights[i] = a[0] - origin.y
		elif a[2] > 0.0:
			var target: float = a[1] / a[2] - origin.y
			heights[i] = lerpf(heights[i], target, a[3])


## Flat direction away from the nearest street.
static func _away(net: StreetNetwork, p: Vector3) -> Vector2:
	var e := 0.75
	var gx := net.distance_at(p + Vector3(e, 0, 0)) - net.distance_at(p - Vector3(e, 0, 0))
	var gz := net.distance_at(p + Vector3(0, 0, e)) - net.distance_at(p - Vector3(0, 0, e))
	var v := Vector2(gx, gz)
	return v.normalized() if v.length() > 0.0001 else Vector2.ZERO
