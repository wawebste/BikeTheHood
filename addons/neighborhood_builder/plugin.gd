@tool
extends EditorPlugin
## Neighborhood Builder: place, paint and erase props, and shape hills,
## straight in the 3D view.
##
## Turn it on in Project > Project Settings > Plugins. A "Builder" panel
## appears on the right. Pick a picture, pick Place or Paint, and click in
## the 3D view. Everything you do can be undone with Ctrl+Z.
##
## It also adds a "Map" tab at the top, next to 2D and 3D, to draw a whole
## neighborhood flat, from above (see map/map_screen.gd).

const Dock := preload("builder_dock.gd")
const Catalog := preload("catalog.gd")
const Placement := preload("placement.gd")
const PropMaker := preload("prop_maker.gd")
const MapScreen := preload("map/map_screen.gd")
const LevelBuilder := preload("map/level_builder.gd")
const ROAD_GRID_SCRIPT := "res://scripts/road_grid.gd"
const TERRAIN_SCRIPT := "res://scripts/terrain.gd"
const STREET_SCRIPT := "res://scripts/streets/street.gd"
const STREET_NETWORK_SCRIPT := "res://scripts/streets/street_network.gd"
const DIRT_ROAD_SCRIPT := "res://scripts/construction/dirt_road.gd"
## A street that starts or ends this close (m) to another one joins it.
const JOIN_DISTANCE := 9.0
const TEMPLATE_SCENE := "res://scenes/neighborhood_template.tscn"
const LEVELS_DIR := "res://scenes/levels"

enum Mode { OFF, PLACE, PAINT, ERASE, RAISE, LOWER, SMOOTH, FLATTEN, STREET }
const HILL_TOOLS := {
	Mode.RAISE: "raise",
	Mode.LOWER: "lower",
	Mode.SMOOTH: "smooth",
	Mode.FLATTEN: "flatten",
}

var dock: Dock
var map: MapScreen
var mode: int = Mode.OFF
var entry: Dictionary = {}
var rot_steps := 0

var _ghost: Node3D
var _ghost_path := ""
var _erase_box: MeshInstance3D
var _erase_target: Node3D
var _ring: MeshInstance3D
var _hover = null  # Vector3 or null

var _stroking := false
var _added: Array = []    # [parent, node]
var _removed: Array = []  # [parent, node, index]
var _last_stamp = null    # Vector3 or null
var _heights_before := PackedFloat32Array()
var _changed_area := Rect2()
var _has_changed_area := false
var _flatten_target := 0.0
## This stroke only placed houses (their yards were graded already).
var _yards_only := false
var _rng := RandomNumberGenerator.new()
## The street being drawn with the Street tool, and its points.
var _drawing: Path3D
var _draw_points: Array[Vector3] = []


func _enter_tree() -> void:
	_rng.randomize()
	dock = Dock.new()
	dock.mode_changed.connect(_on_mode_changed)
	dock.selection_changed.connect(_on_selection_changed)
	dock.rotate_pressed.connect(_rotate)
	dock.new_level_requested.connect(_make_level)
	dock.make_props_requested.connect(_make_props)
	dock.add_terrain_requested.connect(_add_terrain)
	dock.rebuild_streets_requested.connect(_rebuild_streets)
	dock.dress_yards_requested.connect(_dress_yards)
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	set_input_event_forwarding_always_enabled()
	map = MapScreen.new()
	map.setup(get_undo_redo())
	map.new_level_requested.connect(_make_level_from_map)
	map.see_3d_requested.connect(func(): EditorInterface.set_main_screen_editor("3D"))
	map.ride_requested.connect(func():
		EditorInterface.save_scene()
		EditorInterface.play_current_scene())
	EditorInterface.get_editor_main_screen().add_child(map)
	_make_visible(false)
	scene_changed.connect(_on_scene_changed)
	dock.refresh_catalog()


func _exit_tree() -> void:
	_clear_helpers()
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
		dock = null
	if map:
		map.queue_free()
		map = null


# --- The Map tab ------------------------------------------------------------

func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Map"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("GridMap", "EditorIcons")


func _make_visible(on: bool) -> void:
	if map == null or map.visible == on:
		return
	map.visible = on
	if on:
		_clear_helpers()
		map.set_level(EditorInterface.get_edited_scene_root())
	else:
		map.leave()


## Godot calls this before it saves or plays the level.
func _apply_changes() -> void:
	if map and map.visible and map.level == EditorInterface.get_edited_scene_root():
		map.build_if_changed()


