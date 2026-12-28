class_name HouseModel
extends RefCounted
## What a house model looks like to someone who wants to put things on it:
## where its windows are, the free spots on its porch, its chimney top, its
## garage door and its lawn. Worked out once from the model's shapes (by
## material name) and shared by every copy of that house, so new house models
## work without extra setup.
##
## All positions are in the house's own space (the 1.3x size included): +Z is
## the front, y 0 is the ground.

## Windows: [center, outward direction, right direction, half width, half height].
var windows: Array = []
## Front door box, or null.
var door: Variant = null
## Porch floor height (at the front door).
var floor_y := 0.0
## Free spots for a porch swing and for a chair (standing there facing out).
var swing_spots: Array[Vector3] = []
var chair_spots: Array[Vector3] = []
## Where to hang a wind chime (from the porch ceiling), or null.
var chime: Variant = null
## Where a flag pole can go on a porch post, or null.
var flag: Variant = null
## Middle of the chimney's top, or null.
var chimney: Variant = null
## The garage door opening (thin box), or null.
var garage: Variant = null
## Driveway and front walk: how far they reach from side to side (x from, x to).
var paths: Array[Vector2] = []
## Front edge of the house (z), half width and the driveway (box or null).
var front := 0.0
var half_width := 5.0
var drive: Variant = null
## Houses with a raised front yard: how high the lawn is (0 = no raised yard).
var lawn_y := 0.0

static var _known := {}

var _tris: Array = []  # near the porch: [a, b, c, flat?]


static func of(path: String) -> HouseModel:
	if not _known.has(path):
		var hm := HouseModel.new()
		hm._read(path)
		hm._tris.clear()
		_known[path] = hm
	return _known[path]


func _read(path: String) -> void:
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var col := inst.get_node_or_null("Collision") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var size: Vector3 = (col.shape as BoxShape3D).size
		front = col.position.z + size.z * 0.5
		half_width = size.x * 0.5
	var by_mat := {}  # lower-case material name -> triangle corners
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf := LifeKit.to_root(mi, inst)
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			var key := mat.resource_name.to_lower() if mat != null else ""
			var arrays := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var out: PackedVector3Array = by_mat.get(key, PackedVector3Array())
			if idx == null or idx.is_empty():
				for p in v:
					out.append(xf * p)
			else:
				for i in idx:
					out.append(xf * v[i])
			by_mat[key] = out
	inst.free()
	_read_garage(by_mat)
	_read_windows(by_mat)
	_read_chimney(by_mat)
	_read_ground(by_mat)
	_read_porch(by_mat)


## Splits triangles into the separate shapes they make (touching corners).
static func _shapes(tris: PackedVector3Array) -> Array[AABB]:
	var ids := {}
	var parent: Array[int] = []
	var boxes: Array[AABB] = []
	var find := func(i: int) -> int:
		while parent[i] != i:
			i = parent[i]
		return i
	for t in range(0, tris.size(), 3):
		var roots: Array[int] = []
		for k in 3:
			var p := tris[t + k]
			var key := p.snappedf(0.002)
			if not ids.has(key):
				ids[key] = parent.size()
				parent.append(parent.size())
				boxes.append(AABB(p, Vector3.ZERO))
			roots.append(find.call(ids[key]))
		for k in [1, 2]:
			var a: int = find.call(roots[0])
			var b: int = find.call(roots[k])
			if a != b:
				parent[b] = a
				boxes[a] = boxes[a].merge(boxes[b])
	var out: Array[AABB] = []
	for i in parent.size():
		if parent[i] == i:
			out.append(boxes[i])
	return out


func _read_garage(by_mat: Dictionary) -> void:
	var best := 0.0
	for key: String in by_mat:
		if not key.contains("garagedoor"):
			continue
		for box in _shapes(by_mat[key]):
			var area := box.size.x * box.size.y
			if box.size.z > 0.6 or box.position.y > 0.8 or box.size.x < 2.6 or box.size.y < 2.0 or box.size.y > 4.0:
				continue
			if box.end.z > 0.0 and area > best:
				best = area
				garage = box


func _read_windows(by_mat: Dictionary) -> void:
	var middle := AABB()
	var first := true
	var boxes := _shapes(by_mat.get("windowglass", PackedVector3Array()))
	for box in boxes:
		middle = box if first else middle.merge(box)
		first = false
	var c := middle.get_center()
	for box in boxes:
		var s := box.size
		if garage != null and (garage as AABB).grow(0.25).has_point(box.get_center()):
			continue  # the little windows in the garage door
		if s.y < 0.45:
			continue
		var mid := box.get_center()
		if s.z <= s.x:
			var side := 1.0 if mid.z > c.z else -1.0
			# A window in a wall that isn't the outermost one still faces the way it is nearest to.
			windows.append([Vector3(mid.x, mid.y, box.end.z + 0.012 if side > 0.0 else box.position.z - 0.012),
				Vector3(0, 0, side), Vector3(side, 0, 0), s.x * 0.5, s.y * 0.5])
		else:
			var side := 1.0 if mid.x > c.x else -1.0
			windows.append([Vector3(box.end.x + 0.012 if side > 0.0 else box.position.x - 0.012, mid.y, mid.z),
				Vector3(side, 0, 0), Vector3(0, 0, -side), s.z * 0.5, s.y * 0.5])


func _read_chimney(by_mat: Dictionary) -> void:
	var top := 5.0
	for box in _shapes(by_mat.get("stonecap", PackedVector3Array())):
		if box.end.y > top and box.size.x < 3.0:
			top = box.end.y
			chimney = Vector3(box.get_center().x, box.end.y, box.get_center().z)


