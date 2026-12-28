class_name BikePlayer
extends CharacterBody3D
## Simple arcade bike controls for testing levels.
##
## There are two kinds of bike (see six_speed). The single speed just goes
## and stops. The 6 speed has gears, a rear brake and a front brake.
##
## Keyboard: W / Up = pedal, S / Down = brake (rear brake on the 6 speed),
## F = front brake, R / Q = gear up / down, A D / Left Right = steer,
## Space = bunny hop, Shift = wheelie (hold).
## Gamepad (Steam Deck too): A = pedal, L2 = rear brake, R2 = front brake
## (either one stops the single speed), R1 / L1 = gear up / down,
## left stick = steer, B = bunny hop, X = wheelie (hold).
## E / Y = ring the bell (see BikeSounds).
##
## Brakes: a quick squeeze just slows the bike. Keep holding and the tire
## locks up and skids, more and more the longer you hold. A rear skid swings
## the back of the bike around when you steer. Let go to grip again and ride
## off the way the bike points. The front brake stops quicker, dips the nose
## and makes it hard to steer. After a stop, hold the (rear) brake to back up.
##
## Hills: the bike slows down going up and picks up speed going down. Let go
## of the pedals to coast: the pedals stop and the kid stands up.
##
## Camera: click in the game window to capture the mouse, then move the mouse
## to look around the bike (Esc lets the mouse go again). On a gamepad, use
## the right stick, and click it to snap the camera back behind the bike.
## After a moment without camera input, it eases back behind the bike.

@export var max_speed: float = 9.0
@export var reverse_speed: float = 2.5
@export var acceleration: float = 6.0
## How hard the single speed's brake slows the bike (m/s²).
@export var braking: float = 8.5
## How fast the bike slows down when you stop pedaling on flat ground.
@export var coast_drag: float = 1.2
@export var turn_rate: float = 2.4
@export var gravity: float = 20.0
## Off while a menu is showing: the bike stands still and ignores the pedals,
## steering and camera controls (the title screen uses this).
@export var controls_enabled: bool = true
## Paint the bike and helmet with the colors picked on the title screen
## (saved by the Game autoload). Turn off for bikes that aren't the player's.
@export var use_saved_look: bool = true

@export_group("Gears")
## Off: a single speed, with one brake. On: 6 gears and two brakes. The
## player's bike gets this from the My Bike screen (saved by Game).
@export var six_speed: bool = false
## Pedaling top speed on flat ground in each gear, 1st to 6th (m/s).
@export var gear_speeds: PackedFloat32Array = [4.0, 5.5, 7.0, 8.5, 10.0, 11.5]
## How quickly each gear speeds up (m/s²). Low gears are quick off the line.
@export var gear_acceleration: PackedFloat32Array = [8.0, 6.5, 5.2, 4.0, 3.0, 2.3]
## How much a climb slows each gear down (like Uphill Slowdown for the single
## speed). Low gears hardly notice hills, high gears bog down.
@export var gear_uphill_slowdown: PackedFloat32Array = [0.0, 0.15, 0.4, 1.2, 2.6, 3.6]
## Pushing off in a gear that's too high is this weak, as a share of its
## normal acceleration.
@export_range(0.1, 1.0) var wrong_gear_push: float = 0.4

@export_group("Brakes")
## How hard each brake on the 6 speed slows the bike (m/s²).
@export var rear_braking: float = 6.5
@export var front_braking: float = 10.0
## Holding the brake this long locks the rear tire and starts a skid (seconds).
@export var skid_delay: float = 0.25
## How much longer until the skid is at its biggest (seconds).
@export var skid_build_time: float = 0.8
## The front tire holds on longer before it slides (seconds).
@export var front_skid_delay: float = 0.35
## How much braking is left in a full skid. Sliding tires stop slower.
@export_range(0.1, 1.0) var skid_braking: float = 0.6
## How far the back swings out in a full skid while steering.
@export_range(0.0, 80.0) var skid_swing_degrees: float = 50.0
## How long to keep holding the brake after a stop before the bike backs up.
@export var back_up_delay: float = 0.5

