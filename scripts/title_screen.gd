extends Node3D
## The start screen. The neighborhood you last rode in plays behind the menu (wind, falling
## leaves, the day going by) with the player's bike parked in the road.
##
## * Ride!     the camera swoops down behind the bike and you ride off.
## * Neighborhoods  pick somewhere else to ride (see TravelScreen).
## * My Bike   pick bike and helmet colors; the parked bike changes as you pick.
## * Settings  graphics quality, windy trees, season, sound, full screen.
## * Quit      (hidden on Steam Deck, where Steam has its own quit).
##
## Works with a mouse, keyboard (arrows + Enter, Esc to go back) and gamepad
## (D-pad/left stick + A, B to go back).

## Where the camera sits for the main menu, in the bike's own space
## (x right, y up, -z is the way the bike faces), and the point it looks at.
@export var menu_camera_offset := Vector3(-1.4, 1.2, -3.9)
@export var menu_look_offset := Vector3(1.45, 0.95, -0.3)
## Closer shot for the bike picker, from the bike's other side.
@export var bike_camera_offset := Vector3(2.7, 1.2, -0.9)
@export var bike_look_offset := Vector3(-0.4, 0.75, 1.75)
## How far the camera drifts back and forth while you wait, in meters.
@export var drift := 0.25
## How long the swoop down behind the bike takes when you press Ride.
@export var ride_swoop_seconds := 1.4

var bike: BikePlayer
@onready var camera: Camera3D = $Camera

var _ui: Control
var _logo: Control
var _menu: VBoxContainer
var _bike_panel: BikePanel
var _settings: SettingsPanel
var _hint: Label
var _ride_button: Button
var _places_button: Button
var _bike_button: Button
var _settings_button: Button
var _shot := 0.0  # 0 = menu shot, 1 = bike picker shot
var _shot_tween: Tween
var _time := 0.0
var _riding := false


func _ready() -> void:
	Game.in_title_menu = true
	var level := load(Game.neighborhood) as PackedScene
	if level == null:
		level = load(Neighborhoods.DEFAULT)
	var street := level.instantiate()
	street.name = "Street"
	bike = Neighborhoods.bike_in(street)
	bike.controls_enabled = false
	add_child(street)
	move_child(street, 0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.make_current()
	_build_ui()
	_update_camera(0.0)
	_ride_button.grab_focus()


func _exit_tree() -> void:
	Game.in_title_menu = false


func _process(delta: float) -> void:
	if _riding:
		return
	_time += delta
	_update_camera(delta)


func _update_camera(_delta: float) -> void:
	var cam := menu_camera_offset.lerp(bike_camera_offset, _shot)
	var look := menu_look_offset.lerp(bike_look_offset, _shot)
	# A slow sway, like someone holding the camera and breathing.
	cam += Vector3(sin(_time * 0.21), sin(_time * 0.33) * 0.3, cos(_time * 0.17) * 0.5) * drift
	var xf := bike.global_transform
	camera.global_position = xf * cam
	camera.look_at(xf * look, Vector3.UP)


# ---------------------------------------------------------------- menu

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = KidTheme.get_theme()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)

	# A soft shade on the left so the menu reads against the street.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.12, 0.07, 0.03, 0.55))
	grad.set_color(1, Color(0.12, 0.07, 0.03, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 4
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 760
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)

	_logo = _make_logo()
	_ui.add_child(_logo)

	var column := MarginContainer.new()
	column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	column.add_theme_constant_override("margin_left", 64)
	column.add_theme_constant_override("margin_top", 262)
	column.add_theme_constant_override("margin_bottom", 70)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(column)
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.custom_minimum_size = Vector2(560, 0)
	column.add_child(stack)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	stack.add_child(_menu)
	_ride_button = KidTheme.make_button("Ride!")
	_ride_button.add_theme_font_size_override("font_size", 52)
	_ride_button.custom_minimum_size = Vector2(340, 96)
	_ride_button.pressed.connect(_ride)
	_menu.add_child(_ride_button)
	_places_button = _add_menu_button("Neighborhoods", _open_neighborhoods)
	_bike_button = _add_menu_button("My Bike", _open_bike)
	_settings_button = _add_menu_button("Settings", _open_settings)
	if not Graphics.is_steam_deck():
		_add_menu_button("Quit", func(): get_tree().quit())

	# The pickers get the whole left side; the logo steps aside for them.
	var cards := MarginContainer.new()
	cards.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	cards.add_theme_constant_override("margin_left", 48)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(cards)
	var cards_center := CenterContainer.new()
	cards_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.add_child(cards_center)
	_bike_panel = BikePanel.new()
	_bike_panel.visible = false
	_bike_panel.back_pressed.connect(_back_to_menu)
	cards_center.add_child(_bike_panel)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.back_pressed.connect(_back_to_menu)
	cards_center.add_child(_settings)

	_hint = Label.new()
	_hint.text = "A or Enter: choose     B or Esc: back"
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", KidTheme.CREAM)
	_hint.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03, 0.8))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -36
	_hint.offset_bottom = -24
	_ui.add_child(_hint)


