class_name TravelScreen
extends CanvasLayer
## The screen in between neighborhoods. First "Where to ride?", with a card
## for every neighborhood (see Neighborhoods), then a loading screen with the
## place's picture while it gets ready.
##
## Game opens it: from the start screen, from the pause menu, and when you
## ride through a NeighborhoodGate. The world stands still behind it.

## The player picked somewhere to ride.
signal picked(path: String)
## The player went back without picking (or picked where they already are).
signal closed(ride: bool)

const TIPS := [
	"Hold the hop button to jump higher.",
	"Ride through a leaf pile and see what happens!",
	"Let go of the pedals to coast down a hill.",
	"Ride slowly and the squirrels won't run away.",
	"Neighbors wave back when you ride by.",
	"Hear \"CAR!!!\"? Move over to the side.",
	"Hold wheelie to ride on one wheel.",
	"Stop at home and ring your bell to get a job.",
	"Change the season any time in Settings.",
]
## Loading screens stay up at least this long, so they don't just flash by.
const MIN_SECONDS := 1.4

var _root: Control
var _chooser: Control
var _loading: Control
var _bar: RideBar
var _season: Button


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = KidTheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.modulate.a = 0.0
	add_child(_root)


func fade(to: float, seconds := 0.25) -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", to, seconds)
	await tw.finished


# The game underneath mustn't hear buttons pressed while this is up.
func _input(event: InputEvent) -> void:
	if _loading and not (event is InputEventMouseMotion):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _loading:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		closed.emit(false)
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- choosing

## Shows the cards. `here` is the neighborhood you're in now.
func choose(here: String, back_text: String, problem := "") -> void:
	if _loading:
		_loading.queue_free()
		_loading = null
	_chooser = Control.new()
	_chooser.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_chooser)
	var shade := ColorRect.new()
	shade.color = Color(0.16, 0.09, 0.04, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chooser.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	_chooser.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	var heading := KidTheme.make_heading("Where to ride?", 60)
	heading.add_theme_color_override("font_color", KidTheme.CREAM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	if problem != "":
		var oops := KidTheme.make_heading(problem, 28)
		oops.add_theme_color_override("font_color", KidTheme.PUMPKIN)
		oops.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(oops)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	# Room for a card to grow when it's picked, without being cut off.
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	center.add_child(pad)
	var places := Neighborhoods.all()
	var grid := GridContainer.new()
	grid.columns = clampi(places.size(), 1, 3)
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 26)
	pad.add_child(grid)
	var first: Button
	for place in places:
		var is_here: bool = place.path == here
		var card := _card(place, is_here)
		card.pressed.connect(func():
			if is_here:
				closed.emit(true)
			else:
				picked.emit(place.path))
		grid.add_child(card)
		# Start on somewhere new.
		if first == null or (first.get_meta("here") and not is_here):
			first = card

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	box.add_child(row)
	var back := KidTheme.make_button(back_text)
	back.pressed.connect(func(): closed.emit(false))
	row.add_child(back)
	_season = KidTheme.make_button("")
	_season.custom_minimum_size.x = 420
	_season.pressed.connect(_next_season)
	row.add_child(_season)
	_show_season()
	if first == null:
		first = back
	first.grab_focus.call_deferred()


func _card(place: Dictionary, is_here: bool) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(364, 372)
	card.set_meta("here", is_here)
	KidTheme.add_bounce(card)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	var picture := ScenicPicture.make(place)
	picture.custom_minimum_size.y = 200
	box.add_child(picture)
	var title := Label.new()
	title.text = place.title
	title.add_theme_font_size_override("font_size", 34)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var blurb := Label.new()
	blurb.text = "You are here" if is_here else place.blurb
	blurb.add_theme_font_size_override("font_size", 22)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.max_lines_visible = 3
	blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	blurb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(blurb)
	return card


func _next_season() -> void:
	var i := Season.ORDER.find(Game.season)
	Game.set_season(Season.ORDER[(i + 1) % Season.ORDER.size()])
	_show_season()


func _show_season() -> void:
	_season.text = "Season: " + Season.NAMES.get(Game.season, "Autumn")


# ---------------------------------------------------------------- loading

func show_loading(place: Dictionary, heading: String) -> void:
	if _chooser:
		_chooser.queue_free()
		_chooser = null
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_loading)
	var picture := ScenicPicture.make(place)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(picture)
	var shade := ColorRect.new()
	shade.color = Color(0.16, 0.09, 0.04, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	_add_line(box, heading, 36, KidTheme.CREAM)
	_add_line(box, place.title, 88, KidTheme.PUMPKIN)
	_add_line(box, place.blurb, 30, KidTheme.CREAM)
	_bar = RideBar.new()
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_bar)
	_add_line(box, TIPS.pick_random(), 28, KidTheme.CREAM)


func _add_line(box: Control, text: String, font_size: int, color: Color) -> void:
	if text == "":
		return
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", KidTheme.BARK)
	l.add_theme_constant_override("outline_size", maxi(8, font_size / 6))
	box.add_child(l)


## Loads a level a bit at a time while the little bike rides along.
## Returns null if it can't be loaded.
func load_level(path: String) -> PackedScene:
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return null
	var progress := []
	var time := 0.0
	while true:
		await get_tree().process_frame
		var delta := minf(get_process_delta_time(), 0.1)
		time += delta
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			return null
		var done := status == ResourceLoader.THREAD_LOAD_LOADED
		# The last bit of road is for putting the level together.
		var want := minf(0.85 if done else float(progress[0]) * 0.8, time / MIN_SECONDS)
		_bar.value = move_toward(_bar.value, want, delta * 1.5)
		if done and time >= MIN_SECONDS:
			return ResourceLoader.load_threaded_get(path) as PackedScene
	return null


## The bike reaches the flag.
func finish_bar() -> void:
	var tw := create_tween()
	tw.tween_property(_bar, "value", 1.0, 0.25)
	await tw.finished
