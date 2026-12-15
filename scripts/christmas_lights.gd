@tool
class_name ChristmasLights
extends Node3D
## Christmas lights for a house: strings along the roof edges, a string around
## the front door with a wreath, swags along the porch, net lights on the
## bushes and a colored glow on the porch at night.
##
## Put one inside a house scene (all the houses in props/ have one). It reads
## the house model when the level starts and finds the parts by their material
## names, so it also works on new houses:
##   - "Roof" in the name: the lights go along the front roof edges (eaves),
##     up the front gables and along the front of flat porch roofs.
##   - "Door" in the name (not "Garage"): the front door gets a string around
##     it and a wreath.
##   - "PorchCeiling": swags hang along the front of the porch.
##   - "Boxwood", "Bush", "Shrub" or "Hedge": the bushes get net lights.
##
## Every house picks its own look (Style "Surprise"), so the street has a mix:
## old-fashioned colored bulbs, warm white, icicles, candy cane, blue and
## white, red and green, and rainbow. Some steady, some twinkle, some chase.
## Pick a Style in the Inspector to choose one by hand.
##
## The lights turn on at dusk with the DayNight node. The "Christmas Lights"
## switch on the Season node turns them all off (for the rest of the year).

enum Style { SURPRISE, CLASSIC, WARM_WHITE, ICICLES, CANDY_CANE, BLUE_AND_WHITE, RED_AND_GREEN, RAINBOW }

## Which lights this house gets. Surprise picks one from where the house stands.
@export var style: Style = Style.SURPRISE:
	set(value):
		style = value
		_rebuild()
## Lights along the roof edges.
@export var roof := true:
	set(value):
		roof = value
		_rebuild()
## Lights around the front door, and a wreath.
@export var door := true:
	set(value):
		door = value
		_rebuild()
## Swags along the front of the porch.
@export var porch := true:
	set(value):
		porch = value
		_rebuild()
## Net lights on the bushes in the yard.
@export var bushes := true:
	set(value):
		bushes = value
		_rebuild()
## A colored light on the porch that lights up the house front at night.
## (Not on Low graphics.)
@export var porch_glow := true:
	set(value):
		porch_glow = value
		_rebuild()
## See the lights as they look at night, in the editor's 3D view.
@export var preview_night := false:
	set(value):
		preview_night = value
		if Engine.is_editor_hint():
			set_night(1.0 if value else 0.0)

# Blink patterns (the shader's PATTERN numbers)
const STEADY := 0
const TWINKLE := 1
const CHASE := 2
const BLINK := 3
const RAINBOW_WAVE := 4
const SPARKLE := 5
const BREATHE := 6

# Bulb colors (bright, because they glow)
const RED := Color(1.0, 0.07, 0.04)
const GREEN := Color(0.08, 0.85, 0.18)
const BLUE := Color(0.12, 0.28, 1.0)
const ORANGE := Color(1.0, 0.42, 0.04)
const YELLOW := Color(1.0, 0.78, 0.12)
const PINK := Color(1.0, 0.25, 0.55)
const WARM := Color(1.0, 0.66, 0.34)
const COOL := Color(0.78, 0.88, 1.0)
const WHITE := Color(1.0, 0.92, 0.85)

