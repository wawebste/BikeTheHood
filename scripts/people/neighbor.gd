class_name Neighbor
extends Townsperson
## A grown-up who lives on the street.
##
## Pick what they're doing in the Inspector:
## * Stroll: walks back and forth (along the way they face when placed).
## * Rake: rakes leaves on the spot.
## * Stand: hangs out in the yard and looks around.
##
## When the player rides by they stop, turn, and wave. If the bike comes
## right at them they step out of the way. At dusk they walk back to where
## they were placed and go inside; in the morning they're back out.

enum Activity { STROLL, RAKE, STAND }

@export var activity := Activity.STROLL
## How far they stroll before turning around (meters).
@export_range(2.0, 60.0, 0.5) var stroll_distance := 14.0
@export_range(0.3, 2.5, 0.05) var walk_speed := 1.15
## They wave when the player is this close (meters).
@export_range(2.0, 20.0, 0.5) var wave_distance := 7.0

const RAKE_SCENE := "res://assets/rake.glb"

enum State { BUSY, PAUSE, GREET, HOME }

var rig := PersonRig.new()
var state := State.BUSY
var _state_time := 0.0
var _phase := 0.0
var _stride_amount := 0.0
var _going_out := true
var _greet_cooldown := 0.0
var _rake: Node3D
var _umbrella: Node3D  # only while it rains
var _look_target := Vector3.ZERO
var _look_amount := 0.0


func _setup() -> void:
	if model == null or not rig.build(model):
		push_warning("%s: couldn't find the body parts (Hips, Torso...)." % name)
		set_physics_process(false)
		return
	if activity == Activity.RAKE and ResourceLoader.exists(RAKE_SCENE):
		_rake = (load(RAKE_SCENE) as PackedScene).instantiate()
		rig.torso.add_child(_rake)
		_place_rake(0.0)


func _tick(delta: float) -> void:
	_state_time += delta
	_greet_cooldown -= delta
	var d := player_distance()

	if night and state != State.HOME:
		_set_state(State.HOME)
	elif not night and state == State.HOME:
		_set_state(State.BUSY)

	# Moving out of the bike's way beats everything else
	var dodging := make_room(1.4, delta, 2.2)

	match state:
		State.BUSY:
			_do_activity(delta)
			if _greet_cooldown <= 0.0 and d < wave_distance and not dodging:
				_set_state(State.GREET)
		State.PAUSE:
			_idle(delta)
			if _state_time > 1.6:
				_set_state(State.BUSY)
		State.GREET:
			_greet(delta, d)
		State.HOME:
			_walk_home(delta)

	_hold_umbrella()
	snap_to_ground(delta)

	# Look at the bike when it's near, else straight ahead
	var near := d < wave_distance * 1.6
	rig.look_at_point(player.global_position + Vector3.UP if near and player else global_position, 1.0 if near else 0.0, delta)


## Up goes the umbrella when it rains (Weather).
func _hold_umbrella() -> void:
	if Weather.raining and _umbrella == null:
		_umbrella = (load("res://assets/umbrella.glb") as PackedScene).instantiate()
		rig.space.add_child(_umbrella)
		for g: GeometryInstance3D in _umbrella.find_children("*", "GeometryInstance3D", true, false):
			g.visibility_range_end = active_distance
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif not Weather.raining and _umbrella != null:
		_umbrella.queue_free()
		_umbrella = null
		if _rake:
			_rake.visible = true
	if _umbrella == null:
		return
	if _rake:
		_rake.visible = false
	var shoulder := rig.torso.transform * rig.arm_l.position
	var hand := rig.hips.transform * (shoulder + Vector3(-0.04, -0.12, rig.arm_len * 0.85))
	rig.reach(rig.arm_l, hand)
	_umbrella.transform = Transform3D(Basis(Vector3.RIGHT, -0.12), hand)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _do_activity(delta: float) -> void:
	match activity:
		Activity.STROLL:
			var a := home.origin
			var b := home.origin + home.basis.z.normalized() * stroll_distance
			var target := b if _going_out else a
			var to := target - global_position
			to.y = 0.0
			if to.length() < 0.4:
				_going_out = not _going_out
				_set_state(State.PAUSE)
				return
			_walk_toward(to, delta)
		Activity.RAKE:
			if Weather.raining:
				rig.stand(clock)  # the leaves are too wet to rake
			else:
				_rake_leaves(delta)
		Activity.STAND:
			_idle(delta)


