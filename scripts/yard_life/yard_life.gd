@tool
class_name YardLife
extends Node3D
## Makes the neighborhood look lived in.
##
## * Its children are PropScatter batches made by the "Dress the yards"
##   button in the Builder (or tools/dress_yards.gd): mulch around trees,
##   flower beds and bushes in the front yards, fall leaves along the curbs,
##   grass strips and sidewalks, and the things kids leave out (bikes,
##   scooters, balls, wagons, chalk drawings).
## * It also gives the ground some texture: patchy grass with clumps and
##   clover on the hills and in the grass strip, and worn asphalt and
##   concrete on the streets (shaders/ground_grass.gdshader and
##   shaders/pavement.gdshader).
## * In the fall it scatters loose leaves over the lawns and grass strips.
##
## Put one in a level (the default neighborhood has one). It follows the
## level's Season node by itself.

## How covered in leaves the lawns are in the fall (0 = none, 1 = lots).
@export_range(0.0, 1.0) var lawn_leaves := 0.5:
	set(value):
		lawn_leaves = value
		_season_kind = -1
## How covered in leaves the grass strip by the curb is in the fall.
@export_range(0.0, 1.0) var strip_leaves := 0.85:
	set(value):
		strip_leaves = value
		_season_kind = -1
## Patchy grass and worn pavement. Off gives the old flat colors.
@export var ground_detail := true:
	set(value):
		ground_detail = value
		_season_kind = -1
		if is_inside_tree():
			_dress_streets()

## Concrete joining driveways and walks to the sidewalk, and grass banks
## softening their edges: strips made by the YardDresser. They're solid, so
## the bike rides on top of them. Each strip is
## [kind, number of cross-sections, points across, then x y z of every
## point, one cross-section after another].
@export_storage var paving := PackedFloat32Array():
	set(value):
		paving = value
		if is_inside_tree() and _paving_mesh != null:
			_build_paving.call_deferred()

## DECK isn't drawn: it's the top of a house model's own driveway or walk,
## so the bike and people have something to stand on there.
enum Paving { CONCRETE, GRASS, DECK }

const GRASS_SHADER := preload("res://shaders/ground_grass.gdshader")
const PAVEMENT_SHADER := preload("res://shaders/pavement.gdshader")
## Street surface material -> [blotches, speckle, speckle size, stains].
const PAVEMENT := {
	"Asphalt": [0.14, 0.05, 0.03, 0.14],
	"Concrete": [0.1, 0.06, 0.02, 0.06],
	"SlabLight": [0.05, 0.04, 0.02, 0.0],
}
const STRIP := "DevilStripGrass"

var _level: Node
var _season: Node
var _season_kind := -1
var _grass_color := Color.BLACK
var _strip_material: ShaderMaterial
var _paved := {}  # material name -> ShaderMaterial
var _check := 0.0
var _paving_mesh: MeshInstance3D
var _paving_body: StaticBody3D


func _ready() -> void:
	_level = _find_level()
	for net in _streets():
		if net.has_signal("rebuilt") and not net.is_connected("rebuilt", _dress_streets):
			net.connect("rebuilt", _dress_streets)
	_dress_streets.call_deferred()


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	var kind := _kind()
	var grass := _terrain_grass()
	if kind == _season_kind and grass == _grass_color:
		return
	_season_kind = kind
	_grass_color = grass
	_apply_season()


## The level this node is in: the top node of its scene.
func _find_level() -> Node:
	var n: Node = self
	while n.get_parent() != null and not (n.get_parent() is Window) and not (n.get_parent() is SubViewport):
		n = n.get_parent()
	return n


func _kind() -> int:
	if _season == null or not is_instance_valid(_season):
		_season = null
		if _level != null:
			for n in _level.find_children("*", "Node", true, false):
				if n.get_script() != null and n.get_script().get_global_name() == "Season":
					_season = n
					break
	if _season != null and "season" in _season:
		return int(_season.season)
	return 1  # autumn


func _autumn() -> bool:
	return _season_kind == 1  # Season.Kind.AUTUMN


