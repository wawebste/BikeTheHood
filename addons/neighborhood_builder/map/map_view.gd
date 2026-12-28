@tool
extends Control
## The map itself: the level from above, and the mouse and keys that draw
## streets, put down houses and move things about.
##
## Every change goes straight into the open level (one Ctrl+Z each). The
## heavy work, cutting the streets into the hills, waits for build().

const Catalog := preload("../catalog.gd")
const Placement := preload("../placement.gd")
const StreetPlan := preload("street_plan.gd")
const Lots := preload("lots.gd")
const LevelBuilder := preload("level_builder.gd")
const LevelFiller := preload("level_filler.gd")
const TopPictures := preload("top_pictures.gd")
const MapPaper := preload("map_paper.gd")

signal status(text: String)
signal selection_changed
signal tool_wanted(tool: int)

enum Tool { MOVE, STREET, HOUSE, ROW, PLACE, TREE, START, ERASE }

## A street that starts or ends this close (m) to another one joins it.
const JOIN := 10.0
const PICK := Color(1.0, 0.82, 0.2)
const BAD := Color(0.93, 0.2, 0.15)
const MIN_ZOOM := 0.4
const MAX_ZOOM := 14.0
const TREE_SPACING := 5.0
## Places that look right bigger than their model.
const PLACE_SCALE := {"pond": Vector3(3, 1, 3)}
const TREES := ["tree_red_oak", "tree_white_oak", "tree_red_maple", "oak_tree", "tree_dogwood", "tree_loblolly_pine"]

var undo: EditorUndoRedoManager
var pictures: TopPictures
var level: Node3D
var tool: int = Tool.MOVE

# What the panel has picked.
var house_path := ""   # "" is a mix
var place_path := ""
var tree_path := ""    # "" is a mix
var snap_to_street := true
var end_in_culdesac := true
var both_sides := true
var spacing := 6.0

## What's selected: a Street, a placed piece, the bike, or null.
var selected: Node3D
## The selected street's picked point, or -1.
var selected_point := -1

var paper: MapPaper
var _sketch: Node2D
var _overlay: Control
var _zoom := 2.0
var _fitted_for := 0
var _mouse := Vector2.ZERO
var _inside := false
var _just_put := false  # don't draw the next piece on top of the last one
var _turn := 0.0
var _panning := false
var _dirty := false
var _rng := RandomNumberGenerator.new()

var _street_points: Array[Vector2] = []
var _hovered: Node3D
var _row_cache := {}

var _dragging := false
var _drag_moved := false
var _drag_grab := Vector2.ZERO
var _drag_from := Transform3D.IDENTITY
var _drag_curves := {}     # Street -> its Curve3D before the drag
var _drag_joined: Array = []  # [Street, point index, how far along (0-1)]
var _painted: Array = []   # trees painted in this drag: Transform3D
var _painted_paths: Array = []


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(200, 200)
	_rng.randomize()
	paper = MapPaper.new()
	add_child(paper)
	_sketch = Node2D.new()
	_sketch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sketch.draw.connect(_draw_sketch)
	add_child(_sketch)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	mouse_entered.connect(func(): _inside = true; _redraw())
	mouse_exited.connect(func(): _inside = false; _redraw())


func setup(undo_redo: EditorUndoRedoManager, top_pictures: TopPictures) -> void:
	undo = undo_redo
	pictures = top_pictures
	paper.pictures = pictures
	pictures.ready_to_draw.connect(func(_p): paper.queue_redraw(); _redraw())


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.2, 0.16))


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not _usable():
		return
	if level.get_instance_id() != _fitted_for and size.x > 50.0:
		fit()
	if _dirty:
		_dirty = false
		refresh()


# --- The level --------------------------------------------------------------------

func set_level(root: Node3D) -> void:
	_cancel()
	level = root
	paper.level = root
	_select(null)
	if root:
		var net := StreetPlan.find_network(root)
		if net:
			net.ensure_field()  # so pieces know the ground they stand on now
	refresh()


func refresh() -> void:
	_row_cache.clear()
	if selected and (not is_instance_valid(selected) or not selected.is_inside_tree()):
		_select(null)
	if level:
		var before := paper.trouble.size()
		paper.refresh()
		if paper.trouble.size() > before:
			status.emit("The red ones are standing on a street or on each other. Drag them somewhere else, or erase them.")
	_redraw()


## Called after every change, and when one is undone.
func changed() -> void:
	_dirty = true


func set_tool(t: int) -> void:
	_cancel()
	tool = t
	_hovered = null
	if t != Tool.MOVE:
		_select(null)
	_redraw()


func _select(n: Node3D, point := -1) -> void:
	if n == selected and point == selected_point:
		return
	selected = n
	selected_point = point
	selection_changed.emit()
	_redraw()