func _make_logo() -> Control:
	var logo := VBoxContainer.new()
	logo.position = Vector2(58, 34)
	logo.add_theme_constant_override("separation", -26)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := _logo_label("Bike the", 64, KidTheme.CREAM)
	var big := _logo_label("Hood", 128, KidTheme.PUMPKIN)
	logo.add_child(top)
	logo.add_child(big)
	logo.rotation_degrees = -3.0
	# A gentle bob, like it's riding over bumps.
	var tw := logo.create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(logo, "rotation_degrees", -1.5, 1.6)
	tw.tween_property(logo, "rotation_degrees", -3.5, 1.6)
	return logo


func _logo_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", KidTheme.BARK)
	l.add_theme_constant_override("outline_size", size / 5)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_y", size / 14)
	return l


func _add_menu_button(text: String, action: Callable) -> Button:
	var b := KidTheme.make_button(text)
	b.pressed.connect(action)
	_menu.add_child(b)
	return b


func _open_neighborhoods() -> void:
	Game.open_neighborhoods()


## Game calls this when "Where to ride?" closes without going anywhere new.
## `ride`: the player picked the neighborhood they're looking at.
func neighborhoods_closed(ride: bool) -> void:
	if ride:
		_ride()
	else:
		_places_button.grab_focus()


func _open_bike() -> void:
	_menu.visible = false
	_show_logo(false)
	_bike_panel.visible = true
	_bike_panel.first_focus.grab_focus()
	_move_to_shot(1.0)


func _open_settings() -> void:
	_menu.visible = false
	_show_logo(false)
	_settings.visible = true
	_settings.first_focus.grab_focus()


func _back_to_menu() -> void:
	var from_bike := _bike_panel.visible
	_bike_panel.visible = false
	_settings.visible = false
	_menu.visible = true
	_show_logo(true)
	(_bike_button if from_bike else _settings_button).grab_focus()
	_move_to_shot(0.0)


func _show_logo(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_logo, "modulate:a", 1.0 if on else 0.0, 0.25)


func _move_to_shot(target: float) -> void:
	if _shot_tween:
		_shot_tween.kill()
	_shot_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shot_tween.tween_property(self, "_shot", target, 0.9)


# ---------------------------------------------------------------- ride

func _ride() -> void:
	if _riding:
		return
	_riding = true
	Game.in_title_menu = false
	_ride_button.release_focus()
	var fade := create_tween()
	fade.tween_property(_ui, "modulate:a", 0.0, 0.35)
	var start := camera.global_transform
	var start_fov := camera.fov
	var swoop := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	swoop.tween_method(func(t: float):
		# The bike's chase camera keeps its own place up to date; blend to it.
		camera.global_transform = start.interpolate_with(bike.camera.global_transform, t)
		camera.fov = lerpf(start_fov, bike.camera.fov, t), 0.0, 1.0, ride_swoop_seconds)
	await swoop.finished
	bike.camera.make_current()
	bike.controls_enabled = true
	_ui.get_parent().queue_free()