@export_group("Hills")
## How hard hills pull on the bike, as a share of real gravity (9.8 m/s²).
## 1 is real; lower is gentler. Kids get tired of slow climbs, so it's soft.
@export_range(0.0, 1.5) var hill_pull: float = 0.7
## How much a climb lowers the pedaling top speed. 1.6 makes a 15° hill about
## 40% slower than flat ground.
@export var uphill_slowdown: float = 1.6
## Pedaling never gets slower than this uphill (m/s), so no hill is too steep.
@export var min_climb_speed: float = 2.5
## The fastest the bike goes, coasting or pedaling downhill (m/s).
@export var downhill_max_speed: float = 12.5
## Extra drag above max_speed, so downhill speed levels off gently.
@export var overspeed_drag: float = 0.6
## Riding off the top of a ramp launches the bike when the ground was carrying
## it upward at least this fast (m/s). Lower means more air off small bumps.
@export var launch_min_rise: float = 1.5
## Extra pop off ramps, so jumps feel big (1 = none).
@export var launch_boost: float = 1.4

@export_group("Tricks")
## How fast the bike pops up on a bunny hop (m/s). 5 is about 0.6 m high
## for a tap, and about 1.1 m when the button is held.
@export var hop_speed: float = 5.0
## A hop pressed this long after rolling off an edge still works (seconds).
@export var hop_grace_time: float = 0.15
## A hop pressed this long before landing happens on landing (seconds).
@export var hop_buffer_time: float = 0.15
## Gravity is lighter while the hop button is held on the way up, so holding
## it hops higher and tapping it does a little hop.
@export_range(0.3, 1.0) var hop_hold_gravity: float = 0.55
## Slowest speed for a wheelie (m/s). Below this the front wheel stays down.
@export var wheelie_min_speed: float = 1.5

@export_group("Skids and crashes")
## A tire only starts to skid above this speed (m/s).
@export var skid_min_speed: float = 3.0
## Hitting a wall head-on faster than this (m/s) makes the kid fall off.
## About 2/3 of top speed by default. Slower bumps just stop the bike.
@export var crash_speed: float = 6.0
## How long the fall, the dizzy stars and getting back on take, in seconds.
@export var crash_duration: float = 2.6

@export_group("Camera")
@export var camera_distance: float = 4.5
@export var camera_height: float = 2.2
@export var camera_smoothing: float = 6.0
## How high on the kid the camera looks at.
@export var camera_look_height: float = 1.0
@export var mouse_sensitivity: float = 0.25
@export var stick_sensitivity: float = 2.5
@export var invert_camera_y: bool = false
## Seconds without camera input before the camera swings back behind the bike.
@export var camera_recenter_delay: float = 1.5
@export var camera_recenter_speed: float = 2.0
@export_range(-30.0, 0.0) var camera_min_pitch: float = -10.0
@export_range(10.0, 85.0) var camera_max_pitch: float = 70.0

var speed: float = 0.0
## Steering input from -1 (right) to 1 (left), read by BikeAnimator.
var steer_input: float = 0.0
## How hard the pedals are pushed, 0 to 1, read by BikeAnimator.
var pedal_input: float = 0.0
## True while the back tire is skidding (brake held, or turning hard at speed).
var skidding: bool = false
## 0 to 1: how big the back tire's skid is. Grows while the brake is held.
var skid_amount: float = 0.0
## 0 to 1: the same for the front tire (6 speed only).
var front_skid: float = 0.0
## How hard the front brake is squeezed, 0 to 1. Read by BikeAnimator.
var front_brake_input: float = 0.0
## The gear the 6 speed is in, 1 to 6.
var gear: int = 1
## True from a crash until the kid is back on the bike. Controls are off.
var crashed: bool = false
## Seconds since the crash started.
var crash_time: float = 0.0
## Which way the bike falls: 1 = to its right, -1 = to its left.
var crash_side: float = 1.0
## How steep the ground is along the way the bike faces, in radians.
## Positive when riding uphill, negative downhill. Read by BikeAnimator.
var slope_angle: float = 0.0
## True while letting the bike roll without pedaling. The kid stands up.
var coasting: bool = false
## 0 to 1: how far the front wheel is up in a wheelie. Read by BikeAnimator.
var wheelie: float = 0.0
## True from a bunny hop until the bike lands.
var hopping: bool = false

