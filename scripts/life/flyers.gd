class_name Flyers
extends Node3D
## Small things that fly: robins that hop around on the lawns and take off
## when you ride close, butterflies around the flowers, and fireflies over
## the grass on warm nights.

const BIRD := "res://assets/bird_robin.glb"
const SCARE := 7.5
const NEAR := 55.0

var life: NeighborhoodLife
var _flocks: Array[Dictionary] = []
var _butterflies: Node3D
var _fireflies: Node3D
var _glow: ShaderMaterial
var _check := 0.0
var _birds_out := true


func _ready() -> void:
	life = get_parent()
	name = "Flyers"
	if life.birds_and_butterflies:
		_make_birds()
		_make_butterflies()
	if life.fireflies:
		_make_fireflies()


# --- Birds ---------------------------------------------------------------------------

func _make_birds() -> void:
	var mesh := LifeKit.mesh_of(BIRD).duplicate() as ArrayMesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bird.gdshader")
	mesh.surface_set_material(0, mat)
	for h in life.houses:
		if life.roll(h, 71) > (0.5 if h.near < 120.0 else 0.22):
			continue
		var spot = life.lawn_spot(h, 1.0)
		if spot == null:
			continue
		var count := 3 + int(life.roll(h, 72) * 4.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = count
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = NEAR
		mmi.custom_aabb = AABB(Vector3(-30, -3, -30), Vector3(60, 25, 60))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		mmi.global_position = spot
		var birds := []
		for i in count:
			var p: Vector3 = spot + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6))
			birds.append({"home": life.ground(p) - spot, "at": life.ground(p) - spot, "yaw": randf() * TAU, "wait": randf() * 2.0, "hop": 1.0, "from": Vector3.ZERO, "to": Vector3.ZERO, "v": Vector3.ZERO, "beat": randf()})
		_flocks.append({"node": mmi, "mm": mm, "birds": birds, "flying": false, "gone": 0.0})
		_draw_flock(_flocks[-1])


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_birds_out = not life.is_night() and life.hour() > 5.5
		var k := life.kind()
		if _butterflies != null:
			_butterflies.visible = _birds_out and not life.is_raining() and life.hour() < 19.0 and (k == Season.Kind.SPRING or k == Season.Kind.SUMMER)
		if _fireflies != null:
			var on := life.day_night.lights_on() if life.day_night != null else 0.0
			_fireflies.visible = on > 0.5 and not life.is_raining() and (k == Season.Kind.SUMMER or k == Season.Kind.SPRING)
			_glow.set_shader_parameter("amount", smoothstep(0.5, 1.0, on))
	var me := life.player_at()
	for f in _flocks:
		var node: Node3D = f.node
		if f.gone > 0.0:
			f.gone -= delta
			if f.gone <= 0.0:
				if me.distance_to(node.global_position) < 26.0:
					f.gone = 3.0  # not while the bike is still around
				else:
					for b in f.birds:
						b.at = b.home
						b.hop = 1.0
					f.flying = false
			node.visible = f.gone <= 0.0 and _birds_out
			continue
		node.visible = _birds_out
		var d := me.distance_to(node.global_position)
		if not _birds_out or d > NEAR:
			if f.flying:
				f.gone = 20.0
			continue
		if not f.flying and d < SCARE:
			_scare(f, me)
		if f.flying:
			_fly(f, delta)
		else:
			_hop(f, delta)
		_draw_flock(f)


func _scare(f: Dictionary, me: Vector3) -> void:
	f.flying = true
	f["time"] = 0.0
	Sound.play_at("flutter", f.node.global_position + Vector3.UP, -5.0, randf_range(0.95, 1.1), 7.0)
	var away: Vector3 = f.node.global_position - me
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	for b in f.birds:
		var dir := away.rotated(Vector3.UP, randf_range(-0.9, 0.9))
		b.v = dir * randf_range(4.0, 6.5) + Vector3.UP * randf_range(3.2, 5.0)
		b.wait = randf() * 0.35


func _fly(f: Dictionary, delta: float) -> void:
	f.time += delta
	for b in f.birds:
		if f.time < b.wait:
			continue
		b.at += b.v * delta
		b.v.y = lerpf(b.v.y, 2.6, delta)
		b.v += Vector3(b.v.x, 0, b.v.z).normalized() * delta * 1.5
		b.yaw = atan2(b.v.x, b.v.z)
	if f.time > 5.0:
		f.gone = randf_range(25.0, 45.0)


