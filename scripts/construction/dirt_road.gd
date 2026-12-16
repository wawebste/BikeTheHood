@tool
class_name DirtRoad
extends Path3D
## A road that isn't finished yet, on the construction site: the ground is
## scraped flat into a bare dirt road bed, the first stretch has its gravel
## base down, and the curbs are poured along part of it. No asphalt yet!
##
## Drag the curve's points in the 3D view: the road bed is graded into the
## ground and painted bare again a moment later (the old spot stays dug up,
## like a real building site). Make the first point meet the end of a paved
## Street to carry a street on into the site.

## Width of the scraped road bed (the paved streets are 10 m curb to curb).
@export_range(4.0, 20.0, 0.5) var width := 10.0:
	set(value):
		width = value
		_changed()
## Bare dirt past the road bed on each side.
@export_range(0.0, 10.0, 0.5) var shoulder := 3.0:
	set(value):
		shoulder = value
		_changed()
## How many meters from the start have their gravel base down.
@export_range(0.0, 500.0, 1.0) var gravel_length := 0.0:
	set(value):
		gravel_length = value
		_changed()
## How many meters from the start have their curbs poured.
@export_range(0.0, 500.0, 1.0) var curb_length := 0.0:
	set(value):
		curb_length = value
		_changed()
## Steepest the road bed gets (0.08 = 8%).
@export_range(0.02, 0.2, 0.01) var max_grade := 0.08

const STEP := 2.0
## The ground blends back to its own shape over this many meters.
const BLEND := 6.0
## The gravel sits this much above the dirt.
const GRAVEL_UP := 0.05
const CURB_H := 0.14
const CURB_W := 0.2

static var _materials := {}

var _timer := -1.0


func _ready() -> void:
	if curve == null:
		curve = Curve3D.new()
	curve.bake_interval = 1.0
	if not curve_changed.is_connected(_on_curve_changed):
		curve_changed.connect(_on_curve_changed)
	build_meshes()


func _on_curve_changed() -> void:
	_changed(true)


func _changed(regrade := false) -> void:
	if not is_inside_tree() or not Engine.is_editor_hint():
		return
	_timer = 0.8
	if regrade:
		set_meta("_regrade", true)


func _process(delta: float) -> void:
	if _timer < 0.0:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = -1.0
		if get_meta("_regrade", false):
			remove_meta("_regrade")
			var terrain := find_terrain()
			if terrain:
				grade(terrain)
		build_meshes()


func find_terrain() -> Terrain:
	var n: Node = get_parent()
	while n != null:
		for c in n.get_children():
			if c is Terrain:
				return c
		n = n.get_parent()
	return null


## Points along the middle of the road (world space), STEP meters apart.
func centerline() -> PackedVector3Array:
	var out := PackedVector3Array()
	if curve == null or curve.point_count < 2:
		return out
	var length := curve.get_baked_length()
	var n := maxi(2, int(ceilf(length / STEP)) + 1)
	for i in n:
		var p := curve.sample_baked(length * i / (n - 1))
		out.append(global_transform * p)
	return out


## Nearest point on a line through points: Vector3(distance, index + t, height).
static func nearest(pts: PackedVector3Array, x: float, z: float) -> Vector3:
	var best := Vector3(1.0e9, 0.0, 0.0)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var len2 := maxf(abx * abx + abz * abz, 0.0001)
		var t := clampf(((x - a.x) * abx + (z - a.z) * abz) / len2, 0.0, 1.0)
		var dx := x - a.x - abx * t
		var dz := z - a.z - abz * t
		var d := sqrt(dx * dx + dz * dz)
		if d < best.x:
			best = Vector3(d, i + t, lerpf(a.y, b.y, t))
	return best


