class_name RoadWidener
extends RefCounted
## Moves a level made with the old narrow roads (12 m tiles, a 6.2 m road)
## onto the wide roads (16 m tiles, a 10 m road with room for two cars to
## pass and one parked at the curb).
##
## RoadGrid runs this by itself the first time an old level is opened (in
## the editor or in the game), so old levels keep working. Save the level
## afterwards to keep the result.
##
## What it does:
##   * every road tile moves from its old 12 m cell to the same 16 m cell;
##   * everything near a road keeps its place on the road: something on the
##     sidewalk stays on the sidewalk, a mailbox in the grass strip stays in
##     the strip, a leaf drift in the gutter stays in the gutter, and so on;
##   * everything between roads spreads out to fill the bigger blocks;
##   * parked cars pull over to the curb;
##   * the hills are stretched to match, the ground is flattened again under
##     the roads and the houses, and everything sits back on the ground.

const Placement := preload("res://addons/neighborhood_builder/placement.gd")

const OLD_CELL := 12.0
const NEW_CELL := 16.0
const SCALE := NEW_CELL / OLD_CELL

## Across a road, from its middle out: where each part starts and ends on
## the old tiles and on the new ones (road, gutter, curb, grass strip,
## sidewalk). See tools/blender/bth_models/roads.py.
const OLD_BANDS := [0.0, 2.3, 3.1, 3.25, 4.45, 6.0]
const NEW_BANDS := [0.0, 4.2, 5.0, 5.15, 6.45, 8.0]

## A parked car's middle, measured from the road's middle: its side 0.2 m
## from the curb (the 1.3x cars are about 2.5 m wide).
const PARKED := 5.0 - 0.2 - 1.25
const VEHICLE_WORDS := ["car_", "wagon", "truck", "van_", "bus_"]

## Groups of pieces in a level (same names the Builder uses).
const FLAT_YARD_GROUPS := ["Houses", "Places"]


## Moves every piece in the level. grid is the level's RoadGrid.
static func widen(grid: Node3D) -> void:
	var level := grid.get_parent() as Node3D
	if level == null:
		return
	var tiles: Array[Node3D] = []
	for c in grid.get_children():
		if c is Node3D:
			tiles.append(c)
	if tiles.is_empty():
		return

	var to_grid := grid.global_transform.affine_inverse()
	var from_grid := grid.global_transform

	# The roads' middle lines, in the grid's own space. A straight piece
	# that runs north-south makes a line across X; one that runs east-west
	# makes a line across Z. Junctions make both.
	var xs := {}
	var zs := {}
	for t in tiles:
		var p := to_grid * t.global_position
		var dir := (to_grid.basis * t.global_transform.basis).z
		var straight := _file_of(t).contains("straight") or _file_of(t).contains("crosswalk")
		var along_z := absf(dir.z) >= absf(dir.x)
		if not straight or along_z:
			xs[snappedf(p.x, OLD_CELL)] = true
		if not straight or not along_z:
			zs[snappedf(p.z, OLD_CELL)] = true
	var map_x := _axis_map(xs.keys())
	var map_z := _axis_map(zs.keys())

	# Remember where everything stood on the old ground before changing it.
	var terrain := _find_terrain(level)
	var old_ground := _GroundSampler.new(terrain, tiles, OLD_CELL)
	var plan: Array = []  # [node, new global transform, old ground height]
	for group in level.get_children():
		if group == grid or not group is Node3D or group == terrain:
			continue
		if group.get_child_count() == 0 or not _is_piece_group(group):
			# A single node, such as the player or the sun.
			if group is Node3D and _moves_alone(group):
				plan.append(_plan_piece(group, map_x, map_z, to_grid, from_grid, old_ground))
			continue
		for c in group.get_children():
			if c is Node3D:
				plan.append(_plan_piece(c, map_x, map_z, to_grid, from_grid, old_ground))

	# Stretch the hills to match.
	if terrain:
		_stretch_terrain(terrain, map_x, map_z, to_grid, from_grid)

	# Roads: same cell, now 16 m. On hills they tilt to follow the ground.
	for t in tiles:
		var p := to_grid * t.global_position
		var cell := Vector3(roundf(p.x / OLD_CELL) * NEW_CELL, 0.0, roundf(p.z / OLD_CELL) * NEW_CELL)
		var cells := int(t.get_meta("footprint_cells", 1))
		if cells % 2 == 0:  # even pieces sit on cell corners
			cell = (p - Vector3.ONE * OLD_CELL * 0.5) / OLD_CELL * NEW_CELL + Vector3.ONE * NEW_CELL * 0.5
			cell.y = 0.0
		var world := from_grid * cell
		var yaw := _yaw_of(t.global_transform.basis)
		var kind := "straight" if _file_of(t).contains("straight") else "other"
		var xf := Placement.road_transform(kind, world, yaw, terrain, NEW_CELL * cells)
		if terrain:
			# The old ground was already sunk under the old tile; don't sink
			# the road along with it.
			xf.origin.y += Placement.ROAD_SINK
		t.global_transform = xf
	if terrain:
		for t in tiles:
			Placement.flatten_under_road(terrain, grid, t)

	# Houses first (they flatten their yards), then everything else.
	var new_ground := _GroundSampler.new(terrain, tiles, NEW_CELL)
	for pass_houses in [true, false]:
		for entry in plan:
			var node: Node3D = entry[0]
			var houses: bool = node.get_parent() and String(node.get_parent().name) in FLAT_YARD_GROUPS
			if houses != pass_houses:
				continue
			var xf: Transform3D = entry[1]
			xf.origin.y += new_ground.height(xf.origin) - float(entry[2])
			node.global_transform = xf
			if houses and terrain:
				Placement.flatten_under(terrain, grid, node)
				new_ground = _GroundSampler.new(terrain, tiles, NEW_CELL)


