extends SceneTree
## Adds Hardhat Hollow (the construction site, see ConstructionSite) to the
## neighborhood you already have, without building the rest again: the
## houses, trees, yards and people stay where they are.
##
## Run it from the project folder (it changes the level!):
##     godot --headless -s tools/add_hardhat_hollow.gd
##     godot --headless -s tools/add_hardhat_hollow.gd -- res://scenes/levels/my_hood.tscn
##
## What it does:
##   * makes the ground reach farther east (the hills that were at the east
##     edge move out to the new edge),
##   * runs Hardhat Lane off Acorn Loop through the woods (clearing the trees
##     and yard things in its way),
##   * builds the site past the woods, grows new woods around it, and moves
##     the east wall out.
## A level that already has a "Construction" node is left alone.

const DEFAULT := "res://scenes/neighborhood.tscn"
const Gen := preload("res://tools/make_neighborhood.gd")

var level: Node3D
var terrain: Terrain
var net: StreetNetwork
var _done := false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		var args := OS.get_cmdline_user_args()
		_add(args[0] if not args.is_empty() else DEFAULT)
		quit()
	return true


## The old east edge's hills (the ground used to stop 300 m out).
static func _old_edge_hill(x: float, z: float) -> float:
	var edge := Gen.HALF - maxf(absf(x), absf(z))
	return pow(75.0 - edge, 2.0) * 0.0045 if edge < 75.0 else 0.0


static func _new_edge_hill(x: float, z: float) -> float:
	var edge := minf(minf(x + Gen.HALF, Gen.EAST - x), Gen.HALF - absf(z))
	return pow(75.0 - edge, 2.0) * 0.0045 if edge < 75.0 else 0.0


## How much higher (or lower) the ground gets at a spot.
static func _lift(x: float, z: float) -> float:
	return _new_edge_hill(x, z) - _old_edge_hill(x, z)


func _add(path: String) -> void:
	level = load(path).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	get_root().add_child(level)
	if level.get_node_or_null("Construction") != null:
		print("This level already has Hardhat Hollow.")
		return
	terrain = level.get_node("Terrain")
	net = level.get_node("Streets")
	net.auto_rebuild = false
	net.field_reach = 40.0
	net.ensure_field()
	_grow_ground()
	_lift_things()
	# Old woods past x 226 sat on the old edge hills: they're planted again below.
	for sc in _woods():
		_drop_spots(sc, 5, func(p: Vector3) -> bool: return p.x > 226.0)
	var site := ConstructionSite.new()
	site.build(level, _house_boxes())
	_clear_lane(site)
	_plant_woods(site)
	_move_walls()
	net.save_bake(path)
	var packed := PackedScene.new()
	var err := packed.pack(level)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("saved ", path, " (error %d)" % err if err != OK else "")


# --- The ground ---------------------------------------------------------------------

func _grow_ground() -> void:
	var old_cells := terrain.cells
	var old_w := old_cells.x + 1
	var old_g := terrain.grid_origin() + Vector2(terrain.position.x, terrain.position.z)
	var cells := Vector2i(int((Gen.EAST + Gen.HALF) / terrain.cell_size), old_cells.y)
	var pos := Vector3((Gen.EAST - Gen.HALF) * 0.5, terrain.position.y, terrain.position.z)
	var new_g := Vector2(-cells.x * terrain.cell_size * 0.5 + pos.x, -cells.y * terrain.cell_size * 0.5 + pos.z)
	var cs := terrain.cell_size
	var fill := func(old: PackedFloat32Array) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		var w := cells.x + 1
		out.resize(w * (cells.y + 1))
		for z in cells.y + 1:
			for x in w:
				var wx := new_g.x + x * cs
				var wz := new_g.y + z * cs
				var ox := roundi((wx - old_g.x) / cs)
				var oz := roundi((wz - old_g.y) / cs)
				if ox >= 0 and ox < old_w and oz >= 0 and oz <= old_cells.y:
					out[z * w + x] = old[oz * old_w + ox] + _lift(wx, wz)
				else:
					out[z * w + x] = Gen.natural_height(wx, wz)
		return out
	var heights: PackedFloat32Array = fill.call(terrain.heights)
	var bake := net.bake
	if bake != null and bake.natural_heights.size() == terrain.heights.size():
		var matched := bake.ground_matches(terrain.heights)
		bake.natural_heights = fill.call(bake.natural_heights)
		bake.carved_heights = heights.duplicate() if matched else fill.call(bake.carved_heights)
	terrain.cells = cells
	terrain.position = pos
	terrain.heights = heights
	terrain.rebuild(true)
	print("ground: %d x %d m" % [cells.x * cs, cells.y * cs])


## Moves everything near the old east edge up or down with the ground.
func _lift_things() -> void:
	for n in level.find_children("*", "Node3D", true, false):
		if n is TreeScatter:
			_lift_spots(n.spots, 5, func(s: PackedFloat32Array) -> void: n.spots = s)
		elif n is PropScatter:
			_lift_spots(n.spots, 12, func(s: PackedFloat32Array) -> void: n.spots = s, 9)
		elif n.owner == level and n.get_parent() != level and _is_placed(n):
			var p: Vector3 = n.global_position
			var d := _lift(p.x, p.z)
			if absf(d) > 0.001:
				n.global_position = p + Vector3.UP * d


