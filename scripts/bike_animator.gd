class_name BikeAnimator
extends Node
## Procedural animation for the kid BMX: spinning wheels, steering handlebars,
## leaning into turns, a nose-up tilt on hops, and a rider who pedals, keeps
## their hands on the grips, leans into turns and squashes on landing.
##
## It needs no skeleton or animation clips. When the game starts it finds the
## bike parts in the model by name and wraps each one in a pivot node placed
## at the part's real center (the wheel axles, the steering tube). That works
## around the offset origins in kid_bmx.glb, and it keeps working after the
## origins are fixed in Blender.
##
## The rider is handled by RiderRig (rider_rig.gd): it splits the kid out of
## the frame mesh (surfaces whose material names start with "Kid_") so the
## feet pedal, the hands follow the handlebars, and the body bobs and leans.

@export var bike: BikePlayer
## The node the bike and rider lean with. It should sit at ground level,
## right under the bike, so the tires stay on the ground when it tilts.
@export var lean_node: Node3D
## The imported kid_bmx model.
@export var model: Node3D

@export_group("Bike")
@export var max_steer_degrees: float = 28.0
## How much less the handlebars turn at top speed (0 = same, 1 = not at all).
@export_range(0.0, 1.0) var steer_reduction_at_speed: float = 0.6
@export var max_lean_degrees: float = 22.0
@export var hop_pitch_degrees: float = 14.0
## How quickly steering and lean catch up with the input.
@export var response: float = 8.0

@export_group("Rider")
@export var rider_material_prefix: String = "Kid_"
## Pedal turns per meter ridden. BMX gearing gives about 0.2.
@export var pedal_turns_per_meter: float = 0.2
@export var pedal_bob_height: float = 0.025
@export var pedal_sway_degrees: float = 4.0
## Extra lean for the rider on top of the bike's lean.
@export var rider_extra_lean_degrees: float = 8.0
@export var rider_tuck_degrees: float = 10.0
@export var landing_squash: float = 0.09

@export_group("Helmet")
@export var helmet_color: Color = Color(0.85, 0.08, 0.08)
@export var spike_color: Color = Color(0.05, 0.05, 0.05)
## How many mohawk spikes run along the helmet, front to back. 0 for none.
@export_range(0, 20) var spike_count: int = 7
@export var spike_height: float = 0.12

var _front_wheel: Node3D
var _rear_wheel: Node3D
var _front_radius: float = 0.25
var _rear_radius: float = 0.25
var _steer_pivot: Node3D
var _bike_root: Node3D
var _steer_rest: Transform3D
var _rider: RiderRig

var _steer: float = 0.0
var _lean: float = 0.0
var _pitch: float = 0.0
var _pedal_phase: float = 0.0
var _pedal_effort: float = 0.0
var _squash: float = 0.0
var _squash_speed: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0


func _ready() -> void:
	if bike == null or lean_node == null or model == null:
		push_warning("BikeAnimator: set Bike, Lean Node and Model in the Inspector.")
		set_process(false)
		return
	var front := model.find_child("FrontWheel", true, false) as MeshInstance3D
	var rear := model.find_child("RearWheel", true, false) as MeshInstance3D
	var bars := model.find_child("Handlebars", true, false) as MeshInstance3D
	var frame := model.find_child("BikeFrameAndKid", true, false) as MeshInstance3D

	if rear:
		_rear_wheel = _wrap_in_pivot(rear, _local_aabb(rear).get_center(), "RearWheelPivot")
		_rear_radius = maxf(_local_aabb(rear).size.y * 0.5, 0.05)
	if front:
		_front_wheel = _wrap_in_pivot(front, _local_aabb(front).get_center(), "FrontWheelPivot")
		_front_radius = maxf(_local_aabb(front).size.y * 0.5, 0.05)
	if bars and _front_wheel:
		_steer_pivot = _make_steer_pivot(bars, _front_wheel)
	if frame:
		_bike_root = frame.get_parent()
		_rider = RiderRig.new()
		if not _rider.build(frame, rider_material_prefix):
			push_warning("BikeAnimator: no surfaces with materials starting with '%s', the rider won't move." % rider_material_prefix)
			_rider = null
		else:
			_rider.style_helmet(helmet_color, spike_color, spike_count, spike_height)
	if _steer_pivot and _bike_root:
		_steer_rest = _bars_transform()


