@tool
extends ScrollContainer
## The "Builder" panel: tools, a picture palette of props, and options.

const Catalog := preload("catalog.gd")

signal mode_changed(mode: int)
signal selection_changed(entry: Dictionary)
signal rotate_pressed(direction: int)
signal new_level_requested(level_name: String)
signal make_props_requested
signal add_terrain_requested
signal rebuild_streets_requested
signal dress_yards_requested

enum Mode { OFF, PLACE, PAINT, ERASE, RAISE, LOWER, SMOOTH, FLATTEN, STREET }

const MODE_INFO := [
	["Select", "Normal Godot editing. The builder does nothing."],
	["Place", "Click to put down one piece."],
	["Paint", "Hold the mouse and drag to paint lots of pieces."],
	["Erase", "Click or drag over pieces to remove them."],
	["Raise", "Drag over the ground to build hills."],
	["Lower", "Drag over the ground to dig dips and valleys."],
	["Smooth", "Drag over bumpy ground to smooth it out."],
	["Flatten", "Drag to make the ground level with where you started."],
	["Street", "Click points on the ground to draw a curvy street. Double-click or press Enter to finish, Backspace takes back a point. Start or end on another street to join them."],
]
const FIRST_HILL_MODE := 4
const SNAP_STEPS := [0.0, 0.5, 1.0, 2.0, 4.0]
const THUMB_SIZE := 96

var entries: Array = []
var _filtered: Array = []
var _thumbs: Dictionary = {}  # path -> Texture2D
var _thumb_queue: Array = []
var _thumb_busy := false

var _mode_buttons: Array[Button] = []
var _category: OptionButton
var _list: ItemList
var _snap: OptionButton
var _spacing: SpinBox
var _mix: CheckBox
var _random_pick: CheckBox
var _brush: SpinBox
var _strength: SpinBox
var _culdesac: CheckBox
var _unfinished: CheckBox
var _status: Label
var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
var _thumb_viewport: SubViewport
var _thumb_camera: Camera3D
var _thumb_holder: Node3D


## Everything in the panel lives in this box, inside a scroll area, so the
## whole panel scrolls on small screens (like a Steam Deck).
var _box: VBoxContainer


func _init() -> void:
	name = "Builder"
	custom_minimum_size = Vector2(220, 0)
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	follow_focus = true
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	_build_ui()


