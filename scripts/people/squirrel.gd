class_name Squirrel
extends Townsperson
## A squirrel that hops around looking for acorns.
##
## When the player rides close it dashes to the nearest tree and runs up
## the trunk, waits there until the coast is clear, then comes back down
## head first. Now and then it climbs a tree just for fun. At night it goes
## up a tree and stays out of sight until morning.
##
## Place them near trees (street trees in the grass strip are perfect).

## How far from where it was placed it looks for food (meters).
@export_range(1.0, 15.0, 0.5) var roam_radius := 4.0
## It runs for a tree when the player is closer than this.
@export_range(2.0, 15.0, 0.5) var scare_distance := 6.0
## Only trees this close count as "its" trees.
@export_range(4.0, 40.0, 1.0) var tree_search := 18.0

const ACORN_SCENE := "res://assets/acorn.glb"

enum State { FORAGE, NIBBLE, DASH, CLIMB, PERCH, DESCEND, AWAY }

var state := State.FORAGE
var _state_time := 0.0
var _hop_target := Vector3.ZERO
var _phase := 0.0
var _tree := {}
var _side := Vector3.FORWARD  # from the trunk's middle out to the squirrel
var _height := 0.0
var _perch_height := 3.0
var _calm_time := 0.0
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _legs_f: Node3D
var _legs_b: Node3D
var _acorn: Node3D
var _body_rest: Vector3


func _setup() -> void:
	_body = part("Body")
	if _body == null:
		push_warning("%s: no Body part in the model." % name)
		set_physics_process(false)
		return
	_head = _body.get_node_or_null("Head")
	_tail = _body.get_node_or_null("Tail")
	_legs_f = _body.get_node_or_null("LegsF")
	_legs_b = _body.get_node_or_null("LegsB")
	_body_rest = _body.position
	if _head and ResourceLoader.exists(ACORN_SCENE):
		_acorn = (load(ACORN_SCENE) as PackedScene).instantiate()
		_head.add_child(_acorn)
		_acorn.position = Vector3(0, 0.0, 0.085)
		_acorn.visible = false
	_new_hop()


func _change(s: State) -> void:
	state = s
	_state_time = 0.0


func _tick(delta: float) -> void:
	_state_time += delta
	var d := player_distance()
	var scared := d < scare_distance and (player_speed > 0.5 or d < 2.5)
	var speed := 0.0

	match state:
		State.FORAGE:
			if scared or night:
				_run_for_tree()
			else:
				speed = _hop_to(_hop_target, 1.6, delta)
				if speed == 0.0:
					if randf() < 0.35:
						_change(State.NIBBLE)
					elif randf() < 0.04:
						_run_for_tree()  # just for fun
					else:
						_new_hop()
		State.NIBBLE:
			if scared or night:
				_run_for_tree()
			elif _state_time > 3.0:
				_new_hop()
		State.DASH:
			speed = _hop_to(_tree_base(), 5.0, delta, 0.05)
			if speed == 0.0:
				_change(State.CLIMB)
				_height = 0.0
		State.AWAY:
			speed = _hop_to(_hop_target, 5.0, delta)
			if speed == 0.0:
				_new_hop()
		State.CLIMB:
			_height += 2.2 * delta
			speed = 2.2
			if _height >= _perch_height:
				_height = _perch_height
				_change(State.PERCH)
				_calm_time = 0.0
		State.PERCH:
			_calm_time = 0.0 if d < scare_distance + 3.0 else _calm_time + delta
			if night:
				if d > 8.0:
					go_inside()
			elif _calm_time > 4.0 or (_state_time > 6.0 and d > scare_distance + 3.0):
				_change(State.DESCEND)
		State.DESCEND:
			if d < scare_distance * 0.7 and player_speed > 0.5:
				_change(State.CLIMB)
			_height -= 1.4 * delta
			speed = 1.4
			if _height <= 0.0:
				_height = 0.0
				_leave_tree()

	if state in [State.CLIMB, State.PERCH, State.DESCEND]:
		_cling()
	else:
		snap_to_ground(delta, 0.6)
	_animate(delta, speed)


