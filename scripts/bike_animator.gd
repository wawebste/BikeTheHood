class_name BikeAnimator
extends Node
## Procedural animation for the kid BMX: spinning wheels, steering handlebars,
## leaning into turns, tilting with hills, a nose-up tilt on hops, wheelies,
## and a rider who pedals, keeps their hands on the grips, leans into turns,
## stands up on level pedals when coasting and squashes on landing.
##
## To feel alive the kid also: stands up and rocks the bike when pushing off
## or climbing, tips their feet on the pedals, sways a little late in turns
## and lurches forward on hard stops, looks where they're steering, puts a
## foot down when the bike stops (and looks around while waiting), and their
## backpack bounces.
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
## Where skid marks are drawn (optional).
@export var skid_marks: SkidMarks

@export_group("Bike")
@export var max_steer_degrees: float = 28.0
## How much less the handlebars turn at top speed (0 = same, 1 = not at all).
@export_range(0.0, 1.0) var steer_reduction_at_speed: float = 0.6
@export var max_lean_degrees: float = 22.0
@export var hop_pitch_degrees: float = 14.0
## How far the nose dips when squeezing the front brake.
@export var front_brake_dip_degrees: float = 5.0
## How far the back wheel lifts when the front brake is held long enough to
## skid (added to the dip).
@export var front_skid_lift_degrees: float = 9.0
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
## How far the kid stands up off the seat when coasting (meters).
@export var coast_stand_height: float = 0.07
## How much the whole bike squashes on a hard landing (0 = none).
@export_range(0.0, 1.0) var bike_squash: float = 0.6

@export_group("Lifelike")
## Below this speed (m/s) with no pedaling, the kid puts a foot down.
@export var stop_speed: float = 0.6
## How far the bike tips toward the foot on the ground.
@export var stop_lean_degrees: float = 9.0
## How far out from the bike the foot goes down (meters).
@export var stop_foot_out: float = 0.36
## How far the kid stands up off the seat when pushing hard (from a stop or uphill).
@export var sprint_stand_height: float = 0.06
## How far the bike rocks from side to side under a standing kid.
@export var sprint_rock_degrees: float = 8.0
## Extra side-to-side body sway when standing and pushing.
@export var sprint_sway_degrees: float = 7.0
## How far the toes tip down at the bottom of the pedal stroke.
@export var ankle_degrees: float = 22.0
## How far the kid looks into a turn, compared to the handlebars (0 = not at all).
@export_range(0.0, 1.5) var head_look: float = 0.9
## How much the head stays level when the body leans (0 = not at all, 1 = fully).
@export_range(0.0, 1.0) var head_level: float = 0.6
## How far the body lurches forward when braking (radians per m/s^2).
@export var brake_lurch: float = 0.02
## How springy the body is: lower = looser, more lag in turns.
@export var body_stiffness: float = 110.0
## How quickly the body settles (lower = more wobble).
@export var body_damping: float = 11.0

@export_group("Tricks")
## How high the front wheel comes up in a wheelie.
@export var wheelie_degrees: float = 26.0
## How far the kid leans back in a wheelie.
@export var wheelie_lean_back_degrees: float = 14.0
## Half the distance between the wheel axles. A wheelie turns the bike around
## the back tire, this far behind the bike's middle.
@export var half_wheelbase: float = 0.885

## Bike frame parts are the surfaces whose material name starts with this.
@export var frame_material_prefix: String = "BMX_"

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
var _frame_paint: BaseMaterial3D

var _steer: float = 0.0
var _lean: float = 0.0
var _pitch: float = 0.0
var _pedal_phase: float = 0.0
var _pedal_effort: float = 0.0
var _squash: float = 0.0
var _squash_speed: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _slope_pitch: float = 0.0
var _wheelie_pitch: float = 0.0
var _stand: float = 0.0
var _landing_dust: CPUParticles3D

