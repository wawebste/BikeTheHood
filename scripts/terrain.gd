@tool
class_name Terrain
extends StaticBody3D
## Hilly ground for a neighborhood.
##
## The ground is a grid of points, each with its own height. Shape it with
## the Raise, Lower, Smooth and Flatten tools in the Builder panel. The
## heights are saved in the level, and the mesh and collision are rebuilt
## from them when the level loads.
##
## Grass turns to dirt where the ground gets steep.

const MAX_HEIGHT := 40.0
const GROUND_SHADER := preload("res://shaders/ground_grass.gdshader")

## How many squares across (x) and deep (z).
@export var cells := Vector2i(128, 128):
	set(value):
		var old := cells
		cells = Vector2i(maxi(value.x, 1), maxi(value.y, 1))
		_resize_heights(old)
		_queue_rebuild(true)

## Size of one square in meters.
@export var cell_size: float = 2.0:
	set(value):
		cell_size = maxf(value, 0.25)
		_queue_rebuild(true)

@export var grass_color := Color(0.42, 0.62, 0.3):
	set(value):
		grass_color = value
		_queue_rebuild(false)

@export var dirt_color := Color(0.58, 0.48, 0.33):
	set(value):
		dirt_color = value
		_queue_rebuild(false)

## Color of bare dirt: building sites, dirt roads and dug-up yards (see
## `bare`). sRGB, like the other colors here.
@export var bare_color := Color(0.55, 0.40, 0.26):
	set(value):
		bare_color = value
		_queue_rebuild(false)

## How bare (dug up, no grass) each grid point is, 0-255, packed small.
## Use get_bare()/set_bare(); the construction site's dirt roads and lots
## paint it.
@export_storage var bare_data := PackedByteArray()

## One height per grid point, row by row. Edit with the Builder tools.
@export_storage var heights := PackedFloat32Array():
	set(value):
		heights = value
		_queue_rebuild(true)

var _mesh_instance: MeshInstance3D
var _collision: CollisionShape3D
var _material: ShaderMaterial
var _rebuild_queued := false
var _collision_queued := false
var _bare := PackedByteArray()
var _bare_loaded := false


func _ready() -> void:
	_resize_heights(cells)
	rebuild(true)


## The ground's material (the YardLife node scatters fall leaves on it).
func ground_material() -> ShaderMaterial:
	_ensure_nodes()
	return _material


# --- Heights ----------------------------------------------------------------

func points_x() -> int:
	return cells.x + 1


func points_z() -> int:
	return cells.y + 1


## Corner of the grid in the terrain's own space (the terrain is centered on
## its position).
func grid_origin() -> Vector2:
	return Vector2(-cells.x * cell_size * 0.5, -cells.y * cell_size * 0.5)


func get_heights() -> PackedFloat32Array:
	return heights.duplicate()


func set_heights(values: PackedFloat32Array) -> void:
	heights = values.duplicate()


## Ground height (world space) under a world position. Matches the mesh
## and collision exactly.
func height_at(world_pos: Vector3) -> float:
	var origin := _origin()
	var g := grid_origin()
	var gx := clampf((world_pos.x - origin.x - g.x) / cell_size, 0.0, float(cells.x))
	var gz := clampf((world_pos.z - origin.z - g.y) / cell_size, 0.0, float(cells.y))
	var ix := mini(int(gx), cells.x - 1)
	var iz := mini(int(gz), cells.y - 1)
	var fx := gx - ix
	var fz := gz - iz
	var w := points_x()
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


## How bare each grid point is (0 grass, 255 bare dirt), one per height,
## or an empty array when nothing is bare. Change it and pass it back to
## set_bare().
func get_bare() -> PackedByteArray:
	if not _bare_loaded:
		_bare_loaded = true
		_bare = PackedByteArray()
		if not bare_data.is_empty():
			_bare = bare_data.decompress(heights.size(), FileAccess.COMPRESSION_DEFLATE)
	if _bare.size() != heights.size() and not _bare.is_empty():
		_bare = PackedByteArray()
	return _bare.duplicate()


func set_bare(values: PackedByteArray) -> void:
	_bare = values.duplicate()
	_bare_loaded = true
	var any := false
	for v in _bare:
		if v > 0:
			any = true
			break
	bare_data = _bare.compress(FileAccess.COMPRESSION_DEFLATE) if any else PackedByteArray()
	_queue_rebuild(false)


