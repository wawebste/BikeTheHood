class_name Weather
extends Node3D
## Rain showers that roll in now and then: the sky goes gray, the streets get
## wet and shiny, puddles fill up along the curb (ride through one!), and
## the neighbors put up umbrellas. A minute or so later the sun is back and
## everything dries.
##
## Press F9 in the game to start or stop a shower. "Rain showers" in Settings
## turns them off. It doesn't rain in winter.

## Seconds of dry weather between showers, and how long a shower lasts.
const DRY := Vector2(240.0, 540.0)
const SHOWER := Vector2(60.0, 100.0)
const PUDDLE_EVERY := 17.0
const PUDDLE_SEE := 75.0

## True while it's raining (for people, trucks...).
static var raining := false

## How hard it's raining right now (0-1).
var amount := 0.0
## How wet the ground is (0-1). Follows the rain, and dries slowly.
var wet := 0.0

var life: NeighborhoodLife
var _on := false
var _left := 0.0
var _drops: GPUParticles3D
var _drop_mat: ShaderMaterial
var _sound: AudioStreamPlayer
var _puddle_mat: ShaderMaterial
var _puddle_root: Node3D
var _puddles: Array[Vector3] = []
var _pavement: Array = []
var _splash: GPUParticles3D
var _splash_wait := 0.0
var _last_wet := -1.0


func _ready() -> void:
	life = get_parent()
	name = "Weather"
	raining = false
	_left = randf_range(150.0, 330.0)
	_make_drops()
	_make_puddles()
	_sound = AudioStreamPlayer.new()
	_sound.stream = Sound.stream("rain")
	_sound.volume_db = -60.0
	add_child(_sound)
	_splash = LifeKit.water(70, 0.8, Vector2(2.0, 4.6), 55.0, Vector3.UP, 0.06)
	_splash.one_shot = true
	_splash.explosiveness = 0.95
	_splash.emitting = false
	add_child(_splash)
	_dress()


func _exit_tree() -> void:
	raining = false
	if life != null and is_instance_valid(life.day_night):
		life.day_night.weather_dim = 0.0


func can_rain() -> bool:
	return Game.rain and life.kind() != Season.Kind.WINTER


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9 and not Game.in_title_menu:
		if _on:
			stop()
		elif life.kind() != Season.Kind.WINTER:
			start(120.0)


func start(seconds := 80.0) -> void:
	_on = true
	_left = seconds


func stop() -> void:
	_on = false
	_left = randf_range(DRY.x, DRY.y)


func _process(delta: float) -> void:
	_left -= delta
	if _on and (_left <= 0.0 or life.kind() == Season.Kind.WINTER):
		stop()
	elif not _on and _left <= 0.0:
		if can_rain() and not Game.in_title_menu:
			start(randf_range(SHOWER.x, SHOWER.y))
		else:
			_left = 60.0
	amount = move_toward(amount, 1.0 if _on else 0.0, delta / 7.0)
	wet = move_toward(wet, 1.0, delta * amount / 14.0) if amount > 0.3 else move_toward(wet, 0.0, delta / 55.0)
	if life.kind() == Season.Kind.WINTER:
		wet = 0.0
		amount = move_toward(amount, 0.0, delta)
	raining = amount > 0.25
	_show()
	_ride_through(delta)


func _show() -> void:
	var cam := get_viewport().get_camera_3d()
	_drops.emitting = amount > 0.05
	_drops.amount_ratio = clampf(amount, 0.05, 1.0)
	_drops.visible = amount > 0.0
	if cam != null and amount > 0.0:
		var ahead := -cam.global_basis.z
		ahead.y = 0.0
		_drops.global_position = cam.global_position + ahead.normalized() * 6.0 + Vector3.UP * 8.0
	if life.day_night != null:
		life.day_night.weather_dim = amount
		_drop_mat.set_shader_parameter("light", lerpf(0.25, 1.0, life.day_night.daylight()))
	if amount > 0.02 and not _sound.playing:
		_sound.play()
	elif amount <= 0.02 and _sound.playing:
		_sound.stop()
	_sound.volume_db = linear_to_db(maxf(0.001, amount * 0.42))
	_puddle_root.visible = wet > 0.02
	if _puddle_root.visible:
		_puddle_mat.set_shader_parameter("wet", wet)
		_puddle_mat.set_shader_parameter("rain", amount)
	if absf(wet - _last_wet) > 0.01 or (wet == 0.0 and _last_wet != 0.0):
		_last_wet = wet
		if _pavement.is_empty():
			_dress()
		for m: ShaderMaterial in _pavement:
			m.set_shader_parameter("wet", wet)