## Smooth road heights from the ground under the curve (not too steep).
## `start_height` and `end_height` pin the ends (to meet a paved street's
## end, or another dirt road).
func profile(terrain: Terrain, start_height := NAN, end_height := NAN) -> PackedVector3Array:
	var pts := centerline()
	var n := pts.size()
	if n < 2:
		return pts
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		raw[i] = terrain.height_at(pts[i])
	# Average over about 20 m, then keep it from getting too steep.
	var smooth := PackedFloat32Array()
	smooth.resize(n)
	var k := 5
	for i in n:
		var sum := 0.0
		var cnt := 0
		for j in range(maxi(0, i - k), mini(n, i + k + 1)):
			sum += raw[j]
			cnt += 1
		smooth[i] = sum / cnt
	var rise := max_grade * STEP
	for i in range(1, n):
		smooth[i] = clampf(smooth[i], smooth[i - 1] - rise, smooth[i - 1] + rise)
	if not is_nan(start_height):
		for i in mini(n, 8):
			smooth[i] = lerpf(start_height, smooth[i], float(i) / 8.0)
	if not is_nan(end_height):
		for i in mini(n, 8):
			smooth[n - 1 - i] = lerpf(end_height, smooth[n - 1 - i], float(i) / 8.0)
	for i in n:
		pts[i].y = smooth[i]
	return pts


## Scrapes the road bed flat into the ground and paints it bare dirt.
## Ground points where `keep(x, z)` is true keep their height (under and
## beside a paved street), but are still painted bare.
func grade(terrain: Terrain, start_height := NAN, end_height := NAN, keep := Callable()) -> void:
	var pts := profile(terrain, start_height, end_height)
	if pts.size() < 2:
		return
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := Vector2(-1.0e9, -1.0e9)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var flat := width * 0.5 + shoulder
	var reach := flat + BLEND
	var origin := terrain.global_position
	var g := terrain.grid_origin()
	var cs := terrain.cell_size
	var w := terrain.points_x()
	var x0 := maxi(0, floori((lo.x - reach - origin.x - g.x) / cs))
	var x1 := mini(terrain.cells.x, ceili((hi.x + reach - origin.x - g.x) / cs))
	var z0 := maxi(0, floori((lo.y - reach - origin.z - g.y) / cs))
	var z1 := mini(terrain.cells.y, ceili((hi.y + reach - origin.z - g.y) / cs))
	var h := terrain.get_heights()
	var bare := terrain.get_bare()
	if bare.size() != h.size():
		bare.resize(h.size())
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var wx := origin.x + g.x + x * cs
			var wz := origin.z + g.y + z * cs
			var near := nearest(pts, wx, wz)
			if near.x > reach:
				continue
			var i := z * w + x
			if not (keep.is_valid() and keep.call(wx, wz)):
				var target := near.z - origin.y
				var wgt := 1.0 - smoothstep(flat, reach, near.x)
				h[i] = lerpf(h[i], target, wgt)
			var ragged := (sin(wx * 0.9 + wz * 0.4) + sin(wz * 1.3 - wx * 0.7)) * 0.7
			var b := clampf(1.0 - (near.x + ragged - flat) / 3.0, 0.0, 1.0)
			bare[i] = maxi(bare[i], int(b * 255.0))
	terrain.heights = h
	terrain.set_bare(bare)
	terrain.rebuild(true)


# --- Gravel and curbs -----------------------------------------------------------

func _clear_meshes() -> void:
	for c in get_children():
		if c.has_meta("dirt_road_mesh"):
			remove_child(c)
			c.queue_free()


