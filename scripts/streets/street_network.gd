@tool
class_name StreetNetwork
extends Node3D
## Builds the roads, curbs, grass strips and sidewalks for every Street under
## it, joins them where they meet, and cuts them into the hills.
##
## How it works: every street's middle line is turned into a "how far from
## the nearest road" map on a 1 m grid. The road is everything closer than
## 5 m, then the curb, the grass strip and the sidewalk. Where two streets
## meet their maps blend, which rounds off the corners like a real crossing.
## A cul-de-sac is a circle at the end of a street.
##
## The built streets are saved next to the level (<level>_streets.res), so
## the game doesn't build them again each time. Editing a street in the
## editor rebuilds them after a moment (turn off "Auto Rebuild" if that gets
## slow on a big map, and use the Builder panel's "Rebuild streets").
##
## Keep this node at the level's origin, not moved or turned.

## Half the road (curb face to the middle), in meters.
const ROAD := 5.0
## The top of the curb.
const CURB := 5.15
## The grass strip between the curb and the sidewalk (the "devil strip").
const STRIP := 6.45
## Outside edge of the sidewalk.
const WALK := 8.0
## Height of the curb, grass strip and sidewalk above the road.
const RAISE := 0.15
## Grid size of the distance map, in meters.
const RES := 1.0
## How round the corners are where streets meet, in meters.
const CORNER := 7.0
## Width of the curb around a cul-de-sac's island.
const ISLAND_CURB := 0.2
## Radius of a cul-de-sac's island.
const ISLAND_RADIUS := 4.0
## The ground sits this far under the road, so it never pokes through.
const SINK := 0.3
## Past the sidewalk, the ground blends back into the hills over this far.
const BLEND := 7.0
## The ground under the grass strip and sidewalk sits this far below them,
## so a yard can rise right behind the sidewalk without poking through it.
const UNDER := 1.0
## The sidewalk's outside edge reaches this far down (below the road), to
## hide the ground under it.
const EDGE_DEPTH := 1.1
## The streets are cut into square pieces this big, so the game only draws
## the ones in view.
const CHUNK := 64.0
## Physics layer people stand on (see Townsperson.WALK_LAYER).
const WALK_LAYER := 1 << 19
const FAR := 1.0e5

enum { R_ASPHALT, R_CURB, R_GRASS, R_WALK, R_ISLAND_CURB, R_ISLAND, R_NONE }
## Material for each region, from the road tiles' model, by name.
const REGION_MATERIAL := ["Asphalt", "SlabLight", "DevilStripGrass", "Concrete", "SlabLight", "DevilStripGrass"]
const SURFACES := ["Asphalt", "SlabLight", "DevilStripGrass", "Concrete", "SlabJoint"]

## Rebuild by itself a moment after a street is changed (editor only).
@export var auto_rebuild := true
## The built streets. Made and saved by this node: no need to touch.
@export var bake: StreetBake

signal rebuilt

## Wait with rebuilding: the Builder's Map tab turns this on while you draw,
## and builds when you're done.
var hold := false

static var _materials := {}

var _queued := false
var _timer := 0.0
var _shown: Array[Node] = []

# The distance map: for each grid point, distance to the nearest road
# middle (D), the road's height there (H) and how far inside a cul-de-sac
# island it is (E, below 0 outside).
var _ox := 0.0
var _oz := 0.0
var _nx := 0
var _nz := 0
var _D := PackedFloat32Array()
var _H := PackedFloat32Array()
var _E := PackedFloat32Array()
## Each street's middle line with road heights: Array of Dictionary
## { street, pts (PackedVector3Array), s (PackedFloat32Array), bulbs }.
var lines: Array = []
## How far from the streets the distance map reaches (scripts that build
## levels make it bigger, to ask about spots farther from the road).
## (HouseLots needs it to reach a little past the front yards.)
var field_reach := WALK + BLEND + 7.0


func _ready() -> void:
	set_notify_transform(true)
	if bake != null and not bake.meshes.is_empty() and (bake.key == shape_key() or bake.rounded_key == rounded_key()):
		_show_bake()
	elif not _streets().is_empty():
		rebuild()


func _process(delta: float) -> void:
	if not _queued or hold:
		return
	_timer -= delta
	if _timer <= 0.0:
		if _is_built():
			_queued = false  # nothing really changed (switching scene tabs asks too)
		else:
			rebuild()


## True if the built streets already match the streets and the ground.
func _is_built() -> bool:
	if bake == null or bake.meshes.is_empty() or bake.key != shape_key():
		return false
	var terrain := _find_terrain()
	return terrain == null or bake.ground_matches(terrain.heights)


## Ask for a rebuild in a moment (streets call this when they change).
func queue_rebuild() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree() or not auto_rebuild:
		return
	_queued = true
	_timer = 0.8


# --- Asking about the streets ---------------------------------------------------

## Distance from a world point to the middle of the nearest road (meters), or
## a big number when there is no road near. Only works after rebuild() (the
## game loads the built streets without the distance map). 0-5 is road, 5-5.15 curb,
## 5.15-6.45 grass strip, 6.45-8 sidewalk.
func distance_at(world: Vector3) -> float:
	return _sample_field(world.x, world.z).x


## Height of the road surface nearest to a world point (the curb, grass strip
## and sidewalk are RAISE higher).
func road_height_at(world: Vector3) -> float:
	return _sample_field(world.x, world.z).y


## The surface height at a world point: road, or RAISE higher on the curb,
## strip and sidewalk.
func surface_height_at(world: Vector3) -> float:
	var f := _sample_field(world.x, world.z)
	if f.x <= ROAD and f.z <= 0.0:
		return f.y
	return f.y + RAISE


