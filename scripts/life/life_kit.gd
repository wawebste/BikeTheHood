class_name LifeKit
extends RefCounted
## Little helpers shared by the scripts that bring the neighborhood to life
## (scripts/life/).

const PROP_SHADER := preload("res://shaders/life_prop.gdshader")

## What the parts of a model do, by part name. Stored in the vertex color's
## alpha, where shaders/life_prop.gdshader reads it.
const MOVES := {"Cloth": 0.75, "Spin": 0.5, "Sway": 0.25, "WingL": 0.6, "WingR": 0.4}

static var _meshes := {}
static var _materials: Array[ShaderMaterial] = []
static var _breeze := 1.0


## Where a node sits compared to an ancestor, without needing the scene tree.
static func to_root(n: Node3D, root: Node) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## A whole model as one mesh with one material (plus one for its glowing
## lamps), with its colors on the vertices, so it draws in one or two calls.
## Parts called Cloth, Spin or Sway move in the wind. `line` is the way a
## Cloth part's fixed edge runs (from the part's origin). `lift` lights it a
## little by itself, for things that are always in the shade.
static func mesh_of(model_path: String, line := Vector3.RIGHT, lift := 0.0) -> ArrayMesh:
	var key := "%s/%s" % [model_path, lift]
	if _meshes.has(key):
		return _meshes[key]
	var inst: Node3D = (load(model_path) as PackedScene).instantiate()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_mat: Material = null
	var pivot := Vector3.ZERO
	var list := inst.find_children("*", "MeshInstance3D", true, false)
	if inst is MeshInstance3D:
		list.append(inst)
	for mi: MeshInstance3D in list:
		var xf := to_root(mi, inst) if mi != inst else Transform3D.IDENTITY
		var move := 1.0
		for part: String in MOVES:
			if String(mi.name) == part:
				move = MOVES[part]
				pivot = xf.origin
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var color := mat.albedo_color if mat != null else Color.WHITE
			color.a = move
			var glows := mat != null and mat.resource_name == "LampGlow"
			if glows:
				glow_mat = mat
			var to := glow if glows else st
			var arrays := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null or idx.is_empty():
				idx = PackedInt32Array(range(v.size()))
			for i in idx:
				var p := xf * v[i]
				# How far this bit of cloth is from the edge that holds it.
				var loose := (p - xf.origin).cross(line.normalized()).length() if move == 0.75 else 0.0
				to.set_color(color)
				to.set_normal((xf.basis * n[i]).normalized())
				to.set_uv(Vector2(loose, 0.0))
				to.add_vertex(p)
	inst.free()
	var mesh := ArrayMesh.new()
	st.index()
	st.commit(mesh)
	var sm := ShaderMaterial.new()
	sm.shader = PROP_SHADER
	sm.set_shader_parameter("pivot", pivot)
	sm.set_shader_parameter("lift", lift)
	sm.set_shader_parameter("breeze", _breeze)
	_materials.append(sm)
	mesh.surface_set_material(0, sm)
	if glow_mat != null:
		glow.index()
		glow.commit(mesh)
		mesh.surface_set_material(1, glow_mat)
	_meshes[key] = mesh
	return mesh


## Where a model is fixed to the house (its part called Mount).
static func mount_of(model_path: String) -> Vector3:
	var inst: Node3D = (load(model_path) as PackedScene).instantiate()
	var at := Vector3.ZERO
	var m := inst.find_child("Mount", true, false) as Node3D
	if m != null:
		at = to_root(m, inst).origin
	inst.free()
	return at


## How windy it is (0-1), for everything that moves in the wind.
static func set_breeze(amount: float) -> void:
	if is_equal_approx(amount, _breeze):
		return
	_breeze = amount
	for m in _materials:
		m.set_shader_parameter("breeze", amount)


## Many copies of one mesh, drawn in batches so only the near ones are drawn.
static func scatter(parent: Node3D, mesh: Mesh, spots: Array, see := 80.0, shadows := false, batch := 48.0) -> void:
	var cells := {}
	for xf: Transform3D in spots:
		var key := Vector2i(floori(xf.origin.x / batch), floori(xf.origin.z / batch))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(xf)
	for key in cells:
		var list: Array = cells[key]
		var middle := Vector3.ZERO
		for xf: Transform3D in list:
			middle += xf.origin / list.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var xf: Transform3D = list[i]
			xf.origin -= middle
			mm.set_instance_transform(i, xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = see
		mmi.visibility_range_end_margin = 6.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.position = middle
		parent.add_child(mmi)


## A burst or stream of water drops: small, pale, falling back down.
static func water(amount: int, lifetime: float, speed: Vector2, spread: float, direction := Vector3.UP, size := 0.045) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 8, 16))
	var m := ParticleProcessMaterial.new()
	m.direction = direction
	m.spread = spread
	m.initial_velocity_min = speed.x
	m.initial_velocity_max = speed.y
	m.gravity = Vector3(0, -9.0, 0)
	m.scale_min = 0.5
	m.scale_max = 1.3
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.45, size * 2.8)
	# Little streaks along the way they fly.
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.93, 0.97, 1.0, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.56, 0.62)
	mat.emission_energy_multiplier = 0.5
	mat.roughness = 0.2
	q.material = mat
	p.draw_pass_1 = q
	return p


## Words that pop up over something for a moment ("Yum!").
static func pop_text(parent: Node3D, text: String, at: Vector3, color: Color, seconds := 1.6) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.009
	label.font_size = 80
	label.outline_size = 24
	label.modulate = color
	label.outline_modulate = Color(0.12, 0.08, 0.1)
	label.render_priority = 10
	label.outline_render_priority = 9
	parent.add_child(label)
	label.position = at
	label.scale = Vector3.ONE * 0.3
	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(seconds)
	tw.tween_property(label, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.3)
	tw.tween_callback(label.queue_free)