## Each style: colors and blink pattern for each part, and a few extras.
## "big" = old-fashioned big bulbs on the roof, "icicles" = hanging strands.
const STYLES := {
	Style.CLASSIC: {
		"roof": [RED, GREEN, BLUE, ORANGE, YELLOW], "roof_blink": STEADY, "big": true,
		"door": [RED, GREEN, BLUE, ORANGE, YELLOW], "door_blink": TWINKLE,
		"bush": [RED, GREEN, BLUE, ORANGE, YELLOW], "bush_blink": TWINKLE,
		"glow": Color(1.0, 0.55, 0.35), "wreath": true,
	},
	Style.WARM_WHITE: {
		"roof": [WARM], "roof_blink": STEADY, "big": false, "icicles": [WARM], "icicle_blink": TWINKLE,
		"door": [WARM], "door_blink": STEADY,
		"bush": [WARM], "bush_blink": TWINKLE,
		"glow": WARM, "wreath": true,
	},
	Style.ICICLES: {
		"roof": [COOL], "roof_blink": STEADY, "big": false, "icicles": [COOL], "icicle_blink": SPARKLE,
		"door": [COOL, BLUE], "door_blink": TWINKLE,
		"bush": [COOL], "bush_blink": TWINKLE,
		"glow": Color(0.65, 0.78, 1.0), "wreath": true,
	},
	Style.CANDY_CANE: {
		"roof": [RED, RED, WHITE, WHITE], "roof_blink": CHASE, "big": true,
		"door": [RED, WHITE], "door_blink": CHASE,
		"bush": [RED], "bush_blink": TWINKLE,
		"glow": Color(1.0, 0.4, 0.4), "wreath": true,
	},
	Style.BLUE_AND_WHITE: {
		"roof": [BLUE, COOL], "roof_blink": BREATHE, "big": false, "icicles": [COOL], "icicle_blink": SPARKLE,
		"door": [BLUE], "door_blink": STEADY,
		"bush": [BLUE], "bush_blink": TWINKLE,
		"glow": Color(0.4, 0.55, 1.0), "wreath": false,
	},
	Style.RED_AND_GREEN: {
		"roof": [RED, GREEN], "roof_blink": BLINK, "big": true,
		"door": [RED, GREEN], "door_blink": BLINK,
		"bush": [GREEN, RED], "bush_blink": TWINKLE,
		"glow": Color(1.0, 0.5, 0.4), "wreath": true,
	},
	Style.RAINBOW: {
		"roof": [RED], "roof_blink": RAINBOW_WAVE, "big": true,
		"door": [PINK, YELLOW, BLUE, GREEN], "door_blink": TWINKLE,
		"bush": [RED, GREEN, BLUE, ORANGE, YELLOW, PINK], "bush_blink": TWINKLE,
		"glow": Color(0.9, 0.5, 1.0), "wreath": false,
	},
}

const BULB_SHADER := preload("res://shaders/christmas_bulb.gdshader")

## On or off for every house (the Season node's switch sets this).
static var shown := true
static var _night := 0.0
static var _bulb_mesh: SphereMesh

var _made: Array[Node] = []
var _rng := RandomNumberGenerator.new()
# Bulbs to place: [position, color, scale, pattern, index]
var _bulbs := []


## Called by the DayNight node: 0 by day, 1 at night.
static func set_night(amount: float) -> void:
	_night = amount
	if _bulb_mesh != null and _bulb_mesh.material != null:
		_bulb_mesh.material.set_shader_parameter("lights_on", amount)


## Turn every house's lights on or off (used by the Season node).
static func show_all(tree: SceneTree, value: bool) -> void:
	shown = value
	if tree == null:
		return
	for n in tree.get_nodes_in_group("christmas_lights"):
		n.visible = value


func _ready() -> void:
	add_to_group("christmas_lights")
	visible = shown
	_rebuild()


func _rebuild() -> void:
	if is_inside_tree():
		_build.call_deferred()


func _build() -> void:
	for n in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()
	_bulbs.clear()
	if not is_inside_tree() or get_parent() == null:
		return
	var parts := _read_house()
	var look: Dictionary = STYLES[_pick_style()]
	var door_box: AABB = parts.door
	if roof:
		_add_roof(parts.roof, look)
	if porch and parts.porch.size() > 0:
		_add_porch(parts.porch, look)
	if door and door_box.size != Vector3.ZERO:
		_add_door(door_box, look)
	if bushes and parts.bush.size() > 0:
		_add_bushes(parts.bush, look)
	_make_bulbs()
	if porch_glow and door_box.size != Vector3.ZERO and not _low_graphics():
		var light := OmniLight3D.new()
		light.name = "PorchGlow"
		light.position = Vector3(door_box.get_center().x, door_box.position.y + 2.0, door_box.end.z + 1.4)
		light.light_color = look.glow
		light.omni_range = 5.0
		light.omni_attenuation = 1.4
		light.light_energy = 0.0
		light.visible = false
		light.set_meta("night_energy", 1.3)
		light.add_to_group("night_lights")
		_keep(light)