func _read_ground(by_mat: Dictionary) -> void:
	var lawn: PackedVector3Array = by_mat.get("lawnraised", PackedVector3Array())
	for t in range(0, lawn.size(), 3):
		var a := lawn[t]
		var n := (lawn[t + 1] - a).cross(lawn[t + 2] - a).normalized()
		if absf(n.y) > 0.9 and minf(a.z, minf(lawn[t + 1].z, lawn[t + 2].z)) > 2.0 and a.y < 2.0:
			lawn_y = maxf(lawn_y, a.y)
	drive = _flat_box(by_mat.get("drivewayconcrete", PackedVector3Array()), -100.0)
	for key in ["drivewayconcrete", "concrete"]:
		for box in _shapes(by_mat.get(key, PackedVector3Array())):
			if box.position.y < 0.6 and box.end.z > front - 0.4:
				paths.append(Vector2(box.position.x, box.end.x))


static func _flat_box(tris: PackedVector3Array, past_z: float) -> Variant:
	var out: Variant = null
	for p in tris:
		if p.y < 0.8 and p.z > past_z:
			out = AABB(p, Vector3.ZERO) if out == null else (out as AABB).expand(p)
	return out


# --- The porch ---------------------------------------------------------------------

func _read_porch(by_mat: Dictionary) -> void:
	# The front door: the door shape furthest forward.
	for key: String in by_mat:
		if not key.contains("door") or key.contains("garage"):
			continue
		for box in _shapes(by_mat[key]):
			if box.size.y < 1.5 or box.position.z < 0.0:
				continue
			if door == null or box.end.z > (door as AABB).end.z:
				door = box
	if door == null:
		return
	var d: AABB = door
	floor_y = d.position.y
	var ceiling: PackedVector3Array = by_mat.get("porchceiling", PackedVector3Array())
	if ceiling.is_empty():
		return
	var roof := AABB(ceiling[0], Vector3.ZERO)
	for p in ceiling:
		roof = roof.expand(p)
	# Only the shapes around the porch matter from here on.
	var area := AABB(Vector3(roof.position.x, floor_y - 0.3, roof.position.z), Vector3(roof.size.x, 3.0, roof.size.z)).grow(0.5)
	var floor_top := -1.0e9
	for key: String in by_mat:
		var tris: PackedVector3Array = by_mat[key]
		for t in range(0, tris.size(), 3):
			var a := tris[t]
			var b := tris[t + 1]
			var c := tris[t + 2]
			var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
			if not area.intersects(box):
				continue
			var flat := box.size.y < 0.02
			_tris.append([a, b, c, flat])
			# The floor is a big flat piece right under the door.
			if flat and box.size.x > 1.5 and box.size.z > 0.8 and absf(a.y - floor_y) < 0.3 and box.end.z > d.end.z + 0.5:
				floor_top = maxf(floor_top, a.y)
	if floor_top > -1.0e8:
		floor_y = floor_top
	var door_x := d.get_center().x
	var z := roof.position.z + 0.4
	while z < roof.end.z:
		var x := roof.position.x + 0.3
		while x < roof.end.x:
			var q := Vector3(x, floor_y, z)
			x += 0.3
			if absf(q.x - door_x) < d.size.x * 0.5 + 0.55:
				continue  # keep the way to the door clear
			if not _clear(q, Vector2(0.45, 0.5), 1.2):
				continue
			chair_spots.append(q)
			if absf(q.x - door_x) > d.size.x * 0.5 + 1.3 and _clear(q, Vector2(1.12, 0.55), 2.1):
				swing_spots.append(q)
		z += 0.25
	# Hang the chime near a front corner of the porch ceiling.
	var side := 1.0 if roof.end.x - door_x > door_x - roof.position.x else -1.0
	var edge := roof.end.x if side > 0.0 else roof.position.x
	chime = Vector3(edge - side * 0.75, roof.position.y, roof.end.z - 0.45)
	# A flag needs a post: look for the front of one at head height.
	for y in [floor_y + 2.1, floor_y + 1.8]:
		for k in 24:
			var fx := edge - side * (0.05 + 0.1 * k)
			var from := Vector3(fx, y, roof.end.z + 1.2)
			var hit := _front_hit(from, 2.0)
			if hit < 1.0e8 and hit > roof.end.z - 0.9:
				flag = Vector3(fx + side * -0.08, y, hit)
				return


## Flat floor under all of a box around q, and nothing standing in it.
func _clear(q: Vector3, half: Vector2, height: float) -> bool:
	for off in [Vector2(0, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p := Vector2(q.x + off.x * half.x, q.z + off.y * half.y)
		var ok := false
		for t in _tris:
			if t[3] and absf(t[0].y - q.y) < 0.05 and Geometry2D.point_is_inside_triangle(p,
					Vector2(t[0].x, t[0].z), Vector2(t[1].x, t[1].z), Vector2(t[2].x, t[2].z)):
				ok = true
				break
		if not ok:
			return false
	var room := AABB(Vector3(q.x - half.x, q.y + 0.06, q.z - half.y), Vector3(half.x * 2.0, height, half.y * 2.0))
	for t in _tris:
		if room.intersects(AABB(t[0], Vector3.ZERO).expand(t[1]).expand(t[2]).grow(0.001)):
			return false
	return true


## The z where a line going straight back from `from` first meets the house.
func _front_hit(from: Vector3, reach: float) -> float:
	var best := -1.0e9
	for t in _tris:
		var hit = Geometry3D.ray_intersects_triangle(from, Vector3.FORWARD, t[0], t[1], t[2])
		if hit != null and from.z - hit.z < reach:
			best = maxf(best, hit.z)
	return best if best > -1.0e8 else 1.0e9