## Where a piece goes on the wide roads.
static func _plan_piece(node: Node3D, map_x: _AxisMap, map_z: _AxisMap, to_grid: Transform3D, from_grid: Transform3D, ground: _GroundSampler) -> Array:
	var xf := node.global_transform
	var p := to_grid * xf.origin
	var q := Vector3(map_x.forward(p.x), p.y, map_z.forward(p.z))
	if _is_vehicle(node):
		# Parked cars pull over to the curb on their side of the road.
		var dx := map_x.road_offset(p.x)
		var dz := map_z.road_offset(p.z)
		if dx != INF and absf(dx) < OLD_BANDS[2]:
			q.x = map_x.forward(p.x - dx) + signf(dx if dx != 0.0 else 1.0) * PARKED
		elif dz != INF and absf(dz) < OLD_BANDS[2]:
			q.z = map_z.forward(p.z - dz) + signf(dz if dz != 0.0 else 1.0) * PARKED
	var out := xf
	out.origin = from_grid * q
	return [node, out, ground.height(xf.origin)]


static func _is_piece_group(node: Node) -> bool:
	return node.get_script() == null and node.get_class() == "Node3D"


static func _moves_alone(node: Node3D) -> bool:
	return not node is Light3D


static func _is_vehicle(node: Node) -> bool:
	var f := _file_of(node)
	for w in VEHICLE_WORDS:
		if f.contains(w):
			return true
	return false


static func _file_of(node: Node) -> String:
	var path := node.scene_file_path
	return (path.get_file() if path != "" else String(node.name)).to_lower()


static func _find_terrain(level: Node) -> Node3D:
	for c in level.get_children():
		if c.has_method("height_at") and c.has_method("flatten_area"):
			return c
	return null


static func _yaw_of(b: Basis) -> float:
	var z := b.z
	return atan2(z.x, z.z)


# --- Stretching one axis -----------------------------------------------------

static func _axis_map(lines: Array) -> _AxisMap:
	lines.sort()
	var m := _AxisMap.new()
	m.lines = lines
	if lines.is_empty():
		return m
	var old_bp: Array[float] = []
	var new_bp: Array[float] = []
	for i in lines.size():
		var a: float = lines[i]
		var a2 := a * SCALE
		# The road's own bands, both sides.
		for k in range(OLD_BANDS.size() - 1, 0, -1):
			old_bp.append(a - OLD_BANDS[k])
			new_bp.append(a2 - NEW_BANDS[k])
		old_bp.append(a)
		new_bp.append(a2)
		for k in range(1, OLD_BANDS.size()):
			old_bp.append(a + OLD_BANDS[k])
			new_bp.append(a2 + NEW_BANDS[k])
	# Two roads side by side share an edge: drop the doubled points.
	var o2: Array[float] = []
	var n2: Array[float] = []
	for i in old_bp.size():
		if not o2.is_empty() and old_bp[i] <= o2[-1] + 0.0001:
			continue
		o2.append(old_bp[i])
		n2.append(new_bp[i])
	m.old_points = o2
	m.new_points = n2
	return m


class _AxisMap:
	extends RefCounted
	var lines: Array = []
	var old_points: Array[float] = []
	var new_points: Array[float] = []

	func forward(v: float) -> float:
		return _interp(v, old_points, new_points)

	func back(v: float) -> float:
		return _interp(v, new_points, old_points)

	## How far v is from the middle of the nearest road (old size), or INF
	## if it is not on a road.
	func road_offset(v: float) -> float:
		for a in lines:
			if absf(v - float(a)) <= OLD_BANDS[-1]:
				return v - float(a)
		return INF

	static func _interp(v: float, xs: Array[float], ys: Array[float]) -> float:
		if xs.is_empty():
			return v
		if v <= xs[0]:
			return ys[0] + (v - xs[0])
		if v >= xs[-1]:
			return ys[-1] + (v - xs[-1])
		var lo := 0
		var hi := xs.size() - 1
		while hi - lo > 1:
			var mid := (lo + hi) / 2
			if xs[mid] <= v:
				lo = mid
			else:
				hi = mid
		var t := (v - xs[lo]) / (xs[hi] - xs[lo])
		return lerpf(ys[lo], ys[hi], t)