func _build_ui() -> void:
	var title := Label.new()
	title.text = "Neighborhood Builder"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)

	# Tool buttons
	var tools := GridContainer.new()
	tools.columns = 2
	var group := ButtonGroup.new()
	var hill_tools := GridContainer.new()
	hill_tools.columns = 2
	for i in MODE_INFO.size():
		var b := Button.new()
		b.text = MODE_INFO[i][0]
		b.tooltip_text = MODE_INFO[i][1]
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_mode_button.bind(i))
		(hill_tools if i >= FIRST_HILL_MODE and i != Mode.STREET else tools).add_child(b)
		_mode_buttons.append(b)
	_mode_buttons[0].button_pressed = true
	_box.add_child(tools)

	# Group filter
	_category = OptionButton.new()
	_category.add_item("Everything")
	for c in Catalog.CATEGORIES:
		_category.add_item(c)
	_category.item_selected.connect(func(_i): _apply_filter())
	_box.add_child(_category)

	# Palette
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Tall enough to show a few rows; the list scrolls by itself, and the
	# panel scrolls around it when the screen is small.
	var ui_scale := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	_list.custom_minimum_size = Vector2(0, 280 * ui_scale)
	_list.max_columns = 0
	_list.same_column_width = true
	_list.icon_mode = ItemList.ICON_MODE_TOP
	_list.fixed_icon_size = Vector2i(THUMB_SIZE, THUMB_SIZE)
	_list.fixed_column_width = THUMB_SIZE + 12
	_list.item_selected.connect(_on_item_selected)
	_box.add_child(_list)

	# Turn buttons
	var turn := HBoxContainer.new()
	var left := Button.new()
	left.text = "Turn left (R)"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.pressed.connect(func(): rotate_pressed.emit(1))
	var right := Button.new()
	right.text = "Turn right"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.pressed.connect(func(): rotate_pressed.emit(-1))
	turn.add_child(left)
	turn.add_child(right)
	_box.add_child(turn)

	# Options
	var grid := GridContainer.new()
	grid.columns = 2
	var snap_label := Label.new()
	snap_label.text = "Snap"
	snap_label.tooltip_text = "Grid for everything except roads. Roads always use the 4 m road grid."
	grid.add_child(snap_label)
	_snap = OptionButton.new()
	for s in SNAP_STEPS:
		_snap.add_item("Off" if s == 0.0 else "%s m" % s)
	_snap.select(2)
	_snap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_snap)
	var spacing_label := Label.new()
	spacing_label.text = "Spacing"
	spacing_label.tooltip_text = "How far apart painted pieces are."
	grid.add_child(spacing_label)
	_spacing = SpinBox.new()
	_spacing.min_value = 0.5
	_spacing.max_value = 30.0
	_spacing.step = 0.5
	_spacing.value = 4.0
	_spacing.suffix = "m"
	_spacing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_spacing)
	_box.add_child(grid)

	_mix = CheckBox.new()
	_mix.text = "Mix it up"
	_mix.tooltip_text = "When painting, each piece gets a random turn and a slightly different size. Not used for roads or houses."
	_mix.button_pressed = true
	_box.add_child(_mix)
	_random_pick = CheckBox.new()
	_random_pick.text = "Random from group"
	_random_pick.tooltip_text = "When painting trees, plants or props, pick a random one from the same group each time."
	_box.add_child(_random_pick)

	var keys := Label.new()
	keys.text = "In the 3D view: R turns, Shift+R turns back, Esc stops. Ctrl+Z undoes."
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.modulate = Color(1, 1, 1, 0.7)
	_box.add_child(keys)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_status)

	_box.add_child(HSeparator.new())

	var hills_label := Label.new()
	hills_label.text = "Hills"
	hills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(hills_label)
	_box.add_child(hill_tools)
	var hill_grid := GridContainer.new()
	hill_grid.columns = 2
	var brush_label := Label.new()
	brush_label.text = "Brush size"
	hill_grid.add_child(brush_label)
	_brush = SpinBox.new()
	_brush.min_value = 2.0
	_brush.max_value = 60.0
	_brush.step = 1.0
	_brush.value = 10.0
	_brush.suffix = "m"
	_brush.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hill_grid.add_child(_brush)
	var strength_label := Label.new()
	strength_label.text = "Strength"
	strength_label.tooltip_text = "How fast Raise and Lower change the ground."
	hill_grid.add_child(strength_label)
	_strength = SpinBox.new()
	_strength.min_value = 0.05
	_strength.max_value = 3.0
	_strength.step = 0.05
	_strength.value = 0.3
	_strength.suffix = "m"
	_strength.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hill_grid.add_child(_strength)
	_box.add_child(hill_grid)
	var hilly_btn := Button.new()
	hilly_btn.text = "Make this level's ground hilly"
	hilly_btn.tooltip_text = "Swaps flat ground for ground you can shape. New neighborhoods already have it."
	hilly_btn.pressed.connect(func(): add_terrain_requested.emit())
	_box.add_child(hilly_btn)

	_box.add_child(HSeparator.new())

	var streets_label := Label.new()
	streets_label.text = "Streets"
	streets_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(streets_label)
	_culdesac = CheckBox.new()
	_culdesac.text = "End new streets in a cul-de-sac"
	_culdesac.tooltip_text = "A street you draw ends in a round turnaround, unless you finish it on another street."
	_culdesac.button_pressed = true
	_box.add_child(_culdesac)
	_unfinished = CheckBox.new()
	_unfinished.text = "...or the paving stops (still being built)"
	_unfinished.tooltip_text = "A street you draw stops in a straight line where the paving isn't finished, and a dirt road (gravel, curbs, no asphalt yet) carries on from it. Drag the dirt road's points to move it. Wins over the cul-de-sac box."
	_box.add_child(_unfinished)
	var rebuild_btn := Button.new()
	rebuild_btn.text = "Rebuild streets"
	rebuild_btn.tooltip_text = "Builds the streets again (they rebuild by themselves a moment after you change one, unless Auto Rebuild is off on the Streets node)."
	rebuild_btn.pressed.connect(func(): rebuild_streets_requested.emit())
	_box.add_child(rebuild_btn)
	var dress_btn := Button.new()
	dress_btn.text = "Dress the yards"
	dress_btn.tooltip_text = "Fills in the little things that make it look lived in: mulch around trees, flower beds and bushes, fall leaves along the curbs, and kids' bikes, toys and chalk drawings. Press it again after moving houses or streets (it replaces what it made last time)."
	dress_btn.pressed.connect(func(): dress_yards_requested.emit())
	_box.add_child(dress_btn)

	_box.add_child(HSeparator.new())

	var new_btn := Button.new()
	new_btn.text = "New neighborhood..."
	new_btn.tooltip_text = "Makes a new level with grass, sky, sun and the bike, ready to build in."
	new_btn.pressed.connect(_ask_level_name)
	_box.add_child(new_btn)

	var make_btn := Button.new()
	make_btn.text = "Add new models from assets/"
	make_btn.tooltip_text = "For every .glb in assets/ that isn't in the palette yet, make a prop scene (sits on the ground, has collision)."
	make_btn.pressed.connect(func(): make_props_requested.emit())
	_box.add_child(make_btn)

	var refresh := Button.new()
	refresh.text = "Refresh palette"
	refresh.pressed.connect(refresh_catalog)
	_box.add_child(refresh)

	# Name dialog for new levels
	_name_dialog = ConfirmationDialog.new()
	_name_dialog.title = "New neighborhood"
	_name_dialog.ok_button_text = "Make it"
	var box := VBoxContainer.new()
	var prompt := Label.new()
	prompt.text = "What should this neighborhood be called?"
	box.add_child(prompt)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "maple_street"
	box.add_child(_name_edit)
	_name_dialog.add_child(box)
	_name_dialog.register_text_enter(_name_edit)
	_name_dialog.confirmed.connect(func(): new_level_requested.emit(_name_edit.text))
	_box.add_child(_name_dialog)

	# Off-screen 3D view used to take palette pictures
	_thumb_viewport = SubViewport.new()
	_thumb_viewport.size = Vector2i(THUMB_SIZE * 2, THUMB_SIZE * 2)
	_thumb_viewport.own_world_3d = true
	_thumb_viewport.transparent_bg = true
	_thumb_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_thumb_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	_thumb_viewport.add_child(sun)
	_thumb_camera = Camera3D.new()
	_thumb_camera.fov = 35.0
	_thumb_viewport.add_child(_thumb_camera)
	_thumb_holder = Node3D.new()
	_thumb_viewport.add_child(_thumb_holder)
	_box.add_child(_thumb_viewport)


