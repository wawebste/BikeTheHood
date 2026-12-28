class_name BikePanel
extends PanelContainer
## The "My Bike" card: pick a single speed or a 6 speed, the bike's color, the helmet's color and whether
## the helmet has a mohawk. The bike on the title screen changes as you pick,
## and Game saves the choice.

signal back_pressed

const SWATCH := 56

var first_focus: Control

var _bike_swatches: Array[Button] = []
var _helmet_swatches: Array[Button] = []
var _bike_name: Label
var _helmet_name: Label
var _mohawk: Button
var _speeds: Button


func _ready() -> void:
	theme = KidTheme.get_theme()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	box.add_child(KidTheme.make_heading("My Bike"))

	_speeds = KidTheme.make_button("")
	_speeds.add_theme_font_size_override("font_size", 32)
	_speeds.pressed.connect(func(): Game.set_six_speed(not Game.six_speed); _refresh())
	box.add_child(_speeds)

	_bike_name = _add_row_label(box)
	box.add_child(_make_swatches(Game.BIKE_COLORS, _bike_swatches, Game.set_bike_color))
	box.add_child(_spacer(4))
	_helmet_name = _add_row_label(box)
	box.add_child(_make_swatches(Game.HELMET_COLORS, _helmet_swatches, Game.set_helmet_color))
	box.add_child(_spacer(4))

	_mohawk = KidTheme.make_button("")
	_mohawk.add_theme_font_size_override("font_size", 32)
	_mohawk.pressed.connect(func(): Game.set_mohawk(not Game.mohawk); _refresh())
	box.add_child(_mohawk)
	var done := KidTheme.make_button("Done")
	done.add_theme_font_size_override("font_size", 32)
	done.pressed.connect(func(): back_pressed.emit())
	box.add_child(done)

	first_focus = _bike_swatches[Game.bike_color]
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _add_row_label(parent: Control) -> Label:
	var l := Label.new()
	parent.add_child(l)
	return l


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


func _make_swatches(colors: Array, into: Array[Button], pick: Callable) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for i in colors.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(SWATCH, SWATCH)
		b.tooltip_text = colors[i][0]
		var c: Color = colors[i][1]
		b.add_theme_stylebox_override("normal", _swatch_box(c, KidTheme.CREAM_DARK, 3))
		b.add_theme_stylebox_override("hover", _swatch_box(c, KidTheme.PUMPKIN, 5))
		b.add_theme_stylebox_override("pressed", _swatch_box(c, KidTheme.PUMPKIN_DARK, 5))
		b.add_theme_stylebox_override("focus", _swatch_box(Color.TRANSPARENT, KidTheme.PUMPKIN, 6, true))
		b.pressed.connect(func(): pick.call(i); _refresh())
		# Moving onto a color with the D-pad or stick tries it on right away.
		b.focus_entered.connect(func(): pick.call(i); _refresh())
		KidTheme.add_bounce(b, false)
		grid.add_child(b)
		into.append(b)
	return grid


func _swatch_box(color: Color, border: Color, width: int, outline_only := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.draw_center = not outline_only
	box.set_corner_radius_all(SWATCH)
	box.set_border_width_all(width)
	box.border_color = border
	if outline_only:
		box.set_expand_margin_all(4)
	box.anti_aliasing = true
	return box


func _refresh() -> void:
	_speeds.text = "Gears: " + ("6 speed" if Game.six_speed else "Single speed")
	_bike_name.text = "Bike: " + Game.BIKE_COLORS[Game.bike_color][0]
	_helmet_name.text = "Helmet: " + Game.HELMET_COLORS[Game.helmet_color][0]
	_mohawk.text = "Mohawk: " + ("Yes!" if Game.mohawk else "No")
	_mark(_bike_swatches, Game.bike_color)
	_mark(_helmet_swatches, Game.helmet_color)


# The chosen color gets a thick white ring.
func _mark(swatches: Array[Button], chosen: int) -> void:
	for i in swatches.size():
		var normal := swatches[i].get_theme_stylebox("normal") as StyleBoxFlat
		normal.border_color = Color.WHITE if i == chosen else KidTheme.CREAM_DARK
		normal.set_border_width_all(7 if i == chosen else 3)