func _redraw() -> void:
	_sketch.queue_redraw()
	_overlay.queue_redraw()


# --- Looking around -----------------------------------------------------------------

func to_map(at: Vector2) -> Vector2:
	return (at - paper.position) / _zoom


func to_view(p: Vector2) -> Vector2:
	return p * _zoom + paper.position


## Shows the whole neighborhood.
func fit() -> void:
	if level == null:
		return
	_fitted_for = level.get_instance_id()
	var r := LevelBuilder.play_area(level).grow(14.0)
	_zoom = clampf(minf(size.x / r.size.x, size.y / r.size.y), MIN_ZOOM, MAX_ZOOM)
	paper.position = size * 0.5 - r.get_center() * _zoom
	_place_layers()


func _zoom_at(at: Vector2, factor: float) -> void:
	var keep := to_map(at)
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	paper.position = at - keep * _zoom
	_place_layers()


func _place_layers() -> void:
	paper.scale = Vector2(_zoom, _zoom)
	_sketch.position = paper.position
	_sketch.scale = paper.scale
	_redraw()


# --- Mouse and keys -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not _usable():
		return
	if event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventMouseMotion:
		_mouse = to_map(event.position)
		_just_put = false
		if _panning:
			paper.position += event.relative
			_place_layers()
		else:
			_mouse_moved()
		_redraw()
	elif event is InputEventPanGesture:
		paper.position -= event.delta * 20.0
		_place_layers()
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, event.factor)
	elif event is InputEventKey and event.pressed:
		if _key(event):
			accept_event()


func _mouse_button(event: InputEventMouseButton) -> void:
	_mouse = to_map(event.position)
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_zoom_at(event.position, 1.15)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom_at(event.position, 1.0 / 1.15)
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			_panning = event.pressed
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab_focus()
				_press(event.double_click)
			else:
				_release()
	accept_event()
	_redraw()


