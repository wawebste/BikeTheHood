@tool
class_name Street
extends Path3D
## One street you draw: a curvy road with curbs, a grass strip and sidewalks
## on both sides. Put it under a StreetNetwork node.
##
## Drag the curve's points in the 3D view (or use the Builder panel's
## "Street" tool) and the road, curbs and sidewalks rebuild themselves.
## Where two streets meet they join up into a crossing with rounded
## corners, by themselves. The end of a street can be a cul-de-sac (a round
## turnaround with a little island in the middle).
##
## The street is 16 m across like the old road tiles: a 10 m road (a 2.6 m
## parking lane and two 3.7 m lanes), a curb, a 1.3 m grass strip and a
## 1.55 m sidewalk on each side.

## OPEN: a plain end (right for an end that joins another street).
## CUL_DE_SAC: a round turnaround. PAVING_STOPS: the street isn't finished
## yet, so the road, curbs and sidewalks stop in a straight line (carry it
## on with a DirtRoad).
enum End { OPEN, CUL_DE_SAC, PAVING_STOPS }

## What the start of the street (its first point) looks like. OPEN is
## right for an end that joins another street.
@export var start_end: End = End.OPEN:
	set(value):
		start_end = value
		_changed()
## What the end of the street (its last point) looks like.
@export var finish_end: End = End.OPEN:
	set(value):
		finish_end = value
		_changed()
## Size of a cul-de-sac: how far from its middle to the curb, in meters.
@export_range(9.0, 22.0, 0.5) var culdesac_radius := 13.0:
	set(value):
		culdesac_radius = value
		_changed()
## A round grass island with a curb in the middle of each cul-de-sac.
@export var culdesac_island := true:
	set(value):
		culdesac_island = value
		_changed()
## Follow the hills: the street rides up and down with the ground,
## smoothed out so it never gets too steep. Turn off to use the height of
## each curve point instead.
@export var follow_ground := true:
	set(value):
		follow_ground = value
		_changed()
## Steepest the street gets when it follows the ground (0.1 = 10%).
@export_range(0.02, 0.2, 0.01) var max_grade := 0.1:
	set(value):
		max_grade = value
		_changed()


func _ready() -> void:
	if curve == null:
		curve = Curve3D.new()
	curve.bake_interval = 1.0
	if not curve_changed.is_connected(_changed):
		curve_changed.connect(_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_PARENTED:
		_changed()


func _enter_tree() -> void:
	set_notify_transform(true)


func _changed() -> void:
	if not is_inside_tree():
		return
	var net := get_parent()
	if net != null and net.has_method("queue_rebuild"):
		net.queue_rebuild()


## Points along the middle of the street, about `step` meters apart, in
## world space.
func centerline(step: float = 3.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	if curve == null or curve.point_count < 2:
		return out
	var length := curve.get_baked_length()
	var count := maxi(1, ceili(length / step))
	var xf := global_transform
	for i in count + 1:
		out.append(xf * curve.sample_baked(length * float(i) / count, true))
	return out


## Everything that changes the street's shape, to tell when it needs rebuilding.
func shape_key() -> Array:
	var pts := []
	if curve != null:
		for i in curve.point_count:
			pts.append([curve.get_point_position(i), curve.get_point_in(i), curve.get_point_out(i)])
	return [global_transform, pts, start_end, finish_end, culdesac_radius, culdesac_island, follow_ground, max_grade]