func _streets() -> Array:
	var out := []
	for c in get_children():
		if c is Street:
			out.append(c)
	return out


func _find_terrain() -> Terrain:
	var p := get_parent()
	if p == null:
		return null
	for c in p.get_children():
		if c is Terrain:
			return c
	return null


func shape_key() -> int:
	return hash(var_to_str(_shape_parts()))


## Like shape_key(), but to the nearest centimeter.
func rounded_key() -> int:
	return hash(var_to_str(_rounded(_shape_parts())))


static func _rounded(v: Variant) -> Variant:
	if v is Array:
		return v.map(_rounded)
	if v is Vector3:
		return Vector3i((v * 100.0).round())
	if v is Transform3D:
		return [_rounded(v.basis.x), _rounded(v.basis.y), _rounded(v.basis.z), _rounded(v.origin)]
	return v


func _shape_parts() -> Array:
	var parts := []
	for st in _streets():
		parts.append(st.shape_key())
	var terrain := _find_terrain()
	if terrain:
		parts.append([terrain.cells, terrain.cell_size, terrain.position])
	parts.append(2)  # bump when the way streets are built changes
	return parts


# --- Building ---------------------------------------------------------------------

func rebuild() -> void:
	_queued = false
	var t0 := Time.get_ticks_msec()
	var terrain := _find_terrain()
	var natural := PackedFloat32Array()
	if terrain:
		var now: PackedFloat32Array = terrain.heights
		if bake != null and bake.ground_matches(now):
			natural = bake.natural_heights
		elif bake != null and now.size() == bake.carved_heights.size() and now.size() == bake.natural_heights.size():
			# Only the ground that changed since the last build is new:
			# everywhere else, start again from the hills before the streets.
			natural = now.duplicate()
			for i in natural.size():
				if absf(now[i] - bake.carved_heights[i]) <= 0.003:
					natural[i] = bake.natural_heights[i]
		else:
			natural = now.duplicate()
	lines.clear()
	for st in _streets():
		var line := _profile(st, terrain, natural)
		if not line.is_empty():
			lines.append(line)
	_join_heights()
	_build_field()
	var b := StreetBake.new()
	b.key = shape_key()
	b.rounded_key = rounded_key()
	_build_meshes(b)
	if terrain:
		terrain.heights = _carve(terrain, natural)
		HouseLots.grade(_level(), terrain, self)
		terrain.rebuild(true)
		b.natural_heights = natural
		b.carved_heights = terrain.heights.duplicate()
	bake = b
	_save_bake()
	_show_bake()
	if Engine.is_editor_hint() or OS.is_debug_build():
		print("Streets: built %d streets in %.1f s" % [lines.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	rebuilt.emit()


## Saves the built streets next to the level, so it loads fast. In the
## editor this happens by itself; scripts that build levels call it with
## the level's path.
func save_bake(scene_path: String = "") -> void:
	if bake == null:
		return
	if scene_path == "":
		var root := owner
		if root == null and Engine.is_editor_hint():
			root = get_tree().edited_scene_root
		if root == null or root.scene_file_path == "":
			return
		scene_path = root.scene_file_path
	var path := scene_path.get_basename() + "_streets.res"
	var err := ResourceSaver.save(bake, path, ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		bake.take_over_path(path)
	else:
		push_warning("Streets: couldn't save %s (error %d)" % [path, err])


func _save_bake() -> void:
	if Engine.is_editor_hint():
		save_bake()


## Cuts the streets into the ground again, keeping any other changes made to
## the ground since (used by scripts that flatten yards after the streets).
func carve_again() -> void:
	var terrain := _find_terrain()
	if terrain == null or bake == null or _nx == 0:
		return
	# Keep the old ground under and beside the streets (so a later rebuild
	# gives the streets the same heights), and the new ground everywhere else.
	var natural: PackedFloat32Array = terrain.heights.duplicate()
	var old := bake.natural_heights
	if old.size() == natural.size():
		var origin := terrain.position
		var g := terrain.grid_origin()
		var w: int = terrain.cells.x + 1
		for i in natural.size():
			var wx := origin.x + g.x + (i % w) * terrain.cell_size
			var wz := origin.z + g.y + (i / w) * terrain.cell_size
			if _sample_field(wx, wz).x < WALK + BLEND:
				natural[i] = old[i]
	terrain.heights = _carve(terrain, natural)
	HouseLots.grade(_level(), terrain, self)
	terrain.rebuild(true)
	bake.natural_heights = natural
	bake.carved_heights = terrain.heights.duplicate()


## Grades the yards of the houses near a point (after one was placed or
## moved) and remembers the new ground, so the next street build keeps it.
func grade_yards_near(world: Vector3, radius: float) -> void:
	var terrain := _find_terrain()
	if terrain == null:
		return
	ensure_field()
	HouseLots.grade(_level(), terrain, self, world, radius)
	keep_ground_changes()


## Remembers ground changed since the streets were built (yards, the
## construction site's dirt roads) as part of the hills, so the next street
## build keeps it and the streets don't move.
func keep_ground_changes() -> void:
	var terrain := _find_terrain()
	if terrain == null or bake == null:
		return
	if bake.carved_heights.size() == terrain.heights.size():
		var now: PackedFloat32Array = terrain.heights
		var nat := bake.natural_heights
		for i in now.size():
			if absf(now[i] - bake.carved_heights[i]) > 0.003 and i < nat.size():
				nat[i] = now[i]
		bake.natural_heights = nat
		bake.carved_heights = now.duplicate()


## Makes the "how far from the road" map if it isn't made yet (the game and
## the editor load the built streets without it).
func ensure_field() -> void:
	if _nx != 0 or _streets().is_empty():
		return
	var terrain := _find_terrain()
	var natural := PackedFloat32Array()
	if terrain:
		natural = terrain.heights
		if bake != null and bake.natural_heights.size() == natural.size():
			natural = bake.natural_heights
	lines.clear()
	for st in _streets():
		var line := _profile(st, terrain, natural)
		if not line.is_empty():
			lines.append(line)
	_join_heights()
	_build_field()


## The level this network is in.
func _level() -> Node:
	var t := _find_terrain()
	if t and t.get_parent():
		return t.get_parent()
	return get_parent()


# --- Street heights -------------------------------------------------------------

func _profile(st: Street, terrain: Terrain, natural: PackedFloat32Array) -> Dictionary:
	var pts := st.centerline(3.0)
	var n := pts.size()
	if n < 2:
		return {}
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(1, n):
		s[i] = s[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
	if st.follow_ground and terrain:
		var h := PackedFloat32Array()
		h.resize(n)
		for i in n:
			h[i] = _ground(terrain, natural, pts[i].x, pts[i].z)
		# Smooth out bumps (about 15 m each way), twice.
		for _pass in 2:
			var out := h.duplicate()
			for i in n:
				var total := 0.0
				var weight := 0.0
				for j in range(maxi(0, i - 5), mini(n, i + 6)):
					var w := 1.0 - absf(s[j] - s[i]) / 18.0
					if w > 0.0:
						total += h[j] * w
						weight += w
				out[i] = total / weight
			h = out
		# Never steeper than max_grade.
		for i in range(1, n):
			var step: float = (s[i] - s[i - 1]) * st.max_grade
			h[i] = clampf(h[i], h[i - 1] - step, h[i - 1] + step)
		for i in range(n - 2, -1, -1):
			var step: float = (s[i + 1] - s[i]) * st.max_grade
			h[i] = clampf(h[i], h[i + 1] - step, h[i + 1] + step)
		for i in n:
			pts[i].y = h[i]
	elif terrain == null:
		for i in n:
			pts[i].y += 0.03  # sit just above flat ground, so it doesn't flicker
	var bulbs := []
	if st.start_end == Street.End.CUL_DE_SAC:
		bulbs.append(_bulb(st, pts, 0))
	if st.finish_end == Street.End.CUL_DE_SAC:
		bulbs.append(_bulb(st, pts, n - 1))
	# Unfinished ends: nothing past a straight line across the street.
	var cuts := []
	if st.start_end == Street.End.PAVING_STOPS:
		cuts.append([pts[0], Vector3(pts[0].x - pts[1].x, 0.0, pts[0].z - pts[1].z).normalized()])
	if st.finish_end == Street.End.PAVING_STOPS:
		cuts.append([pts[n - 1], Vector3(pts[n - 1].x - pts[n - 2].x, 0.0, pts[n - 1].z - pts[n - 2].z).normalized()])
	return {"street": st, "pts": pts, "s": s, "bulbs": bulbs, "cuts": cuts}


func _bulb(st: Street, pts: PackedVector3Array, i: int) -> Dictionary:
	# The circle sits a little past the end, so the street runs into its middle.
	var other := pts[1] if i == 0 else pts[pts.size() - 2]
	var dir := Vector3(pts[i].x - other.x, 0.0, pts[i].z - other.z).normalized()
	var c := pts[i] + dir * (st.culdesac_radius - ROAD) * 0.5
	c.y = pts[i].y
	return {"c": c, "r": st.culdesac_radius, "island": ISLAND_RADIUS if st.culdesac_island else 0.0, "end": i}


## Where a street ends on another one, bend its last stretch so both are at
## the same height there.
func _join_heights() -> void:
	var fixes := []
	for a in lines:
		var st: Street = a.street
		var pts: PackedVector3Array = a.pts
		for end in [0, pts.size() - 1]:
			if (end == 0 and st.start_end != Street.End.OPEN) or (end != 0 and st.finish_end != Street.End.OPEN):
				continue
			var p := pts[end]
			var best := ROAD
			var target = null
			for b in lines:
				if b == a:
					continue
				var hit := _nearest_on(b.pts, p)
				if hit.x < best:
					best = hit.x
					target = hit.y
			if target != null:
				fixes.append([a, end, float(target) - p.y])
	for f in fixes:
		var line: Dictionary = f[0]
		var pts: PackedVector3Array = line.pts
		var s: PackedFloat32Array = line.s
		var total: float = s[s.size() - 1]
		for i in pts.size():
			var from_end: float = s[i] if f[1] == 0 else total - s[i]
			var w := 1.0 - smoothstep(0.0, 30.0, from_end)
			pts[i].y += f[2] * w
		line.pts = pts
		for bulb in line.bulbs:
			bulb.c.y = pts[bulb.end].y


## Distance (flat) from p to a middle line, and the line's height there.
static func _nearest_on(pts: PackedVector3Array, p: Vector3) -> Vector2:
	var best := FAR
	var h := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var len2 := abx * abx + abz * abz
		var t := 0.0
		if len2 > 0.0001:
			t = clampf(((p.x - a.x) * abx + (p.z - a.z) * abz) / len2, 0.0, 1.0)
		var dx := p.x - (a.x + abx * t)
		var dz := p.z - (a.z + abz * t)
		var d := sqrt(dx * dx + dz * dz)
		if d < best:
			best = d
			h = a.y + (b.y - a.y) * t
	return Vector2(best, h)


# --- The distance map -------------------------------------------------------------

func _build_field() -> void:
	var lo := Vector2(FAR, FAR)
	var hi := Vector2(-FAR, -FAR)
	for line in lines:
		for p in line.pts:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
		for bulb in line.bulbs:
			lo = Vector2(minf(lo.x, bulb.c.x - bulb.r), minf(lo.y, bulb.c.z - bulb.r))
			hi = Vector2(maxf(hi.x, bulb.c.x + bulb.r), maxf(hi.y, bulb.c.z + bulb.r))
	if lines.is_empty():
		_nx = 0
		_nz = 0
		return
	var pad := maxf(WALK + BLEND, field_reach) + CORNER + 2.0
	_ox = floorf(lo.x - pad)
	_oz = floorf(lo.y - pad)
	_nx = int(ceilf((hi.x + pad - _ox) / RES)) + 1
	_nz = int(ceilf((hi.y + pad - _oz) / RES)) + 1
	var count := _nx * _nz
	_D = PackedFloat32Array()
	_D.resize(count)
	_D.fill(FAR)
	_H = PackedFloat32Array()
	_H.resize(count)
	_E = PackedFloat32Array()
	_E.resize(count)
	_E.fill(-FAR)
	var reach := field_reach
	for line in lines:
		_stamp_line(line, reach)


func _stamp_line(line: Dictionary, reach: float) -> void:
	var pts: PackedVector3Array = line.pts
	# This street's own map, over the box around it.
	var lo := Vector2(FAR, FAR)
	var hi := Vector2(-FAR, -FAR)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	for bulb in line.bulbs:
		lo = Vector2(minf(lo.x, bulb.c.x - bulb.r), minf(lo.y, bulb.c.z - bulb.r))
		hi = Vector2(maxf(hi.x, bulb.c.x + bulb.r), maxf(hi.y, bulb.c.z + bulb.r))
	var x0 := maxi(0, floori((lo.x - reach - _ox) / RES))
	var z0 := maxi(0, floori((lo.y - reach - _oz) / RES))
	var x1 := mini(_nx - 1, ceili((hi.x + reach - _ox) / RES))
	var z1 := mini(_nz - 1, ceili((hi.y + reach - _oz) / RES))
	var lw := x1 - x0 + 1
	var ld := z1 - z0 + 1
	var d2 := PackedFloat32Array()
	d2.resize(lw * ld)
	d2.fill(FAR)
	var hk := PackedFloat32Array()
	hk.resize(lw * ld)
	var reach2 := reach * reach
	var cuts: Array = line.get("cuts", [])
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var aby := b.y - a.y
		var len2 := maxf(abx * abx + abz * abz, 0.0001)
		var sx0 := maxi(x0, floori((minf(a.x, b.x) - reach - _ox) / RES))
		var sx1 := mini(x1, ceili((maxf(a.x, b.x) + reach - _ox) / RES))
		var sz0 := maxi(z0, floori((minf(a.z, b.z) - reach - _oz) / RES))
		var sz1 := mini(z1, ceili((maxf(a.z, b.z) + reach - _oz) / RES))
		for z in range(sz0, sz1 + 1):
			var pz := _oz + z * RES
			var row := (z - z0) * lw - x0
			for x in range(sx0, sx1 + 1):
				var px := _ox + x * RES
				if not cuts.is_empty() and _past_cut(cuts, px, pz):
					continue
				var t := clampf(((px - a.x) * abx + (pz - a.z) * abz) / len2, 0.0, 1.0)
				var dx := px - a.x - abx * t
				var dz := pz - a.z - abz * t
				var dd := dx * dx + dz * dz
				var j := row + x
				if dd < d2[j] and dd < reach2:
					d2[j] = dd
					hk[j] = a.y + aby * t
	for j in d2.size():
		if d2[j] < FAR:
			d2[j] = sqrt(d2[j])
	# Cul-de-sacs: a circle, blended into the street so it flares out smoothly.
	for bulb in line.bulbs:
		var c: Vector3 = bulb.c
		var r: float = bulb.r
		var island: float = bulb.island
		var bx0 := maxi(x0, floori((c.x - r - reach - _ox) / RES))
		var bx1 := mini(x1, ceili((c.x + r + reach - _ox) / RES))
		var bz0 := maxi(z0, floori((c.z - r - reach - _oz) / RES))
		var bz1 := mini(z1, ceili((c.z + r + reach - _oz) / RES))
		for z in range(bz0, bz1 + 1):
			var pz := _oz + z * RES
			for x in range(bx0, bx1 + 1):
				var px := _ox + x * RES
				var dist := Vector2(px - c.x, pz - c.z).length()
				var db := dist - (r - ROAD)
				var j := (z - z0) * lw + (x - x0)
				var mixed := _smin(db, d2[j], 5.0)
				if mixed < d2[j]:
					var w := clampf(0.5 + 0.5 * (d2[j] - db) / 5.0, 0.0, 1.0)
					hk[j] = lerpf(hk[j], c.y, w) if d2[j] < FAR else c.y
					d2[j] = mixed
				if island > 0.0:
					var gi := z * _nx + x
					_E[gi] = maxf(_E[gi], island - dist)
	# Blend into the whole map (rounded corners where streets meet).
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var j := (z - z0) * lw + (x - x0)
			var dk := d2[j]
			if dk >= FAR:
				continue
			var gi := z * _nx + x
			var dg := _D[gi]
			if dg >= FAR:
				_D[gi] = dk
				_H[gi] = hk[j]
				continue
			var w := clampf(0.5 + 0.5 * (dg - dk) / CORNER, 0.0, 1.0)
			_D[gi] = lerpf(dg, dk, w) - CORNER * w * (1.0 - w)
			_H[gi] = lerpf(_H[gi], hk[j], w)


## True if a point is past an unfinished end of a street.
static func _past_cut(cuts: Array, px: float, pz: float) -> bool:
	for c in cuts:
		var e: Vector3 = c[0]
		var d: Vector3 = c[1]
		if (px - e.x) * d.x + (pz - e.z) * d.z > 0.0:
			return true
	return false


static func _smin(a: float, b: float, k: float) -> float:
	if b >= FAR:
		return a
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## Distance, road height and island value at a world point (x, y, z of the
## result), read from the map.
func _sample_field(wx: float, wz: float) -> Vector3:
	if _nx == 0:
		return Vector3(FAR, 0.0, -FAR)
	var gx := (wx - _ox) / RES
	var gz := (wz - _oz) / RES
	if gx < 0.0 or gz < 0.0 or gx >= _nx - 1 or gz >= _nz - 1:
		return Vector3(FAR, 0.0, -FAR)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var i := iz * _nx + ix
	var d := lerpf(lerpf(_D[i], _D[i + 1], fx), lerpf(_D[i + _nx], _D[i + _nx + 1], fx), fz)
	var h := lerpf(lerpf(_H[i], _H[i + 1], fx), lerpf(_H[i + _nx], _H[i + _nx + 1], fx), fz)
	var e := lerpf(lerpf(_E[i], _E[i + 1], fx), lerpf(_E[i + _nx], _E[i + _nx + 1], fx), fz)
	return Vector3(d, h, e)


# --- Meshes -----------------------------------------------------------------------

static func _region(d: float, e: float) -> int:
	if d <= ROAD:
		if e <= 0.0:
			return R_ASPHALT
		return R_ISLAND_CURB if e <= ISLAND_CURB else R_ISLAND
	if d <= CURB:
		return R_CURB
	if d <= STRIP:
		return R_GRASS
	if d <= WALK:
		return R_WALK
	return R_NONE


## The limits of a region: [d_min, d_max, e_min, e_max].
static func _limits(region: int) -> Array:
	match region:
		R_ASPHALT: return [-FAR, ROAD, -FAR, 0.0]
		R_ISLAND_CURB: return [-FAR, ROAD, 0.0, ISLAND_CURB]
		R_ISLAND: return [-FAR, ROAD, ISLAND_CURB, FAR]
		R_CURB: return [ROAD, CURB, -FAR, FAR]
		R_GRASS: return [CURB, STRIP, -FAR, FAR]
		R_WALK: return [STRIP, WALK, -FAR, FAR]
	return [0.0, 0.0, 0.0, 0.0]


static func _region_raise(region: int) -> float:
	return 0.0 if region == R_ASPHALT else RAISE


class _Chunk:
	var verts := []    # per surface: PackedVector3Array
	var normals := []  # per surface: PackedVector3Array
	var faces := PackedVector3Array()
	func _init() -> void:
		for i in StreetNetwork.SURFACES.size():
			verts.append(PackedVector3Array())
			normals.append(PackedVector3Array())


func _chunk_for(chunks: Dictionary, x: float, z: float) -> _Chunk:
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if not chunks.has(key):
		chunks[key] = _Chunk.new()
	return chunks[key]


func _build_meshes(b: StreetBake) -> void:
	var chunks := {}
	for z in _nz - 1:
		for x in _nx - 1:
			var i00 := z * _nx + x
			var i10 := i00 + 1
			var i01 := i00 + _nx
			var i11 := i01 + 1
			var dmin := minf(minf(_D[i00], _D[i10]), minf(_D[i01], _D[i11]))
			if dmin > WALK + 1.0:
				continue
			var px := _ox + x * RES
			var pz := _oz + z * RES
			var ch := _chunk_for(chunks, px + RES * 0.5, pz + RES * 0.5)
			# Same diagonal as the Terrain.
			var a := _vert(px, pz, i00)
			var bb := _vert(px + RES, pz, i10)
			var c := _vert(px + RES, pz + RES, i11)
			var d := _vert(px, pz + RES, i01)
			_collide(ch, a, bb, c)
			_collide(ch, a, c, d)
			if dmin <= WALK:
				_tri(ch, a, bb, c)
				_tri(ch, a, c, d)
	_add_joints(chunks)
	for key in chunks:
		var ch: _Chunk = chunks[key]
		var mesh := ArrayMesh.new()
		for si in SURFACES.size():
			var v: PackedVector3Array = ch.verts[si]
			if v.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = v
			arrays[Mesh.ARRAY_NORMAL] = ch.normals[si]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _material(SURFACES[si]))
			mesh.surface_set_name(mesh.get_surface_count() - 1, SURFACES[si])
		if mesh.get_surface_count() == 0:
			continue
		b.meshes.append(mesh)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(ch.faces)
		b.shapes.append(shape)


## A grid corner: x, z, distance, island, height.
func _vert(x: float, z: float, i: int) -> PackedFloat32Array:
	return PackedFloat32Array([x, z, _D[i], _E[i], _H[i]])


## What the bike (and people) ride on: like the street, but the curbs are
## little ramps so bikes bump up them instead of crashing.
func _collide(ch: _Chunk, a: PackedFloat32Array, b: PackedFloat32Array, c: PackedFloat32Array) -> void:
	ch.faces.append(Vector3(a[0], a[4] + _bump(a[2], a[3]), a[1]))
	ch.faces.append(Vector3(b[0], b[4] + _bump(b[2], b[3]), b[1]))
	ch.faces.append(Vector3(c[0], c[4] + _bump(c[2], c[3]), c[1]))


static func _bump(d: float, e: float) -> float:
	if d <= ROAD - 0.35:
		return RAISE * clampf(e / 0.6 + 0.3, 0.0, 1.0) if e > -0.2 else 0.0
	if d <= CURB:
		return RAISE * clampf((d - (ROAD - 0.35)) / 0.5, 0.0, 1.0)
	if d <= WALK:
		return RAISE
	return RAISE - minf((d - WALK) * 0.25, RAISE + 0.15)


func _tri(ch: _Chunk, a: PackedFloat32Array, b: PackedFloat32Array, c: PackedFloat32Array) -> void:
	var ra := _region(a[2], a[3])
	var rb := _region(b[2], b[3])
	var rc := _region(c[2], c[3])
	var pa := Vector3(a[0], a[4], a[1])
	var n := (Vector3(c[0], c[4], c[1]) - pa).cross(Vector3(b[0], b[4], b[1]) - pa).normalized()
	if ra == rb and rb == rc:
		if ra != R_NONE:
			_emit_poly(ch, PackedFloat32Array(a + b + c), ra, n)
	else:
		var poly := PackedFloat32Array(a + b + c)
		for region in [R_ASPHALT, R_CURB, R_GRASS, R_WALK, R_ISLAND_CURB, R_ISLAND]:
			var lim: Array = _limits(region)
			var p := poly
			if lim[0] > -FAR:
				p = _clip(p, 2, lim[0], true)
			if p.size() >= 15 and lim[1] < FAR:
				p = _clip(p, 2, lim[1], false)
			if p.size() >= 15 and lim[2] > -FAR:
				p = _clip(p, 3, lim[2], true)
			if p.size() >= 15 and lim[3] < FAR:
				p = _clip(p, 3, lim[3], false)
			if p.size() >= 15:
				_emit_poly(ch, p, region, n)
	# Upright faces: the curb, the sidewalk's outer edge, the island's curb.
	_edge(ch, a, b, c, 2, ROAD, 0.0, RAISE, -1.0, true)
	_edge(ch, a, b, c, 2, WALK, RAISE, -EDGE_DEPTH, 1.0, false)
	_edge(ch, a, b, c, 3, 0.0, 0.0, RAISE, -1.0, true)


## Keeps the part of a polygon (flat array, 5 numbers per corner) where
## field `f` is above (keep_above) or below `value`.
static func _clip(poly: PackedFloat32Array, f: int, value: float, keep_above: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := poly.size() / 5
	for i in n:
		var j := (i + 1) % n
		var vi := poly[i * 5 + f] - value
		var vj := poly[j * 5 + f] - value
		var in_i := vi >= 0.0 if keep_above else vi <= 0.0
		var in_j := vj >= 0.0 if keep_above else vj <= 0.0
		if in_i:
			out.append_array(poly.slice(i * 5, i * 5 + 5))
		if in_i != in_j:
			var t := vi / (vi - vj)
			for k in 5:
				out.append(lerpf(poly[i * 5 + k], poly[j * 5 + k], t))
	return out


func _emit_poly(ch: _Chunk, poly: PackedFloat32Array, region: int, n: Vector3) -> void:
	var si: int = SURFACES.find(REGION_MATERIAL[region])
	var v: PackedVector3Array = ch.verts[si]
	var nn: PackedVector3Array = ch.normals[si]
	var raise := _region_raise(region)
	var count := poly.size() / 5
	var p0 := Vector3(poly[0], poly[4] + raise, poly[1])
	for i in range(1, count - 1):
		v.append(p0)
		v.append(Vector3(poly[i * 5], poly[i * 5 + 4] + raise, poly[i * 5 + 1]))
		v.append(Vector3(poly[(i + 1) * 5], poly[(i + 1) * 5 + 4] + raise, poly[(i + 1) * 5 + 1]))
		nn.append(n)
		nn.append(n)
		nn.append(n)
	ch.verts[si] = v
	ch.normals[si] = nn


## An upright face where field `f` crosses `value` inside the triangle,
## from `bottom` to `top` above the road. It faces toward smaller field
## values when `toward` is -1, larger when 1.
func _edge(ch: _Chunk, a: PackedFloat32Array, b: PackedFloat32Array, c: PackedFloat32Array, f: int, value: float, top: float, bottom: float, toward: float, need_road: bool) -> void:
	var corners := [a, b, c]
	var hits: Array[PackedFloat32Array] = []
	var low: PackedFloat32Array
	for i in 3:
		var p: PackedFloat32Array = corners[i]
		var q: PackedFloat32Array = corners[(i + 1) % 3]
		var vp := p[f] - value
		var vq := q[f] - value
		if (vp < 0.0) != (vq < 0.0):
			var t := vp / (vp - vq)
			var hit := PackedFloat32Array()
			for k in 5:
				hit.append(lerpf(p[k], q[k], t))
			hits.append(hit)
		if vp < 0.0:
			low = p
	if hits.size() != 2:
		return
	var h0 := hits[0]
	var h1 := hits[1]
	if need_road and f == 3 and (h0[2] > ROAD or h1[2] > ROAD):
		return  # an island curb only inside the road
	if f == 2 and need_road and (h0[3] > 0.0 or h1[3] > 0.0):
		return
	var p0 := Vector3(h0[0], h0[4], h0[1])
	var p1 := Vector3(h1[0], h1[4], h1[1])
	var along := p1 - p0
	var side := Vector3(-along.z, 0.0, along.x).normalized()
	# Point the face toward the low corner (toward = -1) or away from it.
	var to_low := Vector3(low[0] - p0.x, 0.0, low[1] - p0.z)
	if side.dot(to_low) * -toward < 0.0:
		side = -side
	var si := SURFACES.find("SlabLight" if f == 3 or value == ROAD else "Concrete")
	var v: PackedVector3Array = ch.verts[si]
	var nn: PackedVector3Array = ch.normals[si]
	var a0 := p0 + Vector3.UP * bottom
	var a1 := p1 + Vector3.UP * bottom
	var b0 := p0 + Vector3.UP * top
	var b1 := p1 + Vector3.UP * top
	for tri in [[a0, b0, b1], [a0, b1, a1]]:
		var x: Vector3 = tri[0]
		var y: Vector3 = tri[1]
		var z: Vector3 = tri[2]
		if (y - x).cross(z - x).dot(side) > 0.0:
			var tmp := y
			y = z
			z = tmp
		v.append(x)
		v.append(y)
		v.append(z)
		nn.append(side)
		nn.append(side)
		nn.append(side)
	ch.verts[si] = v
	ch.normals[si] = nn


## Thin dark lines across the sidewalks every 1.6 m, like poured slabs.
func _add_joints(chunks: Dictionary) -> void:
	var si := SURFACES.find("SlabJoint")
	for line in lines:
		var pts: PackedVector3Array = line.pts
		var s: PackedFloat32Array = line.s
		var total: float = s[s.size() - 1]
		var at := 0.8
		var seg := 0
		while at < total:
			while seg < pts.size() - 2 and s[seg + 1] < at:
				seg += 1
			var t := (at - s[seg]) / maxf(s[seg + 1] - s[seg], 0.001)
			var c := pts[seg].lerp(pts[seg + 1], t)
			var dir := Vector3(pts[seg + 1].x - pts[seg].x, 0.0, pts[seg + 1].z - pts[seg].z).normalized()
			var side := Vector3(-dir.z, 0.0, dir.x)
			for sgn in [-1.0, 1.0]:
				_joint(chunks, si, c + side * sgn * (STRIP + 0.02), c + side * sgn * (WALK - 0.02), dir)
			at += 1.6
		for bulb in line.bulbs:
			var r: float = bulb.r + (STRIP - ROAD)
			var steps := int(TAU * r / 1.6)
			for k in steps:
				var ang := TAU * k / steps
				var out := Vector3(cos(ang), 0.0, sin(ang))
				var cc: Vector3 = bulb.c
				_joint(chunks, si, cc + out * r, cc + out * (bulb.r + WALK - ROAD - 0.02), Vector3(-out.z, 0.0, out.x))


func _joint(chunks: Dictionary, si: int, p_in: Vector3, p_out: Vector3, along: Vector3) -> void:
	var f_in := _sample_field(p_in.x, p_in.z)
	var f_out := _sample_field(p_out.x, p_out.z)
	# Only where this really is the sidewalk (not where streets meet).
	if absf(f_in.x - (STRIP + 0.02)) > 0.15 or absf(f_out.x - (WALK - 0.02)) > 0.15:
		return
	var w := along * 0.03
	var y_in := f_in.y + RAISE + 0.006
	var y_out := f_out.y + RAISE + 0.006
	var a := Vector3(p_in.x, y_in, p_in.z) - w
	var b := Vector3(p_in.x, y_in, p_in.z) + w
	var c := Vector3(p_out.x, y_out, p_out.z) + w
	var d := Vector3(p_out.x, y_out, p_out.z) - w
	var ch := _chunk_for(chunks, p_in.x, p_in.z)
	var v: PackedVector3Array = ch.verts[si]
	var nn: PackedVector3Array = ch.normals[si]
	for tri in [[a, b, c], [a, c, d]]:
		var x: Vector3 = tri[0]
		var y: Vector3 = tri[1]
		var z: Vector3 = tri[2]
		if (y - x).cross(z - x).y > 0.0:
			var tmp := y
			y = z
			z = tmp
		v.append(x)
		v.append(y)
		v.append(z)
		for k in 3:
			nn.append(Vector3.UP)
	ch.verts[si] = v
	ch.normals[si] = nn


static func _material(mat_name: String) -> Material:
	if _materials.is_empty():
		var scene: PackedScene = load("res://assets/road_straight.glb")
		if scene:
			var tile := scene.instantiate()
			for mi in tile.find_children("*", "MeshInstance3D", true, false):
				var mesh: Mesh = mi.mesh
				for s in mesh.get_surface_count():
					var m := mesh.surface_get_material(s)
					if m:
						_materials[m.resource_name] = m
			tile.free()
	if _materials.has(mat_name):
		return _materials[mat_name]
	var fallback := StandardMaterial3D.new()
	fallback.resource_name = mat_name
	_materials[mat_name] = fallback
	return fallback


# --- Showing what was built -----------------------------------------------------

func _show_bake() -> void:
	for n in _shown:
		if is_instance_valid(n):
			n.queue_free()
	_shown.clear()
	if bake == null:
		return
	for i in bake.meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "StreetMesh%d" % i
		mi.mesh = bake.meshes[i]
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi, false, Node.INTERNAL_MODE_FRONT)
		mi.global_transform = Transform3D.IDENTITY
		_shown.append(mi)
		if i < bake.shapes.size():
			var body := StaticBody3D.new()
			body.name = "StreetBody%d" % i
			body.top_level = true
			body.collision_layer = 1 | WALK_LAYER
			body.collision_mask = 0
			var col := CollisionShape3D.new()
			col.shape = bake.shapes[i]
			body.add_child(col)
			add_child(body, false, Node.INTERNAL_MODE_FRONT)
			body.global_transform = Transform3D.IDENTITY
			_shown.append(body)


# --- The ground -------------------------------------------------------------------

## Ground height from a list of terrain heights (like Terrain.height_at).
static func _ground(terrain: Terrain, heights: PackedFloat32Array, wx: float, wz: float) -> float:
	var origin := terrain.global_position if terrain.is_inside_tree() else terrain.position
	var g := terrain.grid_origin()
	var cs: float = terrain.cell_size
	var cells: Vector2i = terrain.cells
	var gx := clampf((wx - origin.x - g.x) / cs, 0.0, float(cells.x))
	var gz := clampf((wz - origin.z - g.y) / cs, 0.0, float(cells.y))
	var ix := mini(int(gx), cells.x - 1)
	var iz := mini(int(gz), cells.y - 1)
	var fx := gx - ix
	var fz := gz - iz
	var w := cells.x + 1
	var h00 := heights[iz * w + ix]
	var h10 := heights[iz * w + ix + 1]
	var h01 := heights[(iz + 1) * w + ix]
	var h11 := heights[(iz + 1) * w + ix + 1]
	var h: float
	if fx >= fz:
		h = h00 + fx * (h10 - h00) + fz * (h11 - h10)
	else:
		h = h00 + fz * (h01 - h00) + fx * (h11 - h01)
	return origin.y + h


## The ground with the streets cut in: a little lower than the road under
## the road, just under the grass strip and sidewalk, then back to the hills.
func _carve(terrain: Terrain, natural: PackedFloat32Array) -> PackedFloat32Array:
	var out := natural.duplicate()
	var origin := terrain.global_position if terrain.is_inside_tree() else terrain.position
	var g := terrain.grid_origin()
	var cs: float = terrain.cell_size
	var w: int = terrain.cells.x + 1
	var d: int = terrain.cells.y + 1
	for z in d:
		var wz := origin.z + g.y + z * cs
		if wz < _oz or wz > _oz + (_nz - 1) * RES:
			continue
		for x in w:
			var wx := origin.x + g.x + x * cs
			var f := _sample_field(wx, wz)
			if f.x >= WALK + BLEND:
				continue
			var i := z * w + x
			var nat := natural[i] + origin.y
			# Under the road and curb: below the road. Under the grass strip
			# and sidewalk: just under them, so there's no dip past the
			# sidewalk's edge. Then back to the hills.
			var h: float
			if f.x <= CURB + 0.45 and f.z <= 0.0:
				h = f.y - SINK
			elif f.x <= WALK and f.z <= 0.0:
				h = f.y + RAISE - UNDER
			else:
				h = lerpf(f.y + RAISE - 0.06, nat, smoothstep(WALK, WALK + BLEND, f.x))
			out[i] = h - origin.y
	fit_to_sidewalks(terrain, out)
	return out


## Keeps the ground just past the sidewalk from poking up through it, or
## dropping below its edge. The ground is a 2 m grid, so one of its
## triangles can reach from under the sidewalk out into the yard: this
## lowers (or raises) the yard's corner of it until the triangle crosses the
## sidewalk's edge where the edge can hide it.
func fit_to_sidewalks(terrain: Terrain, heights: PackedFloat32Array) -> void:
	if _nx == 0:
		return
	var origin := terrain.global_position if terrain.is_inside_tree() else terrain.position
	var g := terrain.grid_origin()
	var cs: float = terrain.cell_size
	var w: int = terrain.cells.x + 1
	var dd: int = terrain.cells.y + 1
	var reach := WALK + cs * 1.5
	# Neighbors along the ground's triangle edges (same diagonal as Terrain).
	var nbrs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]
	var fields := {}
	for z in dd:
		var wz := origin.z + g.y + z * cs
		if wz < _oz or wz > _oz + (_nz - 1) * RES:
			continue
		for x in w:
			var wx := origin.x + g.x + x * cs
			var f := _sample_field(wx, wz)
			if f.x <= WALK or f.x > reach:
				continue
			var i := z * w + x
			var hb := heights[i] + origin.y
			var top := 1.0e9
			var bottom := -1.0e9
			for nb: Vector2i in nbrs:
				var nx: int = x + nb.x
				var nz: int = z + nb.y
				if nx < 0 or nz < 0 or nx >= w or nz >= dd:
					continue
				var j := nz * w + nx
				var fa: Vector3
				if fields.has(j):
					fa = fields[j]
				else:
					fa = _sample_field(origin.x + g.x + nx * cs, origin.z + g.y + nz * cs)
					fields[j] = fa
				if fa.x > WALK or fa.z > 0.0:
					continue
				var ha := heights[j] + origin.y
				var t := (WALK - fa.x) / maxf(f.x - fa.x, 0.001)
				if t <= 0.001:
					continue
				var road := lerpf(fa.y, f.y, t)
				# Where this edge crosses the sidewalk's edge, stay between
				# the top of the sidewalk and the bottom of its edge.
				top = minf(top, ha + (road + RAISE - 0.03 - ha) / t)
				bottom = maxf(bottom, ha + (road - EDGE_DEPTH + 0.05 - ha) / t)
			if top < 1.0e8:
				hb = minf(hb, top)
			if bottom > -1.0e8:
				hb = maxf(hb, bottom)
			heights[i] = hb - origin.y