signal hopped
signal gear_changed(new_gear: int)
signal landed(fall_speed: float)

var _air_time: float = 0.0  # seconds since the wheels left the ground
var _hop_buffer: float = 0.0  # seconds left on a hop pressed too early
var _fall_speed: float = 0.0  # fastest downward speed in this jump
var _was_on_floor: bool = true
var _ground_rise: float = 0.0  # how fast the ground was carrying the bike up
var _raw_slope: float = 0.0  # last tick's ground slope, not smoothed
var _rear_hold: float = 0.0  # seconds the rear brake has been held while rolling
var _front_hold: float = 0.0
var _stopped_hold: float = 0.0  # seconds braking while standing still
# In a skid the bike points one way and slides another. This is the angle
# between them, in radians (positive: pointing left of where it's going).
var _slip: float = 0.0
var _slip_side: float = 1.0

signal crash_started
signal crash_ended

# Camera orbit, on top of the normal spot behind the bike.
var _cam_yaw: float = 0.0  # radians around the bike
var _cam_pitch: float = 0.0  # radians up or down from the normal angle
var _cam_idle: float = 0.0  # seconds since the last camera input

# The physics runs 60 times a second, but screens often draw faster (120 Hz,
# 144 Hz...). To keep the bike and camera smooth, the visible bike is moved
# every drawn frame to a point between the last two physics positions.
var _smooth: Node3D
var _prev_xform: Transform3D
var _curr_xform: Transform3D

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	_setup_input()
	# The camera follows on its own so it can lag behind smoothly.
	camera.top_level = true
	_prev_xform = global_transform
	_curr_xform = global_transform
	_smooth = Node3D.new()
	_smooth.name = "Smooth"
	_smooth.top_level = true
	add_child(_smooth)
	_smooth.global_transform = global_transform
	var lean := get_node_or_null("Lean")
	if lean:
		lean.reparent(_smooth, false)
	camera.global_position = _camera_target()
	camera.look_at(_look_point(), Vector3.UP)
	var game := get_node_or_null("/root/Game")
	if use_saved_look and game:
		game.style_bike(self)
		var badge := GearBadge.new()
		badge.bike = self
		add_child(badge)


## Puts the bike somewhere else, standing still, with the camera behind it.
func place(at: Transform3D) -> void:
	global_transform = at
	velocity = Vector3.ZERO
	speed = 0.0
	gear = 1
	_let_go_of_brakes()
	if crashed:
		crashed = false
		crash_ended.emit()
	_prev_xform = at
	_curr_xform = at
	_smooth.global_transform = at
	_cam_yaw = 0.0
	_cam_pitch = 0.0
	camera.global_position = _camera_target()
	camera.look_at(_look_point(), Vector3.UP)


