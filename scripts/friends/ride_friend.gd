class_name RideFriend
extends KidRider
## A kid from the neighborhood who rides along with you (see Friends). They
## ride beside you where there's room, and drop in behind you, right where
## your bike went, where there isn't: that way they never need to steer
## around things by themselves.

enum State { COMING, RIDING, HOME }

## Fast enough to keep up with you downhill.
const FASTEST := 14.0
## How fast they ride to you and back home (m/s).
const EASY := 4.5
## Beside you: this far to the side (m).
const BESIDE := 1.7
## Behind you: this far back (m), so they don't fill the camera.
const BEHIND := 6.5
## Or this far, with a car right behind you.
const CLOSE := 2.2
## If they get this far behind, they catch up in one go.
const LOST := 40.0

var friends: Friends
var address := {}
var look := "kid_bike_blue"
var nickname := ""
## +1 rides on your right, -1 on your left.
var side := 1.0
## Seconds left to play, counted once they've joined you.
var ride_time := 180.0
var way_out: Array[Vector3] = []
var state := State.COMING
## How far along your trail they are (m, see Friends.trail_at).
var along := 0.0

var _to: Array[Vector3] = []  # places to ride through, when not following
var _back := 0.0  # how far behind you to be, and how far to the side
var _out := 0.0
var _no_room := 0.0
var _car_behind := false
var _look_wait := 0.0
var _off_course := 0.0  # how far they still have to turn (radians)
var _around := 0.0  # seconds left of riding around something, and to which side
var _around_side := 1.0


func _ready() -> void:
	goes_inside_at_night = false
	waves = false
	var m: Node3D = (load("res://assets/%s.glb" % look) as PackedScene).instantiate()
	m.name = "Model"
	add_child(m)
	global_position = way_out[0]
	var way := way_out[1] - way_out[0]
	rotation.y = atan2(way.x, way.z)
	_to = way_out.slice(1)
	super._ready()
	player = friends.player


func _make_waypoints() -> void:
	pass  # they follow you instead


func _physics_process(delta: float) -> void:
	if player == null or not friends.player.controls_enabled:
		return
	if state == State.HOME and player_distance() > active_distance:
		queue_free()
		return
	if state != State.HOME and player_distance() > LOST:
		catch_up()
	super._physics_process(delta)


func _tick(delta: float) -> void:
	var before := global_position
	var turned := rotation.y
	match state:
		State.COMING:
			if _ride_through(delta) or player_distance() < 3.5:
				_join()
		State.RIDING:
			ride_time -= delta
			_follow(delta)
			if ride_time <= 0.0 and not friends.player.crashed:
				_go_home()
		State.HOME:
			if _ride_through(delta):
				queue_free()
				return
	make_room(1.0, delta, 2.0)
	_yaw_rate = wrapf(rotation.y - turned, -PI, PI) / maxf(delta, 0.0001)
	if state == State.RIDING:
		# Your trail knows how high the ground is (bridges, big drops).
		var y := friends.trail_at(along).y
		if absf(y - global_position.y) > 1.5:
			global_position.y = y
	snap_to_ground(delta, 0.8)
	var moved := global_position - before
	var flat := Vector2(moved.x, moved.z).length()
	var tilt := -atan2(moved.y, flat) if flat > 0.01 else 0.0
	_pitch = lerpf(_pitch, clampf(tilt, -0.6, 0.6), clampf(delta * 8.0, 0.0, 1.0))
	_animate(delta)


# --- Following ------------------------------------------------------------------------

func _join() -> void:
	state = State.RIDING
	# Start at the nearest bit of the last stretch of trail.
	var end := friends.ridden()
	along = end
	for i in 60:
		if _off_trail(end - i * 0.5) < _off_trail(along):
			along = end - i * 0.5
	_back = clampf(end - along, 0.0, BEHIND)
	_wave_time = 0.0
	friends.joined(self)


