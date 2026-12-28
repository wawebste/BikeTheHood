@tool
class_name NeighborhoodGate
extends Node3D
## The way out of a neighborhood: a wooden arch over the road or a trail.
## Ride through it and the "Where to ride?" screen opens. With Goes To set, it
## skips the choosing and takes you straight there.
##
## Turn it so the writing faces the riders coming up to it. Leave about 8 m
## of flat, open ground in front: that's where you come out when you ride
## back in from another neighborhood.

## The level this gate leads to. Empty: the player picks.
@export_file("*.tscn") var goes_to := "":
	set(value):
		goes_to = Neighborhoods.real_path(value)
		_update_sign()

## How far in front of the arch you come out, in meters.
const COME_OUT := 7.0


func _ready() -> void:
	_update_sign()
	if not Engine.is_editor_hint():
		$Trigger.body_entered.connect(_on_body_entered)


func _update_sign() -> void:
	var label := get_node_or_null("Sign") as Label3D
	if label == null:
		return
	label.text = "MORE NEIGHBORHOODS"
	if goes_to != "":
		label.text = "TO " + String(Neighborhoods.about(goes_to).title).to_upper()


## Where the bike stands after coming in through the gate: in front of the
## arch, facing away from it (into the neighborhood).
func way_in() -> Transform3D:
	var into := global_basis.z
	into.y = 0.0
	into = into.normalized()
	var at := global_position + into * COME_OUT
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at + Vector3.DOWN * 6.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		at.y = hit.position.y
	return Transform3D(Basis(Vector3.UP, atan2(-into.x, -into.z)), at + Vector3.UP * 0.05)


func _on_body_entered(body: Node3D) -> void:
	var game := get_node_or_null("/root/Game")
	if game and body is BikePlayer and body.controls_enabled:
		game.ride_out.call_deferred(self)