func _hop(f: Dictionary, delta: float) -> void:
	for b in f.birds:
		if b.hop < 1.0:
			b.hop = minf(1.0, b.hop + delta * 4.0)
			b.at = b.from.lerp(b.to, b.hop) + Vector3.UP * 0.07 * 4.0 * b.hop * (1.0 - b.hop)
			continue
		b.wait -= delta
		if b.wait > 0.0:
			continue
		b.wait = randf_range(0.15, 1.8)
		if randf() < 0.4:
			continue
		b.yaw += randf_range(-1.0, 1.0)
		var to: Vector3 = b.at + Vector3(sin(b.yaw), 0, cos(b.yaw)) * randf_range(0.12, 0.3)
		if Vector2(to.x, to.z).length() > 2.2:
			b.yaw = atan2(-b.at.x, -b.at.z)
			continue
		var g := life.ground(f.node.global_position + to)
		b.from = b.at
		b.to = Vector3(to.x, g.y - f.node.global_position.y, to.z)
		b.hop = 0.0


func _draw_flock(f: Dictionary) -> void:
	var mm: MultiMesh = f.mm
	for i in f.birds.size():
		var b: Dictionary = f.birds[i]
		var up: bool = f.flying and f.get("time", 0.0) >= b.wait
		# Pecking at the grass between hops
		var peck := maxf(0.0, sin(Time.get_ticks_msec() * 0.009 + b.beat * 60.0)) if not up and b.wait > 0.5 and b.hop >= 1.0 else 0.0
		var turn := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, peck * 0.8 if not up else -0.25)
		mm.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * 1.5), b.at))
		mm.set_instance_custom_data(i, Color(1.0 if up else 0.0, b.beat, 0, 0))


# --- Butterflies ----------------------------------------------------------------------------

func _make_butterflies() -> void:
	var spots := []
	for sc: PropScatter in life.level().find_children("*", "PropScatter", true, false):
		if sc.prop == null:
			continue
		var file := sc.prop.resource_path.get_file()
		if not (file.contains("flower") or file.contains("bed") or file.contains("tulip") or file.contains("daffodil")) or file.begins_with("chalk"):
			continue
		for i in sc.count():
			var p := sc.transform_at(i).origin
			if randf() < 0.4:
				for k in randi_range(1, 3):
					spots.append(Transform3D(Basis(), p + Vector3(randf() - 0.5, 0.0, randf() - 0.5)))
	for n in life.level().find_children("*flower*", "Node3D", true, false):
		if n.scene_file_path != "":
			spots.append(Transform3D(Basis(), n.global_position))
	_butterflies = Node3D.new()
	add_child(_butterflies)
	LifeKit.scatter(_butterflies, _wings(), spots, 38.0)
	_grow_boxes(_butterflies)


## The shader moves them away from where they were put, so make room.
func _grow_boxes(root: Node3D) -> void:
	for mmi: MultiMeshInstance3D in root.get_children():
		mmi.custom_aabb = mmi.multimesh.get_aabb().grow(2.5)


func _wings() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [1.0, -1.0]:
		for wing in [[[0.004, 0.02], [0.035, 0.05], [0.062, 0.045], [0.055, 0.005], [0.004, 0.0]],
				[[0.004, 0.0], [0.045, 0.0], [0.046, -0.03], [0.022, -0.048], [0.004, -0.015]]]:
			for k in range(1, 4):
				for q in [wing[0], wing[k], wing[k + 1]]:
					st.set_uv(Vector2(clampf(q[0] / 0.055, 0.0, 1.0), 0))
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(q[0] * side, 0, q[1]) * 1.5)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/butterfly.gdshader")
	mesh.surface_set_material(0, mat)
	return mesh


# --- Fireflies ---------------------------------------------------------------------------------

func _make_fireflies() -> void:
	var spots := []
	var each := 6 if life.low_quality() else 14
	for h in life.houses:
		var hm: HouseModel = h.model
		for i in each:
			var local := Vector3(randf_range(-hm.half_width - 2.0, hm.half_width + 2.0), 0, hm.front + randf_range(1.0, 9.0))
			var p: Vector3 = h.node.global_transform * local
			p.y = (life.terrain.height_at(p) if life.terrain != null else p.y) + hm.lawn_y
			spots.append(Transform3D(Basis(), p))
	var q := QuadMesh.new()
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://shaders/firefly.gdshader")
	q.material = _glow
	_fireflies = Node3D.new()
	add_child(_fireflies)
	LifeKit.scatter(_fireflies, q, spots, 60.0)
	_grow_boxes(_fireflies)
