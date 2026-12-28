class_name KidRider
extends Townsperson
## Another kid out riding: on a bike (the model has Bike/Fork/Crank parts)
## or a kick scooter (Scooter/Bar parts). It works out which by itself.
##
## By default they ride back and forth along the way they face when placed
## (great on a sidewalk), making a little U-turn at each end. To give them a
## longer trip, add a Path3D to the level, draw the route, and pick it in
## `route`.
##
## They slow down and stop when the player is in their way, wave when the
## player rides past, and ride home and go inside at dusk.

## How far they ride before turning around (when there's no route).
@export_range(4.0, 120.0, 1.0) var ride_distance := 36.0
## Riding speed in m/s. 0 picks one: bikes 3.2, scooters 1.8.
@export_range(0.0, 8.0, 0.1) var speed := 0.0
## Optional route to follow (a Path3D in the level). They loop around it if
## it's closed, or go back and forth if it isn't.
@export var route: NodePath
## Wave at the player when they ride by.
@export var waves := true

enum Ride { BIKE, SCOOTER }

var rig := PersonRig.new()
var ride := Ride.BIKE
var waypoints: Array[Vector3] = []
var _wp := 1
var _dir := 1
var _closed := false
var _speed_now := 0.0
var _yaw_rate := 0.0
var _lean := 0.0
var _pitch := 0.0  # nose down on the way downhill (only RideFriend tilts)
var _crank := 0.0
var _kick := 0.0
var _wave_time := -1.0
var _wave_cooldown := 0.0
var _going_home := false

var _vehicle: Node3D
var _steer: Node3D  # Fork or Bar
var _crank_node: Node3D
var _wheels: Array[Node3D] = []
var _wheel_r := 0.2
var _grip := Vector3(0.2, 0.3, -0.1)  # left grip, in the steering part's space
var _deck_y := 0.1


func _setup() -> void:
	if model == null or not rig.build(model):
		push_warning("%s: couldn't find the rider's body parts." % name)
		set_physics_process(false)
		return
	_vehicle = part("Bike")
	if _vehicle != null:
		ride = Ride.BIKE
		_steer = part("Fork")
		_crank_node = part("Crank")
		_grip = Vector3(0.22, 0.29, -0.12)
	else:
		ride = Ride.SCOOTER
		_vehicle = part("Scooter")
		_steer = part("Bar")
	if _vehicle == null or _steer == null:
		push_warning("%s: no Bike or Scooter part in the model." % name)
		set_physics_process(false)
		return
	if ride == Ride.SCOOTER and _steer is VisualInstance3D:
		var box: AABB = (_steer as VisualInstance3D).get_aabb()
		_grip = Vector3(box.end.x - 0.05, box.end.y - 0.022, -0.02)
		var deck_box: AABB = (_vehicle as VisualInstance3D).get_aabb() if _vehicle is VisualInstance3D else AABB()
		_deck_y = deck_box.end.y
	for n in ["WheelF", "WheelB"]:
		var w := part(n)
		if w:
			_wheels.append(w)
			if w is VisualInstance3D:
				_wheel_r = maxf(0.03, (w as VisualInstance3D).get_aabb().size.y * 0.5)
	if speed <= 0.0:
		speed = 3.2 if ride == Ride.BIKE else 1.8
	_make_waypoints()


func _make_waypoints() -> void:
	waypoints.clear()
	var path := get_node_or_null(route) as Path3D
	if path != null and path.curve != null and path.curve.point_count >= 2:
		var curve := path.curve
		var length := curve.get_baked_length()
		var steps := maxi(2, int(length / 3.0))
		for i in steps + 1:
			waypoints.append(path.global_transform * curve.sample_baked(length * i / steps))
		_closed = waypoints[0].distance_to(waypoints[-1]) < 2.0
		if _closed:
			waypoints.pop_back()
		# Start at the closest point
		var best := 0
		for i in waypoints.size():
			if waypoints[i].distance_to(global_position) < waypoints[best].distance_to(global_position):
				best = i
		_wp = best
		home.origin = waypoints[best]
		return
	# Back and forth along where they face; stop short of anything in the way
	var a := global_position
	var fwd := global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var b := a + fwd * ride_distance
	var hit := blocked(a + fwd * 0.5, b, 0.6)
	if hit:
		b = a + fwd * maxf(3.0, a.distance_to(hit.position) - 2.0)
	waypoints = [a, b]
	_wp = 1


func _tick(delta: float) -> void:
	_wave_cooldown -= delta
	if waypoints.is_empty():
		return
	if night and not _going_home:
		_going_home = true
	elif not night:
		_going_home = false

	var target := home.origin if _going_home else waypoints[_wp]
	var to := target - global_position
	to.y = 0.0
	if to.length() < 1.2:
		if _going_home:
			if player_distance() > 8.0:
				go_inside()
				return
		else:
			_next_waypoint()
			target = waypoints[_wp]
			to = target - global_position
			to.y = 0.0

	# Steer like a bike: can't turn on the spot, so slow down for sharp turns
	var max_turn := maxf(_speed_now, 0.6) / 1.4
	var before := rotation.y
	var diff := turn_toward(to, max_turn, delta)
	_yaw_rate = wrapf(rotation.y - before, -PI, PI) / maxf(delta, 0.0001)
	var want := speed * clampf(1.15 - absf(diff) / PI, 0.35, 1.0)
	if _going_home and to.length() < 1.2:
		want = 0.0

	# Give way to the player
	if player != null:
		var tp := to_player()
		var d := tp.length()
		var ahead := facing().dot(tp.normalized()) if d > 0.01 else 0.0
		if d < 4.0 and ahead > 0.35:
			want = 0.0 if d < 2.6 else want * 0.4
		if waves and d < 7.0 and d > 1.5 and _wave_cooldown <= 0.0 and _wave_time < 0.0:
			_wave_time = 0.0
			_wave_cooldown = 14.0
		make_room(1.2, delta, 1.5)

	_speed_now = move_toward(_speed_now, want, delta * (2.5 if want > _speed_now else 5.0))
	global_position += facing() * _speed_now * delta
	snap_to_ground(delta, 0.8)
	_animate(delta)


