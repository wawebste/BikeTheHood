class_name PorchLife
extends Node3D
## Porch swings and rocking chairs, with neighbors sitting in them.
##
## Reads each house model for a free spot on its porch (see HouseModel), so it
## works on any house with a porch and keeps clear of the door, the posts and
## the seasonal decorations. Neighbors sit out by day and wave when the bike
## goes by; in winter and at night the seats are empty.

## How many porches have something to sit on, and how many of those have
## someone in them.
const SEATS := 0.8
const SITTERS := 0.5
const PEOPLE := ["neighbor_grandma", "neighbor_grandpa", "neighbor_mom", "neighbor_dad", "neighbor_teen"]
const CHAIR := "res://assets/rocking_chair.glb"
const SWING := "res://assets/porch_swing.glb"

var life: NeighborhoodLife


func _ready() -> void:
	life = get_parent()
	name = "PorchLife"
	var n := 0
	for h in life.houses:
		var hm: HouseModel = h.model
		var close: bool = h.near < 80.0
		if hm.chair_spots.is_empty() or (life.roll(h, 1) > SEATS and not close):
			continue
		var node: Node3D = h.node
		var someone: bool = life.roll(h, 2) < (0.85 if close else SITTERS)
		var spot = _pick(h, hm.swing_spots, 1.0) if life.roll(h, 3) < 0.55 else null
		if spot != null:
			_seat(node, spot, true, someone, n)
			n += 1
			continue
		spot = _pick(h, hm.chair_spots, 0.45)
		if spot == null:
			continue
		_seat(node, spot, false, someone, n)
		n += 1
		# A second chair next to it, sometimes with company.
		if life.roll(h, 4) < 0.5:
			var beside = _pick(h, hm.chair_spots, 0.45, spot)
			if beside != null:
				_seat(node, beside, false, someone and life.roll(h, 5) < 0.4, n)
				n += 1


## A spot on this porch with nothing on it (like pumpkins).
func _pick(h: Dictionary, spots: Array[Vector3], radius: float, beside: Variant = null) -> Variant:
	var start := int(life.roll(h, 6) * spots.size())
	for k in spots.size():
		var q := spots[(start + k) % spots.size()]
		if beside != null:
			var away: float = absf(q.x - beside.x)
			if away < 1.05 or away > 1.7:
				continue
		var p: Vector3 = h.node.global_transform * q
		if life.free_at(p, radius * 0.6):
			life.claim(p, radius)
			return q
	return null


func _seat(house: Node3D, spot: Vector3, swing: bool, someone: bool, n: int) -> void:
	var s := PorchSeat.new()
	s.swing = swing
	s.sitter = PEOPLE[n % PEOPLE.size()] if someone else ""
	add_child(s)
	s.global_transform = Transform3D(house.global_basis.orthonormalized(), house.global_transform * spot)