## The gravel base and the curbs, sitting on the graded ground.
func build_meshes() -> void:
	_clear_meshes()
	var terrain := find_terrain()
	if terrain == null or curve == null or curve.point_count < 2:
		return
	var length := curve.get_baked_length()
	var gravel := minf(gravel_length, length)
	var curbs := minf(curb_length, length)
	if gravel <= 0.0 and curbs <= 0.0:
		return
	var inv := global_transform.affine_inverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := width * 0.5
	var across := int(ceilf(width / 1.0))
	if gravel > 0.0:
		var rows := int(ceilf(gravel / 1.0))
		var prev: Array = []
		for r in rows + 1:
			var s := gravel * r / rows
			var frame := _frame(s, length)
			var row: Array = []
			for c in across + 1:
				var off := -half + width * c / across
				var wp: Vector3 = frame[0] + frame[1] * off
				wp.y = terrain.height_at(wp) + GRAVEL_UP
				# The very end of the gravel thins out into the dirt.
				if s > gravel - 3.0:
					wp.y -= (s - (gravel - 3.0)) / 3.0 * GRAVEL_UP * 1.2
				row.append(inv * wp)
			if not prev.is_empty():
				for c in across:
					var shade := 0.85 + 0.3 * absf(sin(r * 12.9898 + c * 78.233) * 43758.5453 - floorf(sin(r * 12.9898 + c * 78.233) * 43758.5453))
					st.set_color(Color(shade, shade, shade))
					st.set_normal(Vector3.UP)
					st.add_vertex(prev[c])
					st.add_vertex(row[c])
					st.add_vertex(row[c + 1])
					st.add_vertex(prev[c])
					st.add_vertex(row[c + 1])
					st.add_vertex(prev[c + 1])
			prev = row
		st.set_material(_material("DirtRoadGravel", Color(0.47, 0.46, 0.43), 0.97))
		var mi := MeshInstance3D.new()
		mi.name = "Gravel"
		st.generate_normals()
		mi.mesh = st.commit()
		mi.set_meta("dirt_road_mesh", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	if curbs > 0.0:
		var cst := SurfaceTool.new()
		cst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			var rows := int(ceilf(curbs / 1.0))
			var prev: Array = []
			for r in rows + 1:
				var s := curbs * r / rows
				var frame := _frame(s, length)
				var base: Vector3 = frame[0] + frame[1] * side * half
				var top := terrain.height_at(base) + GRAVEL_UP + CURB_H
				var outer: Vector3 = base + frame[1] * side * CURB_W
				var bot := minf(terrain.height_at(base), terrain.height_at(outer)) - 0.1
				# Inner bottom, inner top, outer top, outer bottom.
				var ring := [Vector3(base.x, bot, base.z), Vector3(base.x, top, base.z),
					Vector3(outer.x, top, outer.z), Vector3(outer.x, bot, outer.z)]
				for k in 4:
					ring[k] = inv * ring[k]
				if not prev.is_empty():
					for k in 3:
						_quad(cst, prev[k], ring[k], ring[k + 1], prev[k + 1], side)
				else:
					_quad(cst, ring[0], ring[1], ring[2], ring[3], -side)
				prev = ring
			_quad(cst, prev[3], prev[2], prev[1], prev[0], -side)
		cst.generate_normals()
		cst.set_material(_material("DirtRoadCurb", Color(0.62, 0.61, 0.58), 0.9))
		var cm := MeshInstance3D.new()
		cm.name = "Curbs"
		cm.mesh = cst.commit()
		cm.set_meta("dirt_road_mesh", true)
		add_child(cm)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: float) -> void:
	st.set_color(Color.WHITE)
	if side > 0.0:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	else:
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
		st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)


## [world position, world "right" (flat, unit)] at s meters along the road.
func _frame(s: float, length: float) -> Array:
	var p := global_transform * curve.sample_baked(clampf(s, 0.0, length))
	var q := global_transform * curve.sample_baked(clampf(s + 0.5, 0.0, length))
	var r := global_transform * curve.sample_baked(clampf(s - 0.5, 0.0, length))
	var dir := Vector3(q.x - r.x, 0.0, q.z - r.z).normalized()
	return [p, Vector3(-dir.z, 0.0, dir.x)]


static func _material(mat_name: String, color: Color, rough: float) -> StandardMaterial3D:
	if _materials.has(mat_name):
		return _materials[mat_name]
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[mat_name] = m
	return m
