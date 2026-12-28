class_name QuestHud
extends CanvasLayer
## What you see of the jobs while riding: the little round map, the line that
## says what to do, the card that offers a job, and the big map (M on the
## keyboard, D-pad up or the View button on a gamepad), which stops the game
## while it's open. Made by Quests.

var quests: Quests

var _root: Control
var _small: StreetMapView
var _goal: PanelContainer
var _goal_text: Label
var _goal_address: Label
var _goal_picture: TextureRect
var _offer: PanelContainer
var _offer_text: Label
var _offer_address: Label
var _offer_key: Label
var _offer_picture: TextureRect
var _said: VBoxContainer
var _said_text: Label
var _said_more: Label
var _said_tween: Tween
var _big: Control
var _photo: SubViewport
var _photo_of: PackedScene
var _gamepad := false
var _hidden_for_photo := false
var _hint_left := 9.0  # how long "Ride home for a job" stays up
var _mouse_before: Input.MouseMode


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Hides with the gear display while Game takes a neighborhood's picture.
	add_to_group("gear_badge")
	_gamepad = Graphics.is_steam_deck() or not Input.get_connected_joypads().is_empty()
	_setup_input()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = KidTheme.get_theme()
	add_child(_root)
	_make_photo_studio()
	_make_small_map()
	_make_goal()
	_make_offer()
	_make_said()
	quests.changed.connect(_refresh)
	_refresh()
	visible = false


func hide_for_photo(on: bool) -> void:
	_hidden_for_photo = on
	visible = not on and _riding()


func _riding() -> bool:
	return is_instance_valid(quests.player) and quests.player.controls_enabled


func _process(delta: float) -> void:
	visible = _riding() and not _hidden_for_photo
	if not visible or get_tree().paused:
		return
	if quests.state == Quests.State.FREE:
		_hint_left -= delta
	_goal.visible = quests.on_a_job() or (quests.state == Quests.State.FREE and _hint_left > 0.0 and not quests.at_home())


# --- Input --------------------------------------------------------------------------

func _setup_input() -> void:
	if InputMap.has_action("open_map"):
		return
	InputMap.add_action("open_map")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	InputMap.action_add_event("open_map", key)
	for button in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_BACK]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = button
		InputMap.action_add_event("open_map", pad)


func _input(event: InputEvent) -> void:
	var was := _gamepad
	if event is InputEventKey:
		_gamepad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_gamepad = true
	if was != _gamepad:
		_name_keys()
	if _big != null:
		# The map is on top of everything: these close it, nothing else happens.
		if event.is_action_pressed("open_map") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			close_map()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_map") and visible and not get_tree().paused:
		open_map()
		get_viewport().set_input_as_handled()


func _name_keys() -> void:
	_offer_key.text = "Ring your bell (%s) to say yes" % ("Y" if _gamepad else "E")


# --- The big map ----------------------------------------------------------------------

