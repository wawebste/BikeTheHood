@tool
extends VBoxContainer
## The "Map" tab (next to 2D, 3D and Script): draw a neighborhood flat, from
## above. Draw the streets, line them with houses, press Build, and the 3D
## level is ready to ride. The level can still be changed with the 3D tools,
## and the map always shows what's in it.

const Catalog := preload("../catalog.gd")
const MapView := preload("map_view.gd")
const MapPaper := preload("map_paper.gd")
const TopPictures := preload("top_pictures.gd")
const LevelBuilder := preload("level_builder.gd")
const LevelFiller := preload("level_filler.gd")
const StreetPlan := preload("street_plan.gd")

signal new_level_requested(level_name: String, size: float, hills: int)
signal ride_requested
signal see_3d_requested

const LEVELS_DIR := "res://scenes/levels"
const TOOLS := [
	["Move", "Click a street, house, tree or the bike to pick it, and drag to move it. R turns it, Delete removes it."],
	["Street", "Click where the street starts, then along where it goes. Double-click to finish. Click another street to join it, or the first point to make a loop."],
	["House", "Pick a house on the right and click next to a street. It turns to face the street by itself."],
	["Row of houses", "Point at a street to see the houses it has room for. Click to put them all down."],
	["Place", "Ponds, playgrounds, the school, the store and more. R turns it."],
	["Trees", "Click, or hold and drag, to plant trees."],
	["Bike start", "Click where the bike starts. The side of the street you click on sets which way it looks."],
	["Erase", "Click a street, house or tree to remove it, or hold and drag over many."],
]
const HOUSES_TIP := "Mix of houses"
const TREES_TIP := "Mix of trees"
const END_NAMES := ["Plain end", "Cul-de-sac", "The paving stops"]

var view: MapView
var pictures: TopPictures

var _undo: EditorUndoRedoManager
var _tool_buttons: Array[Button] = []
var _status: Label
var _title: Label
var _side_title: Label
var _palette: ItemList
var _pieces: Array = []   # what the palette shows: { path, label }
var _snap: CheckBox
var _culdesac: CheckBox
var _both_sides: CheckBox
var _spacing_row: HBoxContainer
var _ends_box: VBoxContainer
var _end_menus: Array[OptionButton] = []
var _fill_boxes := {}
var _welcome: PanelContainer
var _open_menu: MenuButton
var _new_dialog: ConfirmationDialog
var _new_name: LineEdit
var _new_size: OptionButton
var _new_hills: OptionButton
var _busy: PanelContainer
var _working: Array[Control] = []  # buttons that need a level

var level: Node3D
## The plan as it was last built (or first seen), for each level with
## changes that may still need building (by instance id).
var _built := {}
var _building := false


func _init() -> void:
	name = "Map"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pictures = TopPictures.new()
	add_child(pictures)
	_make_top_bar()
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(middle)
	view = MapView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(view)
	view.status.connect(set_status)
	view.selection_changed.connect(_show_side)
	view.tool_wanted.connect(_pick_tool)
	_make_side(middle)
	_status = Label.new()
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_status)
	_make_welcome()
	_make_busy()
	_make_new_dialog()


func setup(undo_redo: EditorUndoRedoManager) -> void:
	_undo = undo_redo
	view.setup(undo_redo, pictures)
	pictures.ready_to_draw.connect(_on_picture)
	_pick_tool(MapView.Tool.STREET)


# --- Making the screen ----------------------------------------------------------------

func _button(parent: Node, text: String, tip: String, pressed: Callable, needs_level := true) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(pressed)
	parent.add_child(b)
	if needs_level:
		_working.append(b)
	return b


func _make_top_bar() -> void:
	var bar := HFlowContainer.new()
	add_child(bar)
	_button(bar, "New...", "Start a new neighborhood.", ask_new, false)
	_open_menu = MenuButton.new()
	_open_menu.text = "Open"
	_open_menu.flat = false
	_open_menu.about_to_popup.connect(_list_levels)
	_open_menu.get_popup().id_pressed.connect(_open_level)
	bar.add_child(_open_menu)
	bar.add_child(VSeparator.new())
	var group := ButtonGroup.new()
	for i in TOOLS.size():
		var b := _button(bar, TOOLS[i][0], TOOLS[i][1], _pick_tool.bind(i))
		b.toggle_mode = true
		b.button_group = group
		_tool_buttons.append(b)
	bar.add_child(VSeparator.new())
	_button(bar, "Show all", "Zoom out to see the whole neighborhood (F).", func(): view.fit())
	_title = Label.new()
	bar.add_child(_title)


