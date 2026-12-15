@tool
class_name PropScatter
extends Node3D
## Lots of copies of one small prop (a mulch bed, a chalk drawing, a bike
## left in the grass...), drawn together in a few batches. Like TreeScatter,
## but for little things: no trunks to bump into, a short draw distance and
## an optional season, so fall leaves only show up in the fall.
##
## Pick the prop in `prop`. The spots are filled in by scripts that dress a
## level (see scripts/yard_life/yard_dresser.gd), with add().

## The prop to copy (a props/ scene).
@export var prop: PackedScene:
	set(value):
		prop = value
		_queue_build()
## The seasons it shows up in. Leave all ticked for all year.
@export_flags("Summer", "Autumn", "Spring", "Winter") var seasons := 15:
	set(value):
		seasons = value
		_season_kind = -1
## Copies are batched in squares this big, so only the nearby batches are drawn.
@export var batch_size := 48.0:
	set(value):
		batch_size = maxf(value, 8.0)
		_queue_build()
## Batches farther than this aren't drawn.
@export var draw_distance := 110.0:
	set(value):
		draw_distance = value
		_queue_build()
## Casts shadows (bushes and bikes do; flat things like chalk and mulch don't).
@export var shadows := false:
	set(value):
		shadows = value
		_queue_build()
## Every copy: its whole transform (basis x, y, z columns, then position),
## 12 numbers each.
@export_storage var spots := PackedFloat32Array():
	set(value):
		spots = value
		_queue_build()

## Merged meshes, shared by every scatter of the same prop.
static var _merged := {}

var _built: Array[Node] = []
var _queued := false
var _season: Node
var _season_kind := -1
var _check := 0.0


func _ready() -> void:
	_build()
	_check_season()


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_check_season()


## Adds a copy (world-space transform; the scatter itself should sit at the origin).
func add(xf: Transform3D) -> void:
	var b := xf.basis
	spots.append_array(PackedFloat32Array([
		b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z,
		xf.origin.x, xf.origin.y, xf.origin.z]))
	_queue_build()


func count() -> int:
	return spots.size() / 12


func transform_at(i: int) -> Transform3D:
	var k := i * 12
	return Transform3D(
		Basis(Vector3(spots[k], spots[k + 1], spots[k + 2]),
			Vector3(spots[k + 3], spots[k + 4], spots[k + 5]),
			Vector3(spots[k + 6], spots[k + 7], spots[k + 8])),
		Vector3(spots[k + 9], spots[k + 10], spots[k + 11]))


func _check_season() -> void:
	if _season == null or not is_instance_valid(_season):
		_season = null
		var lvl := owner if owner != null else get_parent()
		while lvl != null and lvl.get_parent() != null and lvl.get_parent() != get_tree().root and not (lvl.get_parent() is SubViewport):
			lvl = lvl.get_parent()
		if lvl != null:
			for n in lvl.find_children("*", "", true, false):
				if n.get_script() != null and n.get_script().get_global_name() == "Season":
					_season = n
					break
	var kind := 1  # autumn, when there's no Season node
	if _season != null and "season" in _season:
		kind = int(_season.season)
	if kind == _season_kind:
		return
	_season_kind = kind
	visible = (seasons & (1 << kind)) != 0


## The whole prop as one mesh with one material: each part's color goes
## into the vertex colors. One draw per batch instead of one per color, so
## hundreds of little things stay cheap. (The Season node doesn't recolor
## these; things that only belong to one season use `seasons` instead.)
func _merged_mesh() -> ArrayMesh:
	var cache_key := prop.resource_path
	if _merged.has(cache_key):
		return _merged[cache_key]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var two_sided := false
	var rough := 0.0
	var inst := prop.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != inst and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var nb := xf.basis.inverse().transposed()
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var mat := mesh.surface_get_material(s)
			var color := Color.WHITE
			if mat is BaseMaterial3D:
				color = (mat as BaseMaterial3D).albedo_color
				rough = maxf(rough, (mat as BaseMaterial3D).roughness)
				two_sided = two_sided or (mat as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
			var base := verts.size()
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in v.size():
				verts.append(xf * v[i])
				normals.append((nb * n[i]).normalized() if i < n.size() else Vector3.UP)
				colors.append(color)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null or (idx as PackedInt32Array).is_empty():
				for i in v.size():
					indices.append(base + i)
			else:
				for i in idx:
					indices.append(base + i)
	inst.free()
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough if rough > 0.0 else 0.9
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.surface_set_material(0, m)
	_merged[cache_key] = out
	return out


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
	if prop == null or spots.is_empty():
		return
	var mesh := _merged_mesh()
	if mesh == null:
		return
	var batches := {}  # Vector2i -> Array of Transform3D
	for i in count():
		var xf := transform_at(i)
		var key := Vector2i(floori(xf.origin.x / batch_size), floori(xf.origin.z / batch_size))
		if not batches.has(key):
			batches[key] = []
		batches[key].append(xf)

	for key in batches:
		var xfs: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for j in xfs.size():
			mm.set_instance_transform(j, xfs[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = draw_distance
		mmi.visibility_range_end_margin = 10.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi, false, Node.INTERNAL_MODE_BACK)
		_built.append(mmi)