func _physics_process(delta: float) -> void:
	if crashed:
		_crash_physics(delta)
		_prev_xform = _curr_xform
		_curr_xform = global_transform
		return

	var pedal: float = 0.0
	var rear: float = 0.0
	var front: float = 0.0
	var steer: float = 0.0
	var wheelie_held: bool = false
	if controls_enabled:
		pedal = Input.get_action_strength("bike_pedal")
		rear = Input.get_action_strength("bike_rear_brake")
		front = Input.get_action_strength("bike_front_brake")
		if not six_speed:
			# One brake, on the back wheel: every brake button works it.
			rear = maxf(rear, front)
			front = 0.0
		elif Input.is_action_just_pressed("bike_gear_up"):
			shift(1)
		elif Input.is_action_just_pressed("bike_gear_down"):
			shift(-1)
		steer = Input.get_axis("bike_steer_right", "bike_steer_left")
		wheelie_held = Input.is_action_pressed("bike_wheelie")
		if Input.is_action_just_pressed("bike_hop"):
			_hop_buffer = hop_buffer_time
	var brake: float = maxf(rear, front)
	if brake > 0.0:
		pedal = 0.0  # squeezing a brake always wins over pedaling
	steer_input = steer
	pedal_input = pedal
	front_brake_input = front
	var on_floor: bool = is_on_floor()

	# How steep the ground is, along the way the bike points.
	var forward: Vector3 = -global_transform.basis.z
	var along: Vector3 = forward
	var launch: bool = false
	if on_floor:
		along = forward.slide(get_floor_normal()).normalized()
		var raw: float = asin(clampf(along.y, -1.0, 1.0))
		# The ground just dropped away under the front wheel at the top of a
		# ramp (or a sharp hilltop): fly off it instead of rolling over the lip.
		launch = _ground_rise > launch_min_rise and _raw_slope - raw > deg_to_rad(8.0)
		_raw_slope = raw
		slope_angle = lerpf(slope_angle, raw, clampf(12.0 * delta, 0.0, 1.0))
	var climb: float = sin(slope_angle)  # + uphill, - downhill

	var top: float = _pedal_top(gear, climb)
	_update_skids(rear, front, steer, on_floor, delta)

	if pedal > 0.0:
		var target: float = top * pedal
		if speed < target:
			speed = move_toward(speed, target, _pedal_push() * delta)
		elif six_speed and climb > 0.0:
			# In too high a gear, a climb drags the bike down to a slow grind.
			speed = move_toward(speed, target, (coast_drag + climb * 9.8 * hill_pull) * delta)
		else:
			# Already faster (rolling downhill): pedaling doesn't slow you down.
			speed = move_toward(speed, target, coast_drag * delta)
	elif brake > 0.0:
		if speed > 0.0 or rear <= 0.0:
			speed = move_toward(speed, 0.0, _brake_force(rear, front) * delta)
			_stopped_hold = 0.0
		else:
			# Stopped. Keep holding the rear brake to walk the bike backward.
			_stopped_hold += delta
			if _stopped_hold > back_up_delay or speed < 0.0:
				speed = move_toward(speed, -reverse_speed * rear, 5.0 * delta)
	else:
		_stopped_hold = 0.0
		# Rolling resistance fades away on downhills so coasting picks up speed.
		var drag: float = coast_drag * clampf(1.0 + climb * 4.0, 0.0, 1.0) if climb < 0.0 else coast_drag
		speed = move_toward(speed, 0.0, drag * delta)

	# Hills pull on the bike when coasting, and help it along downhill.
	# Brakes hold it still, and it never rolls backward on its own.
	if on_floor and brake <= 0.0 and (pedal <= 0.0 or climb < 0.0):
		var pull: float = -climb * 9.8 * hill_pull * delta
		if speed > 0.0:
			speed = maxf(speed + pull, 0.0)
		elif climb < 0.0 and speed >= 0.0:
			speed += pull
	# Above normal top speed the wind slows the bike more, so downhills level off.
	var fastest: float = fastest_pedaling()
	if speed > fastest:
		speed = move_toward(speed, fastest, (speed - fastest) * overspeed_drag * delta)
	speed = minf(speed, downhill_max_speed)
	coasting = on_floor and pedal <= 0.0 and brake <= 0.0 and speed > 2.0

	# Wheelie: hold the button while rolling. It balances itself, no falling over.
	var want_wheelie: bool = wheelie_held and on_floor and speed > wheelie_min_speed and not skidding
	wheelie = move_toward(wheelie, 1.0 if want_wheelie else 0.0, (2.2 if want_wheelie else 3.5) * delta)

	# Turn faster once moving, and steer the right way when reversing.
	var grip: float = clampf(absf(speed) / 3.0, 0.0, 1.0)
	# Locked tires don't steer well: the back one plows on while the bike
	# swings around (see _swing_in_skid), the front one just pushes ahead.
	var hold: float = 1.0 - 0.6 * front_skid
	if skidding and _rear_hold > 0.0:
		hold *= 0.45 - 0.3 * skid_amount
	rotate_y(steer * turn_rate * grip * hold * signf(speed) * delta)
	_swing_in_skid(steer, on_floor, delta)
	forward = -global_transform.basis.z
	var heading: Vector3 = forward.rotated(Vector3.UP, -_slip)  # the way it's really going

	# Bunny hop. It still works just after rolling off an edge, and a press just
	# before landing hops as soon as the wheels touch down.
	_hop_buffer = maxf(_hop_buffer - delta, 0.0)
	_air_time = 0.0 if on_floor else _air_time + delta
	var can_hop: bool = (on_floor or _air_time < hop_grace_time) and not hopping
	if _hop_buffer > 0.0 and can_hop:
		_hop_buffer = 0.0
		hopping = true
		on_floor = false
		velocity.y = hop_speed
		hopped.emit()

	if launch and not hopping and on_floor:
		on_floor = false
		velocity.y = _ground_rise * launch_boost
		_ground_rise = 0.0
		_raw_slope = 0.0

	velocity.x = heading.x * speed
	velocity.z = heading.z * speed
	if on_floor:
		velocity.y = 0.0
		# Remember the climb for a moment: going over the lip of a ramp, the
		# ground under the bike flattens out just before the wheels leave it.
		_ground_rise = maxf(along.y * speed, _ground_rise - 8.0 * delta)
	else:
		var g: float = gravity
		if hopping and velocity.y > 0.0 and controls_enabled and Input.is_action_pressed("bike_hop"):
			g *= hop_hold_gravity
		velocity.y -= g * delta
		_fall_speed = minf(_fall_speed, velocity.y)

	var speed_before: float = speed
	move_and_slide()

	# Riding into a wall fast enough knocks the kid off.
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var n: Vector3 = hit.get_normal()
		if n.y < 0.35 and n.y > -0.35 and -n.dot(heading) > 0.6 and absf(speed_before) >= crash_speed:
			_start_crash(n)
			break

	# Bumping into something slows you down instead of pushing through it.
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	if flat_speed < absf(speed):
		speed = signf(speed) * flat_speed

	var now_on_floor: bool = is_on_floor()
	# Rolled off the end of something still going up: keep that upward speed.
	if on_floor and not now_on_floor and not hopping and _ground_rise > launch_min_rise:
		velocity.y = _ground_rise
	if not now_on_floor:
		_ground_rise = 0.0
		_raw_slope = 0.0
	if now_on_floor and not _was_on_floor:
		hopping = false
		if _air_time > 0.12:
			landed.emit(-_fall_speed)
		_fall_speed = 0.0
	_was_on_floor = now_on_floor

	_prev_xform = _curr_xform
	_curr_xform = global_transform