func _key(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_R:
			_rotate(-1.0 if event.shift_pressed else 1.0)
		KEY_F:
			fit()
		KEY_ESCAPE:
			if not _street_points.is_empty():
				_cancel()
				status.emit("Street put away.")
			else:
				_select(null)
				tool_wanted.emit(Tool.MOVE)
		KEY_ENTER, KEY_KP_ENTER:
			_finish_street()
		KEY_BACKSPACE:
			if tool == Tool.STREET and not _street_points.is_empty():
				_street_points.pop_back()
			else:
				delete_selected()
		KEY_DELETE:
			delete_selected()
		_:
			return false
	_redraw()
	return true


func _press(double: bool) -> void:
	match tool:
		Tool.MOVE:
			_start_drag(double)
		Tool.STREET:
			if double:
				_finish_street()
			else:
				_street_click()
		Tool.HOUSE:
			_put(_house_ghost(), "Houses")
		Tool.PLACE:
			_put(_place_ghost(), "Places")
		Tool.ROW:
			_put_row()
		Tool.START:
			_put_bike()
		Tool.ERASE:
			_erase_at(_mouse)
		Tool.TREE:
			_dragging = true
			_painted.clear()
			_painted_paths.clear()
			_paint_tree()


func _mouse_moved() -> void:
	if _dragging:
		if tool == Tool.TREE:
			_paint_tree()
		elif tool == Tool.MOVE:
			_drag()
		return
	if tool == Tool.ERASE:
		_hovered = pick(_mouse)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_erase_at(_mouse)
	elif tool == Tool.MOVE:
		_hovered = pick(_mouse)


func _release() -> void:
	if not _dragging:
		return
	_dragging = false
	if tool == Tool.TREE:
		_finish_trees()
	elif tool == Tool.MOVE:
		_finish_drag()


func _cancel() -> void:
	_street_points.clear()
	if _dragging and tool == Tool.MOVE and _drag_moved:
		_put_back()
	_dragging = false
	_painted.clear()
	_painted_paths.clear()


func _rotate(way: float) -> void:
	if tool == Tool.MOVE and selected and is_instance_valid(selected) and not selected is Street:
		var from := selected.transform
		var to := from
		to.basis = Basis(Vector3.UP, way * PI / 12.0) * from.basis
		_begin("Turn piece")
		undo.add_do_property(selected, "transform", to)
		undo.add_undo_property(selected, "transform", from)
		_end()
	else:
		_turn = wrapf(_turn + way * PI / 12.0, -PI, PI)


# --- Undo steps -----------------------------------------------------------------------

func _begin(what: String) -> void:
	undo.create_action(what, UndoRedo.MERGE_DISABLE, level)


func _end() -> void:
	undo.add_do_method(self, "changed")
	undo.add_undo_method(self, "changed")
	undo.commit_action()


func _do_add(parent: Node, node: Node) -> void:
	undo.add_do_method(parent, "add_child", node, true)
	undo.add_do_method(node, "set_owner", level)
	undo.add_do_reference(node)
	undo.add_undo_method(parent, "remove_child", node)


func _do_remove(node: Node) -> void:
	var parent := node.get_parent()
	undo.add_do_method(parent, "remove_child", node)
	undo.add_undo_method(parent, "add_child", node, true)
	undo.add_undo_method(parent, "move_child", node, node.get_index())
	undo.add_undo_method(node, "set_owner", level)
	undo.add_undo_reference(node)


func _group(group_name: String) -> Node3D:
	var g := level.get_node_or_null(group_name) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = group_name
		level.add_child(g, true)
		g.owner = level
	return g


func _network() -> StreetNetwork:
	var net := StreetPlan.find_network(level)
	if net == null:
		net = StreetNetwork.new()
		net.name = "Streets"
		net.hold = true
		level.add_child(net, true)
		var terrain := Placement.find_terrain(level)
		if terrain:
			level.move_child(net, terrain.get_index() + 1)
		net.owner = level
	return net


func _height(p: Vector2) -> float:
	return Placement.ground_y(Placement.find_terrain(level), Vector3(p.x, 0.0, p.y))


# --- Streets ------------------------------------------------------------------------------

## Keeps a street out of the woods.
func _in_play(p: Vector2) -> Vector2:
	var r := LevelBuilder.play_area(level).grow(-StreetNetwork.WALK)
	return p.clamp(r.position, r.end)


## Where the next street point goes: { p, join (on another street), loop }.
func _next_street_point() -> Dictionary:
	if _street_points.size() >= 3 and _mouse.distance_to(_street_points[0]) < JOIN:
		return {"p": _street_points[0], "join": false, "loop": true}
	var hit := paper.plan.nearest(_mouse, JOIN)
	if not hit.is_empty():
		return {"p": hit.point, "join": true, "loop": false}
	return {"p": _in_play(_mouse), "join": false, "loop": false}


func _street_click() -> void:
	var next := _next_street_point()
	if next.loop:
		_make_loop()
		return
	if not _street_points.is_empty() and _street_points[-1].distance_to(next.p) < 6.0:
		return
	_street_points.append(next.p)
	if next.join and _street_points.size() > 1:
		_finish_street()
	elif _street_points.size() == 1:
		status.emit("Joined on. Click where the street goes next." if next.join else "Click where the street goes next.")
	else:
		status.emit("Double-click ends the street. Click another street to join it, or the first point for a loop. Backspace takes a point back.")


func _on_a_street(p: Vector2) -> bool:
	return not paper.plan.nearest(p, 1.0).is_empty()


func _finish_street() -> void:
	if tool != Tool.STREET or _street_points.is_empty():
		return
	if _street_points.size() < 2:
		_street_points.clear()
		status.emit("A street needs at least two points.")
		return
	var pts := _street_points.duplicate()
	_street_points.clear()
	var st := _make_street(StreetPlan.smooth_curve(pts), 0, pts.size() - 1)
	if end_in_culdesac:
		if not _on_a_street(pts[0]):
			st.start_end = Street.End.CUL_DE_SAC
		if not _on_a_street(pts[-1]):
			st.finish_end = Street.End.CUL_DE_SAC
	_add_streets([st], "Draw street")
	status.emit("Street drawn. Click to start another one, or pick Row of houses and click the street to fill it.")


## A loop is two streets that meet at both ends.
func _make_loop() -> void:
	var c := StreetPlan.smooth_curve(_street_points, true)
	var n := _street_points.size()
	_street_points.clear()
	_add_streets([_make_street(c, 0, n / 2), _make_street(c, n / 2, n)], "Draw loop")
	status.emit("Loop drawn. Start the next street on it to join it.")


## A street along part of a flat curve (from one of its points to another).
func _make_street(c: Curve2D, from: int, to: int) -> Street:
	var st := Street.new()
	st.name = "Street"
	var out := Curve3D.new()
	out.bake_interval = 1.0
	for i in range(from, to + 1):
		var p := c.get_point_position(i)
		var a := c.get_point_in(i)
		var b := c.get_point_out(i)
		out.add_point(Vector3(p.x, _height(p), p.y), Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y))
	st.curve = out
	return st


func _add_streets(streets: Array, what: String) -> void:
	var net := _network()
	var first := paper.plan.lines.is_empty()
	_begin(what)
	for st in streets:
		_do_add(net, st)
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if first and bike:
		# The bike starts on the first street.
		var plan := StreetPlan.new()
		plan.add_street(streets[0])
		if not plan.lines.is_empty():
			_do_bike(bike, LevelBuilder.bike_spot(plan.lines[0], plan.lines[0].length * 0.35))
	undo.add_do_method(net, "queue_rebuild")
	undo.add_undo_method(net, "queue_rebuild")
	_end()