func _make_side(parent: Node) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var ui := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	scroll.custom_minimum_size = Vector2(250 * ui, 0)
	parent.add_child(scroll)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(side)
	_side_title = Label.new()
	_side_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_side_title)

	_culdesac = _check(side, "Dead ends get a cul-de-sac", "A round turnaround at any end that doesn't join another street.", true, func(on): view.end_in_culdesac = on)
	_ends_box = VBoxContainer.new()
	side.add_child(_ends_box)
	for i in 2:
		var row := HBoxContainer.new()
		_ends_box.add_child(row)
		var label := Label.new()
		label.text = ["Start", "End"][i]
		label.custom_minimum_size.x = 50 * ui
		row.add_child(label)
		var menu := OptionButton.new()
		menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for n in END_NAMES:
			menu.add_item(n)
		menu.item_selected.connect(func(kind): view.set_street_end(i == 0, kind))
		row.add_child(menu)
		_end_menus.append(menu)

	_both_sides = _check(side, "Both sides of the street", "Off: only the side you point at.", true, func(on): view.both_sides = on)
	_spacing_row = HBoxContainer.new()
	side.add_child(_spacing_row)
	var gap_label := Label.new()
	gap_label.text = "Room between"
	_spacing_row.add_child(gap_label)
	var gap := SpinBox.new()
	gap.min_value = 2.0
	gap.max_value = 40.0
	gap.step = 1.0
	gap.value = 6.0
	gap.suffix = "m"
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.value_changed.connect(func(v): view.spacing = v)
	_spacing_row.add_child(gap)
	_snap = _check(side, "Face the street", "Houses line up with the sidewalk and turn to face the street. Off: put them anywhere, and turn them with R.", true, func(on): view.snap_to_street = on)

	_palette = ItemList.new()
	_palette.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_palette.custom_minimum_size = Vector2(0, 240 * ui)
	_palette.max_columns = 0
	_palette.same_column_width = true
	_palette.icon_mode = ItemList.ICON_MODE_TOP
	_palette.fixed_icon_size = Vector2i(84, 84) * ui
	_palette.fixed_column_width = int(104 * ui)
	_palette.item_selected.connect(_on_piece)
	side.add_child(_palette)

	side.add_child(HSeparator.new())
	var fill_title := Label.new()
	fill_title.text = "Build fills these in:"
	side.add_child(fill_title)
	for o in LevelFiller.OPTIONS:
		_fill_boxes[o[0]] = _check(side, o[1], o[2], true, func(_on): _save_options())
	_check(side, "Show little things on the map", "Trees, cars, mailboxes and people.", true, func(on):
		view.paper.show_small = on
		view.paper.queue_redraw())
	side.add_child(HSeparator.new())
	var build_btn := _button(side, "Build the neighborhood", "Cuts the streets into the hills, levels the yards, and fills in the things ticked above. Build again whenever you like: it replaces what it filled in, and leaves alone what you placed or moved by hand.", build)
	build_btn.custom_minimum_size.y = 40 * ui
	var after := HBoxContainer.new()
	side.add_child(after)
	for b in [["See it in 3D", "Builds first if anything changed.", func(): see_3d_requested.emit()],
			["Ride it", "Builds if anything changed, saves, and starts the game here.", func(): ride_requested.emit()]]:
		_button(after, b[0], b[1], b[2]).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _check(parent: Node, text: String, tip: String, on: bool, toggled: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.tooltip_text = tip
	c.button_pressed = on
	c.toggled.connect(toggled)
	parent.add_child(c)
	return c


func _over_the_map() -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	return panel


func _make_welcome() -> void:
	_welcome = _over_the_map()
	var box := VBoxContainer.new()
	_welcome.add_child(box)
	var l := Label.new()
	l.text = "Draw a neighborhood from above:\n\n1. Draw the streets.\n2. Line them with houses.\n3. Press Build, and ride it."
	box.add_child(l)
	_button(box, "New neighborhood...", "", ask_new, false)
	var hint := Label.new()
	hint.text = "or pick one from Open, up at the top."
	box.add_child(hint)


func _make_busy() -> void:
	_busy = _over_the_map()
	_busy.visible = false
	var l := Label.new()
	l.text = "   Building the neighborhood...   \n   This takes a few seconds.   "
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_busy.add_child(l)


func _make_new_dialog() -> void:
	_new_dialog = ConfirmationDialog.new()
	_new_dialog.title = "New neighborhood"
	_new_dialog.ok_button_text = "Make it"
	var grid := GridContainer.new()
	grid.columns = 2
	_new_dialog.add_child(grid)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "Maple Street"
	_new_name.custom_minimum_size.x = 220
	_new_size = OptionButton.new()
	for s in LevelBuilder.SIZES:
		_new_size.add_item("%s (%d m across)" % [s, LevelBuilder.SIZES[s]])
	_new_size.select(1)
	_new_hills = OptionButton.new()
	for h in LevelBuilder.HILLS:
		_new_hills.add_item(h)
	_new_hills.select(1)
	for row in [["Name", _new_name], ["Size", _new_size], ["Ground", _new_hills]]:
		var l := Label.new()
		l.text = row[0]
		grid.add_child(l)
		(row[1] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row[1])
	_new_dialog.register_text_enter(_new_name)
	_new_dialog.confirmed.connect(func():
		new_level_requested.emit(_new_name.text, float(LevelBuilder.SIZES.values()[_new_size.selected]), _new_hills.selected))
	add_child(_new_dialog)


# --- Tools and the side panel ------------------------------------------------------------

func _pick_tool(t: int) -> void:
	_tool_buttons[t].button_pressed = true
	view.set_tool(t)
	set_status(TOOLS[t][1])
	_fill_palette()
	_show_side()


func _show_side() -> void:
	var t := view.tool
	var street: Street = view.selected as Street if is_instance_valid(view.selected) else null
	_side_title.text = "Street" if street else TOOLS[t][0]
	_culdesac.visible = t == MapView.Tool.STREET
	_ends_box.visible = street != null
	_both_sides.visible = t == MapView.Tool.ROW
	_spacing_row.visible = t == MapView.Tool.ROW
	_snap.visible = t in [MapView.Tool.HOUSE, MapView.Tool.PLACE, MapView.Tool.MOVE] and street == null
	_palette.visible = t in [MapView.Tool.HOUSE, MapView.Tool.ROW, MapView.Tool.PLACE, MapView.Tool.TREE]
	if street:
		for i in 2:
			var joined := view.end_is_joined(street, i == 0)
			_end_menus[i].disabled = joined
			_end_menus[i].select(street.start_end if i == 0 else street.finish_end)
			_end_menus[i].tooltip_text = "This end joins another street." if joined else ""


func _fill_palette() -> void:
	_palette.clear()
	_pieces.clear()
	var wanted := ""
	var now := ""
	match view.tool:
		MapView.Tool.HOUSE, MapView.Tool.ROW:
			_pieces.append({"path": "", "label": HOUSES_TIP})
			wanted = "Houses"
			now = view.house_path
		MapView.Tool.PLACE:
			wanted = "Places"
			now = view.place_path
		MapView.Tool.TREE:
			_pieces.append({"path": "", "label": TREES_TIP})
			wanted = "Trees"
			now = view.tree_path
		_:
			return
	for e in Catalog.scan():
		if e.category == wanted or (wanted == "Places" and e.name == "neighborhood_gate"):
			if wanted == "Houses" and view.tool == MapView.Tool.ROW and not e.name.begins_with("house_"):
				continue
			_pieces.append(e)
	for i in _pieces.size():
		var path: String = _pieces[i].path
		var icon: Texture2D = null
		if path != "":
			icon = pictures.picture(path).get("tex")
		_palette.add_item(_pieces[i].label, icon)
		_palette.set_item_tooltip(i, _pieces[i].label)
		if path == now and (path != "" or wanted != "Places"):
			_palette.select(i)


func _on_picture(path: String) -> void:
	for i in _pieces.size():
		if _pieces[i].path == path:
			_palette.set_item_icon(i, pictures.picture(path).get("tex"))


func _on_piece(i: int) -> void:
	var path: String = _pieces[i].path
	match view.tool:
		MapView.Tool.PLACE:
			view.place_path = path
		MapView.Tool.TREE:
			view.tree_path = path
		_:
			view.house_path = path


func set_status(text: String) -> void:
	_status.text = " " + text


# --- Levels ----------------------------------------------------------------------------

func ask_new() -> void:
	_new_name.text = ""
	_new_dialog.popup_centered(Vector2i(380, 160))
	_new_name.grab_focus()


func _list_levels() -> void:
	var menu := _open_menu.get_popup()
	menu.clear()
	var paths := ["res://scenes/neighborhood.tscn"]
	if DirAccess.dir_exists_absolute(LEVELS_DIR):
		for f in DirAccess.get_files_at(LEVELS_DIR):
			if f.get_extension() == "tscn":
				paths.append(LEVELS_DIR.path_join(f))
	for p: String in paths:
		menu.add_item(p.get_file().get_basename().capitalize())
		menu.set_item_metadata(menu.item_count - 1, p)
		menu.set_item_id(menu.item_count - 1, menu.item_count - 1)


func _open_level(id: int) -> void:
	open_path(_open_menu.get_popup().get_item_metadata(id))


## Opens a level and stays on the map (Godot goes to the 3D view by itself).
func open_path(path: String) -> void:
	EditorInterface.open_scene_from_path(path)
	await get_tree().process_frame
	await get_tree().process_frame
	EditorInterface.set_main_screen_editor("Map")


## Shows the level that's open in the editor, or the welcome when it's not
## something the map can draw.
func set_level(root: Node) -> void:
	if root and not root.is_inside_tree():
		# Godot is still switching to it.
		set_level(null)
		await root.tree_entered
		set_level.call_deferred(root)
		return
	level = root as Node3D
	if level and not (level.has_node("BikePlayer") and LevelBuilder.Placement.find_terrain(level)):
		level = null
	view.set_level(level)
	_welcome.visible = level == null
	for b in _working:
		(b as Button).disabled = level == null
	_title.text = "  " + String(level.name).capitalize() if level else ""
	if level == null:
		if root:
			set_status("The map can't draw this scene. Open a neighborhood with hilly ground, or make a new one.")
		return
	var id := level.get_instance_id()
	if not _built.has(id):
		_built[id] = LevelBuilder.plan_key(level)
	var options := LevelBuilder.fill_options(level)
	for k in _fill_boxes:
		_fill_boxes[k].set_pressed_no_signal(options[k])
	_hold_streets(true)
	_show_side()


## While the map is open the streets don't rebuild after every click.
func _hold_streets(on: bool) -> void:
	var net := StreetPlan.find_network(level) if level and is_instance_valid(level) else null
	if net:
		net.hold = on


## Called when the map is closed: builds what was drawn.
func leave() -> void:
	build_if_changed()
	_hold_streets(false)
	if level and is_instance_valid(level):
		_built.erase(level.get_instance_id())


# --- Building ----------------------------------------------------------------------------

func _save_options() -> void:
	if level == null:
		return
	var options := {}
	for k in _fill_boxes:
		options[k] = _fill_boxes[k].button_pressed
	level.set_meta(LevelBuilder.OPTIONS_META, options)
	_built[level.get_instance_id()] = 0
	EditorInterface.mark_scene_as_unsaved()


func needs_build() -> bool:
	return level != null and is_instance_valid(level) and level.is_inside_tree() \
		and _built.get(level.get_instance_id()) != LevelBuilder.plan_key(level)


## Builds right now, if the plan changed since the last time.
func build_if_changed() -> void:
	if needs_build() and not _building:
		_build_now()


func build() -> void:
	if level == null or _building:
		return
	_building = true
	_busy.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	_build_now()
	_building = false
	_busy.visible = false


func _build_now() -> void:
	var said := LevelBuilder.build(level)
	_hold_streets(is_visible_in_tree())
	_built[level.get_instance_id()] = LevelBuilder.plan_key(level)
	EditorInterface.mark_scene_as_unsaved()
	view.refresh()
	set_status(said)
	_save_picture(level)


## Saves the map as a picture next to the level (<level>_map.png), for the
## neighborhood picker.
func _save_picture(of: Node3D) -> void:
	var path := of.scene_file_path
	if not path.begins_with(LEVELS_DIR):
		return
	var shot := SubViewport.new()
	shot.size = Vector2i(960, 600)
	shot.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var paper := MapPaper.new()
	paper.pictures = pictures
	paper.level = of
	paper.tree_alpha = 0.8
	var behind := ColorRect.new()
	behind.color = Color(0.36, 0.47, 0.31)  # like the woods
	behind.size = shot.size
	shot.add_child(behind)
	shot.add_child(paper)
	add_child(shot)
	paper.refresh(false)
	# Close in on the streets.
	var box := LevelBuilder.play_area(of)
	if not paper.plan.lines.is_empty():
		box = paper.plan.lines[0].box
		for line in paper.plan.lines:
			box = box.merge(line.box)
		box = box.grow(34.0)
	var zoom := minf(shot.size.x / box.size.x, shot.size.y / box.size.y)
	paper.scale = Vector2(zoom, zoom)
	paper.position = Vector2(shot.size) * 0.5 - box.get_center() * zoom
	# Two looks: the first asks for any pictures still missing.
	for _look in 2:
		paper.queue_redraw()
		shot.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await pictures.finished()
	if is_instance_valid(of) and is_inside_tree():
		var img := shot.get_texture().get_image()
		if img and not img.is_empty():
			var out := path.get_basename() + "_map.png"
			img.save_png(out)
			EditorInterface.get_resource_filesystem().scan()
	shot.queue_free()
