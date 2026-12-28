extends Node
## The player's choices and settings for the whole game (an autoload called
## "Game"). Everything here is saved in user://settings.cfg, next to the
## graphics quality, so it is the same the next time the game starts.
##
## * The bike and helmet colors and the mohawk, picked on the title screen.
##   Every BikePlayer with "Use Saved Look" on is painted with them.
## * The kind of bike: a single speed, or a 6 speed with two brakes.
## * Wind and season, sent to every Season node when a level loads.
## * Cars driving on the streets (on or off).
## * Sound volume and full screen.
##
## * How many jobs you've done (see scripts/quests/).
##
## * The neighborhood you last rode in, so the start screen opens there.
##
## It also takes you from one neighborhood to another (see travel_to and
## TravelScreen), and opens the pause menu (Esc on the keyboard, Start or Menu on a
## gamepad) in any level that isn't showing the title screen.

signal look_changed

const SETTINGS_PATH := "user://settings.cfg"
const TITLE_SCENE := "res://scenes/title_screen.tscn"

## Bike frame colors, in the order the picker shows them.
const BIKE_COLORS := [
	["Red", Color(0.88, 0.18, 0.16)],
	["Orange", Color(0.95, 0.47, 0.12)],
	["Yellow", Color(0.98, 0.80, 0.18)],
	["Lime", Color(0.55, 0.82, 0.22)],
	["Green", Color(0.16, 0.55, 0.30)],
	["Teal", Color(0.10, 0.62, 0.62)],
	["Blue", Color(0.16, 0.40, 0.88)],
	["Purple", Color(0.50, 0.26, 0.78)],
	["Pink", Color(0.96, 0.45, 0.70)],
	["Black", Color(0.10, 0.10, 0.12)],
]
## Helmet colors, in the order the picker shows them.
const HELMET_COLORS := [
	["Red", Color(0.85, 0.08, 0.08)],
	["Orange", Color(0.95, 0.45, 0.10)],
	["Yellow", Color(0.96, 0.78, 0.14)],
	["Green", Color(0.20, 0.65, 0.28)],
	["Sky", Color(0.35, 0.70, 0.95)],
	["Blue", Color(0.12, 0.30, 0.80)],
	["Purple", Color(0.55, 0.30, 0.85)],
	["Pink", Color(0.97, 0.55, 0.75)],
	["White", Color(0.93, 0.93, 0.93)],
	["Black", Color(0.08, 0.08, 0.09)],
]

var bike_color: int = 0
var helmet_color: int = 0
var mohawk: bool = true
## The player rides a 6 speed (gears, two brakes) instead of a single speed.
var six_speed: bool = false
var wind: bool = true
## Cars drive around the streets (Traffic nodes).
var cars: bool = true
## Rain showers now and then (see scripts/life/weather.gd).
var rain: bool = true
## Same numbers as Season.Kind: 0 summer, 1 autumn, 2 spring, 3 winter.
var season: int = 1
## 0 to 1.
var volume: float = 0.8
var fullscreen: bool = false
## The level you're riding in, or rode in last. The start screen shows it.
var neighborhood: String = Neighborhoods.DEFAULT

## Deliveries and pickups done, in every neighborhood together.
var jobs_done: int = 0

## True while the title screen's menu is up; the pause menu stays shut then.
var in_title_menu: bool = false

var _pause_menu: CanvasLayer
var _travel: TravelScreen
var _travel_busy := false  # loading, or closing
var _mouse_before: Input.MouseMode


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_setup_input()
	_apply_volume()
	_apply_fullscreen()
	get_tree().node_added.connect(_on_node_added)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or in_title_menu:
		return
	if _travel or (_pause_menu and is_instance_valid(_pause_menu)):
		return  # those handle their own closing
	get_viewport().set_input_as_handled()
	open_pause_menu()


# ---------------------------------------------------------------- the look

func bike_color_value() -> Color:
	return BIKE_COLORS[bike_color][1]