## Changes one end of the selected street (see Street.End).
func set_street_end(at_start: bool, kind: int) -> void:
	if not selected is Street:
		return
	var prop := "start_end" if at_start else "finish_end"
	if selected.get(prop) == kind:
		return
	_begin("Change street end")
	undo.add_do_property(selected, prop, kind)
	undo.add_undo_property(selected, prop, selected.get(prop))
	_end()


## True if this end of a street meets another street.
func end_is_joined(st: Street, at_start: bool) -> bool:
	var c := StreetPlan.flat_curve(st.curve, st.global_transform)
	return not paper.plan.nearest(c.get_point_position(0 if at_start else c.point_count - 1), StreetNetwork.ROAD, st).is_empty()


# --- Houses, places and the bike --------------------------------------------------------

## What a click would put down: { path, pos, yaw, box, ok }, or {}.
func _house_ghost() -> Dictionary:
	var path := house_path
	if path == "":
		# A mix: the next house is the same until it's been put down.
		path = Lots.pick_from_mix(_peek_dice())
	return _ghost(path, true)


func _place_ghost() -> Dictionary:
	if place_path == "":
		return {}
	return _ghost(place_path, place_path.get_file().get_basename() in HouseLots.PLACE_BUILDINGS)


func _peek_dice() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = _rng.seed
	r.state = _rng.state
	return r


func _ghost(path: String, building: bool, skip: Node3D = null, near := _mouse, yaw := _turn) -> Dictionary:
	var at := {}
	if building and snap_to_street:
		at = Lots.face_street(path, near, paper.plan)
	if at.is_empty():
		at = {"pos": near, "yaw": yaw}
	var s: Vector3 = PLACE_SCALE.get(path.get_file().get_basename(), Vector3.ONE)
	var box := Lots.box_at(path, at.pos, at.yaw, 0.0, Vector2(s.x, s.z))
	at.path = path
	at.box = box
	at.scale = s
	at.ok = Lots.fits(box, paper.plan, _taken(skip), LevelBuilder.ground_rect(level))
	return at


## Boxes of the buildings and places already there.
func _taken(skip: Node3D = null) -> Array:
	var out := []
	for g in ["Houses", "Places", "Construction"]:
		var group := level.get_node_or_null(g)
		if group:
			for c in group.get_children():
				if c != skip and c is Node3D and c.scene_file_path != "" and (g != "Construction" or c.scene_file_path.contains("house_")):
					out.append(Lots.box_of(c))
	return out


func _make_piece(path: String, group: Node3D, pos: Vector2, yaw: float, scl := Vector3.ONE) -> Node3D:
	var node := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = path.get_file().get_basename()
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scl), Vector3(pos.x, _height(pos), pos.y))
	node.transform = group.global_transform.affine_inverse() * xf
	return node


func _put(ghost: Dictionary, group_name: String) -> void:
	if ghost.is_empty():
		status.emit("Pick a picture on the right first.")
		return
	if not ghost.ok:
		status.emit("There's no room there: it would stand on a street or on something else.")
		return
	var group := _group(group_name)
	var node := _make_piece(ghost.path, group, ghost.pos, ghost.yaw, ghost.scale)
	if group_name == "Places" and not HouseLots.is_building(node):
		node.set_meta(LevelBuilder.LEVEL_ME, true)
	var label := Catalog.pretty_name(node.name)
	_begin("Place %s" % label)
	_do_add(group, node)
	_end()
	_just_put = true
	if group_name == "Houses":
		_rng.randi()  # next house of the mix
	status.emit("%s placed. Ctrl+Z to undo." % label)


## The houses a click would add along the street under the mouse.
func _row_ghosts() -> Array:
	var hit := paper.plan.nearest(_mouse, 40.0)
	if hit.is_empty():
		return []
	var dir := StreetPlan.direction(hit.line, hit.s)
	var side := 0
	if not both_sides:
		side = 1 if (_mouse - hit.point).dot(Vector2(-dir.y, dir.x)) >= 0.0 else -1
	var key := [hit.line.street, side, house_path, spacing]
	if not _row_cache.has(key):
		_row_cache[key] = Lots.row(hit.line, paper.plan, _taken(), LevelBuilder.play_area(level), house_path, side, spacing)
	return _row_cache[key]


