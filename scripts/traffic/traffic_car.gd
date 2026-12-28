class_name TrafficCar
extends AnimatableBody3D
## One car driving around (made and steered by a Traffic node).
##
## It follows a list of route points in its lane, slows down for bends,
## stops for anything in front of it (and honks if the bike stays in the
## way), turns its wheels, hums along and turns its headlights on at night.
## The bike crashes into it like a parked car if it rides in hard.

var traffic: Traffic
var model_name := ""
## Normal speed for this car (m/s).
var cruise := 7.0
## Speed right now (m/s).
var speed := 0.0
## Which way the car points (flat).
var forward := Vector3.FORWARD
## Already shouted about while the bike is near (Traffic resets it).
var shouted := false

# Where the route goes on from: street (index into Traffic.lines), its
# direction (+1/-1) and distance along it, and the corner coming up.
var line := 0
var dir := 1
var s := 0.0
var pending = null
var pending_is_branch := false

var _pts := PackedVector3Array()
var _dist := PackedFloat32Array()
var _u := 0.0  # distance along the route points
var _wheels: Array[Node3D] = []
var _front: Array[bool] = []
var _wheel_radius := 0.33
var _spin := 0.0
var _steer := 0.0
var _half_base := 1.45  # half the distance between the axles (scaled)
var _engine: AudioStreamPlayer3D
var _light: SpotLight3D
var _day_night: Node
var _light_timer := 0.0
var _horn_wait := 0.0
var _horn_cooldown := 0.0


## Half the length of the car, bumper to middle.
var half_length := 2.4


func setup() -> void:
	collision_layer = 1
	collision_mask = 0
	var model: Node3D = get_node("Model")
	var sc: float = model.scale.x
	# A box around the car for the bike to bump into.
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := model.transform * _to_model(m, model)
		var bb := xf * m.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x * 0.96, box.size.y * 0.9, box.size.z * 0.97)
	half_length = box.size.z * 0.5
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = box.get_center() + Vector3(0, box.size.y * 0.05, 0)
	add_child(col)
	# Wheels.
	var axle_z := []
	for wn in ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]:
		var w := model.find_child(wn, true, false) as Node3D
		if w == null:
			continue
		_wheels.append(w)
		_front.append(wn.begins_with("WheelF"))
		w.set_meta("rest", w.transform)
		_wheel_radius = maxf(0.2, w.position.y)
		axle_z.append(w.position.z)
	if axle_z.size() >= 2:
		_half_base = absf(float(axle_z.max()) - float(axle_z.min())) * 0.5 * sc
	_wheel_radius *= sc
	# Engine hum.
	var sound := get_node_or_null("/root/Sound")
	if sound != null and sound.stream("car_engine") != null:
		_engine = AudioStreamPlayer3D.new()
		_engine.stream = sound.stream("car_engine")
		_engine.unit_size = 7.0
		_engine.max_distance = 70.0
		_engine.volume_db = -4.0
		_engine.attenuation_filter_cutoff_hz = 3000.0
		_engine.position = Vector3(0, 0.8, 1.5)
		add_child(_engine)
		_engine.play(randf() * 1.9)
	# Headlights (on at night).
	_light = SpotLight3D.new()
	_light.position = Vector3(0, 0.9, box.end.z - 0.2)
	_light.rotation_degrees = Vector3(-8, 180, 0)  # spot lights shine down -Z; the car faces +Z
	_light.spot_range = 26.0
	_light.spot_angle = 38.0
	_light.light_energy = 3.0
	_light.light_color = Color(1.0, 0.93, 0.78)
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	for n in traffic.get_parent().find_children("*", "Node", true, false):
		if n is DayNight:
			_day_night = n
			break