func _on_scene_changed(root: Node) -> void:
	_clear_helpers()
	if map and map.visible:
		map.set_level(root)


func _make_level_from_map(level_name: String, size: float, hills: int) -> void:
	var path := _make_level(level_name, size, hills)
	if path == "":
		map.set_status(dock.status_text())
		return
	map.open_path(path)


# --- Dock events ------------------------------------------------------------

func _on_mode_changed(new_mode: int) -> void:
	if _stroking:
		_finish_stroke()
	if _drawing:
		_finish_street()
	mode = new_mode
	_clear_helpers()
	if HILL_TOOLS.has(mode) and _scene_root() and Placement.find_terrain(_scene_root()) == null:
		dock.set_status("This level has flat ground. Click \"Make this level's ground hilly\" first.")


func _on_selection_changed(new_entry: Dictionary) -> void:
	entry = new_entry
	_update_helpers()


func _rotate(direction: int) -> void:
	rot_steps += direction
	_update_helpers()


# --- 3D view input ----------------------------------------------------------

func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if mode == Mode.OFF:
		return EditorPlugin.AFTER_GUI_INPUT_PASS
	var root := _scene_root()
	if root == null:
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	if event is InputEventMouseMotion:
		_update_hover(camera, event.position)
		if _stroking:
			_stroke_step()
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	if mode == Mode.STREET:
		return _street_input(camera, event)

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_update_hover(camera, event.position)
			_start_stroke()
		elif _stroking:
			_finish_stroke()
		return EditorPlugin.AFTER_GUI_INPUT_STOP

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_rotate(-1 if event.shift_pressed else 1)
				return EditorPlugin.AFTER_GUI_INPUT_STOP
			KEY_ESCAPE:
				dock.set_mode(Mode.OFF)
				return EditorPlugin.AFTER_GUI_INPUT_STOP
	return EditorPlugin.AFTER_GUI_INPUT_PASS


func _update_hover(camera: Camera3D, screen_pos: Vector2) -> void:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var terrain := Placement.find_terrain(_scene_root())
	if terrain:
		_hover = terrain.intersect_ray(from, dir)
	else:
		_hover = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if mode == Mode.ERASE:
		_erase_target = _pick_placed(from, dir)
	_update_helpers()


# --- Strokes (one click or drag = one undo step) ----------------------------

func _start_stroke() -> void:
	var terrain := Placement.find_terrain(_scene_root())
	if (mode == Mode.PLACE or mode == Mode.PAINT) and entry.is_empty():
		dock.set_status("Click a picture in the list first.")
		return
	if HILL_TOOLS.has(mode) and terrain == null:
		dock.set_status("This level has flat ground. Click \"Make this level's ground hilly\" first.")
		return
	_stroking = true
	_yards_only = false
	_added.clear()
	_removed.clear()
	_last_stamp = null
	_has_changed_area = false
	_heights_before = terrain.get_heights() if terrain else PackedFloat32Array()
	if mode == Mode.FLATTEN and _hover != null:
		_flatten_target = (_hover as Vector3).y
	_stroke_step()
	if mode == Mode.PLACE:
		_finish_stroke()


func _stroke_step() -> void:
	match mode:
		Mode.PLACE:
			if _hover != null:
				_stamp(entry, _hover, false)
		Mode.PAINT:
			if _hover == null:
				return
			if entry.category == "Roads":
				_paint_road(_hover)
			elif _last_stamp == null or (_hover as Vector3).distance_to(_last_stamp) >= dock.paint_spacing():
				var pick := entry
				if dock.random_pick():
					var group := dock.entries_in_category(entry.category)
					if not group.is_empty():
						pick = group[_rng.randi() % group.size()]
				_stamp(pick, _hover, true)
				_last_stamp = _hover
		Mode.ERASE:
			if _erase_target and is_instance_valid(_erase_target) and _erase_target.is_inside_tree():
				var parent := _erase_target.get_parent()
				_removed.append([parent, _erase_target, _erase_target.get_index()])
				parent.remove_child(_erase_target)
				_erase_target = null
				_update_helpers()
		_:
			if HILL_TOOLS.has(mode) and _hover != null:
				var spacing := dock.brush_size() * 0.15
				if _last_stamp == null or (_hover as Vector3).distance_to(_last_stamp) >= spacing:
					_brush_at(_hover)
					_last_stamp = _hover


