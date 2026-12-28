class_name SkyLife
extends Node3D
## Clouds that drift over the neighborhood, and smoke from the chimneys when
## it's cold out (fall and winter).
##
## Only the chimneys closest to you smoke: a handful of smoke puffers move
## from house to house as you ride.

const PUFFERS := 7
const SEE := 130.0
## Season.Kind -> how much of the sky the clouds cover.
const COVER := {Season.Kind.SUMMER: 0.36, Season.Kind.AUTUMN: 0.5, Season.Kind.SPRING: 0.44, Season.Kind.WINTER: 0.52}

var life: NeighborhoodLife
var _chimneys: Array[Vector3] = []
var _smoke: Array[GPUParticles3D] = []
var _at: Array[int] = []
var _clouds: MeshInstance3D
var _mat: ShaderMaterial
var _drift := Vector2(randf(), randf())
var _check := 0.0


func _ready() -> void:
	life = get_parent()
	name = "SkyLife"
	if life.chimney_smoke:
		for h in life.houses:
			if h.model.chimney != null and life.roll(h, 81) < 0.7:
				_chimneys.append(h.node.global_transform * h.model.chimney)
		for i in mini(PUFFERS if not life.low_quality() else 4, _chimneys.size()):
			var s := _make_smoke()
			add_child(s)
			_smoke.append(s)
			_at.append(-1)
	if life.clouds:
		_make_clouds()


func _make_smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 34
	p.lifetime = 7.0
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 14, 18))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.12
	m.direction = Vector3.UP
	m.spread = 9.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.12, 0.03, 0.05)
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.angular_velocity_min = -12.0
	m.angular_velocity_max = 12.0
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 2.6))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	m.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	m.color_ramp = fade_tex
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.8, 0.81, 0.85)
	mat.albedo_texture = _puff()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = mat
	p.draw_pass_1 = q
	return p


static func _puff() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _make_clouds() -> void:
	var tex := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 5
	tex.noise = n
	tex.seamless = true
	tex.width = 512
	tex.height = 512
	tex.generate_mipmaps = true
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/clouds.gdshader")
	_mat.render_priority = -100  # behind smoke, rain and glass
	_mat.set_shader_parameter("noise", tex)
	var ball := SphereMesh.new()
	ball.radius = 10.0
	ball.height = 10.0
	ball.is_hemisphere = true
	ball.radial_segments = 32
	ball.rings = 12
	_clouds = MeshInstance3D.new()
	_clouds.mesh = ball
	_clouds.material_override = _mat
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_clouds.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(_clouds)


func _process(delta: float) -> void:
	if _mat != null:
		var wind := 0.35 + 0.65 * life.windy()
		_drift += Vector2(0.0011, 0.0005) * delta * wind * 2.0
		_mat.set_shader_parameter("drift", _drift)
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	if _mat != null:
		_color_clouds()
	if not _smoke.is_empty():
		_move_smoke()


func _color_clouds() -> void:
	var day := life.day_night.daylight() if life.day_night != null else 1.0
	var rain: float = life.weather.amount if life.weather != null else 0.0
	var h := life.hour()
	# Pink and gold around sunrise and sunset
	var low := maxf(1.0 - absf(h - 6.6) / 1.2, 1.0 - absf(h - 19.2) / 1.4)
	var bright := Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.72, 0.55), clampf(low, 0.0, 1.0) * 0.8)
	var shade := Color(0.72, 0.76, 0.83).lerp(Color(0.66, 0.5, 0.58), clampf(low, 0.0, 1.0) * 0.8)
	bright = bright.lerp(Color(0.62, 0.65, 0.7), rain)
	shade = shade.lerp(Color(0.42, 0.45, 0.5), rain)
	var light := lerpf(0.05, 1.0, day)
	_mat.set_shader_parameter("bright", bright * Color(light, light, light * (1.0 + 0.4 * (1.0 - day))))
	_mat.set_shader_parameter("shade", shade * Color(light, light, light * (1.0 + 0.4 * (1.0 - day))))
	_mat.set_shader_parameter("cover", lerpf(COVER.get(life.kind(), 0.45), 0.95, rain))
	_mat.set_shader_parameter("strength", lerpf(0.5, 0.85, day))


func _move_smoke() -> void:
	var cold := life.kind() == Season.Kind.WINTER or life.kind() == Season.Kind.AUTUMN
	var me := life.player_at()
	var order := range(_chimneys.size())
	order.sort_custom(func(a, b): return _chimneys[a].distance_squared_to(me) < _chimneys[b].distance_squared_to(me))
	var wanted := []
	if cold and not life.is_raining():
		for i in order:
			if wanted.size() < _smoke.size() and _chimneys[i].distance_to(me) < SEE:
				wanted.append(i)
	for k in _smoke.size():
		if _at[k] in wanted:
			wanted.erase(_at[k])
		else:
			_at[k] = -1
	for k in _smoke.size():
		var s := _smoke[k]
		if _at[k] < 0 and not wanted.is_empty():
			_at[k] = wanted.pop_front()
			s.global_position = _chimneys[_at[k]] + Vector3.UP * 0.05
			s.preprocess = 6.0
			s.restart()
		s.emitting = _at[k] >= 0
	var gust := 0.12 + 0.28 * life.windy()
	var day := life.day_night.daylight() if life.day_night != null else 1.0
	for s in _smoke:
		var mat := (s.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		mat.albedo_color = Color(0.1, 0.11, 0.15).lerp(Color(0.84, 0.85, 0.89), day)
		(s.process_material as ParticleProcessMaterial).gravity = Vector3(gust, 0.03, gust * 0.4)
