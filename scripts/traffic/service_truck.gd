class_name ServiceTruck
extends TrafficCar
## A truck with a job: it drives like the other cars, and pulls over to the
## curb to do its work. Made by the Traffic node (see service_trucks there).
##
## * Ice cream truck: plays its tune, stops near you, and kids run out for a
##   cone. Roll up to the window (the side by the curb) and stop: you get
##   one too, on your handlebars. It takes the winter and rainy spells off.
## * Mail truck: stops at the mailboxes on its side of the street.
## * Garbage truck: stops at the bins, lifts them with its arm and empties them.
##
## All three are done for the day when it gets dark.

enum Job { ICE_CREAM, MAIL, GARBAGE }

const MODELS := {Job.ICE_CREAM: "truck_ice_cream", Job.MAIL: "truck_mail", Job.GARBAGE: "truck_garbage"}
## Seconds each stop takes.
const STOP_TIME := {Job.ICE_CREAM: 13.0, Job.MAIL: 2.2, Job.GARBAGE: 3.4}
## Middle of the truck when it's pulled over, from the middle of the street.
const CURB_LANE := 3.55

var job := Job.MAIL
## Out working right now (Traffic takes it off the street when it isn't).
var on_duty := false

var _stops: Array = []  # [Node3D, position, time it was last done]
var _stop := -1  # which one we're stopping at
var _serving := 0.0
var _rest := 0.0
var _pull := 0.0  # how far to the right of its lane
var _want_pull := 0.0
var _look := 0.0
var _tune: AudioStreamPlayer3D
var _clock := 0.0
var _arm: Node3D
var _arm_rest := Vector3.ZERO
var _kids: Array[ConeKid] = []
var _cone_wait := 0.0
var _at_window := 0.0
var _greeted := false


func setup() -> void:
	super.setup()
	var level := traffic.get_parent()
	var words: Array = {Job.MAIL: ["mailbox"], Job.GARBAGE: ["trash_bin"], Job.ICE_CREAM: []}[job]
	for n in level.find_children("*", "Node3D", true, false):
		if not String(n.scene_file_path).ends_with(".tscn"):
			continue  # the model inside the prop
		var file := String(n.scene_file_path).get_file()
		for w: String in words:
			if file.begins_with(w):
				_stops.append([n, n.global_position, -1000.0])
	_arm = get_node("Model").find_child("Arm", true, false)
	if _arm != null:
		_arm_rest = _arm.position
	if job == Job.ICE_CREAM and Sound.stream("ice_cream_jingle") != null:
		_tune = AudioStreamPlayer3D.new()
		_tune.stream = Sound.stream("ice_cream_jingle")
		_tune.unit_size = 16.0
		_tune.max_distance = 170.0
		_tune.volume_db = -5.0
		_tune.attenuation_filter_cutoff_hz = 4000.0
		_tune.position = Vector3(0, 3.0, 1.0)
		add_child(_tune)


## Should this truck be out now?
func has_work() -> bool:
	if _day_night != null and (_day_night.lights_on() > 0.5 or _day_night.time < 7.0):
		return false
	if job == Job.ICE_CREAM:
		return traffic.season_kind() != Season.Kind.WINTER and not Weather.raining
	return true


func go_off_duty() -> void:
	on_duty = false
	visible = false
	collision_layer = 0
	if _tune != null:
		_tune.stop()
	if _engine != null:
		_engine.stop()
	for k in _kids:
		if is_instance_valid(k):
			k.queue_free()
	_kids.clear()
	_put_bin_back()


func go_on_duty() -> void:
	on_duty = true
	visible = true
	collision_layer = 1
	_stop = -1
	_serving = 0.0
	_pull = 0.0
	_want_pull = 0.0
	if _tune != null:
		_tune.play()
	if _engine != null:
		_engine.play()