## Makes the ground bare dirt in a box (a building lot): `half` is the
## half-size, fading back to grass over `margin` meters, a little ragged.
func paint_bare_area(center: Vector3, yaw: float, half: Vector2, margin: float, amount := 1.0) -> void:
	var b := get_bare()
	if b.size() != heights.size():
		b.resize(heights.size())
	var origin := _origin()
	var g := grid_origin()
	var reach := half.length() + margin
	var x0 := maxi(0, floori((center.x - reach - origin.x - g.x) / cell_size))
	var x1 := mini(cells.x, ceili((center.x + reach - origin.x - g.x) / cell_size))
	var z0 := maxi(0, floori((center.z - reach - origin.z - g.y) / cell_size))
	var z1 := mini(cells.y, ceili((center.z + reach - origin.z - g.y) / cell_size))
	var inv := Basis(Vector3.UP, yaw).inverse()
	var w := points_x()
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var wx := origin.x + g.x + x * cell_size
			var wz := origin.z + g.y + z * cell_size
			var local := inv * Vector3(wx - center.x, 0.0, wz - center.z)
			var outside := Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.y, 0.0)).length()
			# Ragged edge: a little noise so it isn't a perfect box.
			outside += (sin(wx * 0.9 + wz * 0.4) + sin(wz * 1.3 - wx * 0.7)) * 0.6
			var v := clampf(1.0 - outside / maxf(margin, 0.01), 0.0, 1.0) * amount
			var i := z * w + x
			b[i] = maxi(b[i], int(v * 255.0))
	set_bare(b)


## Where a ray (from the camera) first touches the ground, or null.
func intersect_ray(from: Vector3, dir: Vector3, max_distance: float = 3000.0) -> Variant:
	dir = dir.normalized()
	var step := cell_size * 0.5
	var t := 0.0
	var prev_above := from.y - height_at(from)
	if prev_above < 0.0:
		return null
	while t < max_distance:
		var t_next := t + step
		var p := from + dir * t_next
		var above := p.y - height_at(p)
		if above <= 0.0:
			var lo := t
			var hi := t_next
			for i in 14:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y - height_at(q) > 0.0:
					lo = mid
				else:
					hi = mid
			var hit := from + dir * hi
			hit.y = height_at(hit)
			return hit
		t = t_next
		# Take bigger steps when far above the ground.
		step = maxf(cell_size * 0.5, above * 0.5)
	return null


# --- Shaping ----------------------------------------------------------------

## Shapes the ground in a circle. `mode` is "raise", "lower", "smooth" or
## "flatten". `amount` is meters for raise/lower and 0-1 for smooth/flatten.
## `target` is the height (world) that flatten moves toward.
func brush(world_center: Vector3, radius: float, mode: String, amount: float, target: float = 0.0) -> void:
	var origin := _origin()
	var g := grid_origin()
	var cx := (world_center.x - origin.x - g.x) / cell_size
	var cz := (world_center.z - origin.z - g.y) / cell_size
	var r := radius / cell_size
	var x0 := maxi(0, floori(cx - r))
	var x1 := mini(cells.x, ceili(cx + r))
	var z0 := maxi(0, floori(cz - r))
	var z1 := mini(cells.y, ceili(cz + r))
	var w := points_x()
	var src := heights  # copy-on-write: smoothing reads the old values
	var out := heights.duplicate()
	var local_target := target - origin.y
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x - cx, z - cz).length() / maxf(r, 0.001)
			if d >= 1.0:
				continue
			var f := (1.0 - d * d) * (1.0 - d * d)
			var i := z * w + x
			var h := src[i]
			match mode:
				"raise":
					h += amount * f
				"lower":
					h -= amount * f
				"smooth":
					var avg := (_h(src, x - 1, z) + _h(src, x + 1, z) + _h(src, x, z - 1) + _h(src, x, z + 1)) * 0.25
					h = lerpf(h, avg, clampf(amount * f, 0.0, 1.0))
				"flatten":
					h = lerpf(h, local_target, clampf(amount * f, 0.0, 1.0))
			out[i] = clampf(h, -MAX_HEIGHT, MAX_HEIGHT)
	heights = out


## Makes the ground match a flat (or tilted) slab, for road tiles and
## houses. `center` is the slab's middle (world), `yaw` its turn, `half` its
## half-size in meters, `up` the slab's up direction (tilted for ramps).
## The ground blends back to its old shape over `margin` meters. Inside
## the slab the ground is pushed `sink` meters lower, so it never pokes
## through a road. Points inside any area in `keep` (each an Array of
## [center, yaw, half]) are left alone, so one road doesn't bend the next.
func flatten_area(center: Vector3, yaw: float, half: Vector2, margin: float, up: Vector3 = Vector3.UP, sink: float = 0.0, keep: Array = []) -> void:
	var origin := _origin()
	var g := grid_origin()
	var reach := half.length() + margin
	var x0 := maxi(0, floori((center.x - reach - origin.x - g.x) / cell_size))
	var x1 := mini(cells.x, ceili((center.x + reach - origin.x - g.x) / cell_size))
	var z0 := maxi(0, floori((center.z - reach - origin.z - g.y) / cell_size))
	var z1 := mini(cells.y, ceili((center.z + reach - origin.z - g.y) / cell_size))
	var w := points_x()
	var out := heights.duplicate()
	var inv := Basis(Vector3.UP, yaw).inverse()
	up = up.normalized()
	if up.y < 0.2:
		up = Vector3.UP
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var wx := origin.x + g.x + x * cell_size
			var wz := origin.z + g.y + z * cell_size
			var local := inv * Vector3(wx - center.x, 0.0, wz - center.z)
			var ox := maxf(absf(local.x) - half.x, 0.0)
			var oz := maxf(absf(local.z) - half.y, 0.0)
			var outside := Vector2(ox, oz).length()
			if outside > margin + 0.001:
				continue
			var weight := 1.0
			var plane_h := center.y - (up.x * (wx - center.x) + up.z * (wz - center.z)) / up.y
			if outside > 0.001:
				if _inside_any(keep, wx, wz):
					continue
				weight = 1.0 - smoothstep(0.0, margin, outside)
			else:
				plane_h -= sink
			var i := z * w + x
			out[i] = lerpf(out[i], plane_h - origin.y, weight)
	heights = out