# ------------------------------------------------------------ gears

## Changes gear on the 6 speed: 1 is one gear up, -1 is one down.
func shift(by: int) -> void:
	var to: int = clampi(gear + by, 1, gear_speeds.size())
	if to != gear and six_speed:
		gear = to
		gear_changed.emit(gear)


## Top pedaling speed on flat ground, in the highest gear.
func fastest_pedaling() -> float:
	return gear_speeds[gear_speeds.size() - 1] if six_speed else max_speed


## How far around the pedals go for each meter ridden, compared to the single
## speed. Low gears spin the pedals fast, high gears turn them slowly.
func pedal_ratio() -> float:
	return max_speed / gear_speeds[gear - 1] if six_speed else 1.0


## Which way to shift to go faster right now: 1 up, -1 down, 0 this gear is
## fine. The gear badge lights up its arrows with this.
func shift_hint() -> int:
	if not six_speed or crashed or pedal_input < 0.5:
		return 0
	var climb: float = sin(slope_angle)
	var top: float = _pedal_top(gear, climb)
	if gear > 1 and (_pedal_top(gear - 1, climb) > top + 0.1 or speed < gear_speeds[gear - 1] * 0.3):
		return -1
	if gear < gear_speeds.size() and speed > top * 0.92 and _pedal_top(gear + 1, climb) > top + 0.1:
		return 1
	return 0


# Top pedaling speed on this slope: lower uphill (but never a crawl), higher
# downhill.
func _pedal_top(in_gear: int, climb: float) -> float:
	var flat: float = gear_speeds[in_gear - 1] if six_speed else max_speed
	if climb <= 0.0:
		return minf(flat - climb * 9.8 * hill_pull, downhill_max_speed)
	var slowdown: float = gear_uphill_slowdown[in_gear - 1] if six_speed else uphill_slowdown
	return maxf(flat * (1.0 - climb * slowdown), min_climb_speed)


func _pedal_push() -> float:
	if not six_speed:
		return acceleration
	# A high gear is hard to get going from slow. First gear always pushes well.
	var rolling: float = clampf(speed / (gear_speeds[gear - 1] * 0.5), 0.0, 1.0) if gear > 1 else 1.0
	return gear_acceleration[gear - 1] * lerpf(wrong_gear_push, 1.0, rolling)


