extends Node
## The player's choices and settings for the whole game (an autoload called
## "Game"). Everything here is saved in user://settings.cfg, next to the
## graphics quality, so it is the same the next time the game starts.
##
## * The bike and helmet colors and the mohawk, picked on the title screen.
##   Every BikePlayer with "Use Saved Look" on is painted with them.
## * Wind and season, sent to every Season node when a level loads.
## * Cars driving on the streets (on or off).
## * Sound volume and full screen.
##
## It also opens the pause menu (Esc on the keyboard, Start or Menu on a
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
var wind: bool = true
## Cars drive around the streets (Traffic nodes).
var cars: bool = true
## Same numbers as Season.Kind: 0 summer, 1 autumn, 2 spring, 3 winter.
var season: int = 1
## 0 to 1.
var volume: float = 0.8
var fullscreen: bool = false

## True while the title screen's menu is up; the pause menu stays shut then.
var in_title_menu: bool = false

var _pause_menu: CanvasLayer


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
	if _pause_menu and is_instance_valid(_pause_menu):
		return  # the pause menu handles its own closing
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


## Paints a BikePlayer with the saved colors. BikePlayer calls this itself.
func style_bike(bike: Node) -> void:
	var animator := bike.get_node_or_null("Animator")
	if animator and animator.has_method("set_look"):
		animator.set_look(bike_color_value(), helmet_color_value(), mohawk)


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
	cfg.set_value("world", "wind", wind)
	cfg.set_value("world", "cars", cars)
	cfg.set_value("world", "season", Season.NAMES[season].to_lower())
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
	wind = bool(cfg.get_value("world", "wind", true))
	cars = bool(cfg.get_value("world", "cars", true))
	season = Season.Kind.AUTUMN
	var saved := str(cfg.get_value("world", "season", "autumn"))
	for kind in Season.NAMES:
		if Season.NAMES[kind].to_lower() == saved:
			season = kind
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


func go_to_title() -> void:
	get_tree().paused = false
	if _pause_menu and is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	get_tree().change_scene_to_file(TITLE_SCENE)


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