# --- Reading the house model ---------------------------------------------

## Finds the roof triangles, the front door box, the porch ceiling and the
## bush triangles, in this node's space.
func _read_house() -> Dictionary:
	var roof_tris := PackedVector3Array()
	var porch_pts := PackedVector3Array()
	var bush_tris := PackedVector3Array()
	var door_pts := PackedVector3Array()
	var to_me := global_transform.affine_inverse()
	for mi in get_parent().find_children("*", "MeshInstance3D", true, false):
		if is_ancestor_of(mi) or mi.mesh == null:
			continue
		var xf: Transform3D = to_me * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			var mat_name := mat.resource_name.to_lower() if mat != null else ""
			var kind := ""
			if mat_name.contains("roof"):
				kind = "roof"
			elif mat_name.contains("door") and not mat_name.contains("garage"):
				kind = "door"
			elif mat_name.contains("porchceiling"):
				kind = "porch"
			elif mat_name.contains("boxwood") or mat_name.contains("bush") or mat_name.contains("shrub") or mat_name.contains("hedge"):
				kind = "bush"
			if kind == "":
				continue
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var tris := PackedVector3Array()
			if idx == null or idx.size() == 0:
				for v in verts:
					tris.append(xf * v)
			else:
				for i in idx:
					tris.append(xf * verts[i])
			match kind:
				"roof": roof_tris.append_array(tris)
				"door": door_pts.append_array(tris)
				"porch": porch_pts.append_array(tris)
				"bush": bush_tris.append_array(tris)
	# The front door: the door part that sits furthest forward (+Z is the front)
	var door_box := AABB()
	if door_pts.size() > 0:
		var front := -INF
		for p in door_pts:
			front = maxf(front, p.z)
		var first := true
		for p in door_pts:
			if p.z > front - 0.4:
				if first:
					door_box = AABB(p, Vector3.ZERO)
					first = false
				else:
					door_box = door_box.expand(p)
	return {"roof": roof_tris, "door": door_box, "porch": porch_pts, "bush": bush_tris}


func _pick_style() -> Style:
	if style != Style.SURPRISE:
		return style
	# Same house spot, same lights, every time the level loads
	var p := global_position
	_rng.seed = hash(Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0)))
	return (1 + _rng.randi() % (Style.size() - 1)) as Style


func _low_graphics() -> bool:
	if Engine.is_editor_hint():
		return false
	var graphics := get_node_or_null("/root/Graphics")
	return graphics != null and int(graphics.get("quality")) == 0


# --- Placing the strings -------------------------------------------------