# Lifelike extras
var _last_speed: float = 0.0
var _accel: float = 0.0  # smoothed forward acceleration, m/s^2
var _sprint: float = 0.0  # 0 to 1: standing and pushing hard
var _body_roll: float = 0.0  # body spring (rig space, radians)
var _body_roll_v: float = 0.0
var _body_pitch: float = 0.0
var _body_pitch_v: float = 0.0
var _stop: float = 0.0  # 0 to 1: foot going down to the ground
var _stop_timer: float = 0.0
var _plant_leg: int = -1
var _plant_side: float = 1.0  # which side the foot goes down, in the Lean node's space
var _plant_world: Vector3  # where on the ground the foot goes
var _stop_lean: float = 0.0
var _look: float = 0.0  # head yaw while looking around at a stop
var _look_target: float = 0.0
var _look_timer: float = 0.0
var _last_body_y: float = 0.0
var _pack_pitch: float = 0.0
var _pack_pitch_v: float = 0.0
var _pack_roll: float = 0.0
var _pack_roll_v: float = 0.0
var _last_sway: float = 0.0
var _last_body_vy: float = 0.0
var _last_sway_v: float = 0.0

var _nose_dip: float = 0.0
var _last_marks: Array = [null, null]  # back tire, front tire
var _dust: CPUParticles3D

# Crash animation
var _rider_rest_rel: Transform3D  # rider's rest pose, in the bike's own space
var _hip_rest: Vector3  # the rider's seat point, in the bike's own space
var _stars: Node3D
var _was_crashed: bool = false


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
	if _rider:
		_rider_rest_rel = bike.global_transform.affine_inverse() * _rider.root.global_transform
		_hip_rest = _rider_rest_rel * _rider.body_pivot()
		_stars = _make_stars()
	_dust = _make_dust()
	_landing_dust = _make_landing_dust()
	bike.landed.connect(_on_landed)
	bike.hopped.connect(_on_hopped)


## Repaints the bike frame and the helmet, and turns the mohawk on or off.
## The title screen's bike picker calls this every time a color is picked.
## Frame parts are found by their material name (BMX_ in kid_bmx.glb).
func set_look(frame_color: Color, new_helmet_color: Color, mohawk: bool) -> void:
	if model == null:
		return
	if _frame_paint == null:
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mi as MeshInstance3D).mesh
			if mesh == null:
				continue
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as BaseMaterial3D
				if mat and mat.resource_name.begins_with(frame_material_prefix):
					if _frame_paint == null:
						_frame_paint = mat.duplicate()
					mi.set_surface_override_material(i, _frame_paint)
	if _frame_paint:
		_frame_paint.albedo_color = frame_color
	helmet_color = new_helmet_color
	if _rider:
		# Black spikes vanish on a dark helmet, so those get white ones.
		var spikes: Color = spike_color if new_helmet_color.get_luminance() > 0.2 else Color(0.95, 0.95, 0.95)
		_rider.style_helmet(new_helmet_color, spikes, spike_count if mohawk else 0, spike_height)