func _follow(delta: float) -> void:
	# How far along the trail are they now?
	var end := friends.ridden()
	var best := along
	for i in range(-2, 9):
		if _off_trail(along + i * 0.25) < _off_trail(best):
			best = along + i * 0.25
	along = minf(best, end + 2.0)

	# Beside or behind? Look ahead for things in the way, a few times a second.
	_look_wait -= delta
	_no_room -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.12
		if not _room_beside(2.5 + _speed_now * 0.9):
			_no_room = 1.2
			_car_behind = friends.solid_between(friends.trail_at(end - 1.8), friends.trail_at(end - BEHIND - 2.0))
	var tuck := _no_room > 0.0
	_out = move_toward(_out, 0.0 if tuck else BESIDE, delta * (4.0 if tuck else 1.5))
	var behind := (CLOSE if _car_behind else BEHIND) + (0.0 if side > 0.0 else 2.0)
	_back = move_toward(_back, behind if tuck else 0.4, delta * (6.0 if tuck else 2.0))

	var gap := end - _back - along
	var want := clampf(maxf(friends.player.speed, 0.0) + gap * 1.3, 0.0, FASTEST)
	if friends.player.speed < 0.3 and gap < 0.8:
		want = 0.0
	# Slow for a sharp turn, or they'd ride in circles around where they want to be.
	want = minf(want, lerpf(FASTEST, 2.5, clampf((absf(_off_course) - 0.4) / 0.8, 0.0, 1.0)))
	_speed_now = move_toward(_speed_now, want, delta * (7.0 if want > _speed_now else 10.0))
	if _speed_now > 0.05:
		var goal := _beside(along + clampf(_speed_now * 0.45, 1.5, 5.0), _out)
		_off_course = turn_toward(goal - global_position, minf(maxf(_speed_now, 0.6) / 1.4, 4.0), delta)
		global_position += facing() * _speed_now * delta
	else:
		_off_course = 0.0
	if tuck and _speed_now < 3.0:
		# Too slow to steer back onto the trail: shuffle over, so nobody ends
		# up standing in a parked car when you stop next to one.
		var spot := friends.trail_at(minf(along, end - 1.8))
		var step := global_position.move_toward(spot, 2.0 * delta)
		global_position = Vector3(step.x, global_position.y, step.z)


## A point next to the trail, `out` meters to their side.
func _beside(at: float, out: float) -> Vector3:
	var way := friends.trail_at(at + 0.6) - friends.trail_at(at - 0.6)
	way.y = 0.0
	return friends.trail_at(at) + way.normalized().cross(Vector3.UP) * side * out


func _off_trail(at: float) -> float:
	return Friends._flat(global_position, friends.trail_at(at))


## Is the way beside you clear for this far ahead?
func _room_beside(ahead: float) -> bool:
	var a := _beside(along, BESIDE)
	var b := _beside(along + ahead, BESIDE)
	var mid := friends.trail_at(along + ahead)
	a.y = ground_height(a)
	b.y = ground_height(b)
	if absf(b.y - ground_height(mid)) > 0.7:
		return false  # a ledge, a bridge or a pond
	return not friends.solid_between(a, b) and not friends.solid_between(friends.trail_at(along), a) \
		and not friends.solid_between(mid, b)


## Left far behind: back on the trail, a little way behind the camera (or next
## to you, if you've only just got here).
func catch_up() -> void:
	if state == State.COMING:
		_join()
	along = friends.trail_start(20.0)
	global_position = friends.trail_at(along)
	var way := friends.trail_at(along + 1.0) - global_position
	if way.length() > 0.1:
		rotation.y = atan2(way.x, way.z)
	_back = BEHIND
	_out = 0.0
	if friends.trail_at(along).distance_to(player.global_position) < 2.0:
		global_position += player.global_basis.x * side * BESIDE
		rotation.y = player.global_rotation.y + PI
	_speed_now = maxf(friends.player.speed, 0.0)


## Already nearer to the place after the next one?
func _passed() -> bool:
	return _to.size() > 1 and Friends._flat(global_position, _to[1]) < Friends._flat(_to[0], _to[1])


# --- Coming out and going home ------------------------------------------------------------

func _go_home() -> void:
	state = State.HOME
	_to = friends.way_home(self)
	_wave_time = 0.0
	friends.leaving(self)


## Rides through the places in _to. True when they're all behind.
func _ride_through(delta: float) -> bool:
	while not _to.is_empty() and (Friends._flat(_to[0], global_position) < 1.8 or _passed()):
		_to.pop_front()
	if _to.is_empty():
		return true
	# Around parked cars and trucks. (The way around the house is known to be
	# clear: that's the last few places.)
	var way := _to[0] - global_position
	way.y = 0.0
	way = way.normalized()
	var right := way.cross(Vector3.UP)
	_around -= delta
	_look_wait -= delta
	if _look_wait <= 0.0 and _to.size() >= way_out.size():
		_look_wait = 0.15
		var here := global_position
		if not friends.clear_lane(here, here + way * 6.0):
			for s: float in ([_around_side, -_around_side] if _around > 0.0 else [-1.0, 1.0]):
				if friends.clear_lane(here + right * s * 2.0, here + right * s * 2.0 + way * 6.0):
					_around_side = s
					_around = 0.7
					break
	if _around > 0.0:
		way = (way + right * _around_side).normalized()
	var diff := turn_toward(way, maxf(_speed_now, 0.8) / 1.3, delta)
	var want := EASY * clampf(1.15 - absf(diff) / PI, 0.3, 1.0)
	_speed_now = move_toward(_speed_now, want, delta * (3.0 if want > _speed_now else 6.0))
	global_position += facing() * _speed_now * delta
	return false
