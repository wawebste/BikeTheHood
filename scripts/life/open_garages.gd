class_name OpenGarages
extends Node3D
## Some garage doors stand open, so you can see the bikes, tools and boxes
## inside (assets/garage_inside.glb).
##
## The house models have a flat garage door. For the houses picked here, the
## door is cut out of a copy of the house's shape while the game runs, and
## the room is fitted in behind the hole. The house stays solid.

const ROOM := "res://assets/garage_inside.glb"
## The doorway in the room model, and how far back the room goes.
const DOORWAY := Vector2(3.1, 2.25)
const DEPTH := 3.4
const HOUSES := 0.3

static var _cut := {}  # original mesh + house path -> mesh with a hole

var life: NeighborhoodLife


func _ready() -> void:
	life = get_parent()
	name = "OpenGarages"
	var room := LifeKit.mesh_of(ROOM, Vector3.RIGHT, 0.22)
	for h in life.houses:
		var hm: HouseModel = h.model
		if hm.garage == null or life.roll(h, 61) > (0.6 if h.near < 100.0 else HOUSES):
			continue
		var door: AABB = hm.garage
		var hole := AABB(Vector3(door.position.x + 0.02, door.position.y - 0.02, door.position.z - DEPTH),
			Vector3(door.size.x - 0.04, door.size.y, door.size.z + DEPTH + 0.25))
		_open(h.node, hole)
		var mi := MeshInstance3D.new()
		mi.mesh = room
		mi.visibility_range_end = 120.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var fit := Vector3(door.size.x / DOORWAY.x, door.size.y / DOORWAY.y, 1.0)
		mi.global_transform = h.node.global_transform * Transform3D(Basis.from_scale(fit),
			Vector3(door.get_center().x, door.position.y - 0.01, door.end.z - 0.02))


func _open(house: Node3D, hole: AABB) -> void:
	for mi: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf := LifeKit.to_root(mi, house)
		if not (xf * mi.mesh.get_aabb()).intersects(hole):
			continue
		var key := "%s|%s|%d" % [house.scene_file_path, mi.name, mi.mesh.get_instance_id()]
		if not _cut.has(key):
			_cut[key] = _with_hole(mi.mesh, xf, hole)
		mi.mesh = _cut[key]
		if life.season != null:
			life.season._apply(mi)  # the season's colors belong to the old shape


static func _with_hole(mesh: Mesh, xf: Transform3D, hole: AABB) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx == null or idx.is_empty():
			idx = PackedInt32Array(range(v.size()))
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var back := xf.affine_inverse()
		for t in range(0, idx.size(), 3):
			var poly := PackedVector3Array([xf * v[idx[t]], xf * v[idx[t + 1]], xf * v[idx[t + 2]]])
			var box := AABB(poly[0], Vector3.ZERO).expand(poly[1]).expand(poly[2])
			if not box.intersects(hole.grow(0.001)):
				for k in 3:
					nv.append(v[idx[t + k]])
					nn.append(n[idx[t + k]])
				continue
			# Everything outside each side of the hole stays; what's left in
			# the end is inside it and goes.
			for side in 6:
				var axis := side / 2
				var high := side % 2 == 1
				var edge: float = hole.end[axis] if high else hole.position[axis]
				var keep := _side(poly, axis, edge, high)
				for k in range(1, keep.size() - 1):
					for q in [keep[0], keep[k], keep[k + 1]]:
						nv.append(back * q)
						nn.append(n[idx[t]])
				poly = _side(poly, axis, edge, not high)
				if poly.size() < 3:
					break
		if nv.is_empty():
			continue
		var made := []
		made.resize(Mesh.ARRAY_MAX)
		made[Mesh.ARRAY_VERTEX] = nv
		made[Mesh.ARRAY_NORMAL] = nn
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


## The part of a flat shape above (or below) an edge along one axis.
static func _side(poly: PackedVector3Array, axis: int, edge: float, above: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var way := 1.0 if above else -1.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := (a[axis] - edge) * way
		var db := (b[axis] - edge) * way
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out