## A prop placed in a group (not a part of a prop, the streets or the ground).
func _is_placed(n: Node) -> bool:
	var parent := n.get_parent()
	return parent.get_parent() == level and not (parent is StreetNetwork or parent is Terrain)


func _lift_spots(spots: PackedFloat32Array, stride: int, put: Callable, at := 0) -> void:
	var changed := false
	for i in range(0, spots.size(), stride):
		var d := _lift(spots[i + at], spots[i + at + 2])
		if absf(d) > 0.001:
			spots[i + at + 1] += d
			changed = true
	if changed:
		put.call(spots)


func _woods() -> Array:
	var out := []
	for name in ["WoodsPines", "WoodsOaks", "WoodsMaples"]:
		var sc := level.get_node_or_null("Trees/" + name)
		if sc:
			out.append(sc)
	return out


## Takes out the spots where `gone(position)` is true.
func _drop_spots(n: Node, stride: int, gone: Callable, at := 0) -> int:
	var spots: PackedFloat32Array = n.spots
	var keep := PackedFloat32Array()
	var dropped := 0
	for i in range(0, spots.size(), stride):
		if gone.call(Vector3(spots[i + at], spots[i + at + 1], spots[i + at + 2])):
			dropped += 1
		else:
			keep.append_array(spots.slice(i, i + stride))
	n.spots = keep
	return dropped


## Houses and places, so the site and the woods keep off them.
func _house_boxes() -> Array:
	var out := []
	for g in ["Houses", "Places"]:
		var node := level.get_node_or_null(g)
		if node == null:
			continue
		for h in node.get_children():
			if h is Node3D:
				out.append([Vector2(h.global_position.x, h.global_position.z), h.global_rotation.y, Vector2(11.0, 11.0)])
	return out


# --- Hardhat Lane through the old yards and woods -------------------------------------

func _clear_lane(site: ConstructionSite) -> void:
	var cl := site.lane.centerline(2.0)
	var in_way := func(p: Vector3) -> bool:
		return DirtRoad.nearest(cl, p.x, p.z).x < StreetNetwork.WALK + 2.5
	var gone := 0
	for g in ["Trees", "Plants", "Props", "People"]:
		var node := level.get_node_or_null(g)
		if node == null:
			continue
		for n in node.get_children():
			if n is TreeScatter:
				gone += _drop_spots(n, 5, in_way)
			elif n is Node3D and in_way.call(n.global_position):
				node.remove_child(n)
				n.free()
				gone += 1
	for n in level.find_children("*", "PropScatter", true, false):
		gone += _drop_spots(n, 12, in_way, 9)
	print("cleared %d trees and things out of Hardhat Lane's way" % gone)


func _plant_woods(site: ConstructionSite) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ConstructionSite.SEED + 1
	var scatters := _woods()
	if scatters.is_empty():
		return
	var houses := _house_boxes()
	var count := 0
	var x := 226.0
	while x < Gen.EAST - 4.0:
		var z := -Gen.HALF + 4.0
		while z < Gen.HALF - 4.0:
			var p := Vector3(x + rng.randf_range(-4.5, 4.5), 0.0, z + rng.randf_range(-4.5, 4.5))
			z += 11.0
			var inside := Gen._inside_play(p)
			if p.x <= 226.0 or inside > 14.0:
				continue
			if inside > 0.0 and rng.randf() < inside / 14.0:
				continue
			if net.distance_at(p) < StreetNetwork.WALK + 4.0 or site.near_dirt_road(p, 4.0):
				continue
			var box := [Vector2(p.x, p.z), 0.0, Vector2(2.0, 2.0)]
			var blocked := false
			for t in site.taken + houses:
				if ConstructionSite.overlap(box, t):
					blocked = true
					break
			if blocked:
				continue
			p.y = terrain.height_at(p) - 0.1
			var r := rng.randf()
			var sc: TreeScatter = scatters[0] if r < 0.5 else (scatters[1 % scatters.size()] if r < 0.75 else scatters[2 % scatters.size()])
			sc.add_tree(p, rng.randf() * TAU, rng.randf_range(0.85, 1.3))
			count += 1
		x += 11.0
	print("new woods trees: ", count)


func _move_walls() -> void:
	var body := level.get_node_or_null("EdgeWalls")
	if body == null:
		return
	var shapes := body.get_children()
	if shapes.size() != 4:
		return
	var mid_x := (Gen.WALL_EAST - Gen.WALL) * 0.5
	var long := Gen.WALL_EAST + Gen.WALL + 2.0
	for i in 4:
		var col: CollisionShape3D = shapes[i]
		var box := (col.shape as BoxShape3D).duplicate() as BoxShape3D
		if i < 2:
			box.size.x = long
			col.position.x = mid_x
		else:
			col.position.x = -Gen.WALL - 1.0 if i == 2 else Gen.WALL_EAST + 1.0
		col.shape = box