func _terrains() -> Array:
	if _level == null:
		return []
	return _level.find_children("*", "Terrain", true, false)


func _terrain_grass() -> Color:
	for t in _terrains():
		return t.grass_color
	return Color(0.56, 0.55, 0.32)


func _streets() -> Array:
	if _level == null:
		return []
	var out := []
	# Road tiles are scenes placed in the level, so in the editor their
	# meshes are left alone (a change there could get saved into the level).
	var kinds := ["StreetNetwork"] if Engine.is_editor_hint() else ["StreetNetwork", "RoadGrid"]
	for n in _level.find_children("*", "Node3D", true, false):
		if n.get_script() != null and n.get_script().get_global_name() in kinds:
			out.append(n)
	return out


func _apply_season() -> void:
	for t in _terrains():
		var mat: ShaderMaterial = t.ground_material()
		mat.set_shader_parameter("fallen_leaves", lawn_leaves if _autumn() else 0.0)
		mat.set_shader_parameter("variation", 1.0 if ground_detail else 0.0)
	if _strip_material != null:
		_strip_material.set_shader_parameter("base_color", _grass_color)
		_strip_material.set_shader_parameter("fallen_leaves", strip_leaves if _autumn() else 0.0)


## Puts the grass and pavement shaders on the street surfaces. Only on the
## renderer side of things (surface overrides on meshes the streets make
## themselves), so nothing is saved into the streets or the road tiles.
func _dress_streets() -> void:
	if not is_inside_tree():
		return
	for net in _streets():
		for mi in _meshes(net):
			var mesh: Mesh = mi.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var base := mesh.surface_get_material(s)
				if base == null:
					continue
				var mat: Material = _shader_for(base) if ground_detail else null
				var current: Material = mi.get_surface_override_material(s)
				if mat != null:
					mi.set_surface_override_material(s, mat)
				elif current != null and (current == _strip_material or current in _paved.values()):
					mi.set_surface_override_material(s, null)
	_season_kind = -1
	_build_paving()


func _meshes(n: Node) -> Array:
	var out := []
	for c in n.get_children(true):
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_meshes(c))
	return out


func _shader_for(base: Material) -> Material:
	var mat_name := base.resource_name
	if mat_name == STRIP:
		if _strip_material == null:
			_strip_material = ShaderMaterial.new()
			_strip_material.shader = GRASS_SHADER
			_strip_material.set_shader_parameter("use_vertex_color", false)
			_strip_material.set_shader_parameter("base_color", _terrain_grass())
		return _strip_material
	if PAVEMENT.has(mat_name) and base is BaseMaterial3D:
		if not _paved.has(mat_name):
			var v: Array = PAVEMENT[mat_name]
			var mat := ShaderMaterial.new()
			mat.shader = PAVEMENT_SHADER
			mat.set_shader_parameter("albedo", (base as BaseMaterial3D).albedo_color)
			mat.set_shader_parameter("roughness", (base as BaseMaterial3D).roughness)
			mat.set_shader_parameter("blotches", v[0])
			mat.set_shader_parameter("speckle", v[1])
			mat.set_shader_parameter("speckle_size", v[2])
			mat.set_shader_parameter("stains", v[3])
			_paved[mat_name] = mat
		return _paved[mat_name]
	return null


## The road, curb and sidewalk materials (Weather makes them wet).
func pavement_materials() -> Array:
	return _paved.values()


# --- Paving strips ------------------------------------------------------------

func clear_paving() -> void:
	paving = PackedFloat32Array()


## Adds a strip: `rows` is an Array of PackedVector3Array, one per
## cross-section, each going across the strip from one edge to the other.
func add_paving(kind: Paving, rows: Array) -> void:
	var across: int = (rows[0] as PackedVector3Array).size()
	var add := PackedFloat32Array([float(kind), float(rows.size()), float(across)])
	for row: PackedVector3Array in rows:
		for p in row:
			add.append_array(PackedFloat32Array([p.x, p.y, p.z]))
	var all := paving
	all.append_array(add)
	paving = all


