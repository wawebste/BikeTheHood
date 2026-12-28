class_name WindowLights
extends Node3D
## House windows that light up at dusk, one room after another, and go dark
## at bedtime. Some houses have a TV flickering in the front room.
##
## Every house gets a thin pane just in front of each window. The panes only
## show at night, so the houses look the same as before by day. Which
## windows light up, and when, comes from the house's own dice, so each house
## keeps its habits. The timing is worked out in shaders/window_glow.gdshader.

const SHADER := preload("res://shaders/window_glow.gdshader")

static var _meshes := {}

var life: NeighborhoodLife
var _mat: ShaderMaterial
var _panes: Array[MeshInstance3D] = []
var _wait := 0.0


func _ready() -> void:
	life = get_parent()
	name = "WindowLights"
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	for h in life.houses:
		var hm: HouseModel = h.model
		if hm.windows.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _pane_mesh(h.node.scene_file_path, hm)
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = 260.0
		add_child(mi)
		mi.global_transform = h.node.global_transform
		mi.set_instance_shader_parameter("house", h.dice)
		_panes.append(mi)
	_update()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.2
		_update()


func _update() -> void:
	var on := life.day_night.lights_on() if life.day_night != null else 0.0
	visible = on > 0.02
	if visible:
		_mat.set_shader_parameter("dusk", on)
		# Hours since noon, so the evening and the small hours are in order.
		_mat.set_shader_parameter("evening", fposmod(life.hour() - 12.0, 24.0))


## One quad per window. UV goes across the window; UV2 is the window's own
## dice and how high up it is.
static func _pane_mesh(path: String, hm: HouseModel) -> ArrayMesh:
	if _meshes.has(path):
		return _meshes[path]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in hm.windows.size():
		var w: Array = hm.windows[i]
		var c: Vector3 = w[0]
		var out: Vector3 = w[1]
		var right: Vector3 = w[2] * float(w[3])
		var up := Vector3.UP * float(w[4])
		var dice := fposmod(sin(i * 91.17 + 3.1) * 4375.85, 1.0)
		var front := 1.0 if out.z > 0.5 and c.y < 5.0 else 0.0
		# Neighboring panes of one wide window belong to the same room.
		for j in i:
			var o: Array = hm.windows[j]
			if o[1].is_equal_approx(out) and absf(o[0].y - c.y) < 0.4 and o[0].distance_to(c) < float(w[3]) + float(o[3]) + 0.5:
				dice = fposmod(sin(j * 91.17 + 3.1) * 4375.85, 1.0)
				break
		var corners := [[c - right - up, Vector2(0, 0)], [c - right + up, Vector2(0, 1)], [c + right + up, Vector2(1, 1)], [c + right - up, Vector2(1, 0)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(out)
			st.set_uv(corners[k][1])
			st.set_uv2(Vector2(dice, front))
			st.add_vertex(corners[k][0])
	_meshes[path] = st.commit()
	return _meshes[path]
