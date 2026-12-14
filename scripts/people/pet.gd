class_name Pet
extends Townsperson
## A dog or a cat that lives in a yard.
##
## Dogs trot around their yard, and when the player rides by they run along
## inside the yard to keep up (like a dog running along the fence), bounce
## and wag. Cats nap, stroll, watch the player go by, and scamper off a few
## steps if the bike zooms right past them.
##
## The yard is a circle around where the pet is placed. Put a fence around it
## if you like: pets never need to cross it.

enum Kind { DOG, CAT }

@export var kind := Kind.DOG
## How far from where they were placed they'll go (meters).
@export_range(1.0, 20.0, 0.5) var yard_radius := 5.0
## Dogs: come running along when the player rides by.
@export var follows_player := true

enum State { IDLE, WANDER, FOLLOW, SCAMPER, HOME }

var state := State.IDLE
var _state_time := 0.0
var _target := Vector3.ZERO
var _phase := 0.0
var _gait := 0.0
var _excited := 0.0
var _sit := 0.0
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _body_rest: Vector3
var _head_yaw := 0.0
var _hop := 0.0


func _setup() -> void:
	_body = part("Body")
	if _body == null:
		push_warning("%s: no Body part in the model." % name)
		set_physics_process(false)
		return
	_head = _body.get_node_or_null("Head")
	_tail = _body.get_node_or_null("Tail")
	for n in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		_legs.append(_body.get_node_or_null(n))
	_body_rest = _body.position
	if kind == Kind.CAT:
		follows_player = false
	_pick_idle()


func _run_speed() -> float:
	return 4.2 if kind == Kind.DOG else 3.0


func _walk_speed() -> float:
	return 1.1 if kind == Kind.DOG else 0.6


func _tick(delta: float) -> void:
	_state_time += delta
	var d := player_distance()
	var speed := 0.0
	_excited = move_toward(_excited, 1.0 if d < 9.0 else 0.0, delta * 1.5)

	if night and state != State.HOME:
		_change(State.HOME)
	elif not night and state == State.HOME:
		_pick_idle()

	match state:
		State.IDLE:
			if follows_player and d < yard_radius + 10.0:
				_change(State.FOLLOW)
			elif kind == Kind.CAT and d < 3.0 and player_speed > 3.0:
				_scamper()
			elif _state_time > _target.y:
				_wander()
		State.WANDER:
			speed = _go_to(_target, _walk_speed(), delta)
			if speed == 0.0:
				_pick_idle()
			elif follows_player and d < yard_radius + 10.0:
				_change(State.FOLLOW)
			elif kind == Kind.CAT and d < 3.0 and player_speed > 3.0:
				_scamper()
		State.FOLLOW:
			if d > yard_radius + 14.0 or player == null:
				_pick_idle()
			else:
				# Run to the spot in the yard closest to the player, and keep
				# a friendly distance from the bike
				var off := player.global_position - home.origin
				off.y = 0.0
				off = off.limit_length(yard_radius)
				var spot := home.origin + off
				if spot.distance_to(player.global_position) < 2.0:
					spot = player.global_position - to_player().normalized() * 2.0
				speed = _go_to(spot, _run_speed(), delta, 0.5)
				if speed == 0.0:
					turn_toward(to_player(), 5.0, delta)
		State.SCAMPER:
			speed = _go_to(_target, _run_speed(), delta)
			if speed == 0.0 or _state_time > 2.5:
				_pick_idle()
		State.HOME:
			speed = _go_to(home.origin, _walk_speed() * 1.5, delta)
			if speed == 0.0 and player_distance() > 6.0:
				go_inside()

	make_room(1.0, delta, 2.5)
	snap_to_ground(delta, 0.6)
	_animate(delta, speed, d)


func _change(s: State) -> void:
	state = s
	_state_time = 0.0


func _pick_idle() -> void:
	_change(State.IDLE)
	_target = Vector3(0, randf_range(2.0, 6.0) * (2.0 if kind == Kind.CAT else 1.0), 0)


func _wander() -> void:
	var a := randf() * TAU
	var r := sqrt(randf()) * yard_radius
	_target = home.origin + Vector3(cos(a) * r, 0, sin(a) * r)
	_change(State.WANDER)


func _scamper() -> void:
	var away := -to_player().normalized()
	var spot := global_position + away * 2.5
	var off := (spot - home.origin).limit_length(yard_radius)
	_target = home.origin + off
	_change(State.SCAMPER)


## Move toward a point; returns the speed used (0 once there).
func _go_to(target: Vector3, max_speed: float, delta: float, close := 0.3) -> float:
	var to := target - global_position
	to.y = 0.0
	if to.length() < close:
		return 0.0
	var diff := turn_toward(to, 6.0, delta)
	var go := clampf(1.0 - absf(diff) / 1.5, 0.15, 1.0)
	var s := minf(max_speed, to.length() * 3.0) * go
	global_position += facing() * s * delta
	return s


func _animate(delta: float, speed: float, d: float) -> void:
	var stride := 0.55 if kind == Kind.DOG else 0.4
	_gait = move_toward(_gait, clampf(speed / 1.2, 0.0, 1.0), delta * 4.0)
	_phase += speed * delta * TAU / stride
	var swing := sin(_phase) * 0.6 * _gait
	# Trot: front-left with back-right, front-right with back-left
	var signs := [1.0, -1.0, -1.0, 1.0]
	for i in 4:
		if _legs[i]:
			_legs[i].rotation = Vector3(swing * signs[i], 0, 0)

	# Cats sit down when they're idle for a while
	var sitting := kind == Kind.CAT and state == State.IDLE and _state_time > 1.0
	_sit = move_toward(_sit, 1.0 if sitting else 0.0, delta * 2.0)

	# Dogs bounce when excited and the player is near and slow
	var bounce := 0.0
	if kind == Kind.DOG and state == State.FOLLOW and speed == 0.0 and d < 7.0:
		_hop += delta * 9.0
		bounce = absf(sin(_hop)) * 0.06
	var bob := absf(sin(_phase)) * 0.025 * _gait + bounce
	_body.position = _body_rest + Vector3(0, bob - _sit * _body_rest.y * 0.3, 0)
	_body.rotation = Vector3(-_sit * 0.45 + bounce * 2.0, 0, 0)
	if _sit > 0.0:
		# Back legs fold under, front legs stay straight down
		for i in [0, 1]:
			if _legs[i]:
				_legs[i].rotation.x += _sit * 0.45
		for i in [2, 3]:
			if _legs[i]:
				_legs[i].rotation.x += -_sit * 1.1

	# Tail: dogs wag (faster when excited), cats swish slowly
	if _tail:
		if kind == Kind.DOG:
			var wag_speed := lerpf(6.0, 18.0, _excited)
			_tail.rotation = Vector3(-0.2 * _excited, sin(clock * wag_speed) * lerpf(0.3, 0.7, _excited), 0)
		else:
			_tail.rotation = Vector3(0, sin(clock * 1.3) * 0.35, sin(clock * 0.7) * 0.15)

	# Head: watch the player when near, otherwise look around now and then
	if _head:
		var want := 0.0
		if player != null and d < 10.0:
			var p := _body.global_transform.affine_inverse() * player.global_position
			want = clampf(atan2(p.x, p.z), -1.2, 1.2)
		else:
			want = sin(clock * 0.37) * 0.5 if speed == 0.0 else 0.0
		_head_yaw = lerpf(_head_yaw, want, clampf(delta * 4.0, 0.0, 1.0))
		_head.rotation = Vector3(_sit * 0.35, _head_yaw, 0)


func _on_came_out() -> void:
	_pick_idle()