func _next_waypoint() -> void:
	if _closed:
		_wp = (_wp + 1) % waypoints.size()
		return
	if _wp + _dir >= waypoints.size() or _wp + _dir < 0:
		_dir = -_dir
	_wp += _dir


func _animate(delta: float) -> void:
	# Lean into turns, and turn the handlebars
	var lean_want := clampf(-_yaw_rate * _speed_now * 0.09, -0.35, 0.35)
	_lean = lerpf(_lean, lean_want, clampf(delta * 5.0, 0.0, 1.0))
	model.rotation = Vector3(_pitch, 0, _lean)
	_steer.rotation.y = lerpf(_steer.rotation.y, clampf(_yaw_rate * 0.25, -0.5, 0.5), clampf(delta * 6.0, 0.0, 1.0))
	var spin := _speed_now / _wheel_r * delta
	for w in _wheels:
		w.rotation.x += spin

	if _wave_time >= 0.0:
		_wave_time += delta
		if _wave_time > 2.2:
			_wave_time = -1.0

	if ride == Ride.BIKE:
		_pedal(delta)
	else:
		_scoot(delta)

	# Hands on the grips (one waves while passing)
	var grip_l := _steer_point(Vector3(_grip.x, _grip.y, _grip.z))
	var grip_r := _steer_point(Vector3(-_grip.x, _grip.y, _grip.z))
	rig.reach(rig.arm_l, grip_l)
	if _wave_time >= 0.0:
		var up := clampf(_wave_time * 4.0, 0.0, 1.0) * clampf((2.2 - _wave_time) * 4.0, 0.0, 1.0)
		rig.reach(rig.arm_r, grip_r)
		var down_dir := rig.arm_r.basis * Vector3.DOWN
		var wave_dir := Vector3(-0.6 - sin(_wave_time * 9.0) * 0.3, 0.75, 0.2).normalized()
		rig.aim_dir(rig.arm_r, down_dir.lerp(wave_dir, up).normalized())
	else:
		rig.reach(rig.arm_r, grip_r)
	var look := player != null and player_distance() < 9.0
	rig.look_at_point(player.global_position + Vector3.UP if look else global_position, 1.0 if look else 0.0, delta)


func _steer_point(local: Vector3) -> Vector3:
	return rig.space.global_transform.affine_inverse() * (_steer.global_transform * local)


func _pedal(delta: float) -> void:
	# Two turns of the wheel for each turn of the pedals, but no blurry legs
	_crank += minf(_speed_now / _wheel_r * 0.5, 12.0) * delta
	if _crank_node:
		_crank_node.rotation.x = _crank
	rig.hips.position = rig.hips_rest + Vector3(0, absf(sin(_crank)) * 0.008, 0)
	rig.torso.rotation = Vector3(0.28 + sin(_crank * 2.0) * 0.02, sin(_crank) * 0.04, 0)
	for side in [1.0, -1.0]:
		var ang := deg_to_rad(200.0 if side > 0.0 else 20.0)
		var pedal := Vector3(side * 0.12, -cos(ang) * 0.1, -sin(ang) * 0.1)
		var world_in_model := _vehicle.transform * (_crank_node.transform * pedal) if _crank_node else pedal
		var foot := world_in_model + Vector3(0, 0.05, 0)
		if side > 0.0:
			rig.foot_to(rig.leg_l, rig.shin_l, foot)
		else:
			rig.foot_to(rig.leg_r, rig.shin_r, foot)


func _scoot(delta: float) -> void:
	# One kick about every second while moving; glide when slow or stopped
	var pushing := _speed_now > 0.2
	if pushing:
		_kick += delta * TAU * clampf(_speed_now / speed, 0.4, 1.0) * 0.9
	var k := fmod(_kick, TAU) / TAU  # 0..1 through one kick
	# 0..0.55 foot on the ground sliding back, then lifted and brought forward
	var z: float
	var lift: float
	if k < 0.55:
		z = lerpf(0.18, -0.38, k / 0.55)
		lift = 0.0
	else:
		var r := (k - 0.55) / 0.45
		z = lerpf(-0.38, 0.18, r)
		lift = sin(r * PI) * 0.12
	if not pushing:
		z = 0.0
		lift = 0.0
	var push := 1.0 - absf(k - 0.27) / 0.27 if pushing and k < 0.55 else 0.0
	var ankle := 0.07
	rig.hips.position = rig.hips_rest + Vector3(0, -0.02 - 0.05 * maxf(push, 0.0), 0)
	rig.torso.rotation = Vector3(0.12 + 0.05 * push, 0, 0)
	var deck_foot := Vector3(0.05, _deck_y + ankle, 0.02)
	var kick_foot := Vector3(-0.14, ankle + lift, z) if pushing else Vector3(-0.06, _deck_y + ankle, -0.14)
	rig.foot_to(rig.leg_l, rig.shin_l, deck_foot)
	rig.foot_to(rig.leg_r, rig.shin_r, kick_foot)


func _on_came_out() -> void:
	_make_waypoints()
	_going_home = false
	_speed_now = 0.0
