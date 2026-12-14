@tool
class_name TreeScatter
extends Node3D
## Lots of copies of one tree, drawn together in a few batches. Much cheaper
## than placing hundreds of separate trees, so it's what the woods around
## the edge of the neighborhood are made of.
##
## Pick the tree in `tree`. The spots are filled in by scripts that build
## levels (see tools/make_neighborhood.gd), with add_tree(). The trees have
## trunks you bump into, but squirrels don't climb them.

## The tree to copy (a props/ scene).
@export var tree: PackedScene:
	set(value):
		tree = value
		_queue_build()
## Trees are batched in squares this big, so only the nearby batches are drawn.
@export var batch_size := 96.0:
	set(value):
		batch_size = maxf(value, 16.0)
		_queue_build()
## Batches farther than this aren't drawn.
@export var draw_distance := 450.0:
	set(value):
		draw_distance = value
		_queue_build()
## Radius of each trunk (for bumping into), in meters. 0 = no bumping.
@export var trunk_radius := 0.35
## Every tree: x, y, z, turn (radians) and size, one after the other.
@export_storage var spots := PackedFloat32Array():
	set(value):
		spots = value
		_queue_build()

var _built: Array[Node] = []
var _queued := false


func _ready() -> void:
	_build()


func add_tree(pos: Vector3, yaw: float, size: float = 1.0) -> void:
	spots.append_array(PackedFloat32Array([pos.x, pos.y, pos.z, yaw, size]))
	_queue_build()


func tree_count() -> int:
	return spots.size() / 5


func _queue_build() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_build.call_deferred()


func _build() -> void:
	_queued = false
	for n in _built:
		if is_instance_valid(n):
			n.queue_free()
	_built.clear()
	if tree == null or spots.is_empty():
		return
	# One single-surface mesh per material, so each batch can be recolored
	# by the Season node like the separate trees are.
	var parts := []  # [mesh, transform in the tree's own space]
	var inst := tree.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != inst and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var single := ArrayMesh.new()
			single.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(s))
			single.surface_set_material(0, mesh.surface_get_material(s))
			parts.append([single, xf])
	inst.free()

	var batches := {}  # Vector2i -> Array of Transform3D
	for i in tree_count():
		var k := i * 5
		var pos := Vector3(spots[k], spots[k + 1], spots[k + 2])
		var xf := Transform3D(Basis(Vector3.UP, spots[k + 3]).scaled(Vector3.ONE * spots[k + 4]), pos)
		var key := Vector2i(floori(pos.x / batch_size), floori(pos.z / batch_size))
		if not batches.has(key):
			batches[key] = []
		batches[key].append(xf)

	for key in batches:
		var xfs: Array = batches[key]
		for part in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for j in xfs.size():
				mm.set_instance_transform(j, xfs[j] * part[1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = draw_distance
			mmi.visibility_range_end_margin = 20.0
			add_child(mmi, false, Node.INTERNAL_MODE_BACK)
			_built.append(mmi)

	if trunk_radius > 0.0:
		var body := StaticBody3D.new()
		body.collision_mask = 0
		var shape := CylinderShape3D.new()
		shape.radius = trunk_radius
		shape.height = 5.0
		for i in tree_count():
			var k := i * 5
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position = Vector3(spots[k], spots[k + 1] + 2.0, spots[k + 2])
			body.add_child(col)
		add_child(body, false, Node.INTERNAL_MODE_BACK)
		_built.append(body)
