class_name SkidMarks
extends MultiMeshInstance3D
## Dark rubber marks left on the ground by a skidding tire. Each mark is a
## thin strip from the last point to the new one. Old marks fade away, and the
## oldest are reused once `max_marks` is reached, so this never grows.

@export var max_marks: int = 600
## How wide the biggest skid's marks are. Small skids leave thinner ones.
@export var width: float = 0.09
@export var color: Color = Color(0.07, 0.07, 0.08, 0.85)
## Seconds a mark stays before it starts to fade.
@export var lifetime: float = 12.0
@export var fade_time: float = 3.0

var _born: PackedFloat64Array
var _dark: PackedFloat32Array  # each mark's own see-through amount
var _next: int = 0
var _used: int = 0
var _clock: float = 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var strip := PlaneMesh.new()
	strip.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	strip.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = strip
	mm.instance_count = max_marks
	mm.visible_instance_count = 0
	multimesh = mm
	_born.resize(max_marks)
	_dark.resize(max_marks)


## Adds a strip of rubber from `from` to `to`, lying on a surface facing `normal`.
## `amount` (0 to 1) is how hard the tire skids: more is wider and darker.
func add_mark(from: Vector3, to: Vector3, normal: Vector3, amount := 1.0) -> void:
	var length: float = from.distance_to(to)
	if length < 0.005 or length > 2.0:
		return
	var up: Vector3 = normal.normalized()
	var along: Vector3 = (to - from) / length
	var side: Vector3 = up.cross(along).normalized()
	along = side.cross(up)
	var basis := Basis(side * width * lerpf(0.55, 1.0, amount), up, along * (length + width * 0.5))
	var center: Vector3 = (from + to) * 0.5 + up * 0.012
	multimesh.set_instance_transform(_next, Transform3D(basis, center))
	_dark[_next] = color.a * lerpf(0.4, 1.0, amount)
	multimesh.set_instance_color(_next, Color(color, _dark[_next]))
	_born[_next] = _clock
	_next = (_next + 1) % max_marks
	_used = mini(_used + 1, max_marks)
	multimesh.visible_instance_count = _used


func _process(delta: float) -> void:
	_clock += delta
	if _used == 0:
		return
	# Fade marks near the end of their life.
	for i in _used:
		var age: float = _clock - _born[i]
		if age > lifetime:
			var a: float = clampf(1.0 - (age - lifetime) / fade_time, 0.0, 1.0)
			multimesh.set_instance_color(i, Color(color, _dark[i] * a))