func _brush_at(point: Vector3) -> void:
	var terrain := Placement.find_terrain(_scene_root())
	if terrain == null:
		return
	var tool: String = HILL_TOOLS[mode]
	var amount := dock.brush_strength()
	if tool == "smooth":
		amount = 0.6
	elif tool == "flatten":
		amount = 0.5
	terrain.brush(point, dock.brush_size(), tool, amount, _flatten_target)
	_mark_changed(point, dock.brush_size())


func _mark_changed(point: Vector3, radius: float) -> void:
	var r := Rect2(point.x - radius, point.z - radius, radius * 2.0, radius * 2.0)
	_changed_area = _changed_area.merge(r) if _has_changed_area else r
	_has_changed_area = true


func _finish_stroke() -> void:
	_stroking = false
	var root := _scene_root()
	var terrain := Placement.find_terrain(root)
	var moved: Array = []  # [node, old_transform, new_transform]
	if terrain and _has_changed_area:
		moved = _settle_pieces(root, terrain)
	var heights_after: PackedFloat32Array = terrain.get_heights() if terrain else PackedFloat32Array()
	var hills_changed: bool = terrain != null and heights_after != _heights_before
	if terrain:
		terrain.rebuild(true)
	var streets := _street_network(root, false) if root else null
	if hills_changed and streets and not _yards_only:
		streets.queue_rebuild()  # streets follow the new hills
	if _added.is_empty() and _removed.is_empty() and moved.is_empty() and not hills_changed:
		return

	var what := ""
	if not _added.is_empty():
		what = "Place %s" % entry.get("label", "piece")
		if _added.size() > 1:
			what = "Paint %d pieces" % _added.size()
	elif not _removed.is_empty():
		what = "Erase %d piece%s" % [_removed.size(), "" if _removed.size() == 1 else "s"]
	else:
		what = "%s ground" % String(HILL_TOOLS.get(mode, "shape")).capitalize()
	var ur := get_undo_redo()
	ur.create_action(what, UndoRedo.MERGE_DISABLE, root)
	if hills_changed:
		ur.add_do_method(terrain, "set_heights", heights_after)
	for r in _removed:
		ur.add_do_method(r[0], "remove_child", r[1])
	for a in _added:
		ur.add_do_method(a[0], "add_child", a[1], true)
		ur.add_do_method(a[1], "set_owner", root)
		ur.add_do_reference(a[1])
	for m in moved:
		ur.add_do_property(m[0], "transform", m[2])
	for m in moved:
		ur.add_undo_property(m[0], "transform", m[1])
	for i in range(_added.size() - 1, -1, -1):
		ur.add_undo_method(_added[i][0], "remove_child", _added[i][1])
	for i in range(_removed.size() - 1, -1, -1):
		var r: Array = _removed[i]
		ur.add_undo_method(r[0], "add_child", r[1], true)
		ur.add_undo_method(r[0], "move_child", r[1], r[2])
		ur.add_undo_method(r[1], "set_owner", root)
		ur.add_undo_reference(r[1])
	if hills_changed:
		ur.add_undo_method(terrain, "set_heights", _heights_before)
		if streets:
			ur.add_undo_method(streets, "queue_rebuild")
	ur.commit_action(false)  # already done above, just record it
	dock.set_status(what + ". Ctrl+Z to undo.")
	_added.clear()
	_removed.clear()
	_yards_only = false


## True if a building's yard is graded to fit the streets (levels with
## drawn streets), not just flattened.
func _yards_by_streets(root: Node3D, node: Node) -> bool:
	if not HouseLots.is_building(node):
		return false
	var net := _street_network(root, false)
	return net != null and not net.get_children().filter(func(c): return c is Street).is_empty()


## After the hills change, put every piece in the changed area back on the
## ground: roads tilt to follow the slope and keep a flat bed, houses keep a
## flat yard, everything else just moves up or down.
func _settle_pieces(root: Node3D, terrain: Node3D) -> Array:
	var moved: Array = []
	var area := _changed_area.grow(Placement.DEFAULT_CELL)
	var grid := _group_node(root, "Roads", false)
	var just_added := {}
	for a in _added:
		just_added[a[1]] = true
	for category in ["Roads", "Houses", "Places", "Trees", "Plants", "Props", "People & Pets"]:
		var group := _group_node(root, category, false)
		if group == null:
			continue
		for c in group.get_children():
			if not c is Node3D or just_added.has(c):
				continue
			var node := c as Node3D
			var p := node.global_position
			if not area.has_point(Vector2(p.x, p.z)):
				continue
			if category != "Roads" and _yards_by_streets(root, node):
				continue  # the streets grade its yard when they rebuild
			var before := node.transform
			var after := Placement.settled_transform(node, category, terrain, grid)
			if not after.is_equal_approx(before):
				node.transform = after
				moved.append([node, before, after])
			if category == "Roads":
				Placement.flatten_under_road(terrain, grid, node)
			elif category == "Houses" or category == "Places":
				Placement.flatten_under(terrain, grid, node)
	return moved


