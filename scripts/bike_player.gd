class_name BikePlayer
extends CharacterBody3D
## Simple arcade bike controls for testing levels.
##
## Keyboard: W / Up = pedal, S / Down = brake and reverse,
## A D / Left Right = steer, Space = hop.
## Gamepad (Steam Deck too): right trigger = pedal, left trigger = brake,
## left stick = steer, A / bottom button = hop.
##
## Camera: click in the game window to capture the mouse, then move the mouse
## to look around the bike (Esc lets the mouse go again). On a gamepad, use
## the right stick, and click it to snap the camera back behind the bike.
## After a moment without camera input, it eases back behind the bike.

@export var max_speed: float = 9.0
@export var reverse_speed: float = 2.5
@export var acceleration: float = 6.0
@export var braking: float = 12.0
@export var coast_drag: float = 2.5
@export var turn_rate: float = 2.4
@export var hop_speed: float = 4.5
@export var gravity: float = 20.0
## Off while a menu is showing: the bike stands still and ignores the pedals,
## steering and camera controls (the title screen uses this).
@export var controls_enabled: bool = true
## Paint the bike and helmet with the colors picked on the title screen
## (saved by the Game autoload). Turn off for bikes that aren't the player's.
@export var use_saved_look: bool = true

@export_group("Skids and crashes")
## Braking above this speed (m/s) skids the back tire.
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
## True while the back tire is skidding (braking hard, or turning hard at speed).
var skidding: bool = false
## True from a crash until the kid is back on the bike. Controls are off.
var crashed: bool = false
## Seconds since the crash started.
var crash_time: float = 0.0
## Which way the bike falls: 1 = to its right, -1 = to its left.
var crash_side: float = 1.0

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


func _physics_process(delta: float) -> void:
	if crashed:
		_crash_physics(delta)
		_prev_xform = _curr_xform
		_curr_xform = global_transform
		return

	var pedal: float = 0.0
	var brake: float = 0.0
	var steer: float = 0.0
	if controls_enabled:
		pedal = Input.get_action_strength("bike_pedal")
		brake = Input.get_action_strength("bike_brake")
		steer = Input.get_axis("bike_steer_right", "bike_steer_left")
	steer_input = steer
	pedal_input = pedal

	if pedal > 0.0:
		speed = move_toward(speed, max_speed * pedal, acceleration * delta)
	elif brake > 0.0:
		var target: float = -reverse_speed if speed <= 0.5 else 0.0
		speed = move_toward(speed, target, braking * brake * delta)
	else:
		speed = move_toward(speed, 0.0, coast_drag * delta)

	# The back tire skids when braking hard at speed, or turning hard near top speed.
	skidding = is_on_floor() and speed > skid_min_speed and (brake > 0.3 or (absf(steer) > 0.9 and speed > max_speed * 0.85))

	# Turn faster once moving, and steer the right way when reversing.
	var grip: float = clampf(absf(speed) / 3.0, 0.0, 1.0)
	rotate_y(steer * turn_rate * grip * signf(speed) * delta)

	var forward: Vector3 = -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if is_on_floor():
		velocity.y = 0.0
		if controls_enabled and Input.is_action_just_pressed("bike_hop"):
			velocity.y = hop_speed
	else:
		velocity.y -= gravity * delta

	var speed_before: float = speed
	move_and_slide()

	# Riding into a wall fast enough knocks the kid off.
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var n: Vector3 = hit.get_normal()
		if n.y < 0.35 and n.y > -0.35 and -n.dot(forward) > 0.6 and absf(speed_before) >= crash_speed:
			_start_crash(n)
			break

	# Bumping into something slows you down instead of pushing through it.
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	if flat_speed < absf(speed):
		speed = signf(speed) * flat_speed

	_prev_xform = _curr_xform
	_curr_xform = global_transform


func _start_crash(wall_normal: Vector3) -> void:
	crashed = true
	crash_time = 0.0
	skidding = false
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
	elif event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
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
	_add_action("bike_pedal", [KEY_W, KEY_UP], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_action("bike_brake", [KEY_S, KEY_DOWN], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_action("bike_steer_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("bike_steer_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("bike_hop", [KEY_SPACE], -1, 0.0, JOY_BUTTON_A)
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