func _new_hop() -> void:
	var a := randf() * TAU
	var r := sqrt(randf()) * roam_radius
	_hop_target = home.origin + Vector3(cos(a) * r, 0, sin(a) * r)
	# Short dashes, not long walks
	var to := _hop_target - global_position
	to.y = 0.0
	_hop_target = global_position + to.limit_length(randf_range(0.6, 1.8))
	_change(State.FORAGE)


func _run_for_tree() -> void:
	_tree = {}
	var best := tree_search
	for t in trees():
		var dist := global_position.distance_to(t.pos)
		if dist < best:
			best = dist
			_tree = t
	if _tree.is_empty():
		if night and player_distance() > 8.0:
			go_inside()
			return
		# No tree near: just scurry away from the bike
		var away := -to_player().normalized()
		if away.length() < 0.5:
			away = -facing()
		_hop_target = global_position + away * 4.0
		_change(State.AWAY)
		return
	_side = global_position - _tree.pos
	_side.y = 0.0
	_side = _side.normalized() if _side.length() > 0.01 else Vector3.FORWARD
	_perch_height = randf_range(2.4, 4.0)
	_change(State.DASH)


func _tree_base() -> Vector3:
	return _tree.pos + _side * (_tree.radius + 0.06)


func _leave_tree() -> void:
	# Hop off the trunk facing away from it
	global_position = _tree_base() + _side * 0.15
	global_position.y = _tree.pos.y
	global_basis = Basis(Vector3.UP, atan2(_side.x, _side.z)).scaled(global_basis.get_scale())
	_new_hop()


## Hold on to the trunk: belly to the bark, head up (or down when coming down).
func _cling() -> void:
	var s := global_basis.get_scale()
	var fwd := Vector3.UP if state != State.DESCEND else Vector3.DOWN
	var up := _side
	var x := up.cross(fwd).normalized()
	global_basis = Basis(x * s.x, up * s.y, fwd * s.z)
	global_position = _tree.pos + _side * (_tree.radius + 0.03) + Vector3.UP * (_height + 0.12)


## Hop toward a point; returns the speed used (0 once there).
func _hop_to(target: Vector3, max_speed: float, delta: float, close := 0.12) -> float:
	var to := target - global_position
	to.y = 0.0
	if to.length() < close:
		return 0.0
	turn_toward(to, 12.0, delta)
	var s := minf(max_speed, to.length() * 6.0)
	global_position += facing() * s * delta
	return s


func _animate(delta: float, speed: float) -> void:
	_phase += speed * delta * TAU / 0.35
	var moving := speed > 0.05
	var hop := absf(sin(_phase)) if moving else 0.0
	var climbing := state in [State.CLIMB, State.PERCH, State.DESCEND]
	var nibble := state == State.NIBBLE
	var sit_up := 0.0
	if nibble:
		sit_up = clampf(_state_time * 4.0, 0.0, 1.0) * clampf((3.0 - _state_time) * 4.0, 0.0, 1.0)
	if _acorn:
		_acorn.visible = nibble and _state_time > 0.3 and _state_time < 2.8
	_body.position = _body_rest + Vector3(0, (0.0 if climbing else hop * 0.05) + sit_up * 0.04, 0)
	_body.rotation = Vector3(-sit_up * 0.9 + (sin(_phase) * 0.2 if moving else 0.0), 0, 0)
	if _legs_f:
		_legs_f.rotation = Vector3(sin(_phase) * 0.7 if moving else sit_up * 0.6, 0, 0)
	if _legs_b:
		_legs_b.rotation = Vector3(-sin(_phase) * 0.6 if moving else 0.0, 0, 0)
	if _tail:
		var flick := sin(clock * (14.0 if state == State.PERCH else 4.0)) * (0.25 if state == State.PERCH else 0.1)
		_tail.rotation = Vector3(-cos(_phase) * 0.3 if moving else flick, 0, 0)
	if _head:
		var nod := sin(clock * 12.0) * 0.12 if nibble and sit_up > 0.5 else 0.0
		_head.rotation = Vector3(sit_up * 0.5 + nod, sin(clock * 0.9) * 0.5 if not moving else 0.0, 0)


func _on_came_out() -> void:
	_new_hop()