func _put_row() -> void:
	var row := _row_ghosts()
	if row.is_empty():
		status.emit("Point at a street. If it's already full, there's no room for more houses.")
		return
	var group := _group("Houses")
	_begin("Add %d houses" % row.size())
	for h in row:
		_do_add(group, _make_piece(h.path, group, h.pos, h.yaw))
	_end()
	status.emit("%d houses added. Ctrl+Z takes them all back." % row.size())


func _bike_ghost() -> Dictionary:
	var hit := paper.plan.nearest(_mouse, StreetNetwork.WALK)
	if hit.is_empty():
		return {"pos": _mouse, "yaw": _turn}
	# You ride on the right, so the side you point at sets the direction.
	var dir := StreetPlan.direction(hit.line, hit.s)
	return LevelBuilder.bike_spot(hit.line, hit.s, (_mouse - hit.point).dot(Vector2(-dir.y, dir.x)) < 0.0)


func _put_bike() -> void:
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike == null:
		status.emit("This level has no BikePlayer.")
		return
	_begin("Move the start")
	_do_bike(bike, _bike_ghost())
	_end()
	status.emit("The bike starts here.")


func _do_bike(bike: Node3D, spot: Dictionary) -> void:
	var to := Transform3D(Basis(Vector3.UP, spot.yaw), Vector3(spot.pos.x, _height(spot.pos) + 0.06, spot.pos.y))
	undo.add_do_property(bike, "transform", to)
	undo.add_undo_property(bike, "transform", bike.transform)


# --- Trees ----------------------------------------------------------------------------------

func _paint_tree() -> void:
	for xf: Transform3D in _painted:
		if _mouse.distance_to(StreetPlan.flat(xf.origin)) < TREE_SPACING:
			return
	if paper.plan.distance(_mouse) < StreetNetwork.CURB:
		return
	for t in _taken():
		if Lots.box_has(t, _mouse):
			return
	var path := tree_path if tree_path != "" else Catalog.PROPS_DIR.path_join(TREES[_rng.randi() % TREES.size()] + ".tscn")
	_painted.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.85, 1.15)), Vector3(_mouse.x, _height(_mouse), _mouse.y)))
	_painted_paths.append(path)


func _finish_trees() -> void:
	if _painted.is_empty():
		return
	var group := _group("Trees")
	_begin("Plant %d trees" % _painted.size())
	for i in _painted.size():
		var node := _make_piece(_painted_paths[i], group, Vector2.ZERO, 0.0)
		node.transform = _painted[i]
		_do_add(group, node)
	_end()
	status.emit("%d tree%s planted." % [_painted.size(), "" if _painted.size() == 1 else "s"])
	_painted.clear()
	_painted_paths.clear()


# --- Picking, moving and erasing ------------------------------------------------------------

## The piece or street at a spot. Filled-in pieces don't count: they're
## made again with every build.
func pick(p: Vector2) -> Node3D:
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike and tool == Tool.MOVE and StreetPlan.flat(bike.global_position).distance_to(p) < maxf(2.0, 11.0 / _zoom):
		return bike
	for g in ["Trees", "Props", "People", "Plants", "Houses", "Places", "Construction"]:
		if not paper.show_small and g in ["Trees", "Props", "People", "Plants"]:
			continue
		var group := level.get_node_or_null(g)
		if group == null:
			continue
		var best: Node3D = null
		var best_d := INF
		for c in group.get_children():
			if not c is Node3D or c.scene_file_path == "" or LevelFiller.is_filled(c):
				continue
			var d := StreetPlan.flat(c.global_position).distance_to(p)
			if d < best_d and (d < 1.8 if g == "Trees" else Lots.box_has(Lots.box_of(c, 0.3), p)):
				best = c
				best_d = d
		if best:
			return best
	var hit := paper.plan.nearest(p, 20.0)
	if not hit.is_empty() and StreetPlan.line_distance(hit.line, p) < StreetNetwork.WALK:
		return hit.line.street
	return null


func _start_drag(double: bool) -> void:
	if selected is Street and is_instance_valid(selected):
		var i := _handle_at(selected, _mouse)
		if i >= 0:
			_select(selected, i)
			_dragging = true
			_drag_moved = false
			_note_curves(selected)
			return
	var hit := pick(_mouse)
	if hit is Street and hit == selected and double:
		_add_street_point(hit)
		return
	_select(hit)
	if hit == null:
		return
	if hit is Street:
		status.emit("Drag a yellow dot to bend the street. Double-click the street to add a dot. Delete takes away the picked dot, or the street.")
		return
	_dragging = true
	_drag_moved = false
	_drag_from = hit.transform
	_drag_grab = StreetPlan.flat(hit.global_position) - _mouse