func _process(delta: float) -> void:
	var speed: float = bike.speed
	var top_speed: float = maxf(bike.max_speed, 0.1)
	var speed_frac: float = clampf(absf(speed) / top_speed, 0.0, 1.0)
	var on_floor: bool = bike.is_on_floor()
	var blend: float = clampf(response * delta, 0.0, 1.0)

	# Wheels roll at the speed the bike moves.
	if _front_wheel:
		_front_wheel.rotate_object_local(Vector3.RIGHT, speed / _front_radius * delta)
	if _rear_wheel:
		_rear_wheel.rotate_object_local(Vector3.RIGHT, speed / _rear_radius * delta)

	# Handlebars turn with the stick, a bit less at high speed.
	var steer_limit: float = deg_to_rad(max_steer_degrees) * (1.0 - steer_reduction_at_speed * speed_frac)
	_steer = lerpf(_steer, bike.steer_input * steer_limit, blend)
	if _steer_pivot:
		_steer_pivot.transform.basis = Basis(Vector3.UP, _steer)

	# Lean into turns, more when going fast. No lean while stopped.
	var grip: float = clampf(absf(speed) / 3.0, 0.0, 1.0)
	var target_lean: float = bike.steer_input * deg_to_rad(max_lean_degrees) * grip * (0.4 + 0.6 * speed_frac)
	_lean = lerpf(_lean, target_lean, blend)

	# Nose up while rising from a hop, level out on the way down.
	var target_pitch: float = 0.0
	if not on_floor:
		target_pitch = clampf(bike.velocity.y / maxf(bike.hop_speed, 0.1), -0.3, 1.0) * deg_to_rad(hop_pitch_degrees)
	_pitch = lerpf(_pitch, target_pitch, blend)
	lean_node.transform.basis = Basis.from_euler(Vector3(_pitch, 0.0, _lean))

	_animate_rider(delta, speed, speed_frac, on_floor)


func _animate_rider(delta: float, speed: float, speed_frac: float, on_floor: bool) -> void:
	if _rider == null:
		return
	# The pedals only go around while pedaling. Coasting keeps the feet still.
	var pedaling: float = Input.get_action_strength("bike_pedal") if on_floor else 0.0
	_pedal_effort = lerpf(_pedal_effort, pedaling, clampf(6.0 * delta, 0.0, 1.0))
	var cadence: float = maxf(absf(speed) * pedal_turns_per_meter * TAU, 4.0)
	_pedal_phase = fmod(_pedal_phase + pedaling * cadence * delta, TAU)

	# Landing squash: a little spring that dips the rider and bounces back.
	if not on_floor:
		_fall_speed = minf(_fall_speed, bike.velocity.y)
	elif not _was_on_floor:
		_squash_speed -= clampf(-_fall_speed / 8.0, 0.2, 1.0) * landing_squash * 30.0
		_fall_speed = 0.0
	_was_on_floor = on_floor
	_squash_speed += (-_squash * 260.0 - _squash_speed * 18.0) * delta
	_squash += _squash_speed * delta

	# Two bobs per pedal turn (one per foot), and a sway from side to side.
	var bob: float = absf(sin(_pedal_phase)) * pedal_bob_height * _pedal_effort
	var sway: float = sin(_pedal_phase) * deg_to_rad(pedal_sway_degrees) * _pedal_effort
	var rider_lean: float = (_lean / maxf(deg_to_rad(max_lean_degrees), 0.01)) * deg_to_rad(rider_extra_lean_degrees)
	var tuck: float = speed_frac * deg_to_rad(rider_tuck_degrees)

	# The body moves around its pivot on the seat.
	var pivot: Vector3 = _rider.body_pivot()
	# The model faces +Z, so leaning toward the bike's left is a negative Z turn here.
	var turn := Basis.from_euler(Vector3(tuck, 0.0, -(sway + rider_lean)))
	var body_delta := Transform3D(Basis.IDENTITY, pivot + Vector3(0.0, bob + _squash, 0.0)) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)

	var bars_delta := Transform3D.IDENTITY
	if _steer_pivot:
		bars_delta = _bars_transform() * _steer_rest.affine_inverse()
	_rider.update(body_delta, _pedal_phase, bars_delta)


## The handlebars' transform in the bike model's space.
func _bars_transform() -> Transform3D:
	return _bike_root.global_transform.affine_inverse() * _steer_pivot.global_transform


## Makes a pivot node at `center` (in the part's own space), puts it where the
## part is, and moves the part under it without changing where it shows up.
func _wrap_in_pivot(part: Node3D, center: Vector3, pivot_name: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	part.get_parent().add_child(pivot)
	pivot.transform = part.transform * Transform3D(Basis.IDENTITY, center)
	part.reparent(pivot, true)
	return pivot


## Builds the steering pivot at the front axle, tilted along the fork, so the
## handlebars and the front wheel turn together.
func _make_steer_pivot(bars: MeshInstance3D, front_pivot: Node3D) -> Node3D:
	var parent: Node3D = bars.get_parent()
	var axle: Vector3 = front_pivot.transform.origin
	var box: AABB = _local_aabb(bars)
	var top_local := Vector3(box.get_center().x, box.end.y, box.get_center().z)
	var top: Vector3 = bars.transform * top_local
	var axis: Vector3 = (top - axle).normalized()
	if axis.y < 0.5:
		axis = Vector3.UP  # Something looks off with the model, steer straight up.

	var pivot := Node3D.new()
	pivot.name = "SteerPivot"
	parent.add_child(pivot)
	# Y follows the fork, X stays along the axle.
	var x_axis: Vector3 = Vector3.RIGHT
	var z_axis: Vector3 = x_axis.cross(axis).normalized()
	pivot.transform = Transform3D(Basis(x_axis, axis, z_axis).orthonormalized(), axle)
	# A second node holds the rest pose so turning is a plain Y rotation.
	var turn := Node3D.new()
	turn.name = "Turn"
	pivot.add_child(turn)
	bars.reparent(turn, true)
	front_pivot.reparent(turn, true)
	return turn


func _local_aabb(part: MeshInstance3D) -> AABB:
	return part.mesh.get_aabb() if part.mesh else AABB()
