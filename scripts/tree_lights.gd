@tool
class_name TreeLights
extends Node3D
## Holiday string lights wrapped around a street tree's trunk, like the trees
## in the reference photo. Put one inside a tree scene
## (props/tree_street_oak_lights.tscn has one).
##
## Every tree is wrapped a little differently, picked from where it stands:
## warm white, colored, cool white, blue, red and white, red and green or
## gold bulbs; tight or loose wraps that start and stop at different heights,
## uneven like a real person did it; some trees get a second strand, some
## twinkle or chase. The same tree always gets the same lights.
##
## Like the Christmas lights on the houses, they only show in winter (the
## Season node turns them on and off) and light up at dusk with DayNight.

## Bottom and top of the trunk wrap are picked per tree; this scales them.
@export_range(0.5, 1.5, 0.05) var height_scale := 1.0:
	set(value):
		height_scale = value
		_rebuild()
## Pick a different look for this tree (0 = from where it stands).
@export var variation := 0:
	set(value):
		variation = value
		_rebuild()


## The look of the lights: bulb colors (a strand picks from these).
const LOOKS := [
	[[ChristmasLights.WARM], 34],
	[[ChristmasLights.RED, ChristmasLights.GREEN, ChristmasLights.BLUE, ChristmasLights.ORANGE, ChristmasLights.YELLOW], 22],
	[[ChristmasLights.COOL], 11],
	[[ChristmasLights.BLUE, ChristmasLights.BLUE, ChristmasLights.COOL], 8],
	[[ChristmasLights.RED, ChristmasLights.WHITE], 7],
	[[ChristmasLights.RED, ChristmasLights.GREEN], 7],
	[[ChristmasLights.YELLOW, ChristmasLights.WARM, ChristmasLights.ORANGE], 6],
	[[ChristmasLights.PINK, ChristmasLights.BLUE, ChristmasLights.GREEN, ChristmasLights.YELLOW], 5],
]
## Trunk size in the tree model (before the 1.3x of the prop scene).
const MODEL_SCALE := 1.3
const WIRE_HALF := 0.007

static var _wire_mat: StandardMaterial3D

var _rng := RandomNumberGenerator.new()
var _made: Array[Node] = []
var _bulbs := []  # [position, color, size, pattern, index]
var _wire := PackedVector3Array()  # triangles


func _ready() -> void:
	add_to_group("christmas_lights")
	visible = ChristmasLights.shown
	_rebuild()


func _rebuild() -> void:
	if is_inside_tree():
		_build.call_deferred()


## Trunk radius at height z (prop space), from tree_street_oak's shape.
func _trunk_r(z: float) -> float:
	var mz := z / MODEL_SCALE
	var r := 0.28 + (0.18 - 0.28) * (mz - 0.5) / 5.7 if mz >= 0.5 else lerpf(0.42, 0.28, mz / 0.5)
	# The trunk has 7 flat sides: the wire sits on the corners.
	return r * MODEL_SCALE + 0.02


func _build() -> void:
	for n in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()
	_bulbs.clear()
	_wire.clear()
	if not is_inside_tree():
		return
	var p := global_position
	_rng.seed = hash([roundi(p.x * 4.0), roundi(p.z * 4.0), variation])
	var colors: Array = _pick_look()
	var pattern := _pick_pattern()
	var spacing := _rng.randf_range(0.07, 0.1)
	var size := _rng.randf_range(0.38, 0.55)
	var bottom := _rng.randf_range(0.3, 1.0) * height_scale
	var top := _rng.randf_range(3.2, 5.6) * height_scale
	var index := _strand(bottom, top, colors, pattern, spacing, size, 0)
	# Some trees get a second strand: another color, or more of the same higher up.
	var r := _rng.randf()
	if r < 0.22:
		var other: Array = _pick_look()
		_strand(_rng.randf_range(0.4, 1.4), top + _rng.randf_range(-0.6, 0.6), other, pattern, spacing, size, 0)
	elif r < 0.4:
		_strand(top - _rng.randf_range(0.2, 0.5), top + _rng.randf_range(0.8, 1.6), colors, pattern, spacing, size, index)
	_make_nodes(colors[0])


func _pick_look() -> Array:
	var total := 0
	for l in LOOKS:
		total += l[1]
	var roll := _rng.randi() % total
	for l in LOOKS:
		roll -= l[1]
		if roll < 0:
			return l[0]
	return LOOKS[0][0]


func _pick_pattern() -> int:
	var r := _rng.randf()
	if r < 0.58:
		return ChristmasLights.STEADY
	if r < 0.82:
		return ChristmasLights.TWINKLE
	if r < 0.9:
		return ChristmasLights.CHASE
	return ChristmasLights.BREATHE