func _drag() -> void:
	if selected == null or not is_instance_valid(selected):
		return
	if selected is Street:
		_drag_moved = true
		var st := selected as Street
		var p := _in_play(_mouse)
		if selected_point == 0 or selected_point == st.curve.point_count - 1:
			var hit := paper.plan.nearest(_mouse, JOIN, st)
			if not hit.is_empty() and not _drag_joined.any(func(j): return j[0] == hit.line.street):
				p = hit.point
		_move_point(st, selected_point, p)
		_carry_joined(st)
		paper.refresh(false)
		return
	var to := _mouse + _drag_grab
	if not _drag_moved and to.distance_to(StreetPlan.flat(selected.global_position)) < 3.0 / _zoom:
		return
	_drag_moved = true
	if selected.name == "BikePlayer":
		var spot := _bike_ghost()
		selected.transform = Transform3D(Basis(Vector3.UP, spot.yaw), Vector3(spot.pos.x, _height(spot.pos) + 0.06, spot.pos.y))
	else:
		var yaw := atan2(_drag_from.basis.z.x, _drag_from.basis.z.z)
		if HouseLots.is_building(selected) and snap_to_street:
			var at := Lots.face_street(selected.scene_file_path, to, paper.plan)
			if not at.is_empty():
				to = at.pos
				yaw = at.yaw
		var b := Basis(Vector3.UP, yaw) * Basis.from_scale(_drag_from.basis.get_scale())
		selected.transform = Transform3D(b, Vector3(to.x, _height(to), to.y))
	paper.queue_redraw()


func _finish_drag() -> void:
	if not _drag_moved or selected == null or not is_instance_valid(selected):
		return
	_drag_moved = false
	if selected is Street:
		_begin("Bend street")
		for st: Street in _drag_curves:
			undo.add_do_property(st, "curve", st.curve)
			undo.add_undo_property(st, "curve", _drag_curves[st])
		_end()
		_drag_curves = {}
		return
	_begin("Move %s" % Catalog.pretty_name(selected.name))
	undo.add_do_property(selected, "transform", selected.transform)
	undo.add_undo_property(selected, "transform", _drag_from)
	if selected.get_parent().name == "Places" and not HouseLots.is_building(selected):
		undo.add_do_method(selected, "set_meta", LevelBuilder.LEVEL_ME, true)
	_end()


func _put_back() -> void:
	if selected is Street:
		for st: Street in _drag_curves:
			st.curve = _drag_curves[st]
	elif selected and is_instance_valid(selected):
		selected.transform = _drag_from
	_dirty = true


func _handle_at(st: Street, p: Vector2) -> int:
	var best := -1
	var best_d := 11.0 / _zoom
	for i in st.curve.point_count:
		var d := StreetPlan.flat(st.global_transform * st.curve.get_point_position(i)).distance_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


## Remembers a street's shape, and which streets end on it, before a drag.
func _note_curves(st: Street) -> void:
	_drag_curves = {st: st.curve}
	st.curve = st.curve.duplicate()
	_drag_joined.clear()
	var flat := StreetPlan.flat_curve(st.curve, st.global_transform)
	for other in st.get_parent().get_children():
		if not other is Street or other == st or other.curve == null or other.curve.point_count < 2:
			continue
		for i: int in [0, other.curve.point_count - 1]:
			if (other.start_end if i == 0 else other.finish_end) != Street.End.OPEN:
				continue
			var p := StreetPlan.flat(other.global_transform * other.curve.get_point_position(i))
			if flat.get_closest_point(p).distance_to(p) < StreetNetwork.ROAD:
				if not _drag_curves.has(other):
					_drag_curves[other] = other.curve
					other.curve = other.curve.duplicate()
				_drag_joined.append([other, i, flat.get_closest_offset(p) / flat.get_baked_length()])


## Streets that end on the one being bent come along with it.
func _carry_joined(st: Street) -> void:
	var flat := StreetPlan.flat_curve(st.curve, st.global_transform)
	for j in _drag_joined:
		_move_point(j[0], j[1], flat.sample_baked(flat.get_baked_length() * j[2]))


## Moves one point of a street and smooths the bends around it.
func _move_point(st: Street, i: int, to: Vector2) -> void:
	var c := st.curve
	var p := st.global_transform.affine_inverse() * Vector3(to.x, _height(to), to.y)
	c.set_point_position(i, p)
	_smooth_around(st, i)


func _smooth_around(st: Street, i: int) -> void:
	var c := st.curve
	var pts := []
	for k in c.point_count:
		pts.append(StreetPlan.flat(c.get_point_position(k)))
	for k in range(maxi(i - 1, 0), mini(i + 2, c.point_count)):
		if (k == 0 or k == c.point_count - 1) and _is_loop_joint(st, k):
			continue  # keep the bend smooth into the other half of the loop
		var t := StreetPlan.smooth_tangent(pts, k)
		c.set_point_in(k, Vector3(-t.x, 0, -t.y))
		c.set_point_out(k, Vector3(t.x, 0, t.y))


