class_name ControlsPanel
extends PanelContainer
## The "How to Ride" card in the pause menu: what each button does, on the
## keyboard and on a gamepad or Steam Deck.

signal back_pressed

const SINGLE_SPEED := [
	["Go", "W or ↑", "A"],
	["Stop (hold to skid)", "S or ↓", "L2 or R2"],
]
const SIX_SPEED := [
	["Go", "W or ↑", "A"],
	["Rear brake (hold to skid)", "S or ↓", "L2"],
	["Front brake", "F", "R2"],
	["Gear up", "R", "R1"],
	["Gear down", "Q", "L1"],
]
const BOTH := [
	["Steer", "A D or ← →", "Left stick"],
	["Bunny hop (hold = higher)", "Space", "B"],
	["Wheelie (hold)", "Shift", "X"],
	["Ring the bell (jobs, friends)", "E", "Y"],
	["Open the map", "M", "D-pad up"],
	["Look around", "Mouse", "Right stick"],
	["Pause", "Esc", "Menu ☰"],
]
const TIP := "Let go of the pedals to coast. Hold the brake after a stop to back up.\n"
const SINGLE_TIP := TIP + "Steer in a skid to swing the back around!"
const SIX_TIP := TIP + "Low gears are best for starting and hills, high gears for speed.\nSteer in a rear skid to swing the back around!"

var first_focus: Control

var _heading: Label
var _grid: GridContainer
var _tips: Label


func _ready() -> void:
	theme = KidTheme.get_theme()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	_heading = KidTheme.make_heading("")
	box.add_child(_heading)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 36)
	_grid.add_theme_constant_override("v_separation", 1)
	box.add_child(_grid)
	_tips = _label("", 22)
	_tips.add_theme_color_override("font_color", KidTheme.BARK)
	box.add_child(_tips)

	var back := KidTheme.make_button("Back")
	back.pressed.connect(func(): back_pressed.emit())
	box.add_child(back)
	first_focus = back
	_fill()
	# The player can change bikes and come back here.
	visibility_changed.connect(_fill)


# Lists the controls for the bike being ridden.
func _fill() -> void:
	_heading.text = "How to Ride: " + ("6 Speed" if Game.six_speed else "Single Speed")
	_tips.text = SIX_TIP if Game.six_speed else SINGLE_TIP
	for old in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	for title in ["", "Keyboard", "Gamepad"]:
		var head := _label(title, 24)
		head.add_theme_color_override("font_color", KidTheme.PUMPKIN_DARK)
		_grid.add_child(head)
	for row in (SIX_SPEED if Game.six_speed else SINGLE_SPEED) + BOTH:
		_grid.add_child(_label(row[0], 26))
		for key in row.slice(1):
			var l := _label(key, 24)
			l.add_theme_color_override("font_color", KidTheme.BARK)
			_grid.add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l
