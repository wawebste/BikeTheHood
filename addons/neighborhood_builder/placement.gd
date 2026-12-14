@tool
extends RefCounted
## Where pieces go: road grid snapping, sitting on hills, tilting roads up
## slopes, and flattening the ground under roads and houses.
##
## Used by the Builder panel, and handy for scripts that build levels.

const Catalog := preload("catalog.gd")
const DEFAULT_CELL := 16.0
## Steepest a road tile tilts, in degrees.
const MAX_RAMP_DEG := 20.0
## How far flattened ground blends back into the hills.
const BLEND := 4.0
## Ground sits this far under road tiles so grass never pokes through.
const ROAD_SINK := 0.03


## The level's Terrain (hilly ground), or null if the ground is flat.
static func find_terrain(root: Node) -> Node3D:
	if root == null:
		return null
	for c in root.get_children():
		if c.has_method("height_at") and c.has_method("flatten_area"):
			return c
	return null


## The ground's height at a point: the hills, or the top of the grass strip
## or sidewalk where a street is (the hills sit under those).
static func ground_y(terrain: Node3D, world: Vector3) -> float:
	if terrain == null:
		return 0.0
	var y: float = terrain.height_at(world)
	var net := street_network(terrain)
	if net:
		net.ensure_field()
		if net.distance_at(world) <= StreetNetwork.WALK:
			y = maxf(y, net.surface_height_at(world))
	return y


## The StreetNetwork next to the Terrain, or null.
static func street_network(terrain: Node3D) -> StreetNetwork:
	var p := terrain.get_parent() if terrain else null
	if p == null:
		return null
	for c in p.get_children():
		if c is StreetNetwork:
			return c
	return null


static func cell_size(grid: Node3D) -> float:
	if grid and grid.get("cell_size") != null:
		return grid.get("cell_size")
	return DEFAULT_CELL


## Center of the road grid cell under a world point (height 0).
static func road_cell_center(grid: Node3D, footprint_cells: int, world_point: Vector3) -> Vector3:
	var gxf := grid.global_transform if grid and grid.is_inside_tree() else Transform3D.IDENTITY
	var cell := cell_size(grid)
	var p := gxf.affine_inverse() * world_point
	var offset := cell * 0.5 if footprint_cells % 2 == 0 else 0.0
	p = Vector3(
		roundf((p.x - offset) / cell) * cell + offset,
		0.0,
		roundf((p.z - offset) / cell) * cell + offset)
	var w := gxf * p
	return Vector3(w.x, 0.0, w.z)


## World transform for a road tile at a cell center: on the ground, and for
## straight pieces tilted to run up or down the slope.
static func road_transform(piece_name: String, center: Vector3, yaw: float, terrain: Node3D, length: float) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw)
	var y := ground_y(terrain, center)
	if terrain and piece_name.contains("straight"):
		var along := basis.z  # straight roads run along their own Z
		var h_plus := ground_y(terrain, center + along * length * 0.5)
		var h_minus := ground_y(terrain, center - along * length * 0.5)
		var limit := tan(deg_to_rad(MAX_RAMP_DEG)) * length
		var rise := clampf(h_plus - h_minus, -limit, limit)
		y = (h_plus + h_minus) * 0.5
		var z_axis := (along * length + Vector3.UP * rise).normalized()
		var x_axis := basis.x
		basis = Basis(x_axis, z_axis.cross(x_axis).normalized(), z_axis)
	return Transform3D(basis, Vector3(center.x, y, center.z))


## Footprints of the road tiles near a point, as [center, yaw, half].
static func road_footprints(grid: Node3D, near: Vector3, radius: float, skip: Node = null) -> Array:
	var out: Array = []
	if grid == null:
		return out
	var half := cell_size(grid) * 0.5
	for c in grid.get_children():
		if c == skip or not c is Node3D or not c.is_inside_tree():
			continue
		var p: Vector3 = c.global_position
		if Vector2(p.x - near.x, p.z - near.z).length() > radius:
			continue
		var cells := int(c.get_meta("footprint_cells", 1))
		out.append([p, _yaw_of(c.global_transform.basis), Vector2(half, half) * cells])
	return out


## Flattens the ground under a road tile (tilted to match it).
static func flatten_under_road(terrain: Node3D, grid: Node3D, road: Node3D) -> void:
	if terrain == null:
		return
	var xf := road.global_transform
	var cells := int(road.get_meta("footprint_cells", 1))
	var half := cell_size(grid) * 0.5 * cells
	var keep := road_footprints(grid, xf.origin, half * 4.0 + BLEND, road)
	terrain.flatten_area(xf.origin, _yaw_of(xf.basis), Vector2(half, half), BLEND, xf.basis.y, ROAD_SINK, keep)


## Makes a flat yard under a house (and anything else big and boxy).
static func flatten_under(terrain: Node3D, grid: Node3D, node: Node3D, extra: float = 1.0) -> void:
	if terrain == null:
		return
	# Box in the piece's own space (undo its own transform).
	var box := Catalog.compute_aabb(node, node.transform.affine_inverse())
	var xf := node.global_transform
	var yaw := _yaw_of(xf.basis)
	var s := xf.basis.get_scale()
	var center := xf * Vector3(box.get_center().x, 0.0, box.get_center().z)
	center.y = xf.origin.y
	var half := Vector2(box.size.x * 0.5 * s.x + extra, box.size.z * 0.5 * s.z + extra)
	var keep := road_footprints(grid, center, half.length() + BLEND + cell_size(grid))
	# Don't bend the yards of the houses next door either.
	var parent := node.get_parent()
	if parent:
		for other in parent.get_children():
			if other == node or not other is Node3D:
				continue
			var oxf: Transform3D = other.global_transform
			if Vector2(oxf.origin.x - center.x, oxf.origin.z - center.z).length() > half.length() * 2.0 + BLEND + 20.0:
				continue
			var obox := Catalog.compute_aabb(other, other.transform.affine_inverse())
			var os := oxf.basis.get_scale()
			var oc := oxf * Vector3(obox.get_center().x, 0.0, obox.get_center().z)
			keep.append([oc, _yaw_of(oxf.basis), Vector2(obox.size.x * 0.5 * os.x + extra, obox.size.z * 0.5 * os.z + extra)])
	terrain.flatten_area(center, yaw, half, BLEND, Vector3.UP, 0.0, keep)


## Puts an existing piece back on the ground after the hills changed.
## Returns its new local transform.
static func settled_transform(node: Node3D, category: String, terrain: Node3D, grid: Node3D) -> Transform3D:
	var parent := node.get_parent() as Node3D
	var parent_xf := parent.global_transform if parent else Transform3D.IDENTITY
	var xf := node.global_transform
	if category == "Roads":
		var kind := "straight" if _is_straight(node) else "other"
		var length := cell_size(grid) * int(node.get_meta("footprint_cells", 1))
		var world := road_transform(kind, Vector3(xf.origin.x, 0.0, xf.origin.z), _yaw_of(xf.basis), terrain, length)
		return parent_xf.affine_inverse() * world
	xf.origin.y = ground_y(terrain, xf.origin)
	return parent_xf.affine_inverse() * xf


static func _is_straight(node: Node) -> bool:
	var path := node.scene_file_path
	if path != "":
		return path.get_file().contains("straight")
	return String(node.name).contains("straight")


static func _yaw_of(b: Basis) -> float:
	var z := b.z
	return atan2(z.x, z.z)
