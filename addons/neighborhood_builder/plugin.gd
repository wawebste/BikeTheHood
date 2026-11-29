@tool
extends EditorPlugin
## Neighborhood Builder: place, paint and erase props straight in the 3D view.
##
## Turn it on in Project > Project Settings > Plugins. A "Builder" panel
## appears on the right. Pick a picture, pick Place or Paint, and click in
## the 3D view. Everything you do can be undone with Ctrl+Z.

const Dock := preload("builder_dock.gd")
const Catalog := preload("catalog.gd")
const PropMaker := preload("prop_maker.gd")
const ROAD_GRID_SCRIPT := "res://scripts/road_grid.gd"
const TEMPLATE_SCENE := "res://scenes/neighborhood_template.tscn"
const LEVELS_DIR := "res://scenes/levels"

enum Mode { OFF, PLACE, PAINT, ERASE }

var dock: Dock
var mode: int = Mode.OFF
var entry: Dictionary = {}
var rot_steps := 0

var _ghost: Node3D
var _ghost_path := ""
var _erase_box: MeshInstance3D
var _erase_target: Node3D
var _hover = null  # Vector3 or null

var _stroking := false
var _added: Array = []    # [parent, node]
var _removed: Array = []  # [parent, node, index]
var _last_stamp = null    # Vector3 or null
var _rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	_rng.randomize()
	dock = Dock.new()
	dock.mode_changed.connect(_on_mode_changed)
	dock.selection_changed.connect(_on_selection_changed)
	dock.rotate_pressed.connect(_rotate)
	dock.new_level_requested.connect(_make_level)
	dock.make_props_requested.connect(_make_props)
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	set_input_event_forwarding_always_enabled()
	scene_changed.connect(func(_root): _clear_helpers())
	dock.refresh_catalog()


func _exit_tree() -> void:
	_clear_helpers()
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
		dock = null


# --- Dock events ------------------------------------------------------------

func _on_mode_changed(new_mode: int) -> void:
	if _stroking:
		_finish_stroke()
	mode = new_mode
	_clear_helpers()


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
	_hover = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if mode == Mode.ERASE:
		_erase_target = _pick_placed(from, dir)
	_update_helpers()


# --- Strokes (one click or drag = one undo step) ----------------------------

func _start_stroke() -> void:
	if mode != Mode.ERASE and entry.is_empty():
		dock.set_status("Click a picture in the list first.")
		return
	_stroking = true
	_added.clear()
	_removed.clear()
	_last_stamp = null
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


func _finish_stroke() -> void:
	_stroking = false
	if _added.is_empty() and _removed.is_empty():
		return
	var root := _scene_root()
	var what := ""
	if not _added.is_empty():
		what = "Place %s" % entry.get("label", "piece")
		if _added.size() > 1:
			what = "Paint %d pieces" % _added.size()
	else:
		what = "Erase %d piece%s" % [_removed.size(), "" if _removed.size() == 1 else "s"]
	var ur := get_undo_redo()
	ur.create_action(what, UndoRedo.MERGE_DISABLE, root)
	for r in _removed:
		ur.add_do_method(r[0], "remove_child", r[1])
	for a in _added:
		ur.add_do_method(a[0], "add_child", a[1], true)
		ur.add_do_method(a[1], "set_owner", root)
		ur.add_do_reference(a[1])
	for i in range(_added.size() - 1, -1, -1):
		ur.add_undo_method(_added[i][0], "remove_child", _added[i][1])
	for i in range(_removed.size() - 1, -1, -1):
		var r: Array = _removed[i]
		ur.add_undo_method(r[0], "add_child", r[1], true)
		ur.add_undo_method(r[0], "move_child", r[1], r[2])
		ur.add_undo_method(r[1], "set_owner", root)
		ur.add_undo_reference(r[1])
	ur.commit_action(false)  # already done above, just record it
	dock.set_status(what + ". Ctrl+Z to undo.")
	_added.clear()
	_removed.clear()


## Puts one piece in the level right now (the undo step is recorded when
## the stroke ends).
func _stamp(e: Dictionary, point: Vector3, painting: bool) -> void:
	var root := _scene_root()
	var parent := _group_node(root, e.category, true)
	var xf := _target_transform(e, point, parent)
	if painting and dock.mix_it_up() and e.category != "Roads" and e.category != "Houses":
		var s := _rng.randf_range(0.85, 1.15)
		xf.basis = Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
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