# --- Public -----------------------------------------------------------------

func get_mode() -> int:
	for i in _mode_buttons.size():
		if _mode_buttons[i].button_pressed:
			return i
	return Mode.OFF


func set_mode(mode: int) -> void:
	_mode_buttons[mode].button_pressed = true
	_on_mode_button(mode)


func snap_step() -> float:
	return SNAP_STEPS[_snap.selected]


func end_in_culdesac() -> bool:
	return _culdesac.button_pressed


func end_unfinished() -> bool:
	return _unfinished.button_pressed


func paint_spacing() -> float:
	return _spacing.value


func mix_it_up() -> bool:
	return _mix.button_pressed


func random_pick() -> bool:
	return _random_pick.button_pressed


func brush_size() -> float:
	return _brush.value


func brush_strength() -> float:
	return _strength.value


static func is_hill_mode(mode: int) -> bool:
	return mode >= FIRST_HILL_MODE


func set_status(text: String) -> void:
	_status.text = text


func status_text() -> String:
	return _status.text


func selected_entry() -> Dictionary:
	var sel := _list.get_selected_items()
	if sel.is_empty():
		return {}
	return _filtered[sel[0]]


func entries_in_category(category: String) -> Array:
	return entries.filter(func(e): return e.category == category)


func refresh_catalog() -> void:
	var previous: String = selected_entry().get("path", "")
	entries = Catalog.scan()
	_apply_filter()
	for i in _filtered.size():
		if _filtered[i].path == previous:
			_list.select(i)
	for e in entries:
		if not _thumbs.has(e.path) and not e.path in _thumb_queue:
			_thumb_queue.append(e.path)
	_process_thumb_queue()
	set_status("%d pieces in the palette." % entries.size())


# --- Internals --------------------------------------------------------------

func _on_mode_button(mode: int) -> void:
	mode_changed.emit(mode)
	if mode in [Mode.PLACE, Mode.PAINT] and selected_entry().is_empty():
		set_status("Now click a picture in the list to choose what to %s." % MODE_INFO[mode][0].to_lower())
	else:
		set_status(MODE_INFO[mode][1])


func _on_item_selected(_index: int) -> void:
	var entry := selected_entry()
	selection_changed.emit(entry)
	if not get_mode() in [Mode.PLACE, Mode.PAINT]:
		set_mode(Mode.PLACE)
	set_status("%s: %s" % [entry.label, MODE_INFO[get_mode()][1]])


func _apply_filter() -> void:
	var cat_index := _category.selected
	_filtered = entries if cat_index <= 0 else entries_in_category(Catalog.CATEGORIES[cat_index - 1])
	_list.clear()
	for e in _filtered:
		var idx := _list.add_item(e.label, _thumbs.get(e.path, null))
		_list.set_item_tooltip(idx, "%s (%s)\n%s" % [e.label, e.category, e.path])
		_list.set_item_metadata(idx, e.path)


func _ask_level_name() -> void:
	_name_edit.text = ""
	_name_dialog.popup_centered(Vector2i(320, 100))
	_name_edit.grab_focus()


func _process_thumb_queue() -> void:
	if _thumb_busy or not is_inside_tree():
		return
	_thumb_busy = true
	while not _thumb_queue.is_empty() and is_inside_tree():
		var path: String = _thumb_queue.pop_front()
		var tex := await _render_thumb(path)
		if tex == null:
			continue
		_thumbs[path] = tex
		for i in _list.item_count:
			if _list.get_item_metadata(i) == path:
				_list.set_item_icon(i, tex)
	_thumb_busy = false


func _render_thumb(path: String) -> Texture2D:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate()
	_thumb_holder.add_child(inst)
	var box := Catalog.compute_aabb(inst)
	var center := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.25)
	var dist := radius / sin(deg_to_rad(_thumb_camera.fov * 0.5)) * 1.05
	_thumb_camera.position = center + Vector3(1.0, 0.75, 1.2).normalized() * dist
	_thumb_camera.look_at(center)
	_thumb_camera.near = maxf(0.05, dist - radius * 2.0)
	_thumb_camera.far = dist + radius * 2.0
	_thumb_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var tex: Texture2D = null
	if is_inside_tree():
		var img := _thumb_viewport.get_texture().get_image()
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	inst.queue_free()
	return tex