func _add_roof(tris: PackedVector3Array, look: Dictionary) -> void:
	var segs := []  # [a, b, outward]
	var seen := {}
	for t in range(0, tris.size() - 2, 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var n := (c - a).cross(b - a)  # Godot's front faces wind clockwise
		if n.length_squared() < 1e-8:
			continue
		n = n.normalized()
		if n.y < 0.25:
			continue  # walls, edges and the underside
		var pts := [a, b, c]
		var pair := []
		var out := Vector3(0, 0, 1)
		if n.z > 0.35 and n.z >= absf(n.x):
			# Roof slope that faces the street: its bottom edge is the eave
			var low := minf(a.y, minf(b.y, c.y))
			pair = _edge_where(pts, func(p): return absf(p.y - low) < 0.03)
			out = Vector3(n.x, 0, n.z).normalized()
		elif absf(n.x) > 0.35 and absf(n.z) < 0.35:
			# Slope facing the side: its front edge is a gable edge
			var fz := maxf(a.z, maxf(b.z, c.z))
			pair = _edge_where(pts, func(p): return absf(p.z - fz) < 0.03)
			if pair.size() == 2 and absf(pair[0].y - pair[1].y) < 0.3:
				pair = []
		elif n.y > 0.9:
			# Flat porch roof: its front edge
			var fz := maxf(a.z, maxf(b.z, c.z))
			pair = _edge_where(pts, func(p): return absf(p.z - fz) < 0.03)
			if pair.size() == 2 and absf(pair[0].x - pair[1].x) < 1.2:
				pair = []
		if pair.size() != 2:
			continue
		var key := _seg_key(pair[0], pair[1])
		if seen.has(key):
			continue
		seen[key] = true
		segs.append([pair[0], pair[1], out])
	var big: bool = look.big
	var spacing := 0.36 if big else 0.22
	var size := 1.0 if big else 0.6
	var index := 0
	for seg in segs:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var out: Vector3 = seg[2]
		var off := out * 0.07 + Vector3.DOWN * 0.06
		index = _string(a + off, b + off, spacing, look.roof, size, look.roof_blink, index)
		if look.has("icicles") and absf(a.y - b.y) < 0.05:
			_icicles(a + off + Vector3.DOWN * 0.05, b + off + Vector3.DOWN * 0.05, look)


## The two corners of a triangle that pass the test (or none).
func _edge_where(pts: Array, test: Callable) -> Array:
	var hits := []
	for p in pts:
		if test.call(p):
			hits.append(p)
	return hits if hits.size() == 2 else []


func _seg_key(a: Vector3, b: Vector3) -> String:
	var ka := "%.1f,%.1f,%.1f" % [a.x, a.y, a.z]
	var kb := "%.1f,%.1f,%.1f" % [b.x, b.y, b.z]
	return ka + "|" + kb if ka < kb else kb + "|" + ka


## Bulbs evenly along a straight line. Returns the next bulb number, so a
## chase runs on around corners.
func _string(a: Vector3, b: Vector3, spacing: float, colors: Array, size: float, blink: int, index := 0) -> int:
	var count := maxi(2, roundi(a.distance_to(b) / spacing))
	for i in count:
		var p := a.lerp(b, (i + 0.5) / count)
		_bulbs.append([p, colors[index % colors.size()], size, blink, index])
		index += 1
	return index


func _icicles(a: Vector3, b: Vector3, look: Dictionary) -> void:
	var count := maxi(1, roundi(a.distance_to(b) / 0.3))
	var colors: Array = look.icicles
	for i in count:
		var top := a.lerp(b, (i + 0.5) / count)
		var drops := 2 + _rng.randi() % 5  # 2 to 6 bulbs long
		for k in drops:
			var p := top + Vector3.DOWN * (0.12 * k)
			_bulbs.append([p, colors[(i + k) % colors.size()], 0.42, look.icicle_blink, k])


func _add_door(box: AABB, look: Dictionary) -> void:
	var gap := 0.22
	var z := box.end.z + 0.08
	var x0 := box.position.x - gap
	var x1 := box.end.x + gap
	var y0 := box.position.y + 0.05
	var y1 := box.end.y + gap
	var colors: Array = look.door
	var i := _string(Vector3(x0, y0, z), Vector3(x0, y1, z), 0.18, colors, 0.55, look.door_blink)
	i = _string(Vector3(x0, y1, z), Vector3(x1, y1, z), 0.18, colors, 0.55, look.door_blink, i)
	_string(Vector3(x1, y1, z), Vector3(x1, y0, z), 0.18, colors, 0.55, look.door_blink, i)
	if look.wreath:
		_add_wreath(Vector3(box.get_center().x, box.end.y - 0.6, box.end.z + 0.05))


func _add_wreath(at: Vector3) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.13
	ring.outer_radius = 0.27
	ring.rings = 12
	ring.ring_segments = 6
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.09, 0.26, 0.11)
	green.roughness = 0.9
	ring.material = green
	var wreath := MeshInstance3D.new()
	wreath.name = "Wreath"
	wreath.mesh = ring
	wreath.position = at
	wreath.rotation.x = PI / 2.0  # stand it up, facing the street
	wreath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_keep(wreath)
	var bow_mesh := BoxMesh.new()
	bow_mesh.size = Vector3(0.2, 0.09, 0.05)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.05, 0.06)
	bow_mesh.material = red
	var bow := MeshInstance3D.new()
	bow.name = "Bow"
	bow.mesh = bow_mesh
	bow.position = at + Vector3(0, -0.2, 0.05)
	bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_keep(bow)
	for i in 8:
		var ang := TAU * i / 8.0
		var p := at + Vector3(cos(ang) * 0.2, sin(ang) * 0.2, 0.06)
		_bulbs.append([p, [RED, WARM][i % 2], 0.4, TWINKLE, i])