func drive(delta: float) -> void:
	_clock += delta
	_rest -= delta
	_look -= delta
	_cone_wait -= delta
	if _look <= 0.0:
		_look = 0.25
		if _stop < 0 and _serving <= 0.0 and _rest <= 0.0:
			_find_stop()
	_pull = move_toward(_pull, _want_pull, delta * (0.35 + speed * 0.22))
	if _serving > 0.0:
		_work(delta)
	super.drive(delta)
	if job == Job.ICE_CREAM:
		_check_window(delta)
	if _tune != null:
		var game := get_node_or_null("/root/Game")
		_tune.stream_paused = game != null and game.in_title_menu


## Traffic cars ask this for the fastest they may go: slow down for the stop.
func speed_limit() -> float:
	if _serving > 0.0:
		return 0.0
	if _stop < 0:
		return INF
	var ahead := _ahead(_stops[_stop][1]) - _reach_forward()
	if ahead < -2.0:
		_leave()  # drove past it
		return INF
	if ahead < 0.35 and speed < 1.2:
		_arrive()
		return 0.0
	return maxf(0.6, sqrt(2.0 * 1.6 * maxf(ahead, 0.0)))


func side_shift() -> float:
	return _pull


func _right() -> Vector3:
	return forward.cross(Vector3.UP)


func _ahead(p: Vector3) -> float:
	return (p - global_position).dot(forward)


## Where on the truck the work happens, ahead of its middle.
func _reach_forward() -> float:
	return {Job.MAIL: 1.6, Job.GARBAGE: 1.5, Job.ICE_CREAM: 0.0}[job]


## How far right of its lane it can pull over here (0 if a car is parked there).
func _room_at_curb(p: Vector3) -> float:
	if traffic.car_parked_near(p, 9.0):
		return 0.0
	return CURB_LANE - (Traffic.LANE_WITH if dir > 0 else Traffic.LANE_AGAINST)


func _find_stop() -> void:
	# Not in a bend or a turn.
	if _heading(_u).angle_to(_heading(_u + 14.0)) > 0.25 or pending_is_branch and _dist[_dist.size() - 1] - _u < 25.0:
		return
	if job == Job.ICE_CREAM:
		_find_customers()
		return
	var best := 1.0e9
	for i in _stops.size():
		var st: Array = _stops[i]
		if not is_instance_valid(st[0]) or _clock - st[2] < 150.0 and st[2] > -500.0:
			continue
		var p: Vector3 = st[1]
		var ahead := _ahead(p) - _reach_forward()
		if ahead < 5.0 or ahead > 16.0 or ahead > best or absf(p.y - global_position.y) > 3.0:
			continue
		var side := (p - global_position).dot(_right())
		if side < 0.8 or side > 8.5:
			continue
		best = ahead
		_stop = i
	if _stop >= 0:
		_want_pull = _room_at_curb(_stops[_stop][1])


## The ice cream truck stops for the player when they're near, and now and
## then anyway.
func _find_customers() -> void:
	var near := traffic.player != null and _flat_distance(traffic.player.global_position) < 34.0
	if not near and randf() > 0.02:
		return
	var p := _sample(_u + 9.0)
	if _heading(_u + 9.0).angle_to(forward) > 0.2:
		return
	_stops = [[self, p, 0.0]]
	_stop = 0
	_want_pull = _room_at_curb(p)


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _arrive() -> void:
	_serving = STOP_TIME[job]
	_stops[_stop][2] = _clock
	if job == Job.ICE_CREAM:
		_greeted = false
		_call_kids()
	elif job == Job.GARBAGE:
		var b := _bin()
		if b != null and not b.has_meta("truck_rest"):
			b.set_meta("truck_rest", b.transform)
			Sound.play_at("trash_dump", global_position + _right() * 1.5 + Vector3.UP, -3.0, randf_range(0.95, 1.05), 9.0)


func _leave() -> void:
	_put_bin_back()
	_stop = -1
	_serving = 0.0
	_want_pull = 0.0
	_rest = {Job.ICE_CREAM: 24.0, Job.MAIL: 1.5, Job.GARBAGE: 1.5}[job]


