class_name StreetMap
extends RefCounted
## The streets as lines: how far a point is from the nearest one, what it's
## called, and the shortest way to ride from one place to another. Works for
## the curvy streets and for the old road tiles.

## Streets: { name, pts (PackedVector3Array) }.
var lines: Array[Dictionary] = []
## Round ends of dead-end streets: [middle, radius].
var bulbs: Array = []
## Dirt roads and trails: PackedVector3Array (only drawn on the map).
var trails: Array[PackedVector3Array] = []

## Points along a street are this far apart (m).
const STEP := 4.0
## Streets whose ends come this close to another street join it (m).
const JOIN := 9.0

const CELL := 24.0

var _graph := AStar3D.new()
var _cells := {}  # Vector2i -> Array of Vector2i(line, point): pieces of street


static func of(level: Node) -> StreetMap:
	var map := StreetMap.new()
	map._read(level)
	map._join()
	return map


func _read(level: Node) -> void:
	for n in level.find_children("*", "Node3D", true, false):
		if n is Street:
			var line: PackedVector3Array = n.centerline(STEP)
			if line.size() < 2:
				continue
			lines.append({"name": String(n.name).capitalize(), "pts": line})
			var last := line.size() - 1
			if n.start_end == Street.End.CUL_DE_SAC:
				bulbs.append(_bulb(line[0], line[1], n.culdesac_radius))
			if n.finish_end == Street.End.CUL_DE_SAC:
				bulbs.append(_bulb(line[last], line[last - 1], n.culdesac_radius))
		elif n is RoadGrid:
			_read_tiles(n)
		elif n is Path3D and (n is DirtRoad or n.name == "Trail") and n.curve != null:
			var line := PackedVector3Array()
			for p in n.curve.get_baked_points():
				line.append(n.global_transform * p)
			if line.size() > 1:
				trails.append(line)


## Same place as StreetNetwork puts it: a little past the end.
func _bulb(end: Vector3, before: Vector3, radius: float) -> Array:
	var way := end - before
	way.y = 0.0
	return [end + way.normalized() * (radius - StreetNetwork.ROAD) * 0.5, radius]


## Road tiles: a line from the middle of each tile to every side it opens to.
func _read_tiles(grid: RoadGrid) -> void:
	for tile in grid.get_children():
		var file := String(tile.scene_file_path).get_file().get_basename()
		var ways: Array[Vector3] = []
		match file:
			"road_straight", "road_crosswalk":
				ways = [Vector3.BACK, Vector3.FORWARD]
			"road_corner":
				ways = [Vector3.BACK, Vector3.RIGHT]
			"road_t_junction":
				ways = [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT]
			"road_cross":
				ways = [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]
		var xf := Transform3D((tile as Node3D).global_basis.orthonormalized(), (tile as Node3D).global_position)
		for way in ways:
			var line := PackedVector3Array([xf.origin, xf * (way * grid.cell_size * 0.25), xf * (way * grid.cell_size * 0.5)])
			lines.append({"name": "Main Street", "pts": line})


func _join() -> void:
	var starts: Array[int] = []
	for line in lines:
		starts.append(_graph.get_point_count())
		var pts: PackedVector3Array = line.pts
		for i in pts.size():
			var id := _graph.get_point_count()
			_graph.add_point(id, pts[i])
			if i > 0:
				_graph.connect_points(id - 1, id)
				var cell := _cell(pts[i - 1])
				if not _cells.has(cell):
					_cells[cell] = []
				_cells[cell].append(Vector2i(starts.size() - 1, i - 1))
	for li in lines.size():
		var count: int = lines[li].pts.size()
		for at in [0, count - 1]:
			var id: int = starts[li] + at
			var p := _graph.get_point_position(id)
			for lj in lines.size():
				var best := -1
				var near := JOIN
				for k in lines[lj].pts.size():
					# A loop's two ends meet, but don't join a street to its own next point.
					if lj == li and absi(k - at) < 4:
						continue
					var d := _flat(p, lines[lj].pts[k])
					if d < near:
						near = d
						best = starts[lj] + k
				if best >= 0:
					_graph.connect_points(id, best)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The nearest street: { line (index), along (m from its start), distance,
## point, side (+1 left of the way it goes, -1 right) }, or {} without streets.
func nearest(p: Vector3) -> Dictionary:
	var best := {}
	var cell := _cell(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for piece: Vector2i in _cells.get(cell + Vector2i(dx, dz), []):
				_closer(p, piece, best)
	if best.is_empty() or best.distance > CELL:
		# Nothing close by: look at every street.
		for pieces: Array in _cells.values():
			for piece: Vector2i in pieces:
				_closer(p, piece, best)
	return best


## Is one piece of a street (line, point) nearer than the best so far?
func _closer(p: Vector3, piece: Vector2i, best: Dictionary) -> void:
	var q := Vector2(p.x, p.z)
	var pts: PackedVector3Array = lines[piece.x].pts
	var i := piece.y
	var a := Vector2(pts[i].x, pts[i].z)
	var b := Vector2(pts[i + 1].x, pts[i + 1].z)
	var at := Geometry2D.get_closest_point_to_segment(q, a, b)
	var d := q.distance_to(at)
	if not best.is_empty() and d >= best.distance:
		return
	var part := a.distance_to(at) / maxf(a.distance_to(b), 0.001)
	best.line = piece.x
	best.along = i * a.distance_to(b) + a.distance_to(at)
	best.distance = d
	best.point = pts[i].lerp(pts[i + 1], part)
	best.side = 1 if (b - a).cross(q - a) < 0.0 else -1


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


## How far a point is from the middle of a street, counting a cul-de-sac's
## round end as street.
func distance(p: Vector3) -> float:
	var near := nearest(p)
	var best: float = near.distance if not near.is_empty() else 1.0e6
	for b in bulbs:
		best = minf(best, maxf(_flat(p, b[0]) - (float(b[1]) - StreetNetwork.ROAD), 0.0))
	return best


## The way to ride between two places, along the streets.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	if _graph.get_point_count() > 0:
		var way := _graph.get_point_path(_graph.get_closest_point(from), _graph.get_closest_point(to))
		# Don't ride back to a point just to pass it again.
		var first := 0
		if way.size() > 1 and from.distance_to(way[1]) < way[0].distance_to(way[1]):
			first = 1
		var last := way.size()
		if way.size() - first > 1 and to.distance_to(way[last - 2]) < way[last - 1].distance_to(way[last - 2]):
			last -= 1
		out.append_array(way.slice(first, last))
	out.append(to)
	return out


func route_length(from: Vector3, to: Vector3) -> float:
	var way := route(from, to)
	var total := 0.0
	for i in way.size() - 1:
		total += _flat(way[i], way[i + 1])
	return total