# ------------------------------------------------------------ brakes and skids

# How hard the brakes slow the bike right now (m/s²).
func _brake_force(rear: float, front: float) -> float:
	var back: float = rear * (rear_braking if six_speed else braking) * lerpf(1.0, skid_braking, skid_amount)
	var nose: float = front * front_braking * lerpf(1.0, skid_braking, front_skid)
	# Both brakes stop quicker than one, but not twice as quick.
	return maxf(back, nose) + minf(back, nose) * 0.35


# The longer a brake is held, the bigger its skid. Light squeezes (a trigger
# pulled just a little) never lock the tire.
func _update_skids(rear: float, front: float, steer: float, on_floor: bool, delta: float) -> void:
	_rear_hold = _rear_hold + delta if rear > 0.3 and speed > 0.0 else 0.0
	_front_hold = _front_hold + delta if front > 0.3 and speed > 0.0 else 0.0
	skid_amount = _skid_size(_rear_hold - skid_delay, skid_amount, on_floor)
	front_skid = _skid_size(_front_hold - front_skid_delay, front_skid, on_floor)
	# Turning hard near top speed makes the back tire slip a little too.
	if skid_amount <= 0.0 and on_floor and absf(steer) > 0.9 and speed > fastest_pedaling() * 0.85:
		skid_amount = 0.15
	skidding = skid_amount > 0.0


func _skid_size(locked_for: float, now: float, on_floor: bool) -> float:
	# It takes some speed to start a skid, but then it slides until the end.
	if locked_for <= 0.0 or not on_floor or speed < (0.4 if now > 0.0 else skid_min_speed):
		return 0.0
	return clampf(locked_for / skid_build_time, 0.1, 1.0)


# Swings the back of the bike out in a skid. The bike keeps sliding the way
# it was going; when the tire grips again it rides off the way it points.
func _swing_in_skid(steer: float, on_floor: bool, delta: float) -> void:
	if absf(speed) < 0.3:
		_slip = 0.0
	elif skidding and _rear_hold > 0.0:
		if absf(steer) > 0.1:
			_slip_side = signf(steer)
		# Without steering, just a little fishtail.
		var swing: float = maxf(absf(steer), 0.12) * _slip_side * deg_to_rad(skid_swing_degrees) * skid_amount
		var before: float = _slip
		_slip = move_toward(_slip, swing, 2.4 * delta)
		rotate_y(_slip - before)
	elif on_floor:
		_slip = move_toward(_slip, 0.0, 3.5 * delta)


func _let_go_of_brakes() -> void:
	skidding = false
	skid_amount = 0.0
	front_skid = 0.0
	front_brake_input = 0.0
	_rear_hold = 0.0
	_front_hold = 0.0
	_stopped_hold = 0.0
	_slip = 0.0


# ------------------------------------------------------------ crashes

func _start_crash(wall_normal: Vector3) -> void:
	crashed = true
	crash_time = 0.0
	pedal_input = 0.0
	_let_go_of_brakes()
	coasting = false
	hopping = false
	wheelie = 0.0
	steer_input = 0.0
	# Bounce back off the wall a little.
	velocity = wall_normal * 2.5
	velocity.y = 0.0
	speed = 0.0
	# Fall away from the side the wall angles toward.
	var right: Vector3 = global_transform.basis.x
	crash_side = 1.0 if wall_normal.dot(right) >= 0.0 else -1.0
	crash_started.emit()


func _crash_physics(delta: float) -> void:
	crash_time += delta
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if crash_time >= crash_duration:
		crashed = false
		crash_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var y_sign: float = -1.0 if invert_camera_y else 1.0
		_orbit_camera(-event.relative.x * mouse_sensitivity * 0.01, event.relative.y * mouse_sensitivity * 0.01 * y_sign)
	elif event.is_action_pressed("camera_reset"):
		_cam_yaw = 0.0
		_cam_pitch = 0.0