## Builds one mesh for all the strips: a concrete surface (with sides that
## reach down into the ground, so no gap shows on a slope) and a grass one.
func _build_paving() -> void:
	if _paving_mesh != null and is_instance_valid(_paving_mesh):
		_paving_mesh.queue_free()
	_paving_mesh = null
	if _paving_body != null and is_instance_valid(_paving_body):
		_paving_body.queue_free()
	_paving_body = null
	if paving.is_empty():
		return
	var tools := [SurfaceTool.new(), SurfaceTool.new()]
	var used := [false, false]
	for st: SurfaceTool in tools:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := PackedVector3Array()
	var k := 0
	while k + 3 <= paving.size():
		var kind := int(paving[k])
		var n := int(paving[k + 1])
		var m := int(paving[k + 2])
		k += 3
		var rows := []
		for i in n:
			var row := PackedVector3Array()
			for j in m:
				row.append(Vector3(paving[k], paving[k + 1], paving[k + 2]))
				k += 3
			rows.append(row)
		for i in n - 1:
			for j in m - 1:
				solid.append_array([rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i + 1][j]])
		if kind == Paving.DECK:
			continue
		var st: SurfaceTool = tools[kind]
		used[kind] = true
		for i in n - 1:
			var r0: PackedVector3Array = rows[i]
			var r1: PackedVector3Array = rows[i + 1]
			for j in m - 1:
				_quad(st, r0[j], r0[j + 1], r1[j + 1], r1[j], true)
			if kind == Paving.CONCRETE:
				var down := Vector3.DOWN * 0.35
				_quad(st, r0[0] + down, r0[0], r1[0], r1[0] + down, false)
				_quad(st, r0[m - 1], r0[m - 1] + down, r1[m - 1] + down, r1[m - 1], false)
	if not Engine.is_editor_hint():
		_make_solid(solid)
	var mesh := ArrayMesh.new()
	var mats := [_concrete_material(), _grass_material()]
	for i in 2:
		if not used[i]:
			continue
		var st: SurfaceTool = tools[i]
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[i])
	_paving_mesh = MeshInstance3D.new()
	_paving_mesh.name = "Paving"
	_paving_mesh.mesh = mesh
	_paving_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_paving_mesh, false, Node.INTERNAL_MODE_FRONT)
	_paving_mesh.global_transform = Transform3D.IDENTITY


## Collision for the tops of the strips. Their grass banks work as ramps, so
## the bike rolls up onto a driveway from the lawn without a bump.
func _make_solid(faces: PackedVector3Array) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	_paving_body = StaticBody3D.new()
	_paving_body.name = "StreetBodyPaving"  # BikeSounds: sounds like the street
	_paving_body.collision_layer = 1 | StreetNetwork.WALK_LAYER
	_paving_body.collision_mask = 0
	_paving_body.add_child(col)
	add_child(_paving_body, false, Node.INTERNAL_MODE_FRONT)
	_paving_body.global_transform = Transform3D.IDENTITY


## A quad a-b-c-d (two triangles). A top faces up whichever way it was
## given; a side is drawn from both sides.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, top: bool) -> void:
	# Godot draws the side where a triangle's corners go clockwise.
	var up := (c - a).cross(b - a).y > 0.0
	if top:
		for p in ([a, b, c, a, c, d] if up else [a, c, b, a, d, c]):
			st.add_vertex(p)
	else:
		for p in [a, b, c, a, c, d, a, c, b, a, d, c]:
			st.add_vertex(p)


func _concrete_material() -> Material:
	var base := StandardMaterial3D.new()
	base.resource_name = "Concrete"
	base.albedo_color = Color(0.64, 0.62, 0.59)
	base.roughness = 0.85
	# The same worn look as the sidewalk next to it.
	var mat := _shader_for(base) if ground_detail else null
	return mat if mat != null else base


func _grass_material() -> Material:
	var base := StandardMaterial3D.new()
	base.resource_name = STRIP
	var mat := _shader_for(base)
	if mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("base_color", _terrain_grass())
	return mat
