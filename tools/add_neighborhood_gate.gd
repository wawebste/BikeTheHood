extends SceneTree
## Adds the way out to the two neighborhoods that come with the game: a dirt
## trail and a NeighborhoodGate, under a "WayOut" node. Everything else in the
## level stays where it is, except trees and yard things right on the trail.
##
## Run it from the project folder (it changes the levels!):
##     godot --headless -s tools/add_neighborhood_gate.gd
##
## A level that already has a "WayOut" node is left alone. For your own
## levels, place neighborhood_gate from the Builder panel instead.

## The trail's points (x, z), out from the street, and how many meters
## along it the gate stands.
const JOBS := {
	"res://scenes/neighborhood.tscn": {
		"trail": [Vector2(-183.0, 19.5), Vector2(-204.0, 19.0), Vector2(-226.0, 14.0), Vector2(-257.0, 16.0)],
		"gate": 66.0,
	},
	"res://scenes/test_street.tscn": {
		"trail": [Vector2(0.0, 167.0), Vector2(0.0, 186.0), Vector2(3.0, 211.0)],
		"gate": 20.0,
	},
}
const GATE := "res://props/neighborhood_gate.tscn"
## Things closer to the trail's middle than this are taken away.
const CLEAR := 4.2

var _done := false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		for path in JOBS:
			_add(path, JOBS[path].trail, JOBS[path].gate)
	return true


func _add(path: String, points: Array, gate_at: float) -> void:
	var level: Node3D = load(path).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	get_root().add_child(level)
	if level.get_node_or_null("WayOut") != null:
		print(path, " already has a way out.")
		level.free()
		return
	var terrain: Terrain = level.get_node("Terrain")
	var net: StreetNetwork = level.get_node_or_null("Streets")
	var group := Node3D.new()
	group.name = "WayOut"
	level.add_child(group)
	level.move_child(group, level.get_node("BikePlayer").get_index())
	group.owner = level

	var trail := DirtRoad.new()
	trail.name = "Trail"
	trail.width = 4.0
	trail.shoulder = 1.0
	trail.max_grade = 0.12
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in points.size():
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 1, points.size() - 1)]
		var h := Vector3(after.x - before.x, 0.0, after.y - before.y) / 6.0
		c.add_point(Vector3(points[i].x, 0.0, points[i].y), -h, h)
	trail.curve = c
	group.add_child(trail)
	trail.owner = level

	var start := Vector3(points[0].x, 0.0, points[0].y)
	var on_street := func(x: float, z: float) -> bool: return z < 168.0
	var start_height := terrain.height_at(start)
	if net:
		net.ensure_field()
		on_street = func(x: float, z: float) -> bool: return net.distance_at(Vector3(x, 0.0, z)) < StreetNetwork.WALK + 0.5
		start_height = net.surface_height_at(start)
	trail.grade(terrain, start_height, NAN, on_street)
	_clear_trail(level, trail)

	var gate: Node3D = load(GATE).instantiate()
	group.add_child(gate)
	gate.owner = level
	var at := c.sample_baked(gate_at)
	var back := c.sample_baked(gate_at - 1.0) - at
	at.y = terrain.height_at(at)
	gate.transform = Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), at)

	if net:
		net.keep_ground_changes()
		net.save_bake(path)
	var packed := PackedScene.new()
	var err := packed.pack(level)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("saved %s (error %d), gate at %s" % [path, err, at])
	level.free()


func _clear_trail(level: Node3D, trail: DirtRoad) -> void:
	var line := trail.centerline()
	for name in ["Trees", "Plants", "Props"]:
		var group := level.get_node_or_null(name)
		if group == null:
			continue
		for n in group.get_children():
			if n is TreeScatter:
				_drop_spots(n, line, 5, 0)
			elif n is Node3D and DirtRoad.nearest(line, n.global_position.x, n.global_position.z).x < CLEAR:
				print("  took away ", n.name)
				group.remove_child(n)
				n.free()
	for n in level.find_children("*", "Node3D", true, false):
		if n is PropScatter:
			_drop_spots(n, line, 12, 9)


func _drop_spots(n: Node, line: PackedVector3Array, stride: int, at: int) -> void:
	var spots: PackedFloat32Array = n.spots
	var keep := PackedFloat32Array()
	for i in range(0, spots.size(), stride):
		if DirtRoad.nearest(line, spots[i + at], spots[i + at + 2]).x >= CLEAR:
			keep.append_array(spots.slice(i, i + stride))
	if keep.size() != spots.size():
		print("  took %d things out of %s" % [(spots.size() - keep.size()) / stride, n.name])
		n.spots = keep