static func _to_model(n: Node3D, model: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != model:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Start driving from the street spot Traffic picked.
func start_route() -> void:
	_pts = PackedVector3Array()
	_dist = PackedFloat32Array()
	_u = 0.0
	speed = cruise * 0.7
	shouted = false
	_extend()
	_place()
	if is_inside_tree():
		reset_physics_interpolation()


func _extend() -> void:
	var guard := 0
	while (_dist.is_empty() or _dist[_dist.size() - 1] - _u < 30.0) and guard < 6:
		guard += 1
		var from := NAN if _pts.is_empty() else _pts[_pts.size() - 1].y
		var more := traffic.set_heights(traffic.next_route(self), from)
		for p in more:
			if not _pts.is_empty() and Vector2(p.x - _pts[_pts.size() - 1].x, p.z - _pts[_pts.size() - 1].z).length() < 0.05:
				continue
			var d := 0.0 if _pts.is_empty() else _dist[_dist.size() - 1] + Vector2(p.x - _pts[_pts.size() - 1].x, p.z - _pts[_pts.size() - 1].z).length()
			_pts.append(p)
			_dist.append(d)
	# Forget the route well behind the car.
	var drop := 0
	while drop < _dist.size() - 2 and _dist[drop + 1] < _u - 15.0:
		drop += 1
	if drop > 0:
		var shift := _dist[drop]
		_pts = _pts.slice(drop)
		_dist = _dist.slice(drop)
		for i in _dist.size():
			_dist[i] -= shift
		_u -= shift


func _sample(u: float) -> Vector3:
	if _pts.size() == 1:
		return _pts[0]
	u = clampf(u, 0.0, _dist[_dist.size() - 1])
	var i := clampi(_dist.bsearch(u), 1, _pts.size() - 1)
	var t := (u - _dist[i - 1]) / maxf(_dist[i] - _dist[i - 1], 1e-5)
	return _pts[i - 1].lerp(_pts[i], t)


func _heading(u: float) -> Vector3:
	var v := _sample(u + 1.5) - _sample(u - 1.5)
	v.y = 0.0
	return v.normalized() if v.length() > 0.01 else forward


func drive(delta: float) -> void:
	if _pts.is_empty():
		return
	# How fast to go: slower in bends, stop for things in the way.
	var target := cruise
	var bend := _heading(_u).angle_to(_heading(_u + 12.0))
	target = lerpf(target, 3.2, clampf(bend / 0.9, 0.0, 1.0))
	var look := 7.0 + speed * 1.6
	var gap := traffic.blocked_ahead(self, look)
	if gap < look:
		target = minf(target, maxf(0.0, (gap - 5.0) * 0.9))
	target = minf(target, speed_limit())
	if target < speed:
		speed = maxf(target, speed - 8.0 * delta)
	else:
		speed = minf(target, speed + 2.4 * delta)
	_u += speed * delta
	_extend()
	_place()
	# Wheels roll and the front ones steer.
	_spin = fmod(_spin + speed * delta / maxf(_wheel_radius, 0.1), TAU)
	var ahead := _heading(_u + 4.0)
	var want := clampf(forward.signed_angle_to(ahead, Vector3.UP) * 1.4, -0.55, 0.55)
	_steer = lerpf(_steer, want, clampf(delta * 6.0, 0.0, 1.0))
	for i in _wheels.size():
		var w := _wheels[i]
		var rest: Transform3D = w.get_meta("rest")
		var b := Basis(Vector3.RIGHT, _spin)
		if _front[i]:
			b = Basis(Vector3.UP, _steer) * b
		w.transform = Transform3D(b, rest.origin)
	if _engine != null:
		_engine.pitch_scale = 0.75 + clampf(speed / maxf(cruise, 1.0), 0.0, 1.3) * 0.5
	_honk(delta)
	_light_timer -= delta
	if _light_timer <= 0.0:
		_light_timer = 1.0
		_update_light()


## The fastest it may go right now (trucks slow down for their stops).
func speed_limit() -> float:
	return INF


## How far it has pulled over to the right of its lane (trucks do, at the curb).
func side_shift() -> float:
	return 0.0


func _place() -> void:
	forward = _heading(_u)
	var front := _sample(_u + _half_base)
	var back := _sample(_u - _half_base)
	var pos := _sample(_u)
	pos.y = (front.y + back.y) * 0.5
	var along := Vector3(forward.x, 0.0, forward.z) * (_half_base * 2.0)
	along.y = front.y - back.y
	var z := along.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	pos -= x * side_shift()  # x points to the car's left
	global_transform = Transform3D(Basis(x, y, z), pos)


func _honk(delta: float) -> void:
	_horn_cooldown -= delta
	if speed < 0.4 and traffic.is_player_ahead(self, 10.0):
		_horn_wait += delta
	else:
		_horn_wait = 0.0
	var game := get_node_or_null("/root/Game")
	if game != null and game.in_title_menu:
		_horn_wait = 0.0  # quiet behind the start screen
	if _horn_wait > 2.5 and _horn_cooldown <= 0.0:
		_horn_cooldown = 8.0
		_horn_wait = 0.0
		var sound := get_node_or_null("/root/Sound")
		if sound != null:
			sound.play_at("car_horn", global_position + forward * 2.0 + Vector3.UP, -2.0, randf_range(0.95, 1.05), 12.0)


func _update_light() -> void:
	var night := 0.0
	if _day_night != null:
		night = _day_night.lights_on()
	var g := get_node_or_null("/root/Graphics")
	var low: bool = g != null and g.quality == 0
	var near := traffic.player == null or global_position.distance_to(traffic.player.global_position) < 90.0
	_light.visible = night > 0.5 and near and not low