func _add_porch(pts: PackedVector3Array, look: Dictionary) -> void:
	var front := -INF
	var low := INF
	var x0 := INF
	var x1 := -INF
	for p in pts:
		front = maxf(front, p.z)
		low = minf(low, p.y)
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
	var swags := maxi(1, roundi((x1 - x0) / 2.4))
	var width := (x1 - x0) / swags
	var index := 0
	for s in swags:
		var count := maxi(3, roundi(width / 0.2))
		for i in count + 1:
			var f := float(i) / count
			var x := x0 + width * (s + f)
			var sag := 0.38 * 4.0 * f * (1.0 - f)  # a hanging curve
			var p := Vector3(x, low - 0.08 - sag, front + 0.06)
			_bulbs.append([p, look.door[index % look.door.size()], 0.5, look.door_blink, index])
			index += 1


func _add_bushes(tris: PackedVector3Array, look: Dictionary) -> void:
	var tops := []
	var total := 0.0
	for t in range(0, tris.size() - 2, 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var n := (c - a).cross(b - a)
		var area := n.length() * 0.5
		if area < 1e-5 or n.normalized().y < 0.15:
			continue
		total += area
		tops.append([a, b, c, n.normalized(), total])
	if tops.is_empty():
		return
	var count := clampi(roundi(total * 5.0), 4, 70)
	var colors: Array = look.bush
	for i in count:
		var pick := _rng.randf() * total
		var tri: Array = tops[0]
		for entry in tops:
			if entry[4] >= pick:
				tri = entry
				break
		var u := _rng.randf()
		var v := _rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var p: Vector3 = tri[0] + (tri[1] - tri[0]) * u + (tri[2] - tri[0]) * v + tri[3] * 0.03
		_bulbs.append([p, colors[i % colors.size()], 0.4, look.bush_blink, i])


# --- Making the nodes ----------------------------------------------------

func _make_bulbs() -> void:
	if _bulbs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _shared_bulb()
	mm.instance_count = _bulbs.size()
	for i in _bulbs.size():
		var b: Array = _bulbs[i]
		var s: float = b[2]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s * 1.3, s)), b[0]))
		mm.set_instance_color(i, b[1])
		mm.set_instance_custom_data(i, Color(_rng.randf(), float(b[4]), b[3] / 10.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bulbs"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 220.0
	_keep(mmi)


static func _shared_bulb() -> SphereMesh:
	if _bulb_mesh == null:
		_bulb_mesh = SphereMesh.new()
		_bulb_mesh.radius = 0.06
		_bulb_mesh.height = 0.12
		_bulb_mesh.radial_segments = 8
		_bulb_mesh.rings = 4
		var mat := ShaderMaterial.new()
		mat.shader = BULB_SHADER
		mat.set_shader_parameter("lights_on", _night)
		_bulb_mesh.material = mat
	return _bulb_mesh


## Adds a made node without saving it into the scene.
func _keep(node: Node) -> void:
	add_child(node, false, Node.INTERNAL_MODE_BACK)
	_made.append(node)