func helmet_color_value() -> Color:
	return HELMET_COLORS[helmet_color][1]


func set_bike_color(index: int) -> void:
	bike_color = clampi(index, 0, BIKE_COLORS.size() - 1)
	_look_updated()


func set_helmet_color(index: int) -> void:
	helmet_color = clampi(index, 0, HELMET_COLORS.size() - 1)
	_look_updated()


func set_mohawk(on: bool) -> void:
	mohawk = on
	_look_updated()


func set_six_speed(on: bool) -> void:
	six_speed = on
	_look_updated()


## Paints a BikePlayer with the saved colors, and makes it a single speed or
## a 6 speed. BikePlayer calls this itself.
func style_bike(bike: Node) -> void:
	if bike is BikePlayer:
		bike.six_speed = six_speed
	var animator := bike.get_node_or_null("Animator")
	if animator and animator.has_method("set_look"):
		animator.set_look(bike_color_value(), helmet_color_value(), mohawk)


## Counts a finished job.
func job_done() -> void:
	jobs_done += 1
	save()


func _look_updated() -> void:
	for bike in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		if bike is BikePlayer and bike.use_saved_look:
			style_bike(bike)
	look_changed.emit()
	save()


# ---------------------------------------------------------------- settings

func set_wind(on: bool) -> void:
	wind = on
	for node in get_tree().root.find_children("*", "Node", true, false):
		if node is Season:
			node.wind = wind
	save()


func set_cars(on: bool) -> void:
	cars = on
	for node in get_tree().root.find_children("*", "Node", true, false):
		if node is Traffic:
			node.set_enabled(cars)
	save()


func set_rain(on: bool) -> void:
	rain = on
	if not on:
		for node in get_tree().root.find_children("*", "Node3D", true, false):
			if node is Weather:
				node.stop()
	save()


func set_season(value: int) -> void:
	season = value if Season.NAMES.has(value) else Season.Kind.AUTUMN
	for node in get_tree().root.find_children("*", "Node", true, false):
		if node is Season:
			node.season = season
	save()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	save()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_fullscreen()
	save()


func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))