## True if this end of a street meets the end of another one (a loop).
func _is_loop_joint(st: Street, i: int) -> bool:
	var p := st.global_transform * st.curve.get_point_position(i)
	for other in st.get_parent().get_children():
		if other is Street and other != st and other.curve and other.curve.point_count > 1:
			for k: int in [0, other.curve.point_count - 1]:
				if StreetPlan.flat(other.global_transform * other.curve.get_point_position(k) - p).length() < 1.0:
					return true
	return false


func _add_street_point(st: Street) -> void:
	var flat := StreetPlan.flat_curve(st.curve, st.global_transform)
	var s := flat.get_closest_offset(_mouse)
	var at := 1
	while at < flat.point_count - 1 and flat.get_closest_offset(flat.get_point_position(at)) < s:
		at += 1
	var on := flat.get_closest_point(_mouse)
	var old := st.curve
	st.curve = old.duplicate()
	st.curve.add_point(st.global_transform.affine_inverse() * Vector3(on.x, _height(on), on.y), Vector3.ZERO, Vector3.ZERO, at)
	_smooth_around(st, at)
	_begin("Add street point")
	undo.add_do_property(st, "curve", st.curve)
	undo.add_undo_property(st, "curve", old)
	_end()
	_select(st, at)
	status.emit("Point added. Drag it to bend the street.")


func delete_selected() -> void:
	if selected == null or not is_instance_valid(selected):
		return
	if selected is Street and selected_point >= 0 and selected.curve.point_count > 2:
		var st := selected as Street
		var old := st.curve
		st.curve = old.duplicate()
		st.curve.remove_point(selected_point)
		_smooth_around(st, mini(selected_point, st.curve.point_count - 1))
		_begin("Remove street point")
		undo.add_do_property(st, "curve", st.curve)
		undo.add_undo_property(st, "curve", old)
		_end()
		_select(st)
		return
	_erase(selected)


func _erase_at(p: Vector2) -> void:
	var hit := pick(p)
	if hit:
		_erase(hit)


func _erase(n: Node3D) -> void:
	if n.name == "BikePlayer":
		status.emit("The bike has to start somewhere. Drag it, or use Bike start.")
		return
	var label := "street" if n is Street else Catalog.pretty_name(n.name)
	_select(null)
	_hovered = null
	_begin("Erase %s" % label)
	_do_remove(n)
	if n is Street:
		undo.add_do_method(n.get_parent(), "queue_rebuild")
		undo.add_undo_method(n.get_parent(), "queue_rebuild")
	_end()
	# Right away, so dragging the eraser doesn't find it again.
	paper.refresh(false)
	status.emit("Erased the %s. Ctrl+Z to undo." % label)


# --- Drawing ----------------------------------------------------------------------------------

func _usable() -> bool:
	return level != null and is_instance_valid(level) and level.is_inside_tree() and paper.plan != null


## In meters, like the paper.
func _draw_sketch() -> void:
	if not _usable():
		return
	if tool == Tool.STREET and _inside:
		_draw_new_street()
	if not _inside or _panning or _just_put:
		return
	match tool:
		Tool.HOUSE:
			_draw_ghost(_house_ghost())
		Tool.PLACE:
			_draw_ghost(_place_ghost())
		Tool.ROW:
			var hit := paper.plan.nearest(_mouse, 40.0)
			if not hit.is_empty():
				_sketch.draw_polyline(hit.line.curve.get_baked_points(), Color(PICK, 0.55), 3.0)
			for h in _row_ghosts():
				MapPaper.draw_piece(_sketch, pictures, h.path, Transform3D(Basis(Vector3.UP, h.yaw), Vector3(h.pos.x, 0, h.pos.y)), Color(1, 1, 1, 0.7))
	for i in _painted.size():
		MapPaper.draw_piece(_sketch, pictures, _painted_paths[i], _painted[i])
	_sketch.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_new_street() -> void:
	var next := _next_street_point()
	var pts := _street_points.duplicate()
	var plan := StreetPlan.new()
	if pts.is_empty():
		_sketch.draw_circle(next.p, StreetNetwork.WALK, Color(PICK, 0.35))
		return
	if pts[-1].distance_to(next.p) > 1.0 and not next.loop:
		pts.append(next.p)
	if pts.size() < 2:
		return
	var dead_end := Street.End.CUL_DE_SAC if end_in_culdesac else Street.End.OPEN
	plan.add_curve(StreetPlan.smooth_curve(pts, next.loop),
		Street.End.OPEN if next.loop or _on_a_street(pts[0]) else dead_end,
		Street.End.OPEN if next.loop or next.join else dead_end)
	MapPaper.draw_streets(_sketch, plan.lines, 0.8)


