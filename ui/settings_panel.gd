class_name SettingsPanel
extends PanelContainer
## The Settings card, used on the title screen and in the pause menu.
## Every change is used right away and saved (by Game and Graphics).

signal back_pressed

const QUALITY_HINTS := ["Low (fastest)", "Medium (Steam Deck)", "High (best look)"]

var first_focus: Control

var _graphics: Button
var _wind: Button
var _cars: Button
var _rain: Button
var _season: Button
var _fullscreen: Button
var _volume: HSlider


func _ready() -> void:
	theme = KidTheme.get_theme()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	box.add_child(KidTheme.make_heading("Settings"))

	_graphics = _add_button(box, _cycle_graphics)
	_wind = _add_button(box, func(): Game.set_wind(not Game.wind); _refresh())
	_cars = _add_button(box, func(): Game.set_cars(not Game.cars); _refresh())
	_rain = _add_button(box, func(): Game.set_rain(not Game.rain); _refresh())
	_season = _add_button(box, _cycle_season)

	var sound := HBoxContainer.new()
	sound.add_theme_constant_override("separation", 20)
	var sound_label := Label.new()
	sound_label.text = "Sound"
	sound_label.custom_minimum_size.x = 120
	sound.add_child(sound_label)
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.1
	_volume.value = Game.volume
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.custom_minimum_size.y = 44
	_volume.value_changed.connect(Game.set_volume)
	_volume.mouse_entered.connect(_volume.grab_focus)
	sound.add_child(_volume)
	box.add_child(sound)

	_fullscreen = _add_button(box, func(): Game.set_fullscreen(not Game.fullscreen); _refresh())
	_fullscreen.visible = not Graphics.is_steam_deck()

	var back := _add_button(box, func(): back_pressed.emit())
	back.text = "Back"
	first_focus = _graphics
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _add_button(parent: Control, action: Callable) -> Button:
	var b := KidTheme.make_button("")
	b.add_theme_font_size_override("font_size", 32)
	b.custom_minimum_size.x = 480
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _cycle_graphics() -> void:
	Graphics.set_quality((Graphics.quality + 1) % 3)
	_refresh()


func _cycle_season() -> void:
	var i := Season.ORDER.find(Game.season)
	Game.set_season(Season.ORDER[(i + 1) % Season.ORDER.size()])
	_refresh()


func _refresh() -> void:
	_graphics.text = "Graphics: " + QUALITY_HINTS[Graphics.quality]
	_wind.text = "Windy trees: " + ("On" if Game.wind else "Off")
	_cars.text = "Cars driving: " + ("On" if Game.cars else "Off")
	_rain.text = "Rain showers: " + ("On" if Game.rain else "Off")
	_season.text = "Season: " + Season.NAMES.get(Game.season, "Autumn")
	_fullscreen.text = "Full screen: " + ("On" if Game.fullscreen else "Off")