## The street materials that get wet (YardLife makes them).
func _dress() -> void:
	_pavement.clear()
	for n in life.level().find_children("*", "", true, false):
		if n is YardLife:
			_pavement.append_array(n.pavement_materials())


func _make_drops() -> void:
	_drops = GPUParticles3D.new()
	_drops.amount = 900 if life.low_quality() else 2600
	_drops.lifetime = 0.75
	_drops.local_coords = false
	_drops.emitting = false
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 18, 32))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(13, 2, 13)
	m.direction = Vector3(-0.04, -1, -0.02)
	m.spread = 0.5
	m.initial_velocity_min = 13.0
	m.initial_velocity_max = 16.0
	m.gravity = Vector3.ZERO
	_drops.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.5)
	_drop_mat = ShaderMaterial.new()
	_drop_mat.shader = preload("res://shaders/rain_streak.gdshader")
	q.material = _drop_mat
	_drops.draw_pass_1 = q
	add_child(_drops)


# --- Puddles -------------------------------------------------------------------------------

## Along the curbs, every so often, following the bumps of the street.
func _make_puddles() -> void:
	_puddle_root = Node3D.new()
	_puddle_root.name = "Puddles"
	add_child(_puddle_root)
	_puddle_mat = ShaderMaterial.new()
	_puddle_mat.shader = preload("res://shaders/puddle.gdshader")
	var dice := RandomNumberGenerator.new()
	dice.seed = 90210
	var cells := {}
	for line: PackedVector3Array in life.streets:
		var next := dice.randf_range(6.0, PUDDLE_EVERY)
		var gone := 0.0
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			gone += a.distance_to(b)
			if gone < next:
				continue
			next = gone + PUDDLE_EVERY * dice.randf_range(0.6, 1.5)
			var fwd := b - a
			fwd.y = 0.0
			fwd = fwd.normalized()
			var side := fwd.cross(Vector3.UP) * (1.0 if dice.randf() < 0.5 else -1.0)
			var off := dice.randf_range(2.0, 3.9)
			var p := a + side * off
			# Not where streets meet or end.
			if absf(life.from_street(p) - off) > 0.35:
				continue
			_add_puddle(cells, p, fwd, dice.randf_range(0.9, 1.7), dice.randf_range(0.6, 0.95))
	for key in cells:
		var st: SurfaceTool = cells[key]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _puddle_mat
		mi.visibility_range_end = PUDDLE_SEE + 25.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_puddle_root.add_child(mi)


func _add_puddle(cells: Dictionary, p: Vector3, fwd: Vector3, long: float, wide: float) -> void:
	var key := Vector2i(floori(p.x / 48.0), floori(p.z / 48.0))
	if not cells.has(key):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		cells[key] = made
	var st: SurfaceTool = cells[key]
	var side := fwd.cross(Vector3.UP)
	const N := 4
	var grid := []
	for i in N + 1:
		for j in N + 1:
			var uv := Vector2(i * 2.0 / N - 1.0, j * 2.0 / N - 1.0)
			grid.append([life.ground(p + fwd * uv.x * long + side * uv.y * wide) + Vector3.UP * 0.022, uv])
	for i in N:
		for j in N:
			var a: Array = grid[i * (N + 1) + j]
			var b: Array = grid[(i + 1) * (N + 1) + j]
			var c: Array = grid[(i + 1) * (N + 1) + j + 1]
			var d: Array = grid[i * (N + 1) + j + 1]
			for q: Array in [a, c, b, a, d, c]:
				st.set_normal(Vector3.UP)
				st.set_uv(q[1])
				st.add_vertex(q[0])
	_puddles.append(life.ground(p))


func _ride_through(delta: float) -> void:
	_splash_wait -= delta
	if wet < 0.3 or _splash_wait > 0.0 or life.player == null:
		return
	var v := life.player.velocity
	if Vector2(v.x, v.z).length() < 1.8:
		return
	var me := life.player_at()
	for p in _puddles:
		if absf(p.x - me.x) < 1.1 and absf(p.z - me.z) < 1.1 and absf(p.y - me.y) < 0.8:
			_splash_wait = 0.7
			_splash.global_position = p + (me - p) * 0.5 + Vector3.UP * 0.05
			_splash.restart()
			_splash.emitting = true
			Sound.play_at("splash", me, -1.0, randf_range(0.85, 1.1), 8.0)
			return