func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Steam runs the game full screen on a Steam Deck already.
	if Graphics.is_steam_deck():
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _on_node_added(node: Node) -> void:
	# Levels keep the season they were made with until the Season node is
	# ready, then get the player's wind and season.
	if node is Season:
		node.ready.connect(func():
			node.wind = wind
			node.season = season, CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- saving

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep the graphics quality saved by Graphics
	cfg.set_value("player", "bike_color", BIKE_COLORS[bike_color][0])
	cfg.set_value("player", "helmet_color", HELMET_COLORS[helmet_color][0])
	cfg.set_value("player", "mohawk", mohawk)
	cfg.set_value("player", "six_speed", six_speed)
	cfg.set_value("player", "jobs_done", jobs_done)
	cfg.set_value("world", "wind", wind)
	cfg.set_value("world", "cars", cars)
	cfg.set_value("world", "rain", rain)
	cfg.set_value("world", "season", Season.NAMES[season].to_lower())
	cfg.set_value("world", "neighborhood", neighborhood)
	cfg.set_value("sound", "volume", volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(SETTINGS_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	bike_color = _find_color(BIKE_COLORS, cfg.get_value("player", "bike_color", ""), 0)
	helmet_color = _find_color(HELMET_COLORS, cfg.get_value("player", "helmet_color", ""), 0)
	mohawk = bool(cfg.get_value("player", "mohawk", true))
	six_speed = bool(cfg.get_value("player", "six_speed", false))
	jobs_done = maxi(0, int(cfg.get_value("player", "jobs_done", 0)))
	wind = bool(cfg.get_value("world", "wind", true))
	cars = bool(cfg.get_value("world", "cars", true))
	rain = bool(cfg.get_value("world", "rain", true))
	season = Season.Kind.AUTUMN
	var saved := str(cfg.get_value("world", "season", "autumn"))
	for kind in Season.NAMES:
		if Season.NAMES[kind].to_lower() == saved:
			season = kind
	neighborhood = str(cfg.get_value("world", "neighborhood", Neighborhoods.DEFAULT))
	if not Neighborhoods.exists(neighborhood):
		neighborhood = Neighborhoods.DEFAULT
	volume = clampf(float(cfg.get_value("sound", "volume", 0.8)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))


# Colors are saved by name, so reordering or adding colors keeps old saves.
static func _find_color(list: Array, name: String, fallback: int) -> int:
	for i in list.size():
		if list[i][0] == name:
			return i
	return fallback


# ---------------------------------------------------------------- menus

func open_pause_menu() -> void:
	_pause_menu = preload("res://ui/pause_menu.gd").new()
	var sound := get_node_or_null("/root/Sound")
	if sound:
		sound.play_ui("pause")
	add_child(_pause_menu)


func _close_pause_menu() -> void:
	if _pause_menu and is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null


func go_to_title() -> void:
	neighborhood = here()
	travel_to(neighborhood, false, true)


# ---------------------------------------------------------------- neighborhoods

## The level being ridden now (or showing behind the start screen).
func here() -> String:
	var scene := get_tree().current_scene
	if scene and Neighborhoods.exists(scene.scene_file_path):
		return scene.scene_file_path
	return neighborhood


## Opens "Where to ride?". `gate` is the gate the player rode through, if
## they did.
func open_neighborhoods(gate: NeighborhoodGate = null) -> void:
	if _travel:
		return
	_close_pause_menu()
	_open_travel()
	_show_chooser(gate)
	_travel.fade(1.0)


## Riding through a gate: straight to where it goes, or pick a place.
func ride_out(gate: NeighborhoodGate) -> void:
	if _travel or not is_instance_valid(gate):
		return
	if gate.goes_to != "" and gate.goes_to != here() and Neighborhoods.exists(gate.goes_to):
		travel_to(gate.goes_to, true)
	else:
		open_neighborhoods(gate)


## Loads a neighborhood behind a loading screen and starts riding there.
## `through_gate`: come out at its gate instead of its usual start.
## `to_title`: show the start screen there instead of riding.
func travel_to(path: String, through_gate := false, to_title := false) -> void:
	if _travel_busy:
		return
	_travel_busy = true
	_close_pause_menu()
	_open_travel()
	var tree := get_tree()
	var from := here()
	var clock := _clock()
	_travel.show_loading(Neighborhoods.about(path), "Heading back to" if to_title else "Riding to")
	await _travel.fade(1.0)
	# Nothing to see behind the loading screen, so don't draw it.
	tree.root.disable_3d = true
	var packed: PackedScene = await _travel.load_level(path)
	if packed == null or not packed.can_instantiate():
		tree.root.disable_3d = false
		_travel_busy = false
		_show_chooser(null, "Oops! %s wouldn't open." % Neighborhoods.about(path).title)
		return
	if tree.current_scene:
		tree.unload_current_scene()
	neighborhood = path
	save()
	var scene: Node = load(TITLE_SCENE).instantiate() if to_title else packed.instantiate()
	var bike: BikePlayer
	if not to_title:
		bike = Neighborhoods.bike_in(scene)
		bike.controls_enabled = false
	tree.root.add_child(scene)
	tree.current_scene = scene
	if clock >= 0.0 and not to_title:
		_set_clock(clock)
	# Let the new place settle and draw a few times while it's still covered.
	tree.root.disable_3d = false
	tree.paused = false
	for i in 3:
		await tree.physics_frame
	if bike and through_gate:
		_come_in_by_gate(scene, bike, from)
	await _travel.finish_bar()
	if bike:
		bike.controls_enabled = true
	await _travel.fade(0.0, 0.4)
	_travel.queue_free()
	_travel = null
	_travel_busy = false
	if not to_title:
		_take_photo(path)


func _open_travel() -> void:
	get_tree().paused = true
	if _travel:
		return
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_travel = TravelScreen.new()
	add_child(_travel)
	_travel.picked.connect(func(path: String): travel_to(path, _travel.has_meta("gate")))
	_travel.closed.connect(_stay)


func _show_chooser(gate: NeighborhoodGate, problem := "") -> void:
	if gate:
		_travel.set_meta("gate", gate)
	_travel.choose(here(), "Back" if in_title_menu else "Keep Riding", problem)


# Closed without going anywhere.
func _stay(ride: bool) -> void:
	if _travel_busy:
		return
	_travel_busy = true
	var gate = _travel.get_meta("gate") if _travel.has_meta("gate") else null
	if is_instance_valid(gate):
		# Turn around at the gate, or the bike would roll right through.
		var bike := Neighborhoods.bike_in(get_tree().current_scene)
		bike.place(gate.way_in())
	if not in_title_menu:
		Input.mouse_mode = _mouse_before
	get_tree().paused = false
	await _travel.fade(0.0)
	_travel.queue_free()
	_travel = null
	_travel_busy = false
	var scene := get_tree().current_scene
	if in_title_menu and scene.has_method("neighborhoods_closed"):
		scene.neighborhoods_closed(ride)


# Comes out of the gate that leads back to where you came from, or one that
# leads anywhere. Without one, the bike stays at the level's start.
func _come_in_by_gate(scene: Node, bike: BikePlayer, from: String) -> void:
	var best: NeighborhoodGate
	for n in scene.find_children("*", "Node3D", true, false):
		if n is NeighborhoodGate and (n.goes_to == from or (n.goes_to == "" and best == null)):
			best = n
	if best:
		bike.place(best.way_in())


# The time of day carries on in the next neighborhood. -1: no DayNight.
func _clock() -> float:
	if in_title_menu:
		return -1.0
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n is DayNight:
			return n.time
	return -1.0


func _set_clock(time: float) -> void:
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n is DayNight:
			n.time = time


# The first ride somewhere without a picture takes a photo for its card.
func _take_photo(path: String) -> void:
	if DisplayServer.get_name() == "headless" or Neighborhoods.about(path).picture != null:
		return
	await get_tree().create_timer(1.0).timeout
	if _travel or get_tree().paused or here() != path:
		return
	get_tree().call_group("gear_badge", "hide_for_photo", true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	get_tree().call_group("gear_badge", "hide_for_photo", false)
	if img == null:
		return
	img.convert(Image.FORMAT_RGB8)
	img.resize(960, 960 * img.get_height() / img.get_width(), Image.INTERPOLATE_BILINEAR)
	DirAccess.make_dir_recursive_absolute(Neighborhoods.PHOTO_DIR)
	img.save_jpg(Neighborhoods.photo_path(path), 0.85)


# Menus work with a mouse, the keyboard and a gamepad (D-pad or left stick
# to move, A to choose, B to go back, Start to pause).
func _setup_input() -> void:
	if not InputMap.has_action("pause"):
		InputMap.add_action("pause")
		var esc := InputEventKey.new()
		esc.physical_keycode = KEY_ESCAPE
		InputMap.action_add_event("pause", esc)
		var start := InputEventJoypadButton.new()
		start.button_index = JOY_BUTTON_START
		InputMap.action_add_event("pause", start)
	var stick := {
		"ui_left": [JOY_AXIS_LEFT_X, -1.0], "ui_right": [JOY_AXIS_LEFT_X, 1.0],
		"ui_up": [JOY_AXIS_LEFT_Y, -1.0], "ui_down": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for action in stick:
		var motion := InputEventJoypadMotion.new()
		motion.axis = stick[action][0]
		motion.axis_value = stick[action][1]
		if not InputMap.action_has_event(action, motion):
			InputMap.action_add_event(action, motion)
	_ensure_button("ui_accept", JOY_BUTTON_A)
	_ensure_button("ui_cancel", JOY_BUTTON_B)


func _ensure_button(action: StringName, button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	if not InputMap.action_has_event(action, press):
		InputMap.action_add_event(action, press)