static func _inside_any(areas: Array, wx: float, wz: float) -> bool:
	for a in areas:
		var c: Vector3 = a[0]
		var local := Basis(Vector3.UP, a[1]).inverse() * Vector3(wx - c.x, 0.0, wz - c.z)
		var half: Vector2 = a[2]
		if absf(local.x) <= half.x + 0.001 and absf(local.z) <= half.y + 0.001:
			return true
	return false


func _h(src: PackedFloat32Array, x: int, z: int) -> float:
	x = clampi(x, 0, cells.x)
	z = clampi(z, 0, cells.y)
	return src[z * points_x() + x]


# --- Mesh and collision -----------------------------------------------------

func _queue_rebuild(with_collision: bool) -> void:
	_collision_queued = _collision_queued or with_collision
	if _rebuild_queued or not is_inside_tree():
		return
	_rebuild_queued = true
	_deferred_rebuild.call_deferred()


func _deferred_rebuild() -> void:
	if _rebuild_queued:
		rebuild(_collision_queued)


func rebuild(with_collision: bool = true) -> void:
	_rebuild_queued = false
	if with_collision:
		_collision_queued = false
	_resize_heights(cells)
	_ensure_nodes()
	var w := points_x()
	var d := points_z()
	var g := grid_origin()
	var count := w * d
	var bare := get_bare()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(count)
	normals.resize(count)
	colors.resize(count)
	for z in d:
		for x in w:
			var i := z * w + x
			verts[i] = Vector3(g.x + x * cell_size, heights[i], g.y + z * cell_size)
			var n := Vector3(
				_h(heights, x - 1, z) - _h(heights, x + 1, z),
				2.0 * cell_size,
				_h(heights, x, z - 1) - _h(heights, x, z + 1)).normalized()
			normals[i] = n
			var steep := clampf((1.0 - n.y - 0.06) * 8.0, 0.0, 1.0)
			var c := grass_color.lerp(dirt_color, steep)
			# Alpha says how grassy it is (the ground shader leaves the grass
			# patterns off bare dirt).
			c.a = 1.0
			if bare.size() == count and bare[i] > 0:
				var b := bare[i] / 255.0
				c = c.lerp(bare_color, b)
				c.a = 1.0 - b
			colors[i] = c
	var indices := PackedInt32Array()
	indices.resize(cells.x * cells.y * 6)
	var k := 0
	for z in cells.y:
		for x in cells.x:
			var i00 := z * w + x
			var i10 := i00 + 1
			var i01 := i00 + w
			var i11 := i01 + 1
			# Same diagonal as height_at() so the bike rides on what you see.
			indices[k] = i00
			indices[k + 1] = i10
			indices[k + 2] = i11
			indices[k + 3] = i00
			indices[k + 4] = i11
			indices[k + 5] = i01
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material)
	_mesh_instance.mesh = mesh

	if with_collision:
		var faces := PackedVector3Array()
		faces.resize(indices.size())
		for j in indices.size():
			faces[j] = verts[indices[j]]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		_collision.shape = shape


func _ensure_nodes() -> void:
	if _material == null:
		# Grass with patches, clumps and fall leaves (shaders/ground_grass.gdshader).
		# The grass and dirt colors come from the vertex colors (sRGB, so the
		# grass looks like the color picked in the Inspector).
		_material = ShaderMaterial.new()
		_material.shader = GROUND_SHADER
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "Mesh"
		add_child(_mesh_instance, false, Node.INTERNAL_MODE_FRONT)
	if _collision == null:
		_collision = CollisionShape3D.new()
		_collision.name = "Collision"
		add_child(_collision, false, Node.INTERNAL_MODE_FRONT)


func _resize_heights(old_cells: Vector2i) -> void:
	var w := cells.x + 1
	var d := cells.y + 1
	if heights.size() == w * d:
		return
	var out := PackedFloat32Array()
	out.resize(w * d)
	var ow := old_cells.x + 1
	var od := old_cells.y + 1
	if heights.size() == ow * od:
		for z in mini(d, od):
			for x in mini(w, ow):
				out[z * w + x] = heights[z * ow + x]
	heights = out


func _origin() -> Vector3:
	return global_position if is_inside_tree() else position
