class_name BikePlayer
extends CharacterBody3D
## Simple arcade bike controls for testing levels.
##
## Keyboard: W / Up = pedal, S / Down = brake and reverse,
## A D / Left Right = steer, Space = hop.
## Gamepad (Steam Deck too): right trigger = pedal, left trigger = brake,
## left stick = steer, A / bottom button = hop.

@export var max_speed: float = 9.0
@export var reverse_speed: float = 2.5
@export var acceleration: float = 6.0
@export var braking: float = 12.0
@export var coast_drag: float = 2.5
@export var turn_rate: float = 2.4
@export var hop_speed: float = 4.5
@export var gravity: float = 20.0

@export_group("Camera")
@export var camera_distance: float = 4.5
@export var camera_height: float = 2.2
@export var camera_smoothing: float = 6.0

var speed: float = 0.0
## Steering input from -1 (right) to 1 (left), read by BikeAnimator.
var steer_input: float = 0.0

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	_setup_input()
	# The camera follows on its own so it can lag behind smoothly.
	camera.top_level = true
	camera.global_position = _camera_target()
	camera.look_at(global_position + Vector3.UP, Vector3.UP)


func _physics_process(delta: float) -> void:
	var pedal: float = Input.get_action_strength("bike_pedal")
	var brake: float = Input.get_action_strength("bike_brake")
	var steer: float = Input.get_axis("bike_steer_right", "bike_steer_left")
	steer_input = steer

	if pedal > 0.0:
		speed = move_toward(speed, max_speed * pedal, acceleration * delta)
	elif brake > 0.0:
		var target: float = -reverse_speed if speed <= 0.5 else 0.0
		speed = move_toward(speed, target, braking * brake * delta)
	else:
		speed = move_toward(speed, 0.0, coast_drag * delta)

	# Turn faster once moving, and steer the right way when reversing.
	var grip: float = clampf(absf(speed) / 3.0, 0.0, 1.0)
	rotate_y(steer * turn_rate * grip * signf(speed) * delta)

	var forward: Vector3 = -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if is_on_floor():
		velocity.y = 0.0
		if Input.is_action_just_pressed("bike_hop"):
			velocity.y = hop_speed
	else:
		velocity.y -= gravity * delta

	move_and_slide()

	# Bumping into something slows you down instead of pushing through it.
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	if flat_speed < absf(speed):
		speed = signf(speed) * flat_speed


func _process(delta: float) -> void:
	var weight: float = clampf(camera_smoothing * delta, 0.0, 1.0)
	camera.global_position = camera.global_position.lerp(_camera_target(), weight)
	camera.look_at(global_position + Vector3.UP, Vector3.UP)


func _camera_target() -> Vector3:
	return global_position + global_transform.basis.z * camera_distance + Vector3.UP * camera_height


func _setup_input() -> void:
	_add_action("bike_pedal", [KEY_W, KEY_UP], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_action("bike_brake", [KEY_S, KEY_DOWN], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_action("bike_steer_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("bike_steer_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("bike_hop", [KEY_SPACE], -1, 0.0, JOY_BUTTON_A)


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