func _process(delta: float) -> void:
	# Right stick looks around.
	var stick := Vector2(
		Input.get_axis("camera_left", "camera_right"),
		Input.get_axis("camera_up", "camera_down"))
	if stick.length() > 0.0 and controls_enabled:
		var y_sign: float = -1.0 if invert_camera_y else 1.0
		_orbit_camera(-stick.x * stick_sensitivity * delta, stick.y * stick_sensitivity * delta * y_sign)

	# Swing back behind the bike after a moment, once riding.
	_cam_idle += delta
	if _cam_idle > camera_recenter_delay and absf(speed) > 0.5:
		var ease_weight: float = clampf(camera_recenter_speed * delta, 0.0, 1.0)
		_cam_yaw = lerp_angle(_cam_yaw, 0.0, ease_weight)
		_cam_pitch = lerpf(_cam_pitch, 0.0, ease_weight)

	# Place the visible bike between the last two physics steps.
	var frac: float = Engine.get_physics_interpolation_fraction()
	_smooth.global_transform = _prev_xform.interpolate_with(_curr_xform, frac)

	var weight: float = 1.0 - exp(-camera_smoothing * delta)
	camera.global_position = camera.global_position.lerp(_camera_target(), weight)
	camera.look_at(_look_point(), Vector3.UP)


func _orbit_camera(yaw: float, pitch: float) -> void:
	_cam_yaw = wrapf(_cam_yaw + yaw, -PI, PI)
	var rest: float = _rest_pitch()
	_cam_pitch = clampf(_cam_pitch + pitch, deg_to_rad(camera_min_pitch) - rest, deg_to_rad(camera_max_pitch) - rest)
	_cam_idle = 0.0


## Where the camera looks: the smoothed bike, at kid height.
func _look_point() -> Vector3:
	var at: Vector3 = _smooth.global_position if _smooth else global_position
	return at + Vector3.UP * camera_look_height


## The normal camera angle above the look point, from camera_height and camera_distance.
func _rest_pitch() -> float:
	return atan2(camera_height - camera_look_height, camera_distance)


func _camera_target() -> Vector3:
	var look: Vector3 = _look_point()
	var back: Vector3 = (_smooth.global_transform.basis if _smooth else global_transform.basis).z
	back.y = 0.0
	back = back.normalized().rotated(Vector3.UP, _cam_yaw)
	var reach: float = Vector2(camera_distance, camera_height - camera_look_height).length()
	var pitch: float = _rest_pitch() + _cam_pitch
	var want: Vector3 = look + (back * cos(pitch) + Vector3.UP * sin(pitch)) * reach

	# Don't let the camera go inside walls: stop it just in front of them.
	var query := PhysicsRayQueryParameters3D.create(look, want)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		return hit.position + (look - want).normalized() * 0.2
	return want


func _setup_input() -> void:
	_add_action("bike_pedal", [KEY_W, KEY_UP], -1, 0.0, JOY_BUTTON_A)
	_add_action("bike_rear_brake", [KEY_S, KEY_DOWN], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_action("bike_front_brake", [KEY_F], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_action("bike_gear_down", [KEY_Q], -1, 0.0, JOY_BUTTON_LEFT_SHOULDER)
	_add_action("bike_gear_up", [KEY_R], -1, 0.0, JOY_BUTTON_RIGHT_SHOULDER)
	_add_action("bike_steer_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("bike_steer_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("bike_hop", [KEY_SPACE], -1, 0.0, JOY_BUTTON_B)
	_add_action("bike_wheelie", [KEY_SHIFT], -1, 0.0, JOY_BUTTON_X)
	# Right stick moves the camera. The triggers are separate axes, so no clash.
	_add_action("camera_left", [], JOY_AXIS_RIGHT_X, -1.0)
	_add_action("camera_right", [], JOY_AXIS_RIGHT_X, 1.0)
	_add_action("camera_up", [], JOY_AXIS_RIGHT_Y, -1.0)
	_add_action("camera_down", [], JOY_AXIS_RIGHT_Y, 1.0)
	_add_action("camera_reset", [], -1, 0.0, JOY_BUTTON_RIGHT_STICK)


func _add_action(action: StringName, keys: Array, axis: int, axis_dir: float, button: int = -1) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for key in keys:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)
	if axis >= 0:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = axis_dir
		InputMap.action_add_event(action, motion)
	if button >= 0:
		var press := InputEventJoypadButton.new()
		press.button_index = button
		InputMap.action_add_event(action, press)