## Painting roads: fill each grid cell the mouse passes over. Straight
## pieces turn to follow the direction you drag.
func _paint_road(point: Vector3) -> void:
	var parent := _group_node(_scene_root(), "Roads", true)
	var cell := _target_transform(entry, point, parent).origin
	if _last_stamp != null and cell.is_equal_approx(_last_stamp):
		return
	if _last_stamp != null and entry.name.contains("straight"):
		var d: Vector3 = cell - _last_stamp
		rot_steps = 1 if absf(d.x) > absf(d.z) else 0
		# Fix the very first tile too, now that we know which way you're going.
		if _added.size() == 1 and _added[0][1].name.begins_with(entry.name):
			(_added[0][1] as Node3D).rotation.y = _turn_angle(entry)
	_stamp(entry, point, true)
	_last_stamp = cell


# --- Snapping ---------------------------------------------------------------

## Where a piece goes, in its parent's local space.
func _target_transform(e: Dictionary, world_point: Vector3, parent: Node3D) -> Transform3D:
	var parent_xf := parent.global_transform if parent and parent.is_inside_tree() else Transform3D.IDENTITY
	var p := parent_xf.affine_inverse() * world_point
	var basis := Basis(Vector3.UP, _turn_angle(e))
	if e.category == "Roads":
		var cell := 4.0
		if parent and parent.get("cell_size") != null:
			cell = parent.get("cell_size")
		var offset := cell * 0.5 if int(e.cells) % 2 == 0 else 0.0
		p = Vector3(
			roundf((p.x - offset) / cell) * cell + offset,
			0.0,
			roundf((p.z - offset) / cell) * cell + offset)
	else:
		var step := dock.snap_step()
		if step > 0.0:
			p.x = snappedf(p.x, step)
			p.z = snappedf(p.z, step)
		p.y = 0.0
	return Transform3D(basis, p)


func _turn_angle(e: Dictionary) -> float:
	# Roads and houses turn in quarter turns, everything else in eighths.
	var big: bool = e.get("category", "") in ["Roads", "Houses"]
	return rot_steps * (PI * 0.5 if big else PI * 0.25)


func _road_at(grid: Node3D, local_pos: Vector3) -> Node3D:
	for c in grid.get_children():
		if c is Node3D and (c as Node3D).position.is_equal_approx(local_pos):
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
	if mode == Mode.ERASE:
		_free_ghost()
		_update_erase_box(root)
		return
	_free_erase_box()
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
	var xf := _target_transform(entry, _hover, parent)
	var parent_xf := parent.global_transform if parent else Transform3D.IDENTITY
	_ghost.global_transform = parent_xf * xf
	_ghost.global_position.y += 0.03  # sit just above roads so it doesn't flicker
	_ghost.visible = true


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


func _clear_helpers() -> void:
	_free_ghost()
	_free_erase_box()
	_erase_target = null
	_hover = null


# --- Buttons ----------------------------------------------------------------

func _make_level(level_name: String) -> void:
	var clean := level_name.strip_edges().to_snake_case().validate_filename()
	if clean.is_empty():
		dock.set_status("Type a name for the neighborhood first.")
		return
	var path := LEVELS_DIR.path_join(clean + ".tscn")
	if ResourceLoader.exists(path):
		dock.set_status("There's already a neighborhood called %s. Opening it." % clean)
		EditorInterface.open_scene_from_path(path)
		return
	var template := load(TEMPLATE_SCENE) as PackedScene
	if template == null:
		dock.set_status("Couldn't find %s." % TEMPLATE_SCENE)
		return
	DirAccess.make_dir_recursive_absolute(LEVELS_DIR)
	var level := template.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	level.name = clean.to_pascal_case()
	var packed := PackedScene.new()
	packed.pack(level)
	level.free()
	var err := ResourceSaver.save(packed, path)
	if err != OK:
		dock.set_status("Couldn't save %s (error %d)." % [path, err])
		return
	EditorInterface.get_resource_filesystem().update_file(path)
	EditorInterface.open_scene_from_path(path)
	dock.set_status("Made %s. Pick something and start building!" % path)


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