func _walk_toward(to: Vector3, delta: float, speed_scale := 1.0) -> void:
	var diff := turn_toward(to, 3.0, delta)
	var go := clampf(1.0 - absf(diff) / 1.2, 0.0, 1.0) * speed_scale
	global_position += facing() * walk_speed * go * delta
	_stride_amount = move_toward(_stride_amount, go, delta * 3.0)
	_phase += walk_speed * go * delta * TAU / (rig.thigh_len * 3.4)
	rig.walk(_phase, maxf(_stride_amount, 0.0))
	if _rake:
		_rake.visible = false


func _idle(delta: float) -> void:
	_stride_amount = move_toward(_stride_amount, 0.0, delta * 3.0)
	if _stride_amount > 0.01:
		_phase += delta * 4.0
		rig.walk(_phase, _stride_amount)
	else:
		rig.stand(clock)
	if _rake and activity == Activity.RAKE:
		# Leaning on the rake for a rest
		_place_rake(0.0)
		rig.reach(rig.arm_r, _rake_point(0.78))


func _rake_leaves(_delta: float) -> void:
	rig.stand(clock)
	# Rake in long pulls, with a little rest every few strokes
	var cycle := fmod(clock, 9.0)
	var t := clock * 1.6
	var pull := sin(t) if cycle < 7.0 else 0.0
	rig.torso.rotation = Vector3(0.22 + pull * 0.1, sin(t * 0.5) * 0.12, 0)
	rig.hips.position = rig.hips_rest + Vector3(0, -0.02, 0)
	rig.leg_l.rotation = Vector3(-0.15, 0, 0.04)
	rig.shin_l.rotation = Vector3(0.2, 0, 0)
	rig.leg_r.rotation = Vector3(0.12, 0, -0.04)
	_place_rake(pull)
	rig.reach(rig.arm_r, _rake_point(0.62))
	rig.reach(rig.arm_l, _rake_point(0.86))


# The rake rides on the torso: tines on the ground out in front, handle up to the hands.
func _place_rake(pull: float) -> void:
	if _rake == null:
		return
	_rake.visible = true
	var reach := 0.85 + pull * 0.2
	var ground_local := rig.torso.global_transform.affine_inverse() * (global_position + global_basis.z * reach + Vector3.UP * 0.02)
	var hands := Vector3(0.0, 0.22, 0.28)
	var up := (hands - ground_local).normalized()
	var x := Vector3.RIGHT
	var z := x.cross(up).normalized()
	x = up.cross(z).normalized()
	_rake.transform = Transform3D(Basis(x, up, z), ground_local)


## A point along the rake handle (0 = tines, 1 = top), in model space.
func _rake_point(along: float) -> Vector3:
	var world := _rake.global_transform * Vector3(0, 0.18 + 1.35 * along, 0)
	return rig.space.global_transform.affine_inverse() * world


func _greet(delta: float, d: float) -> void:
	# Turn to the player and wave for a couple of seconds
	turn_toward(to_player(), 4.0, delta)
	_stride_amount = move_toward(_stride_amount, 0.0, delta * 4.0)
	rig.stand(clock)
	var t := _state_time
	var up := clampf(t * 4.0, 0.0, 1.0) * clampf((2.6 - t) * 4.0, 0.0, 1.0)
	rig.wave(t, true, up)
	if _rake:
		_rake.visible = false
	if t > 2.6 or d > wave_distance * 2.0:
		_greet_cooldown = 12.0
		if _rake:
			_rake.visible = true
		_set_state(State.BUSY)


func _walk_home(delta: float) -> void:
	var to := home.origin - global_position
	to.y = 0.0
	if to.length() < 0.4:
		# Only slip inside when the player isn't watching from right there
		if player_distance() > 6.0:
			go_inside()
		else:
			turn_toward(-home.basis.z, 3.0, delta)
			_idle(delta)
		return
	_walk_toward(to, delta)


func _on_came_out() -> void:
	_going_out = true
	_set_state(State.BUSY)