func _draw_ghost(g: Dictionary) -> void:
	if g.is_empty():
		return
	var xf := Transform3D(Basis(Vector3.UP, g.yaw) * Basis.from_scale(g.scale), Vector3(g.pos.x, 0, g.pos.y))
	MapPaper.draw_piece(_sketch, pictures, g.path, xf, Color(1, 1, 1, 0.8) if g.ok else Color(1, 0.4, 0.35, 0.8))
	_sketch.draw_set_transform_matrix(Transform2D.IDENTITY)
	_outline(_sketch, g.box, PICK if g.ok else BAD, 2.0 / _zoom)


func _outline(on: CanvasItem, box: Array, color: Color, width: float) -> void:
	var pts := Lots.corners(box)
	pts.append(pts[0])
	on.draw_polyline(pts, color, width, true)


## In pixels, so dots and words stay the same size.
func _draw_overlay() -> void:
	if not _usable():
		return
	var bike := level.get_node_or_null("BikePlayer") as Node3D
	if bike:
		_draw_bike(StreetPlan.flat(bike.global_position), bike.global_rotation.y, 1.0)
	if tool == Tool.START and _inside:
		var g := _bike_ghost()
		_draw_bike(g.pos, g.yaw, 0.6)
	if tool == Tool.STREET:
		for p in _street_points:
			_dot(to_view(p), PICK, 5.0)
		if _inside:
			var next := _next_street_point()
			if next.join or next.loop:
				_overlay.draw_arc(to_view(next.p), 13.0, 0.0, TAU, 32, PICK, 3.0, true)
	if _hovered and is_instance_valid(_hovered) and _hovered.is_inside_tree() and _hovered != selected:
		_draw_mark(_hovered, BAD if tool == Tool.ERASE else Color(1, 1, 1, 0.8), false)
	if selected and is_instance_valid(selected) and selected.is_inside_tree():
		_draw_mark(selected, PICK, true)
	_draw_scale()


func _draw_mark(n: Node3D, color: Color, handles: bool) -> void:
	if n.name == "BikePlayer":
		_overlay.draw_arc(to_view(StreetPlan.flat(n.global_position)), 15.0, 0.0, TAU, 32, color, 2.0, true)
		return
	if not n is Street:
		var pts := Lots.corners(Lots.box_of(n, 0.3))
		for i in 4:
			_overlay.draw_line(to_view(pts[i]), to_view(pts[(i + 1) % 4]), color, 2.0, true)
		return
	for line in paper.plan.lines:
		if line.street == n:
			var pts: PackedVector2Array = line.curve.get_baked_points()
			for i in pts.size():
				pts[i] = to_view(pts[i])
			_overlay.draw_polyline(pts, color, 3.0, true)
	if handles:
		for i in n.curve.point_count:
			var at := to_view(StreetPlan.flat(n.global_transform * n.curve.get_point_position(i)))
			_dot(at, Color.WHITE if i == selected_point else color, 7.0)


func _dot(at: Vector2, color: Color, r: float) -> void:
	_overlay.draw_circle(at, r + 2.0, Color(0.15, 0.13, 0.1))
	_overlay.draw_circle(at, r, color)


func _draw_bike(p: Vector2, yaw: float, alpha: float) -> void:
	var at := to_view(p)
	var ahead := -Vector2(sin(yaw), cos(yaw))
	var side := ahead.orthogonal()
	_overlay.draw_circle(at, 12.0, Color(0.13, 0.35, 0.75, alpha))
	_overlay.draw_arc(at, 12.0, 0.0, TAU, 32, Color(1, 1, 1, alpha), 2.0, true)
	_overlay.draw_colored_polygon(PackedVector2Array([at + ahead * 9.0, at - ahead * 5.0 + side * 6.0, at - ahead * 2.0, at - ahead * 5.0 - side * 6.0]), Color(1, 1, 1, alpha))


func _draw_scale() -> void:
	var meters := 10.0
	for m: float in [10.0, 20.0, 50.0, 100.0]:
		if m * _zoom <= 160.0:
			meters = m
	var a := Vector2(16.0, size.y - 18.0)
	var b := a + Vector2(meters * _zoom, 0.0)
	_overlay.draw_line(a, b, Color.WHITE, 3.0)
	for p in [a, b]:
		_overlay.draw_line(p + Vector2(0, -5), p + Vector2(0, 5), Color.WHITE, 3.0)
	_overlay.draw_string(get_theme_default_font(), a + Vector2(0, -9), "%d m" % int(meters), HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