## Puts one piece in the level right now (the undo step is recorded when
## the stroke ends).
func _stamp(e: Dictionary, point: Vector3, painting: bool) -> void:
	var root := _scene_root()
	var parent := _group_node(root, e.category, true)
	var terrain := Placement.find_terrain(root)
	var world := _target_world_transform(e, point, parent)
	if painting and dock.mix_it_up() and not e.category in ["Roads", "Houses", "Places"]:
		var s := _rng.randf_range(0.85, 1.15)
		world.basis = Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
	var xf := parent.global_transform.affine_inverse() * world
	if e.category == "Roads":
		var existing := _road_at(parent, xf.origin)
		if existing:
			if painting:
				return  # don't paint over roads that are already there
			_removed.append([parent, existing, existing.get_index()])
			parent.remove_child(existing)
	var scene := load(e.path) as PackedScene
	if scene == null:
		return
	var node := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	if node == null:
		return
	node.name = e.name
	node.transform = xf
	parent.add_child(node, true)
	node.owner = root
	_added.append([parent, node])
	if terrain:
		if e.category == "Roads":
			Placement.flatten_under_road(terrain, parent, node)
			_mark_changed(world.origin, Placement.cell_size(parent))
		elif _yards_by_streets(root, node):
			# A yard that slopes down (or up) to the sidewalk, like the
			# houses the neighborhood maker puts in.
			_street_network(root, false).grade_yards_near(world.origin, 40.0)
			_yards_only = true
		elif e.category == "Houses" or e.category == "Places":
			Placement.flatten_under(terrain, _group_node(root, "Roads", false), node)
			_mark_changed(world.origin, Catalog.compute_aabb(node).size.length() * 0.5 + Placement.BLEND)


## Painting roads: fill each grid cell the mouse passes over. Straight
## pieces turn to follow the direction you drag.
func _paint_road(point: Vector3) -> void:
	var parent := _group_node(_scene_root(), "Roads", true)
	var cell := Placement.road_cell_center(parent, int(entry.cells), point)
	if _last_stamp != null and Vector2(cell.x, cell.z).is_equal_approx(Vector2(_last_stamp.x, _last_stamp.z)):
		return
	if _last_stamp != null and entry.name.contains("straight"):
		var d: Vector3 = cell - _last_stamp
		rot_steps = 1 if absf(d.x) > absf(d.z) else 0
		# Fix the very first tile too, now that we know which way you're going.
		if _added.size() == 1 and _added[0][1].name.begins_with(entry.name):
			var first: Node3D = _added[0][1]
			var terrain := Placement.find_terrain(_scene_root())
			var world := Placement.road_transform(entry.name, first.global_position, _turn_angle(entry), terrain, Placement.cell_size(parent) * int(entry.cells))
			first.transform = parent.global_transform.affine_inverse() * world
			if terrain:
				Placement.flatten_under_road(terrain, parent, first)
	_stamp(entry, point, true)
	_last_stamp = cell


# --- Snapping ---------------------------------------------------------------

## Where a piece goes, in world space: snapped, turned, and on the ground.
func _target_world_transform(e: Dictionary, world_point: Vector3, parent: Node3D) -> Transform3D:
	var terrain := Placement.find_terrain(_scene_root())
	if e.category == "Roads":
		var grid := parent if parent else _group_node(_scene_root(), "Roads", false)
		var center := Placement.road_cell_center(grid, int(e.cells), world_point)
		var length := Placement.cell_size(grid) * int(e.cells)
		return Placement.road_transform(e.name, center, _turn_angle(e), terrain, length)
	var p := world_point
	var step := dock.snap_step()
	if step > 0.0:
		p.x = snappedf(p.x, step)
		p.z = snappedf(p.z, step)
	p.y = Placement.ground_y(terrain, p)
	return Transform3D(Basis(Vector3.UP, _turn_angle(e)), p)


func _turn_angle(e: Dictionary) -> float:
	# Roads, houses and places turn in quarter turns, everything else in eighths.
	var big: bool = e.get("category", "") in ["Roads", "Houses", "Places"]
	return rot_steps * (PI * 0.5 if big else PI * 0.25)