func _process(delta: float) -> void:
	var speed: float = bike.speed
	var top_speed: float = maxf(bike.max_speed, 0.1)
	var speed_frac: float = clampf(absf(speed) / top_speed, 0.0, 1.0)
	var on_floor: bool = bike.is_on_floor()
	var blend: float = clampf(response * delta, 0.0, 1.0)

	# Wheels roll at the speed the bike moves.
	if _front_wheel and bike.front_skid <= 0.0:
		_front_wheel.rotate_object_local(Vector3.RIGHT, speed / _front_radius * delta)
	# A skidding back tire is locked, so it slides instead of rolling.
	if _rear_wheel and not bike.skidding:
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

	# Tilt with the hill under the wheels. In the air, nose up while rising and
	# level out on the way down.
	var target_pitch: float = 0.0
	if on_floor:
		_slope_pitch = lerpf(_slope_pitch, bike.slope_angle, blend)
	else:
		_slope_pitch = lerpf(_slope_pitch, 0.0, clampf(2.0 * delta, 0.0, 1.0))
		target_pitch = clampf(bike.velocity.y / maxf(bike.hop_speed, 0.1), -0.3, 1.0) * deg_to_rad(hop_pitch_degrees)
	_pitch = lerpf(_pitch, target_pitch, blend)
	# Wheelie: ease the front up, with a little wobble while balancing.
	var wobble: float = sin(Time.get_ticks_msec() * 0.006) * deg_to_rad(2.0) * bike.wheelie
	_wheelie_pitch = ease(bike.wheelie, -1.8) * deg_to_rad(wheelie_degrees) + wobble

	# The front brake throws the weight forward: the nose dips, and holding it
	# into a skid lifts the back wheel. (BikePlayer turns the bike in skids.)
	var target_dip: float = 0.0
	if on_floor and not bike.crashed:
		target_dip = deg_to_rad(front_brake_dip_degrees) * bike.front_brake_input * grip
		target_dip += deg_to_rad(front_skid_lift_degrees) * bike.front_skid * grip
	_nose_dip = lerpf(_nose_dip, target_dip, clampf(9.0 * delta, 0.0, 1.0))
	# Stopped: tip toward the foot on the ground. Pushing hard standing up:
	# the bike rocks under the kid, opposite to the way the body sways.
	_update_stop(delta, speed, on_floor)
	_stop_lean = -_plant_side * deg_to_rad(stop_lean_degrees) * smoothstep(0.0, 1.0, _stop)
	var rock: float = -sin(_pedal_phase) * deg_to_rad(sprint_rock_degrees) * _sprint * _pedal_effort
	var tilt := Basis.from_euler(Vector3(_pitch + _slope_pitch + _wheelie_pitch - _nose_dip, 0.0, _lean + _stop_lean + rock))
	# Squash the whole bike a little on a hard landing, cartoon style.
	var squish: float = clampf(_squash / maxf(landing_squash, 0.001), -1.0, 1.0) * 0.12 * bike_squash
	var squash_scale := Basis.from_scale(Vector3(1.0 - squish * 0.4, 1.0 + squish, 1.0 - squish * 0.4))
	lean_node.transform.basis = tilt * squash_scale
	# A wheelie turns around the back tire, not the middle: lift to keep it on the ground.
	var hill := Basis(Vector3.RIGHT, _slope_pitch)
	# The front brake turns it around the front tire the same way.
	lean_node.position = hill * Vector3(0.0, sin(_wheelie_pitch) + sin(_nose_dip), cos(_nose_dip) - cos(_wheelie_pitch)) * half_wheelbase

	_update_skid_effects()
	_animate_rider(delta, speed, speed_frac, on_floor)
	_animate_crash(delta)


