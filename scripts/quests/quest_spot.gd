class_name QuestSpot
extends Node3D
## The marker that shows where to ride: a glowing ring on the ground, a soft
## beam of light you can see from down the street, and a big pin bobbing on
## top (a little house for home).

const HOME_COLOR := Color(0.20, 0.72, 0.95)
const GO_COLOR := Color(1.0, 0.43, 0.05)
## Size of the ring (m).
const RADIUS := 3.0
const PIN_HEIGHT := 4.6

var _life: NeighborhoodLife
var _pin: Node3D
var _ring: MeshInstance3D
var _beam_mat: ShaderMaterial
var _time := 0.0

const BEAM_SHADER := preload("res://shaders/quest_beam.gdshader")


## `life` finds the ground, so the ring lies on slopes and curbs.
func setup(life: NeighborhoodLife, at: Vector3, home: bool) -> void:
	_life = life
	position = at
	var color := HOME_COLOR if home else GO_COLOR
	_ring = _part(_ring_mesh(life, at), _paint(Color(color, 0.8)))
	add_child(_ring)

	var tube := CylinderMesh.new()
	tube.top_radius = RADIUS * 0.55
	tube.bottom_radius = RADIUS * 0.55
	tube.height = 22.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 24
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER
	_beam_mat.set_shader_parameter("color", color)
	var beam := _part(tube, _beam_mat)
	beam.position.y = 11.0
	add_child(beam)

	_pin = Node3D.new()
	add_child(_pin)
	if home:
		_house_pin(color)
	else:
		_drop_pin(color)


func _process(delta: float) -> void:
	_time += delta
	_pin.rotation.y += delta * 1.4
	(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.65 + 0.25 * sin(_time * 4.0)
	# The beam is for finding it from far away; up close it's out of the way.
	var away := 60.0
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		away = Vector2(cam.global_position.x - global_position.x, cam.global_position.z - global_position.z).length()
		# Bigger when it's far, so it doesn't get lost.
		_pin.scale = Vector3.ONE * clampf(away / 45.0, 1.0, 2.6)
	# Lower when you're there, so it stays on the screen.
	_pin.position.y = lerpf(3.2, PIN_HEIGHT, smoothstep(8.0, 25.0, away)) + sin(_time * 2.6) * 0.2
	_beam_mat.set_shader_parameter("strength", lerpf(0.12, 0.6, smoothstep(6.0, 30.0, away)) * (0.35 if _life.is_night() else 1.0))


func _part(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 4000.0  # keeps DrawDistance from hiding it
	return mi


static func _paint(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A flat band lying on the ground, following its bumps.
static func _ring_mesh(life: NeighborhoodLife, at: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	const PARTS := 48
	for i in PARTS + 1:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / PARTS)
		for r: float in [RADIUS - 0.38, RADIUS]:
			var p := at + way * r
			st.set_normal(Vector3.UP)
			st.add_vertex(life.ground(p) - at + Vector3.UP * 0.07)
	return st.commit()


func _drop_pin(color: Color) -> void:
	var paint := _paint(color)
	var ball := SphereMesh.new()
	ball.radius = 0.62
	ball.height = 1.24
	ball.radial_segments = 20
	ball.rings = 10
	_pin.add_child(_part(ball, paint))
	var tip := CylinderMesh.new()
	tip.top_radius = 0.56
	tip.bottom_radius = 0.0
	tip.height = 1.15
	tip.radial_segments = 20
	var t := _part(tip, paint)
	t.position.y = -0.82
	_pin.add_child(t)
	var dot := SphereMesh.new()
	dot.radius = 0.3
	dot.height = 0.6
	var white := _paint(Color(1.0, 0.98, 0.92))
	for side: float in [-1.0, 1.0]:
		var d := _part(dot, white)
		d.position.z = side * 0.4
		d.scale.z = 0.95
		_pin.add_child(d)


func _house_pin(color: Color) -> void:
	var walls := BoxMesh.new()
	walls.size = Vector3(1.0, 0.75, 1.0)
	_pin.add_child(_part(walls, _paint(Color(1.0, 0.98, 0.92))))
	var roof := PrismMesh.new()
	roof.size = Vector3(1.5, 0.75, 1.2)
	var r := _part(roof, _paint(color))
	r.position.y = 0.72
	_pin.add_child(r)
	var door := BoxMesh.new()
	door.size = Vector3(0.28, 0.48, 1.04)
	var d := _part(door, _paint(color.darkened(0.25)))
	d.position.y = -0.13
	_pin.add_child(d)