## One strand spiraling up the trunk, unevenly. Returns the next bulb number.
func _strand(z0: float, z1: float, colors: Array, pattern: int, spacing: float, size: float, index: int) -> int:
	var turn := 1.0 if _rng.randf() < 0.5 else -1.0
	var angle := _rng.randf() * TAU
	# How far it climbs each time round: some trees tight, some loose, and
	# some wrapped tighter at the bottom than the top.
	var rise := _rng.randf_range(0.16, 0.42)
	var spread := _rng.randf_range(0.0, 0.5) if _rng.randf() < 0.35 else 0.0
	var slack := _rng.randf_range(0.0, 0.035)
	var path := PackedVector3Array()
	var z := z0
	var step := TAU / 28.0
	var this_rise := rise
	var wobble_phase := _rng.randf() * TAU
	while z < z1:
		var rr := _trunk_r(z) + slack * (0.5 + 0.5 * sin(angle * 2.0 + wobble_phase))
		path.append(Vector3(cos(angle) * rr, z, sin(angle) * rr))
		angle += step * turn
		# Each time round, the climb changes a little (hands aren't machines).
		if fmod(absf(angle), TAU) < step:
			this_rise = rise * _rng.randf_range(0.7, 1.35) * (1.0 + spread * (z - z0) / maxf(z1 - z0, 0.1))
			# Now and then a quick jump up, where the wrap got loose.
			if _rng.randf() < 0.12:
				this_rise *= 2.2
		z += this_rise * step / TAU
	if path.size() < 2:
		return index
	# The wire, and bulbs evenly along it.
	var along := _rng.randf() * spacing
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		_tube(a, b)
		var seg := a.distance_to(b)
		var out := Vector3(a.x, 0.0, a.z).normalized() * 0.012
		while along < seg:
			var q := a.lerp(b, along / seg) + out
			_bulbs.append([q, colors[index % colors.size()], size * _rng.randf_range(0.9, 1.1), pattern, index])
			index += 1
			along += spacing
		along -= seg
	return index


## A thin square tube from a to b (the black wire).
func _tube(a: Vector3, b: Vector3) -> void:
	var t := (b - a).normalized()
	var s := t.cross(Vector3.UP)
	if s.length() < 0.001:
		s = Vector3.RIGHT
	s = s.normalized() * WIRE_HALF
	var u := s.cross(t).normalized() * WIRE_HALF
	var ring := [s + u, s - u, -s - u, -s + u]
	for k in 4:
		var c0: Vector3 = ring[k]
		var c1: Vector3 = ring[(k + 1) % 4]
		_wire.append_array(PackedVector3Array([a + c0, b + c0, b + c1, a + c0, b + c1, a + c1]))


func _make_nodes(glow_color: Color) -> void:
	if not _wire.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _wire
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if _wire_mat == null:
			_wire_mat = StandardMaterial3D.new()
			_wire_mat.albedo_color = Color(0.02, 0.02, 0.02)
			_wire_mat.roughness = 0.6
			_wire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, _wire_mat)
		var mi := MeshInstance3D.new()
		mi.name = "Wire"
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 90.0
		_keep(mi)
	if not _bulbs.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = ChristmasLights._shared_bulb()
		mm.instance_count = _bulbs.size()
		for i in _bulbs.size():
			var bulb: Array = _bulbs[i]
			var sz: float = bulb[2]
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sz, sz * 1.3, sz)), bulb[0]))
			mm.set_instance_color(i, bulb[1])
			mm.set_instance_custom_data(i, Color(_rng.randf(), float(bulb[4]), bulb[3] / 10.0, 0.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Bulbs"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 220.0
		_keep(mmi)
	# A soft glow on the ground and the trunk at night (not on Low graphics).
	var graphics := get_node_or_null("/root/Graphics")
	if Engine.is_editor_hint() or graphics == null or int(graphics.get("quality")) > 0:
		var light := OmniLight3D.new()
		light.name = "NightLight"
		light.position = Vector3(0, 2.4, 0.6)
		light.light_color = glow_color.lerp(Color(1, 0.8, 0.6), 0.4)
		light.omni_range = 5.0
		light.omni_attenuation = 1.6
		light.light_energy = 0.0
		light.visible = false
		light.set_meta("night_energy", 1.0)
		light.add_to_group("night_lights")
		_keep(light)


func _keep(node: Node) -> void:
	add_child(node, false, Node.INTERNAL_MODE_BACK)
	_made.append(node)