func _animate_rider(delta: float, speed: float, speed_frac: float, on_floor: bool) -> void:
	if _rider == null:
		return
	# Forward acceleration, smoothed: the body lurches forward on hard stops.
	if delta > 0.0:
		var raw_accel: float = (speed - _last_speed) / delta
		_accel = lerpf(_accel, raw_accel, clampf(8.0 * delta, 0.0, 1.0))
	_last_speed = speed

	# The pedals only go around while pedaling. Coasting keeps the feet still.
	var pedaling: float = bike.pedal_input if on_floor and not bike.crashed else 0.0
	_pedal_effort = lerpf(_pedal_effort, pedaling, clampf(6.0 * delta, 0.0, 1.0))
	var cadence: float = maxf(absf(speed) * pedal_turns_per_meter * bike.pedal_ratio() * TAU, 4.0)
	# Low gears spin the pedals faster, but only so fast.
	cadence = minf(cadence, 15.0)
	# Standing up and pushing turns the cranks a little quicker for the speed.
	cadence *= 1.0 + 0.25 * _sprint
	_pedal_phase = fposmod(_pedal_phase + pedaling * cadence * delta, TAU)

	# Pushing off from a stop or climbing a hill: stand up and stomp.
	var pushing: bool = pedaling > 0.3 and bike.wheelie < 0.1 and (absf(speed) < _sprint_below_speed() or bike.slope_angle > 0.06)
	_sprint = lerpf(_sprint, 1.0 if pushing else 0.0, clampf(4.0 * delta, 0.0, 1.0))

	# Coasting, hopping or doing a wheelie: stop pedaling with the feet level
	# and stand up off the seat.
	var standing: bool = (bike.coasting or bike.hopping or not on_floor) and bike.wheelie < 0.5 and pedaling <= 0.0
	_stand = lerpf(_stand, 1.0 if standing else 0.0, clampf(5.0 * delta, 0.0, 1.0))
	if pedaling <= 0.0 and _plant_leg >= 0:
		# Foot down: bring the other pedal up and forward, ready to push off.
		var ready: float = _rider.crank_for_foot(1 - _plant_leg, deg_to_rad(35.0))
		var to_ready: float = wrapf(ready - _pedal_phase, -PI, PI)
		_pedal_phase = fposmod(_pedal_phase + to_ready * clampf(5.0 * delta, 0.0, 1.0), TAU)
	elif pedaling <= 0.0 and (standing or bike.wheelie > 0.0):
		var level: float = _rider.level_crank_angle()
		var to_level: float = wrapf(level - _pedal_phase, -PI * 0.5, PI * 0.5)
		_pedal_phase = fposmod(_pedal_phase + to_level * clampf(6.0 * delta, 0.0, 1.0), TAU)

	# Landing squash: a little spring that dips the rider and bounces back.
	if not on_floor:
		_fall_speed = minf(_fall_speed, bike.velocity.y)
	elif not _was_on_floor:
		_squash_speed -= clampf(-_fall_speed / 8.0, 0.2, 1.0) * landing_squash * 30.0
		_fall_speed = 0.0
	_was_on_floor = on_floor

	# Where the body wants to lean: into turns, and forward when braking.
	var rider_lean: float = (_lean / maxf(deg_to_rad(max_lean_degrees), 0.01)) * deg_to_rad(rider_extra_lean_degrees)
	var lurch: float = clampf(-_accel * brake_lurch, -0.08, 0.3) if on_floor else 0.0

	# Small steps keep the stiff springs steady even when a frame takes long.
	var left: float = minf(delta, 0.25)
	while left > 0.0:
		var step: float = minf(left, 1.0 / 120.0)
		_squash_speed += (-_squash * 260.0 - _squash_speed * 18.0) * step
		_squash += _squash_speed * step
		# The body follows the lean and the lurch a little late, and overshoots
		# a touch before settling, like a real kid's weight shifting.
		_body_roll_v += (body_stiffness * (rider_lean - _body_roll) - body_damping * _body_roll_v) * step
		_body_roll += _body_roll_v * step
		_body_pitch_v += (body_stiffness * (lurch - _body_pitch) - body_damping * _body_pitch_v) * step
		_body_pitch += _body_pitch_v * step
		left -= step

	# Two bobs per pedal turn (one per foot), and a sway from side to side.
	# Standing up to push makes both bigger.
	var bob: float = absf(sin(_pedal_phase)) * (pedal_bob_height + 0.02 * _sprint) * _pedal_effort
	var sway_amount: float = deg_to_rad(pedal_sway_degrees + sprint_sway_degrees * _sprint)
	var sway: float = sin(_pedal_phase) * sway_amount * _pedal_effort
	# The bike rocks the other way under a standing kid (see _process); lean
	# the body back against it so the head stays over the bike.
	var rock: float = sin(_pedal_phase) * deg_to_rad(sprint_rock_degrees) * _sprint * _pedal_effort
	var tuck: float = speed_frac * deg_to_rad(rider_tuck_degrees) * (1.0 - 0.5 * _stand)
	tuck += deg_to_rad(12.0) * _sprint + _body_pitch
	# Lean back to hold the front wheel up in a wheelie.
	tuck -= ease(bike.wheelie, -1.8) * deg_to_rad(wheelie_lean_back_degrees)
	var stand_up: float = maxf(_stand * coast_stand_height, _sprint * sprint_stand_height)

	# Foot down: slide off the seat toward that foot and stay upright while
	# the bike tips. Breathe a little while waiting.
	var stop_k: float = smoothstep(0.0, 1.0, _stop)
	var stop_shift := Vector3.ZERO
	var plant_target := Vector3.ZERO
	if _plant_leg >= 0:
		var hip: Vector3 = _rider.hip_position(_plant_leg)
		var side_x: float = signf(hip.x - _rider.body_pivot().x)
		stop_shift = Vector3(side_x * 0.07, -0.09, 0.04) * stop_k
		stop_shift.y += sin(Time.get_ticks_msec() * 0.0022) * 0.004 * stop_k
		plant_target = _bike_root.global_transform.affine_inverse() * _plant_world
	_rider.set_foot_plant(_plant_leg, plant_target, stop_k)

	# The body moves around its pivot on the seat.
	var pivot: Vector3 = _rider.body_pivot()
	# The model faces +Z, so leaning toward the bike's left is a negative Z turn here.
	# The Lean node is turned around from the model, so its tilts flip sign here.
	var body_roll: float = -(sway + _body_roll) - rock + _stop_lean * 0.85
	var turn := Basis.from_euler(Vector3(tuck, 0.0, body_roll))
	var lift: float = bob + _squash + stand_up
	var body_delta := Transform3D(Basis.IDENTITY, pivot + stop_shift + Vector3(0.0, lift, 0.0)) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)

	var bars_delta := Transform3D.IDENTITY
	if _steer_pivot:
		bars_delta = _bars_transform() * _steer_rest.affine_inverse()

	# The head looks where the bike is going and stays fairly level while the
	# body and bike lean. Stopped, the kid glances around.
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(1.2, 3.0)
		_look_target = [-0.7, -0.3, 0.0, 0.0, 0.25, 0.6].pick_random() if _stop > 0.9 else 0.0
	if _stop < 0.5:
		_look_target = 0.0
	_look = lerpf(_look, _look_target, clampf(4.0 * delta, 0.0, 1.0))
	var world_roll: float = body_roll - (_lean + _stop_lean - rock)
	var head_yaw: float = _steer * head_look + _look
	var head_pitch: float = -tuck * 0.7 - _slope_pitch * 0.3
	var head_turn := Basis.from_euler(Vector3(head_pitch, head_yaw, -world_roll * head_level))

	# The backpack swings out when the body bounces or speeds up, and from
	# side to side with the sway, then settles back against the kid's back.
	var dt: float = maxf(delta, 0.001)
	var vy: float = (lift - _last_body_y) / dt
	var vroll: float = (world_roll - _last_sway) / dt
	var ay: float = (vy - _last_body_vy) / dt
	var aroll: float = (vroll - _last_sway_v) / dt
	_last_body_y = lift
	_last_body_vy = vy
	_last_sway = world_roll
	_last_sway_v = vroll
	var pitch_push: float = clampf(absf(ay) * 0.15 + _accel * 1.5, -20.0, 40.0)
	var roll_push: float = clampf(-aroll * 1.0, -20.0, 20.0)
	left = minf(delta, 0.25)
	while left > 0.0:
		var step: float = minf(left, 1.0 / 120.0)
		_pack_pitch_v += (pitch_push - 180.0 * _pack_pitch - 9.0 * _pack_pitch_v) * step
		_pack_pitch += _pack_pitch_v * step
		_pack_roll_v += (roll_push - 180.0 * _pack_roll - 9.0 * _pack_roll_v) * step
		_pack_roll += _pack_roll_v * step
		left -= step
	# It can swing out from the back (positive), but only a little into it.
	var pack_out: float = _pack_pitch if _pack_pitch > 0.0 else _pack_pitch * 0.2
	var pack_swing := Basis.from_euler(Vector3(clampf(pack_out, -0.05, 0.5), 0.0, clampf(_pack_roll, -0.3, 0.3)))

	_rider.update(body_delta, _pedal_phase, bars_delta, deg_to_rad(ankle_degrees) * maxf(_pedal_effort, 0.3), head_turn, pack_swing)


