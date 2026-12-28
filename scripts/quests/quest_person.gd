class_name QuestPerson
extends Townsperson
## The neighbor (or your own mom or dad) who waits at the end of the driveway
## to hand you something or take it. When it's done they carry it back to the
## front door.

const LOOKS := ["neighbor_mom", "neighbor_dad", "neighbor_grandma", "neighbor_grandpa", "neighbor_teen"]

var look := "neighbor_mom"
## Where they go when they're done.
var door := Vector3.ZERO

enum State { WAIT, HAPPY, INSIDE }

var rig := PersonRig.new()
var state := State.WAIT
var _t := 0.0
var _phase := 0.0
var _held: Node3D


func _ready() -> void:
	goes_inside_at_night = false
	var m: Node3D = (load("res://assets/%s.glb" % look) as PackedScene).instantiate()
	m.name = "Model"
	add_child(m)
	super._ready()


func _setup() -> void:
	if not rig.build(model):
		queue_free()


## Puts something in their hands.
func hold(thing: Node3D) -> void:
	_held = thing
	if thing.get_parent() != null:
		thing.get_parent().remove_child(thing)
	rig.torso.add_child(thing)
	thing.transform = Transform3D(Basis(), hands())


func hands() -> Vector3:
	return Vector3(0.0, 0.08, 0.36)


func hands_in_world() -> Vector3:
	return rig.torso.global_transform * hands()


## Takes it out of their hands again.
func let_go() -> Node3D:
	var thing := _held
	_held = null
	return thing


## Jumps for joy, then goes in.
func done() -> void:
	state = State.HAPPY
	_t = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# Finished and out of sight.
	if state != State.WAIT and player_distance() > active_distance:
		queue_free()


func _tick(delta: float) -> void:
	_t += delta
	if state != State.INSIDE:
		make_room(1.1, delta, 2.2)
	match state:
		State.WAIT:
			rig.stand(clock)
			var d := player_distance()
			if d < 40.0:
				turn_toward(to_player(), 3.0, delta)
			if d < 30.0 and d > 3.0:
				rig.wave(clock, false)  # over here!
		State.HAPPY:
			rig.stand(clock)
			rig.hips.position.y += absf(sin(_t * 8.0)) * 0.08 * clampf(1.4 - _t, 0.0, 1.0)
			turn_toward(to_player(), 5.0, delta)
			rig.wave(_t, false)
			if _t > 3.2:
				state = State.INSIDE
				_t = 0.0
		State.INSIDE:
			var way := door - global_position
			way.y = 0.0
			if way.length() < 0.4 or _t > 20.0:
				queue_free()
				return
			turn_toward(way, 4.0, delta)
			global_position += facing() * 1.5 * delta
			_phase += delta * 6.0
			rig.walk(_phase, 1.0)
	if _held != null:
		rig.reach(rig.arm_r, _in_model(hands() + Vector3(-0.12, 0.05, 0.0)))
		if state == State.INSIDE:
			rig.reach(rig.arm_l, _in_model(hands() + Vector3(0.12, 0.05, 0.0)))
	snap_to_ground(delta)


func _in_model(torso_point: Vector3) -> Vector3:
	return rig.space.global_transform.affine_inverse() * (rig.torso.global_transform * torso_point)
