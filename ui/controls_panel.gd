class_name ControlsPanel
extends PanelContainer
## The "How to Ride" card in the pause menu: what each button does, on the
## keyboard and on a gamepad or Steam Deck.

signal back_pressed

const ROWS := [
	["Pedal", "W or ↑", "Right trigger"],
	["Brake / back up", "S or ↓", "Left trigger"],
	["Steer", "A D or ← →", "Left stick"],
	["Bunny hop (hold = higher)", "Space", "A"],
	["Wheelie (hold)", "Shift", "X or right bumper"],
	["Ring the bell", "E", "Y"],
	["Look around", "Mouse", "Right stick"],
	["Pause", "Esc", "Menu ☰"],
]

var first_focus: Control


func _ready() -> void:
	theme = KidTheme.get_theme()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	box.add_child(KidTheme.make_heading("How to Ride"))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for title in ["", "Keyboard", "Gamepad"]:
		var head := _label(title, 24)
		head.add_theme_color_override("font_color", KidTheme.PUMPKIN_DARK)
		grid.add_child(head)
	for row in ROWS:
		grid.add_child(_label(row[0], 26))
		for key in row.slice(1):
			var l := _label(key, 24)
			l.add_theme_color_override("font_color", KidTheme.BARK)
			grid.add_child(l)

	var tips := _label("Let go of the pedals to coast. Hills slow you down going up\nand speed you up going down. Ride off a ramp to fly!", 22)
	tips.add_theme_color_override("font_color", KidTheme.BARK)
	box.add_child(tips)

	var back := KidTheme.make_button("Back")
	back.pressed.connect(func(): back_pressed.emit())
	box.add_child(back)
	first_focus = back


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l