## Below this speed, pushing the pedals makes the kid stand up and stomp.
func _sprint_below_speed() -> float:
	return bike.max_speed * 0.4


## Decides when to put a foot down: stopped on the ground and not pedaling.
## Picks the lower foot, and finds the ground beside the bike for it.
func _update_stop(delta: float, speed: float, on_floor: bool) -> void:
	if _rider == null or not _rider.legs_ok:
		return
	var stopped: bool = on_floor and not bike.crashed and absf(speed) < stop_speed and bike.pedal_input <= 0.0 and bike.wheelie < 0.1
	_stop_timer = _stop_timer + delta if stopped else 0.0
	var want: bool = _stop_timer > 0.15
	if want and _plant_leg < 0:
		_plant_leg = _rider.lower_leg(_pedal_phase)
		var frame: Transform3D = lean_node.get_parent().global_transform
		var hip_world: Vector3 = _bike_root.global_transform * _rider.hip_position(_plant_leg)
		_plant_side = signf((frame.affine_inverse() * hip_world).x)
		if _plant_side == 0.0:
			_plant_side = 1.0
	if _plant_leg >= 0:
		# Where the foot goes: out to the side, just ahead of the crank,
		# on whatever ground is there.
		var frame: Transform3D = lean_node.get_parent().global_transform
		var crank_world: Vector3 = _bike_root.global_transform * _rider.foot_on_pedal(_plant_leg, _pedal_phase)
		var crank_local: Vector3 = frame.affine_inverse() * crank_world
		var spot: Vector3 = frame * Vector3(_plant_side * stop_foot_out, 0.0, crank_local.z)
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 0.6)
		query.exclude = [bike.get_rid()]
		var hit := bike.get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			spot = hit.position
		# Sneakers have some thickness: put the sole on the ground, not the middle.
		_plant_world = spot + Vector3.UP * 0.03
		_stop = move_toward(_stop, 1.0 if want else 0.0, delta * (2.8 if want else 6.0))
		if _stop <= 0.0 and not want:
			_plant_leg = -1