func _work(delta: float) -> void:
	_serving -= delta
	if job == Job.GARBAGE:
		_lift_bin(1.0 - _serving / STOP_TIME[job])
	if job == Job.ICE_CREAM and _at_window > 0.0 and _serving < 2.0:
		_serving = 2.0  # don't drive off while the player is at the window
	if _serving <= 0.0:
		_leave()


# --- Garbage ------------------------------------------------------------------------

func _bin() -> Node3D:
	if _stop < 0 or job != Job.GARBAGE or not is_instance_valid(_stops[_stop][0]):
		return null
	return _stops[_stop][0].get_node_or_null("Model")


## The arm slides out, the bin rides up the side, tips over the top and
## comes back down. k goes 0 to 1.
func _lift_bin(k: float) -> void:
	var b := _bin()
	if b == null:
		return
	var rest: Transform3D = b.get_parent().global_transform * (b.get_meta("truck_rest", b.transform) as Transform3D)
	var reach := smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.85, 1.0, k))
	var up := smoothstep(0.18, 0.45, k) * (1.0 - smoothstep(0.62, 0.84, k))
	var by_truck := global_position + forward * _reach_forward() + _right() * 1.85
	var from := rest.origin
	var at := from.lerp(Vector3(by_truck.x, from.y, by_truck.z), smoothstep(0.0, 0.3, up))
	at.y = lerpf(from.y, global_position.y + 3.1, up)
	at -= _right() * 0.5 * smoothstep(0.7, 1.0, up)
	var tip := Basis(forward, -2.2 * smoothstep(0.65, 1.0, up))
	b.global_transform = Transform3D(tip * rest.basis, at)
	if _arm != null:
		var out := maxf(0.0, (from - global_position).dot(_right()) - 1.9) / 1.3
		_arm.position = _arm_rest + Vector3(-out * reach * (1.0 - smoothstep(0.0, 0.3, up)), up * 1.4, 0.0)


func _put_bin_back() -> void:
	var b := _bin()
	if b != null and b.has_meta("truck_rest"):
		b.transform = b.get_meta("truck_rest")
		b.remove_meta("truck_rest")
	if _arm != null:
		_arm.position = _arm_rest


# --- Ice cream -----------------------------------------------------------------------

## In front of the serving window, out on the grass strip.
func window_spot() -> Vector3:
	return global_position + _right() * 2.2 - forward * 0.45


func _call_kids() -> void:
	for k in _kids:
		if is_instance_valid(k):
			return  # still finishing their cones
	_kids.clear()
	if traffic.player == null or _flat_distance(traffic.player.global_position) > 60.0:
		return
	var looks := ["kid_play_yellow", "kid_play_green", "kid_play_purple", "kid_play_red"]
	looks.shuffle()
	for i in 3:
		var kid := ConeKid.new()
		kid.look = looks[i]
		kid.truck = self
		kid.place_in_line = i
		traffic.get_parent().add_child(kid)
		# From the front yards, a few steps apart.
		kid.start_from(global_position + _right() * (13.0 + i * 1.3) - forward * (2.0 + i * 2.4))
		_kids.append(kid)


## Roll up to the window and stop to get a cone.
func _check_window(delta: float) -> void:
	var p := traffic.player as BikePlayer
	if p == null or _serving <= 0.0:
		_at_window = 0.0
		return
	var near := p.global_position.distance_to(window_spot()) < 4.2
	if near and not _greeted and _cone_wait <= 0.0:
		_greeted = true
		LifeKit.pop_text(self, "Ice cream!", Vector3(-1.4, 3.6, -0.4), Color(1.0, 0.75, 0.85))
	if near and Vector2(p.velocity.x, p.velocity.z).length() < 1.2 and _cone_wait <= 0.0:
		_at_window += delta
		if _at_window > 0.7:
			_at_window = 0.0
			_cone_wait = 20.0
			ConeKid.give_player_a_cone(p)
	else:
		_at_window = 0.0