# --- Ground -------------------------------------------------------------------

## Height of the ground (a road tile's top, or the hills) under a point.
class _GroundSampler:
	extends RefCounted
	var terrain: Node3D
	var half: float
	var tiles: Array = []  # [transform, cells]

	func _init(t: Node3D, road_tiles: Array[Node3D], cell: float) -> void:
		terrain = t
		half = cell * 0.5
		for r in road_tiles:
			tiles.append([r.global_transform, int(r.get_meta("footprint_cells", 1))])

	func height(p: Vector3) -> float:
		for t in tiles:
			var xf: Transform3D = t[0]
			var h := half * float(t[1])
			var local := xf.basis.inverse() * Vector3(p.x - xf.origin.x, 0.0, p.z - xf.origin.z)
			if absf(local.x) <= h and absf(local.z) <= h:
				var up := xf.basis.y.normalized()
				return xf.origin.y - (up.x * (p.x - xf.origin.x) + up.z * (p.z - xf.origin.z)) / up.y
		if terrain:
			return terrain.height_at(p)
		return 0.0


static func _stretch_terrain(terrain: Node3D, map_x: _AxisMap, map_z: _AxisMap, to_grid: Transform3D, from_grid: Transform3D) -> void:
	var cell: float = terrain.cell_size
	var cells: Vector2i = terrain.cells
	var old_heights: PackedFloat32Array = terrain.get_heights()
	var old_origin: Vector3 = terrain.global_position
	var g: Vector2 = terrain.grid_origin()
	# The old corners, moved.
	var c0 := to_grid * (old_origin + Vector3(g.x, 0.0, g.y))
	var c1 := to_grid * (old_origin + Vector3(-g.x, 0.0, -g.y))
	var n0 := Vector3(map_x.forward(c0.x), 0.0, map_z.forward(c0.z))
	var n1 := Vector3(map_x.forward(c1.x), 0.0, map_z.forward(c1.z))
	var new_cells := Vector2i(int(ceilf((n1.x - n0.x) / cell / 2.0)) * 2, int(ceilf((n1.z - n0.z) / cell / 2.0)) * 2)
	var center := from_grid * ((n0 + n1) * 0.5)
	center.y = old_origin.y
	var sampler := _OldTerrain.new(old_heights, cells, cell, old_origin)

	terrain.global_position = center
	terrain.cells = new_cells
	var w := new_cells.x + 1
	var out := PackedFloat32Array()
	out.resize(w * (new_cells.y + 1))
	var ng: Vector2 = terrain.grid_origin()
	for z in new_cells.y + 1:
		for x in w:
			var world := center + Vector3(ng.x + x * cell, 0.0, ng.y + z * cell)
			var p := to_grid * world
			var back := from_grid * Vector3(map_x.back(p.x), 0.0, map_z.back(p.z))
			out[z * w + x] = sampler.height(back) - center.y
	terrain.set_heights(out)


## Reads the hills as they were before stretching (same math as
## Terrain.height_at).
class _OldTerrain:
	extends RefCounted
	var heights: PackedFloat32Array
	var cells: Vector2i
	var cell: float
	var origin: Vector3

	func _init(h: PackedFloat32Array, c: Vector2i, size: float, o: Vector3) -> void:
		heights = h
		cells = c
		cell = size
		origin = o

	func height(p: Vector3) -> float:
		var g := Vector2(-cells.x * cell * 0.5, -cells.y * cell * 0.5)
		var gx := clampf((p.x - origin.x - g.x) / cell, 0.0, float(cells.x))
		var gz := clampf((p.z - origin.z - g.y) / cell, 0.0, float(cells.y))
		var ix := mini(int(gx), cells.x - 1)
		var iz := mini(int(gz), cells.y - 1)
		var fx := gx - ix
		var fz := gz - iz
		var w := cells.x + 1
		var h00 := heights[iz * w + ix]
		var h10 := heights[iz * w + ix + 1]
		var h01 := heights[(iz + 1) * w + ix]
		var h11 := heights[(iz + 1) * w + ix + 1]
		if fx >= fz:
			return origin.y + h00 + fx * (h10 - h00) + fz * (h11 - h10)
		return origin.y + h00 + fz * (h01 - h00) + fx * (h11 - h01)
