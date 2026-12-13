class_name FallingLeaves
extends GPUParticles3D
## A few leaves drifting down around the player, like a breezy autumn day.
##
## Put one in a level (the test street and new neighborhoods have one). It
## follows the camera, so leaves always fall where you are looking. Leaves
## only fall in autumn: if the level has a Season node set to Summer, this
## stays quiet.
##
## It's cheap: about 150 flat leaves (2 triangles each) drawn by the GPU.

## How many leaves are in the air at once.
@export_range(10, 600) var leaves := 150:
	set(value):
		leaves = value
		amount = value
## How big the box of falling leaves is around the camera, in meters.
@export var area := Vector3(26, 9, 26)
## How fast the leaves fall, in meters per second.
@export var fall_speed := 0.9
## Which way the breeze carries the leaves (and how hard).
@export var breeze := Vector3(0.5, 0, 0.25)

const COLORS := [
	Color(0.87, 0.66, 0.24), Color(0.88, 0.52, 0.18), Color(0.84, 0.45, 0.18),
	Color(0.68, 0.30, 0.16), Color(0.62, 0.58, 0.28), Color(0.55, 0.36, 0.2),
]

var _season: Node
var _check := 0.0


func _ready() -> void:
	amount = leaves
	lifetime = area.y / fall_speed
	preprocess = lifetime  # start with leaves already in the air
	local_coords = false  # leaves stay put in the world when the camera moves
	visibility_aabb = AABB(-area, area * 2.0)
	explosiveness = 0.0
	randomness = 1.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	process_material = _make_motion()
	draw_pass_1 = _make_leaf_mesh()
	_season = _find_season()
	if Engine.is_editor_hint():
		emitting = false


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		# Sit a little ahead of the camera and above it, so leaves fall into view.
		var ahead := -cam.global_transform.basis.z
		ahead.y = 0.0
		global_position = cam.global_position + ahead.normalized() * area.x * 0.3 + Vector3(0, area.y * 0.45, 0)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		var autumn: bool = _season == null or not ("season" in _season) or _season.season == 1  # Season.Kind.AUTUMN
		if emitting != autumn:
			emitting = autumn


func _find_season() -> Node:
	var level := get_parent()
	if level == null:
		return null
	for n in level.find_children("*", "Node", true, false):
		if n.get_script() != null and n.get_script().get_global_name() == "Season":
			return n
	return null


func _make_motion() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = area * 0.5
	m.direction = Vector3(breeze.x, -fall_speed, breeze.z).normalized()
	m.spread = 25.0
	m.initial_velocity_min = fall_speed * 0.8
	m.initial_velocity_max = fall_speed * 1.2
	m.gravity = Vector3.ZERO
	# Tumbling: spin around the up axis on a tilted leaf, plus a wobble from turbulence
	m.particle_flag_rotate_y = true
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.angular_velocity_min = -160.0
	m.angular_velocity_max = 160.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.2
	m.turbulence_noise_scale = 4.0
	m.turbulence_noise_speed_random = 0.4
	m.turbulence_influence_min = 0.04
	m.turbulence_influence_max = 0.12
	m.scale_min = 0.7
	m.scale_max = 1.3
	# Shrink away at the very end instead of popping out
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.9, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var shrink_tex := CurveTexture.new()
	shrink_tex.curve = shrink
	m.scale_curve = shrink_tex
	# Each leaf picks one of the autumn colors
	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	for i in COLORS.size():
		offsets.append(float(i) / COLORS.size())
	grad.offsets = offsets
	grad.colors = PackedColorArray(COLORS)
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	m.color_initial_ramp = grad_tex
	return m


func _make_leaf_mesh() -> ArrayMesh:
	# A small flat diamond, tilted so it flickers as it spins.
	var s := 0.09
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(50.0))
	var pts := [Vector3(0, 0, -s), Vector3(s * 0.6, 0, 0), Vector3(0, 0, s), Vector3(-s * 0.6, 0, 0)]
	var verts := PackedVector3Array()
	for i in [0, 1, 2, 0, 2, 3]:
		verts.append(tilt * pts[i])
	var normals := PackedVector3Array()
	for i in 6:
		normals.append(tilt * Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	mesh.surface_set_material(0, mat)
	return mesh