func _on_hopped() -> void:
	# A quick spring up off the pedals.
	_squash_speed += landing_squash * 12.0


func _on_landed(fall_speed: float) -> void:
	if fall_speed > 4.0 and _landing_dust:
		_landing_dust.global_position = bike.global_position + Vector3.UP * 0.05
		_landing_dust.restart()


## Rubber marks from both tires, and dust from the back one, while skidding.
func _update_skid_effects() -> void:
	if _rear_wheel:
		var contact := _tire_mark(0, _rear_wheel, _rear_radius, bike.skid_amount)
		if _dust:
			_dust.global_position = contact + Vector3.UP * 0.05
			_dust.emitting = bike.skidding
			# A bigger skid kicks up bigger, faster puffs.
			_dust.scale_amount_max = lerpf(0.8, 2.0, bike.skid_amount)
			_dust.initial_velocity_max = lerpf(0.8, 1.8, bike.skid_amount)
	if _front_wheel:
		_tire_mark(1, _front_wheel, _front_radius, bike.front_skid)


# Draws one tire's skid mark, wider and darker for a bigger skid. Returns the
# spot where the tire touches the ground.
func _tire_mark(tire: int, wheel: Node3D, radius: float, amount: float) -> Vector3:
	var contact: Vector3 = wheel.global_position - lean_node.global_transform.basis.y * radius
	var hit := {}
	if amount > 0.0:
		var query := PhysicsRayQueryParameters3D.create(contact + Vector3.UP * 0.4, contact + Vector3.DOWN * 0.4)
		query.exclude = [bike.get_rid()]
		hit = bike.get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		if _last_marks[tire] != null and skid_marks:
			skid_marks.add_mark(_last_marks[tire], hit.position, hit.normal, amount)
		_last_marks[tire] = hit.position
	else:
		_last_marks[tire] = null
	return contact