func _road_at(grid: Node3D, local_pos: Vector3) -> Node3D:
	for c in grid.get_children():
		if c is Node3D:
			var p: Vector3 = (c as Node3D).position
			if is_equal_approx(p.x, local_pos.x) and is_equal_approx(p.z, local_pos.z):
				return c
	return null


# --- Level structure --------------------------------------------------------

func _scene_root() -> Node3D:
	return EditorInterface.get_edited_scene_root() as Node3D


## The node a group's pieces go under (RoadGrid, Houses, Trees, ...).
## Made automatically the first time you place something from that group.
func _group_node(root: Node3D, category: String, create: bool) -> Node3D:
	if root == null:
		return null
	var node_name: String = Catalog.GROUP_NODES.get(category, "Props")
	var node := root.get_node_or_null(node_name) as Node3D
	if node or not create:
		return node
	node = Node3D.new()
	node.name = node_name
	if category == "Roads" and ResourceLoader.exists(ROAD_GRID_SCRIPT):
		node.set_script(load(ROAD_GRID_SCRIPT))
	root.add_child(node, true)
	node.owner = root
	return node


## The placed piece under the mouse (closest to the camera).
func _pick_placed(from: Vector3, dir: Vector3) -> Node3D:
	var root := _scene_root()
	var best: Node3D = null
	var best_dist := INF
	for category in Catalog.GROUP_NODES:
		var group := _group_node(root, category, false)
		if group == null:
			continue
		for c in group.get_children():
			if not c is Node3D:
				continue
			var box := Catalog.compute_aabb(c, group.global_transform)
			box = box.grow(0.05)
			var hit = box.intersects_ray(from, dir)
			if hit == null and box.has_point(from):
				hit = from
			if hit != null:
				var d := from.distance_to(hit)
				if d < best_dist:
					best_dist = d
					best = c
	return best


# --- Preview helpers (never saved: they have no owner) ----------------------

func _update_helpers() -> void:
	var root := _scene_root()
	if root == null:
		return
	if mode != Mode.ERASE:
		_free_erase_box()
	if not HILL_TOOLS.has(mode) and mode != Mode.STREET:
		_free_ring()
	if mode == Mode.STREET:
		_free_ghost()
		_update_ring(root, StreetNetwork.WALK)
		return
	if mode == Mode.ERASE:
		_free_ghost()
		_update_erase_box(root)
		return
	if HILL_TOOLS.has(mode):
		_free_ghost()
		_update_ring(root)
		return
	if mode == Mode.OFF or entry.is_empty() or _hover == null:
		if _ghost:
			_ghost.visible = false
		return
	if _ghost == null or not is_instance_valid(_ghost) or _ghost_path != entry.path or _ghost.get_parent() != root:
		_free_ghost()
		var scene := load(entry.path) as PackedScene
		if scene == null:
			return
		_ghost = scene.instantiate() as Node3D
		_ghost_path = entry.path
		_ghost.name = "_BuilderPreview"
		_make_see_through(_ghost)
		root.add_child(_ghost, false, Node.INTERNAL_MODE_BACK)
	var parent := _group_node(root, entry.category, false)
	_ghost.global_transform = _target_world_transform(entry, _hover, parent)
	_ghost.global_position.y += 0.03  # sit just above roads so it doesn't flicker
	_ghost.visible = true


## A circle on the ground showing the hill brush.
func _update_ring(root: Node3D, radius: float = -1.0) -> void:
	var terrain := Placement.find_terrain(root)
	if _hover == null or terrain == null:
		if _ring:
			_ring.visible = false
		return
	if _ring == null or not is_instance_valid(_ring):
		_ring = MeshInstance3D.new()
		_ring.name = "_BuilderBrush"
		_ring.mesh = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.2, 0.8)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring.material_override = mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(_ring, false, Node.INTERNAL_MODE_BACK)
	_ring.global_transform = Transform3D.IDENTITY
	var r := dock.brush_size() if radius <= 0.0 else radius
	var width := clampf(r * 0.04, 0.15, 0.6)
	var center: Vector3 = _hover
	var im := _ring.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segments := 64
	for i in segments + 1:
		var a := TAU * i / segments
		var d := Vector3(cos(a), 0.0, sin(a))
		for rr in [r, r - width]:
			var p: Vector3 = center + d * rr
			p.y = maxf(terrain.height_at(p), center.y) + 0.15
			im.surface_add_vertex(p)
	im.surface_end()
	_ring.visible = true


