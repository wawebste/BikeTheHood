class_name KidsPlaying
extends Node3D
## Kids playing outside in small groups: tossing a ball, shooting hoops,
## jumping rope and drawing with chalk (see play_group.gd).
##
## There's one of each near the start of the ride and a few more around the
## neighborhood. In winter they throw snowballs.

## How many other houses have kids out playing.
const HOUSES := 0.1

var life: NeighborhoodLife


func _ready() -> void:
	life = get_parent()
	name = "KidsPlaying"
	var want := [PlayGroup.Game.CATCH, PlayGroup.Game.HOOPS, PlayGroup.Game.CHALK, PlayGroup.Game.ROPE]
	var last := -1.0e9
	for h in life.houses:
		var near: bool = h.near < 150.0 and not want.is_empty()
		if not near and life.roll(h, 31) > HOUSES:
			continue
		if near and h.near - last < 12.0:
			continue  # spread them along the street
		var tries: Array = want.duplicate() if near else [int(life.roll(h, 32) * 4.0) % 4]
		for game: int in tries:
			var g := _place(h, game)
			if g != null:
				want.erase(game)
				last = h.near
				break


func _place(h: Dictionary, game: int) -> PlayGroup:
	var hm: HouseModel = h.model
	var node: Node3D = h.node
	var turn := node.global_basis.orthonormalized()
	var at = null
	match game:
		PlayGroup.Game.CATCH, PlayGroup.Game.ROPE:
			at = life.lawn_spot(h, 1.8)
			if at == null:
				return null
			life.claim(at, 2.3)
		PlayGroup.Game.HOOPS, PlayGroup.Game.CHALK:
			# On the driveway, down by the street end.
			if hm.drive == null:
				return null
			var d: AABB = hm.drive
			var x := d.get_center().x
			var end := life.yard_end(h, x)
			if d.size.x < 2.6 or end - hm.front < 5.0:
				return null
			var z := end - 2.2 if game == PlayGroup.Game.CHALK else hm.front + (end - hm.front) * 0.5
			var p := node.global_transform * Vector3(x, 0, z)
			if not life.free_at(p, 1.2):
				return null
			if game == PlayGroup.Game.HOOPS:
				# The hoop stands on the grass beside the driveway, facing it.
				var side := -1.0 if x > 0.0 else 1.0
				var post := node.global_transform * Vector3(x + side * (d.size.x * 0.5 + 0.5), 0, z)
				if not life.free_at(post, 0.5):
					side = -side
					post = node.global_transform * Vector3(x + side * (d.size.x * 0.5 + 0.5), 0, z)
					if not life.free_at(post, 0.5):
						return null
				at = life.ground(post)
				turn = turn * Basis(Vector3.UP, -PI * 0.5 * side)
				life.claim(post, 1.0)
			else:
				at = life.ground(p)
			life.claim(p, 2.0)
	var g := PlayGroup.new()
	g.game = game
	g.life = life
	add_child(g)
	g.global_transform = Transform3D(turn, at)
	g.set_up()
	return g
