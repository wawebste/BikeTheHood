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
## Sways in the wind (meters at the top), like a blow-up yard inflatable.
@export_range(0.0, 0.5, 0.01) var wobble := 0.0:
	set(value):
		wobble = value
		_queue_build()
## Glows softly from inside at night (for inflatables). Parts whose material
## has "Glow" in its name (a jack-o'-lantern's face) always glow at night.
@export_range(0.0, 2.0, 0.05) var night_glow := 0.0:
	set(value):
		night_glow = value
		_queue_build()
## Every copy: its whole transform (basis x, y, z columns, then position),
## 12 numbers each.
@export_storage var spots := PackedFloat32Array():
	set(value):
		spots = value
		_queue_build()

## Merged meshes, shared by every scatter of the same prop.
static var _merged := {}
## Materials that glow at night (see set_night()).
static var _night_materials: Array[ShaderMaterial] = []
static var _night := 0.0

const MOVING_SHADER := preload("res://shaders/prop_scatter.gdshader")
## A carved pumpkin's warm candle glow.
const CANDLE := Color(1.0, 0.55, 0.16)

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


## How dark it is (0 day, 1 night): glowing props light up. DayNight calls this.
static func set_night(amount: float) -> void:
	if is_equal_approx(amount, _night):
		return
	_night = amount
	for i in range(_night_materials.size() - 1, -1, -1):
		var mat := _night_materials[i]
		if mat == null:
			_night_materials.remove_at(i)
		else:
			mat.set_shader_parameter("night", amount)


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
## Parts with "Glow" in their material name go in a second surface that
## lights up at night.
func _merged_mesh() -> ArrayMesh:
	var cache_key := "%s/%s/%s" % [prop.resource_path, wobble, night_glow]
	if _merged.has(cache_key):
		return _merged[cache_key]
	# [verts, normals, colors, indices] for the plain parts and the glowing parts
	var groups := [[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()],
		[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]]
	var two_sided := false
	var rough := 0.0
	var top := 0.0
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
			var g: Array = groups[0]
			if mat is BaseMaterial3D:
				color = (mat as BaseMaterial3D).albedo_color
				rough = maxf(rough, (mat as BaseMaterial3D).roughness)
				two_sided = two_sided or (mat as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
			if mat != null and mat.resource_name.contains("Glow"):
				g = groups[1]
			var verts: PackedVector3Array = g[0]
			var normals: PackedVector3Array = g[1]
			var colors: PackedColorArray = g[2]
			var indices: PackedInt32Array = g[3]
			var base := verts.size()
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in v.size():
				var w := xf * v[i]
				top = maxf(top, w.y)
				verts.append(w)
				normals.append((nb * n[i]).normalized() if i < n.size() else Vector3.UP)
				colors.append(color)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null or (idx as PackedInt32Array).is_empty():
				for i in v.size():
					indices.append(base + i)
			else:
				for i in idx:
					indices.append(base + i)
			g[0] = verts
			g[1] = normals
			g[2] = colors
			g[3] = indices
	inst.free()
	if groups[0][0].is_empty() and groups[1][0].is_empty():
		return null
	var out := ArrayMesh.new()
	for k in 2:
		var g: Array = groups[k]
		if (g[0] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g[0]
		arrays[Mesh.ARRAY_NORMAL] = g[1]
		arrays[Mesh.ARRAY_COLOR] = g[2]
		arrays[Mesh.ARRAY_INDEX] = g[3]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var surface := out.get_surface_count() - 1
		var roughness := rough if rough > 0.0 else 0.9
		if k == 0 and wobble <= 0.0 and night_glow <= 0.0:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = roughness
			if two_sided:
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			out.surface_set_material(surface, m)
		else:
			var sm := ShaderMaterial.new()
			sm.shader = MOVING_SHADER
			sm.set_shader_parameter("wobble", wobble)
			sm.set_shader_parameter("height", maxf(top, 0.5))
			sm.set_shader_parameter("roughness", roughness)
			sm.set_shader_parameter("night", _night)
			if k == 1:
				sm.set_shader_parameter("glow", 10.0)
				sm.set_shader_parameter("glow_color", Vector3(CANDLE.r, CANDLE.g, CANDLE.b))
			else:
				sm.set_shader_parameter("glow", night_glow)
			_night_materials.append(sm)
			out.surface_set_material(surface, sm)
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
