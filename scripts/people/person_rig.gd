class_name PersonRig
extends RefCounted
## Moves a person from tools/blender people.py like a puppet: no skeleton,
## just turning the parts at their joints.
##
##   Hips > Torso > Head, ArmL, ArmR
##   Hips > LegL > ShinL,  Hips > LegR > ShinR
##
## Every part hangs straight down (or stands straight up) when it isn't
## turned, so a turn of 0 is "standing tall". Godot axes: the person faces
## +Z, their left is +X. Turning a leg or arm by a negative X angle swings it
## forward.

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
## The node all the parts hang from (model space).
var space: Node3D
var ok := false

var thigh_len := 0.4
var shin_len := 0.4
var arm_len := 0.5
var hips_rest: Vector3
var torso_rest: Vector3

var _head_yaw := 0.0


func build(model: Node3D) -> bool:
	hips = model.find_child("Hips", true, false)
	if hips == null:
		return false
	torso = hips.get_node_or_null("Torso")
	head = torso.get_node_or_null("Head") if torso else null
	arm_l = torso.get_node_or_null("ArmL") if torso else null
	arm_r = torso.get_node_or_null("ArmR") if torso else null
	leg_l = hips.get_node_or_null("LegL")
	leg_r = hips.get_node_or_null("LegR")
	shin_l = leg_l.get_node_or_null("ShinL") if leg_l else null
	shin_r = leg_r.get_node_or_null("ShinR") if leg_r else null
	ok = torso != null and head != null and arm_l != null and arm_r != null and shin_l != null and shin_r != null
	if not ok:
		return false
	space = hips.get_parent()
	hips_rest = hips.position
	torso_rest = torso.position
	thigh_len = shin_l.position.length()
	# The shin mesh hangs down from the knee; the ankle is just above the sole.
	var shin_box := (shin_l as VisualInstance3D).get_aabb() if shin_l is VisualInstance3D else AABB(Vector3(0, -0.4, 0), Vector3.ONE)
	shin_len = maxf(0.1, -shin_box.position.y - 0.05)
	var arm_box := (arm_l as VisualInstance3D).get_aabb() if arm_l is VisualInstance3D else AABB(Vector3(0, -0.5, 0), Vector3.ONE)
	arm_len = maxf(0.1, -arm_box.position.y - 0.04)
	return true


## Standing tall, breathing a little.
func stand(t: float) -> void:
	hips.position = hips_rest
	hips.rotation = Vector3.ZERO
	torso.rotation = Vector3(sin(t * 1.6) * 0.015, 0, 0)
	for leg in [leg_l, leg_r]:
		leg.rotation = Vector3.ZERO
	for shin in [shin_l, shin_r]:
		shin.rotation = Vector3.ZERO
	arm_l.rotation = Vector3(sin(t * 1.6) * 0.03, 0, 0.06)
	arm_r.rotation = Vector3(sin(t * 1.6 + 0.4) * 0.03, 0, -0.06)


## A walking step. phase goes around 0..TAU once per two steps.
## amount 0..1 blends from standing to a full stride.
func walk(phase: float, amount: float) -> void:
	var s := sin(phase)
	var c := cos(phase)
	hips.position = hips_rest + Vector3(s * 0.015, (absf(c) - 1.0) * 0.03 * amount, 0)
	hips.rotation = Vector3(0, s * 0.08 * amount, 0)
	torso.rotation = Vector3(0.04 * amount, -s * 0.12 * amount, 0)
	leg_l.rotation = Vector3(-s * 0.45 * amount, 0, 0)
	leg_r.rotation = Vector3(s * 0.45 * amount, 0, 0)
	shin_l.rotation = Vector3((0.08 + 0.65 * maxf(0.0, c)) * amount, 0, 0)
	shin_r.rotation = Vector3((0.08 + 0.65 * maxf(0.0, -c)) * amount, 0, 0)
	arm_l.rotation = Vector3(s * 0.45 * amount, 0, 0.06)
	arm_r.rotation = Vector3(-s * 0.45 * amount, 0, -0.06)


## Wave hello with the right arm (or the left). t is seconds since it began.
func wave(t: float, right := true, amount := 1.0) -> void:
	var arm := arm_r if right else arm_l
	var side := -1.0 if right else 1.0
	var wiggle := sin(t * 9.0) * 0.35
	var dir := Vector3(side * (0.55 + wiggle), 0.8, 0.25).normalized()
	var down := Vector3.DOWN
	aim_dir(arm, down.lerp(dir, amount).normalized())


## Point a hanging arm in a direction (in the torso's space).
func aim_dir(arm: Node3D, dir: Vector3) -> void:
	if dir.length() < 0.001:
		return
	arm.basis = Basis(Quaternion(Vector3.DOWN, dir.normalized()))


## Point an arm at a point in model space (reaches toward it).
func reach(arm: Node3D, target_model: Vector3) -> void:
	var p := (torso.global_transform.affine_inverse() * space.global_transform) * target_model
	aim_dir(arm, p - arm.position)


## Bend a leg so the foot lands on target (in model space).
## The knee bends forward, like sitting on a bike or kicking a scooter.
func foot_to(leg: Node3D, shin: Node3D, target_model: Vector3) -> void:
	var p := hips.transform.affine_inverse() * target_model
	var d := p - leg.position
	var a := atan2(d.z, -d.y)
	var dist := clampf(Vector2(d.y, d.z).length(), 0.05, thigh_len + shin_len - 0.002)
	var cos_hip := clampf((thigh_len * thigh_len + dist * dist - shin_len * shin_len) / (2.0 * thigh_len * dist), -1.0, 1.0)
	var cos_knee := clampf((thigh_len * thigh_len + shin_len * shin_len - dist * dist) / (2.0 * thigh_len * shin_len), -1.0, 1.0)
	var sideways := atan2(d.x, -d.y) * 0.5
	leg.rotation = Vector3(-(a + acos(cos_hip)), 0, sideways)
	shin.rotation = Vector3(PI - acos(cos_knee), 0, 0)


## Turn the head toward a world point (amount 0 looks straight ahead).
func look_at_point(world: Vector3, amount: float, delta: float) -> void:
	var want := 0.0
	if amount > 0.0:
		var p := torso.global_transform.affine_inverse() * world
		want = clampf(atan2(p.x, p.z), -1.1, 1.1) * amount
	_head_yaw = lerpf(_head_yaw, want, clampf(delta * 5.0, 0.0, 1.0))
	head.rotation = Vector3(head.rotation.x, _head_yaw, 0)


## Nod or tip the head (radians, + looks down).
func head_pitch(pitch: float) -> void:
	head.rotation.x = pitch
