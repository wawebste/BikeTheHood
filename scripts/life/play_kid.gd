class_name PlayKid
extends Townsperson
## One of the kids in a PlayGroup. The group moves them around; this keeps
## them on the ground, out of the bike's way, and looking at it.

var look := "kid_play_red"
var rig := PersonRig.new()
## Where the game wants them (world space), and which way to face.
var spot := Vector3.ZERO
var face := Vector3.FORWARD
## Height off the ground (jumping).
var lift := 0.0
var walking := 0.0
var _phase := 0.0
var _floor := 0.0


func _ready() -> void:
	goes_inside_at_night = false
	var m: Node3D = (load("res://assets/%s.glb" % look) as PackedScene).instantiate()
	m.name = "Model"
	add_child(m)
	super._ready()


func _setup() -> void:
	rig.build(model)


func start(at: Vector3, toward: Vector3) -> void:
	at.y = ground_height(at)
	_floor = at.y
	spot = at
	face = toward
	global_position = at
	rotation.y = atan2(toward.x, toward.z)
	home = global_transform


func _tick(delta: float) -> void:
	var dodge := make_room(1.3, delta, 2.6)
	var to := spot - global_position
	to.y = 0.0
	var step := minf(to.length(), 2.2 * delta)
	if to.length() > 0.08 and not dodge:
		global_position += to.normalized() * step
		walking = move_toward(walking, 1.0, delta * 5.0)
	else:
		walking = move_toward(walking, 0.0, delta * 5.0)
	turn_toward(to if to.length() > 0.5 else face, 7.0, delta)
	_floor = lerpf(_floor, ground_height(Vector3(global_position.x, _floor, global_position.z)), clampf(delta * 14.0, 0.0, 1.0))
	global_position.y = _floor + lift
	if walking > 0.05:
		_phase += delta * 9.0
		rig.walk(_phase, walking)
	else:
		rig.stand(clock)
	var near := player_distance() < 9.0
	rig.look_at_point(player.global_position + Vector3.UP if player != null else global_position, 0.7 if near else 0.0, delta)


## A point given in the kid's own space, in the world.
func hand(right := true) -> Vector3:
	var arm := rig.arm_r if right else rig.arm_l
	return arm.global_transform * Vector3(0, -rig.arm_len, 0)