## Falling over after a crash, dizzy stars, and hopping back on.
func _animate_crash(delta: float) -> void:
	if not bike.crashed:
		if _was_crashed:
			_was_crashed = false
			if _rider:
				_rider.root.transform = Transform3D.IDENTITY
			if _stars:
				_stars.visible = false
		return
	_was_crashed = true
	var t: float = bike.crash_time
	var total: float = bike.crash_duration
	var get_up: float = total - 0.6  # when the kid starts hopping back on

	# The bike tips over onto its side with a little bounce, then stands back up.
	var tip: float
	if t < 0.35:
		tip = ease(t / 0.35, 2.0)
	elif t < get_up:
		tip = 1.0 - 0.08 * sin((t - 0.35) * 18.0) * exp(-(t - 0.35) * 6.0)
	else:
		tip = 1.0 - ease(clampf((t - get_up) / 0.5, 0.0, 1.0), -2.0)
	_lean = -bike.crash_side * deg_to_rad(70.0) * tip
	_nose_dip = 0.0
	_wheelie_pitch = 0.0
	lean_node.transform.basis = Basis.from_euler(Vector3(0.0, 0.0, _lean))
	lean_node.position = Vector3.ZERO

	if _rider == null:
		return
	# The kid tumbles off and lands on their back beside the bike (away from the wall),
	# lies there seeing stars, then hops back onto the seat.
	var land := Vector3(bike.crash_side * -0.9, 0.18, -0.2)  # beside the bike, in its space (forward is -Z)
	var hip: Vector3
	var back_tilt: float
	if t < 0.55:
		var k: float = t / 0.55
		hip = _hip_rest.lerp(land, k) + Vector3.UP * sin(k * PI) * 0.45
		back_tilt = deg_to_rad(80.0) * ease(k, 0.6)
	elif t < get_up:
		var k: float = t - 0.55
		hip = land + Vector3.UP * absf(sin(k * 9.0)) * 0.06 * exp(-k * 5.0)
		back_tilt = deg_to_rad(80.0)
	else:
		var k: float = clampf((t - get_up) / 0.55, 0.0, 1.0)
		hip = land.lerp(_hip_rest, k) + Vector3.UP * sin(k * PI) * 0.5
		back_tilt = deg_to_rad(80.0) * (1.0 - ease(k, 0.5))
	var pose := Transform3D(Basis.IDENTITY, hip) * Transform3D(Basis(Vector3.RIGHT, back_tilt), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -_hip_rest)
	var frame: Transform3D = lean_node.get_parent().global_transform
	_rider.root.global_transform = frame * pose * _rider_rest_rel

	# Dizzy stars circle the head while lying down.
	if _stars and _rider.helmet:
		var dazed: bool = t > 0.6 and t < get_up
		_stars.visible = dazed
		if dazed:
			_stars.global_position = _rider.helmet.global_transform * _rider.helmet.mesh.get_aabb().get_center() + Vector3.UP * 0.22
			_stars.rotate_y(5.0 * delta)


func _make_stars() -> Node3D:
	var holder := Node3D.new()
	holder.name = "DizzyStars"
	holder.top_level = true
	holder.visible = false
	add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.15)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a0: float = TAU * i / 10.0
		var a1: float = TAU * (i + 1) / 10.0
		var r0: float = 0.07 if i % 2 == 0 else 0.03
		var r1: float = 0.03 if i % 2 == 0 else 0.07
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0), cos(a0), 0.0) * r0)
		st.add_vertex(Vector3(sin(a1), cos(a1), 0.0) * r1)
	var star: ArrayMesh = st.commit()
	star.surface_set_material(0, mat)
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = star
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a: float = TAU * i / 3.0
		m.position = Vector3(cos(a), 0.0, sin(a)) * 0.2
		holder.add_child(m)
	return holder


func _make_dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = "SkidDust"
	dust.top_level = true
	dust.emitting = false
	dust.amount = 28
	dust.lifetime = 0.7
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.06
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 60.0
	dust.initial_velocity_min = 0.4
	dust.initial_velocity_max = 1.1
	dust.gravity = Vector3(0, -0.6, 0)
	dust.damping_min = 1.0
	dust.damping_max = 2.0
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.6))
	dust.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.72, 0.66, 0.56, 0.55))
	fade.set_color(1, Color(0.72, 0.66, 0.56, 0.0))
	dust.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.06
	puff.height = 0.12
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = mat
	dust.mesh = puff
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	return dust


## A ring of dust that puffs out when the bike lands from a big jump.
func _make_landing_dust() -> CPUParticles3D:
	var dust: CPUParticles3D = _make_dust()
	dust.name = "LandingDust"
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.amount = 22
	dust.lifetime = 0.8
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 0.6
	dust.emission_ring_inner_radius = 0.3
	dust.emission_ring_height = 0.05
	dust.spread = 80.0
	dust.initial_velocity_min = 0.8
	dust.initial_velocity_max = 1.6
	return dust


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
