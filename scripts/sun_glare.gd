class_name SunGlare
extends MeshInstance3D
## The beating summer sun: glare, lens flare and heat shimmer over the whole
## screen (shaders/sun_glare.gdshader). The Season node adds one in summer
## while the game runs, and takes it away in other seasons.
##
## It follows whatever camera is in use, fades out at dusk (with DayNight)
## and hides the sun's flare when a house or a tree is in front of it.

const SHADER := preload("res://shaders/sun_glare.gdshader")

## How strong the whole effect is (0-1.5).
@export_range(0.0, 1.5, 0.05) var amount := 1.0
## Wobbly hot air over the far street.
@export var heat_shimmer := true

var _mat := ShaderMaterial.new()
var _sun: DirectionalLight3D
var _day_night: Node


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.custom_aabb = AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
	mesh = quad
	_mat.shader = SHADER
	_mat.render_priority = 100  # after everything else
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	var level := get_parent()
	while level != null and level.get_parent() != null and level.get_parent() != get_tree().root:
		level = level.get_parent()
	if level != null:
		for n in level.find_children("*", "DirectionalLight3D", true, false):
			_sun = n
			break
		for n in level.find_children("*", "Node", true, false):
			if n.get_script() != null and n.get_script().get_global_name() == "DayNight":
				_day_night = n
				break


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _sun == null or not is_instance_valid(_sun):
		visible = false
		return
	# Stay with the camera so the quad is never culled.
	global_position = cam.global_position
	var to_sun := _sun.global_transform.basis.z.normalized()
	var day := 1.0
	if _day_night != null and _day_night.has_method("daylight"):
		day = _day_night.daylight()
	# Strongest with the sun high, gone at night.
	var height := clampf(to_sun.y / 0.35, 0.0, 1.0)
	var strength := amount * day * smoothstep(0.0, 1.0, height)
	visible = strength > 0.01
	if not visible:
		return
	var far := cam.global_position + to_sun * 1000.0
	var in_front := not cam.is_position_behind(far)
	var size := get_viewport().get_visible_rect().size
	var uv := Vector2(0.5, -1.0)
	if in_front:
		uv = cam.unproject_position(far) / size
	_mat.set_shader_parameter("sun_uv", uv)
	_mat.set_shader_parameter("sun_in_front", 1.0 if in_front else 0.0)
	_mat.set_shader_parameter("facing", maxf(0.0, (-cam.global_transform.basis.z).dot(to_sun)))
	_mat.set_shader_parameter("strength", strength)
	var c := _sun.light_color
	_mat.set_shader_parameter("sun_color", Vector3(c.r, c.g * 0.96, c.b * 0.85))
	var graphics := get_node_or_null("/root/Graphics")
	var low := graphics != null and int(graphics.get("quality")) == 0
	_mat.set_shader_parameter("shimmer", 0.0 if (low or not heat_shimmer) else 1.0)