func open_map() -> void:
	if _big != null:
		return
	get_tree().paused = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_big = Control.new()
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_small.visible = false
	_goal.visible = false
	_root.add_child(_big)
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.06, 0.03, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var title := KidTheme.make_heading(Neighborhoods.about(Game.here()).title, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var view := StreetMapView.new()
	view.quests = quests
	view.small = false
	view.custom_minimum_size = Vector2(900, 510)
	box.add_child(view)
	var goal := _label(quests.goal_text(), 26)
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(goal)
	var back := KidTheme.make_button("Back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close_map)
	box.add_child(back)
	back.grab_focus.call_deferred()


func close_map() -> void:
	if _big == null:
		return
	_big.queue_free()
	_big = null
	_small.visible = true
	get_tree().paused = false
	Input.mouse_mode = _mouse_before


# --- What's on the screen --------------------------------------------------------------

func _refresh() -> void:
	_offer.visible = quests.state == Quests.State.OFFER
	if quests.job != null:
		_take_photo(quests.job.model)
	if quests.state == Quests.State.OFFER:
		_offer_text.text = quests.offer_text()
		_offer_address.text = _address() if quests.job.kind != Quest.Kind.ROUND else ""
		_offer_address.visible = _offer_address.text != ""
		_hint_left = 0.0  # they know now
	_goal_text.text = quests.goal_text()
	_goal_address.text = _address()
	_goal_address.visible = _goal_address.text != ""
	_goal_picture.visible = quests.on_a_job()


## Where to go, like "14 Maple Way".
func _address() -> String:
	if quests.steps.is_empty() or quests.steps[0].address == quests.book.home:
		return ""
	return quests.steps[0].address.text


## Words from the neighbor, for a few seconds.
func say(words: String, more := "") -> void:
	_said_text.text = "\"%s\"" % words
	_said_more.text = more
	_said_more.visible = more != ""
	if _said_tween != null:
		_said_tween.kill()
	_said.modulate.a = 0.0
	_said.visible = true
	_said_tween = create_tween()
	_said_tween.tween_property(_said, "modulate:a", 1.0, 0.2)
	_said_tween.tween_interval(3.4)
	_said_tween.tween_property(_said, "modulate:a", 0.0, 0.4)
	_said_tween.tween_callback(func(): _said.visible = false)


func _make_small_map() -> void:
	_small = StreetMapView.new()
	_small.quests = quests
	_small.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_small.offset_left = 28
	_small.offset_right = 248
	_small.offset_top = -248
	_small.offset_bottom = -28
	_root.add_child(_small)


func _make_goal() -> void:
	_goal = _card(12)
	_centered(_goal, 18)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_goal.add_child(row)
	_goal_picture = _picture(64)
	row.add_child(_goal_picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	row.add_child(words)
	_goal_text = _label("", 30)
	words.add_child(_goal_text)
	_goal_address = _label("", 21, KidTheme.PUMPKIN_DARK)
	words.add_child(_goal_address)


func _make_offer() -> void:
	_offer = _card(22)
	_centered(_offer, 24)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_offer.add_child(row)
	_offer_picture = _picture(150)
	row.add_child(_offer_picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 4)
	row.add_child(words)
	_offer_text = _label("", 30)
	_offer_text.custom_minimum_size.x = 520
	_offer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_offer_text)
	_offer_address = _label("", 22, KidTheme.PUMPKIN_DARK)
	words.add_child(_offer_address)
	_offer_key = _label("", 28, KidTheme.LEAF_RED)
	words.add_child(_offer_key)
	words.add_child(_label("or just ride away", 20))
	_name_keys()


func _make_said() -> void:
	_said = VBoxContainer.new()
	_said.visible = false
	_centered(_said, 130)
	_said_text = _label("", 40, KidTheme.CREAM)
	_said_more = _label("", 34, Color("ffd34d"))
	for l in [_said_text, _said_more]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", KidTheme.BARK)
		l.add_theme_constant_override("outline_size", 12)
		_said.add_child(l)


## Keeps something in the middle at the top of the screen, whatever its size.
func _centered(what: Control, top: float) -> void:
	var row := CenterContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = top
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	what.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(what)


func _card(margin: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = KidTheme.get_theme().get_stylebox("panel", "PanelContainer").duplicate()
	box.set_content_margin_all(margin)
	box.content_margin_left = margin + 10
	box.content_margin_right = margin + 14
	p.add_theme_stylebox_override("panel", box)
	return p


func _label(text: String, size: int, color := KidTheme.BARK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# --- Pictures of the things to carry ----------------------------------------------------

func _picture(size: int) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = _photo.get_texture()
	return t


## A tiny world of its own with a camera in it.
func _make_photo_studio() -> void:
	_photo = SubViewport.new()
	_photo.size = Vector2i(300, 300)
	_photo.own_world_3d = true
	_photo.transparent_bg = true
	_photo.msaa_3d = Viewport.MSAA_4X
	_photo.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_photo)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 0.9)
	env.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = env
	_photo.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	_photo.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.name = "Camera"
	_photo.add_child(cam)


func _take_photo(of: PackedScene) -> void:
	if of == null or of == _photo_of:
		return
	_photo_of = of
	var old := _photo.get_node_or_null("Thing")
	if old != null:
		old.free()
	var thing := of.instantiate() as Node3D
	thing.name = "Thing"
	_photo.add_child(thing)
	var box := AABB()
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false) + ([thing] if thing is MeshInstance3D else []):
		var b := mi.global_transform * mi.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var cam := _photo.get_node("Camera") as Camera3D
	cam.size = box.size.length() * 0.95
	cam.look_at_from_position(box.get_center() + Vector3(0.7, 0.7, 1.2), box.get_center())
	_photo.render_target_update_mode = SubViewport.UPDATE_ONCE