func _update_erase_box(root: Node3D) -> void:
	if _erase_target == null or not is_instance_valid(_erase_target) or not _erase_target.is_inside_tree():
		if _erase_box:
			_erase_box.visible = false
		return
	if _erase_box == null or not is_instance_valid(_erase_box):
		_erase_box = MeshInstance3D.new()
		_erase_box.name = "_BuilderEraseMark"
		_erase_box.mesh = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.2, 0.15, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_erase_box.material_override = mat
		root.add_child(_erase_box, false, Node.INTERNAL_MODE_BACK)
	var box := Catalog.compute_aabb(_erase_target, _erase_target.get_parent().global_transform)
	(_erase_box.mesh as BoxMesh).size = box.size + Vector3.ONE * 0.1
	_erase_box.global_transform = Transform3D(Basis.IDENTITY, box.get_center())
	_erase_box.visible = true


func _make_see_through(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = 0.45
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for c in node.get_children():
		_make_see_through(c)


func _free_ghost() -> void:
	if _ghost and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_ghost_path = ""


func _free_erase_box() -> void:
	if _erase_box and is_instance_valid(_erase_box):
		_erase_box.queue_free()
	_erase_box = null


func _free_ring() -> void:
	if _ring and is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _clear_helpers() -> void:
	_free_ghost()
	_free_erase_box()
	_free_ring()
	_erase_target = null
	_hover = null


# --- Buttons ----------------------------------------------------------------

## Makes a new level from the template and opens it. With a `size`, its
## ground is that many meters across, with hills (see LevelBuilder.HILLS).
## Returns its path, or "" if it couldn't be made.
func _make_level(level_name: String, size := 0.0, hills := 0) -> String:
	var clean := level_name.strip_edges().to_snake_case().validate_filename()
	if clean.is_empty():
		dock.set_status("Type a name for the neighborhood first.")
		return ""
	var path := LEVELS_DIR.path_join(clean + ".tscn")
	if ResourceLoader.exists(path):
		dock.set_status("There's already a neighborhood called %s. Opening it." % clean)
		EditorInterface.open_scene_from_path(path)
		return path
	var template := load(TEMPLATE_SCENE) as PackedScene
	if template == null:
		dock.set_status("Couldn't find %s." % TEMPLATE_SCENE)
		return ""
	DirAccess.make_dir_recursive_absolute(LEVELS_DIR)
	var level := template.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	level.name = clean.to_pascal_case()
	if size > 0.0:
		LevelBuilder.shape_ground(Placement.find_terrain(level) as Terrain, size, hills, _rng.randi())
	var packed := PackedScene.new()
	packed.pack(level)
	level.free()
	var err := ResourceSaver.save(packed, path)
	if err != OK:
		dock.set_status("Couldn't save %s (error %d)." % [path, err])
		return ""
	EditorInterface.get_resource_filesystem().update_file(path)
	EditorInterface.open_scene_from_path(path)
	dock.set_status("Made %s. Pick something and start building!" % path)
	return path


## Swaps a level's flat ground for hilly ground you can shape.
func _add_terrain() -> void:
	var root := _scene_root()
	if root == null:
		dock.set_status("Open a level first.")
		return
	if Placement.find_terrain(root):
		dock.set_status("This level's ground is already hilly. Use Raise, Lower, Smooth and Flatten.")
		return
	var terrain := StaticBody3D.new()
	terrain.set_script(load(TERRAIN_SCRIPT))
	terrain.name = "Terrain"
	# Center it on what's already built, lined up with the road grid.
	var box := AABB()
	var first := true
	for category in Catalog.GROUP_NODES:
		var group := _group_node(root, category, false)
		if group == null:
			continue
		for c in group.get_children():
			if c is Node3D:
				var p: Vector3 = c.global_position
				box = AABB(p, Vector3.ZERO) if first else box.expand(p)
				first = false
	var cell := Placement.cell_size(_group_node(root, "Roads", false))
	var center := box.get_center()
	terrain.position = Vector3(snappedf(center.x, cell), 0.0, snappedf(center.z, cell))
	var ground := root.get_node_or_null("Ground")
	var ur := get_undo_redo()
	ur.create_action("Make the ground hilly", UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(root, "add_child", terrain, true)
	ur.add_do_method(root, "move_child", terrain, ground.get_index() if ground else 0)
	ur.add_do_method(terrain, "set_owner", root)
	ur.add_do_reference(terrain)
	if ground:
		ur.add_do_method(root, "remove_child", ground)
		ur.add_undo_method(root, "add_child", ground, true)
		ur.add_undo_method(root, "move_child", ground, ground.get_index())
		ur.add_undo_method(ground, "set_owner", root)
		for d in ground.find_children("*", "", true, true):
			if d.owner == root:
				ur.add_undo_method(d, "set_owner", root)
		ur.add_undo_reference(ground)
	ur.add_undo_method(root, "remove_child", terrain)
	ur.commit_action()
	dock.set_status("The ground is ready to shape. Pick Raise and drag in the 3D view.")


func _make_props() -> void:
	var made := PropMaker.make_missing_props()
	if made.is_empty():
		dock.set_status("Every model in assets/ is already in the palette.")
		return
	var fs := EditorInterface.get_resource_filesystem()
	for n in made:
		fs.update_file(Catalog.PROPS_DIR.path_join(n + ".tscn"))
	dock.refresh_catalog()
	dock.set_status("Added %d new piece%s: %s" % [made.size(), "" if made.size() == 1 else "s", ", ".join(made)])


# --- Streets ------------------------------------------------------------------

func _street_input(camera: Camera3D, event: InputEvent) -> int:
	if event is InputEventMouseMotion:
		_update_hover(camera, event.position)
		return EditorPlugin.AFTER_GUI_INPUT_PASS
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_update_hover(camera, event.position)
		if _hover == null:
			return EditorPlugin.AFTER_GUI_INPUT_STOP
		if event.double_click:
			_finish_street()
		else:
			_add_street_point(_hover)
		return EditorPlugin.AFTER_GUI_INPUT_STOP
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return EditorPlugin.AFTER_GUI_INPUT_STOP
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_finish_street()
				return EditorPlugin.AFTER_GUI_INPUT_STOP
			KEY_BACKSPACE:
				if _drawing and _draw_points.size() > 0:
					_draw_points.pop_back()
					_update_drawing_curve()
				return EditorPlugin.AFTER_GUI_INPUT_STOP
			KEY_ESCAPE:
				if _drawing:
					_finish_street()
				else:
					dock.set_mode(Mode.OFF)
				return EditorPlugin.AFTER_GUI_INPUT_STOP
	return EditorPlugin.AFTER_GUI_INPUT_PASS


## The level's StreetNetwork, made (after the Terrain) if there isn't one.
func _street_network(root: Node3D, create: bool) -> Node3D:
	for c in root.get_children():
		if c is StreetNetwork:
			return c
	if not create:
		return null
	var net := Node3D.new()
	net.set_script(load(STREET_NETWORK_SCRIPT))
	net.name = "Streets"
	root.add_child(net, true)
	var terrain := Placement.find_terrain(root)
	if terrain:
		root.move_child(net, terrain.get_index() + 1)
	net.owner = root
	return net


## Snaps a point onto the nearest street's middle when it's close, so the
## new street joins it. Returns the point (moved or not).
func _join_point(net: Node3D, p: Vector3) -> Vector3:
	if net == null:
		return p
	var best := JOIN_DISTANCE
	var out := p
	for st in net.get_children():
		if not st is Street or st == _drawing or st.curve == null or st.curve.point_count < 2:
			continue
		var local: Vector3 = st.global_transform.affine_inverse() * p
		var on: Vector3 = st.global_transform * st.curve.get_closest_point(local)
		var d := Vector2(on.x - p.x, on.z - p.z).length()
		if d < best:
			best = d
			out = on
	return out


func _add_street_point(point: Vector3) -> void:
	var root := _scene_root()
	if root == null:
		return
	if _drawing == null:
		var net := _street_network(root, true)
		var st := Path3D.new()
		st.set_script(load(STREET_SCRIPT))
		st.name = "Street"
		st.curve = Curve3D.new()
		# Don't rebuild while the street is being drawn.
		net.set("auto_rebuild", false)
		net.add_child(st, true)
		st.owner = root
		_drawing = st
		_draw_points.clear()
		point = _join_point(net, point)
	_draw_points.append(point)
	_update_drawing_curve()
	dock.set_status("Street: %d point%s. Keep clicking, double-click or Enter to finish, Backspace to take one back." % [_draw_points.size(), "" if _draw_points.size() == 1 else "s"])


## Smooth bends through the clicked points.
func _update_drawing_curve() -> void:
	if _drawing == null:
		return
	var c := Curve3D.new()
	c.bake_interval = 1.0
	var n := _draw_points.size()
	for i in n:
		var t := Vector3.ZERO
		if n >= 2:
			if i == 0:
				t = _draw_points[1] - _draw_points[0]
			elif i == n - 1:
				t = _draw_points[i] - _draw_points[i - 1]
			else:
				t = (_draw_points[i + 1] - _draw_points[i - 1]) * 0.5
		t.y = 0.0
		c.add_point(_drawing.global_transform.affine_inverse() * _draw_points[i], -t / 3.0, t / 3.0)
	_drawing.curve = c


func _finish_street() -> void:
	var st := _drawing
	_drawing = null
	if st == null or not is_instance_valid(st):
		return
	var net := st.get_parent()
	var root := _scene_root()
	# Two clicks on the same spot (a double-click) add the last point twice.
	while _draw_points.size() >= 2 and _draw_points[-1].distance_to(_draw_points[-2]) < 1.0:
		_draw_points.pop_back()
	if _draw_points.size() < 2:
		net.remove_child(st)
		st.queue_free()
		net.set("auto_rebuild", true)
		dock.set_status("A street needs at least two points.")
		return
	# Ending on another street joins it; otherwise it can end in a cul-de-sac.
	var last := _draw_points[-1]
	var joined := _join_point(net, last)
	if joined != last:
		_draw_points[-1] = joined
	_update_drawing_curve()
	var unfinished: bool = joined == last and dock.end_unfinished()
	if unfinished:
		st.set("finish_end", 2)  # Street.End.PAVING_STOPS
	elif joined == last and dock.end_in_culdesac():
		st.set("finish_end", 1)
	net.remove_child(st)
	net.set("auto_rebuild", true)
	var ur := get_undo_redo()
	ur.create_action("Draw street", UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(net, "add_child", st, true)
	ur.add_do_method(st, "set_owner", root)
	ur.add_do_method(net, "rebuild")
	ur.add_do_reference(st)
	ur.add_undo_method(net, "remove_child", st)
	ur.add_undo_method(net, "rebuild")
	ur.commit_action()
	_draw_points.clear()
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(st)
	if unfinished:
		var dirt := _carry_on_in_dirt(root, net, st)
		if dirt:
			sel.clear()
			sel.add_node(dirt)
			dock.set_status("The paving stops here; a dirt road carries on. Drag its points to move it (the ground is dug up as it goes).")


## A dirt road on from an unfinished street's end, 60 m straight on (under
## the Construction node). The ground it scrapes can't be undone.
func _carry_on_in_dirt(root: Node3D, net: Node, st: Node) -> Node3D:
	var pts: PackedVector3Array = st.centerline(3.0)
	if pts.size() < 2:
		return null
	var end := pts[-1]
	var dir := Vector3(end.x - pts[-2].x, 0.0, end.z - pts[-2].z).normalized()
	var group := _group_node(root, "Construction", true)
	var road := Path3D.new()
	road.set_script(load(DIRT_ROAD_SCRIPT))
	road.name = "DirtRoad"
	var c := Curve3D.new()
	c.bake_interval = 1.0
	var inv := group.global_transform.affine_inverse()
	for k in [-4.0, 28.0, 60.0]:
		c.add_point(inv * (end + dir * k), -dir * 10.0, dir * 10.0)
	road.curve = c
	road.set("gravel_length", 30.0)
	road.set("curb_length", 20.0)
	group.add_child(road, true)
	road.owner = root
	var terrain := Placement.find_terrain(root)
	if terrain:
		var keep := func(x: float, z: float) -> bool: return net.distance_at(Vector3(x, 0.0, z)) < 8.5
		road.grade(terrain, net.road_height_at(end - dir * 4.0), NAN, keep)
		net.keep_ground_changes()
		road.build_meshes()
	return road
	dock.set_status("Street drawn. Drag its points to bend it; pick it to make an end a cul-de-sac in the Inspector.")


func _dress_yards() -> void:
	var root := _scene_root()
	if root == null or not (root is Node3D):
		dock.set_status("Open a level first.")
		return
	var life := YardDresser.dress(root)
	var total := 0
	for c in life.get_children():
		if c is PropScatter:
			total += c.count()
	EditorInterface.mark_scene_as_unsaved()
	dock.set_status("Dressed the yards: %d little things placed (in the YardLife node). Save the level to keep them." % total)


func _rebuild_streets() -> void:
	var root := _scene_root()
	var net := _street_network(root, false) if root else null
	if net == null:
		dock.set_status("This level has no streets yet. Pick Street and click on the ground to draw one.")
		return
	net.rebuild()
	dock.set_status("Streets rebuilt.")
