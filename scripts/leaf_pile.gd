class_name LeafPile
extends Node3D
## A heap of fall leaves. Ride through it and the leaves burst up and flutter
## away, the heap flattens out, and then it slowly piles back up so you can
## do it again.
##
## Place props/leaf_pile.tscn with the Builder. Anything that moves itself
## (the bike, or later other kids and pets) sets it off.

## Seconds before the heap starts piling back up. 0 means it never does.
@export var regrow_time: float = 15.0
## How long piling back up takes, in seconds.
@export var regrow_duration: float = 2.0
## Leaves that fly up at walking speed. Riding fast throws more of them.
@export var leaves_slow: int = 30

signal scattered

var is_scattered := false

@onready var _model: Node3D = $Model
@onready var _trigger: Area3D = $Trigger
@onready var _burst: CPUParticles3D = $Burst
var _tween: Tween


func _ready() -> void:
	_trigger.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if is_scattered:
		return
	if body is CharacterBody3D:
		scatter((body as CharacterBody3D).velocity)
	elif body is RigidBody3D:
		scatter((body as RigidBody3D).linear_velocity)


## Throw the leaves. push is the speed and direction of whatever hit it.
func scatter(push: Vector3 = Vector3.ZERO) -> void:
	if is_scattered:
		return
	is_scattered = true
	var flat := Vector3(push.x, 0.0, push.z)
	var speed := flat.length()

	# Leaves fly up and the way the bike was going.
	var dir_world := (Vector3.UP + flat.normalized() * clampf(speed / 5.0, 0.0, 1.2)).normalized()
	_burst.direction = global_basis.inverse() * dir_world
	_burst.initial_velocity_min = 1.5 + speed * 0.15
	_burst.initial_velocity_max = 3.0 + speed * 0.3
	_burst.amount = leaves_slow + int(clampf(speed, 0.0, 10.0) * 5.0)
	_burst.restart()

	# The heap squashes into a flat scatter of leaves on the ground.
	_kill_tween()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_model, "scale", Vector3(1.35, 0.12, 1.35), 0.25)
	if regrow_time > 0.0:
		_tween.tween_interval(regrow_time)
		_tween.tween_property(_model, "scale", Vector3.ONE, regrow_duration) \
				.set_trans(Tween.TRANS_BACK)
		_tween.tween_callback(_regrown)
	scattered.emit()


func _regrown() -> void:
	is_scattered = false


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
