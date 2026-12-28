class_name GearBadge
extends CanvasLayer
## The 6 speed's gear display, in the bottom right corner while riding: the
## gear number, a bar for each gear, and the two shift buttons. A button lights
## up when shifting that way would make the bike go faster. BikePlayer adds
## this to the player's bike; it hides itself on a single speed and in menus.

var bike: BikePlayer

var _panel: Control
var _gamepad: bool = false
var _hidden_for_photo: bool = false
var _hint: int = 0
var _hint_wait: float = 0.0
var _pop: float = 0.0  # the number jumps a little on each shift
var _time: float = 0.0


func _ready() -> void:
	layer = 5
	add_to_group("gear_badge")
	_gamepad = Graphics.is_steam_deck() or not Input.get_connected_joypads().is_empty()
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel.offset_left = -324
	_panel.offset_top = -142
	_panel.offset_right = -24
	_panel.offset_bottom = -24
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_badge)
	add_child(_panel)
	bike.gear_changed.connect(func(_gear): _pop = 1.0)
	visible = false


## Game turns this on for a moment while it takes a neighborhood's photo.
func hide_for_photo(on: bool) -> void:
	_hidden_for_photo = on
	visible = false


# Show the buttons of whatever is being used: keyboard or gamepad.
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_gamepad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_gamepad = true


func _process(delta: float) -> void:
	visible = bike.six_speed and bike.controls_enabled and not _hidden_for_photo
	if not visible:
		return
	_time += delta
	_pop = move_toward(_pop, 0.0, delta * 5.0)
	# Wait a moment before lighting up, so it doesn't flicker.
	var want := bike.shift_hint()
	_hint_wait = _hint_wait + delta if want != 0 else 0.0
	_hint = want if _hint_wait > 0.35 else 0
	_panel.queue_redraw()


func _draw_badge() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = KidTheme.PANEL
	box.set_corner_radius_all(26)
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_size = 8
	_panel.draw_style_box(box, Rect2(Vector2.ZERO, _panel.size))

	_shift_button(Vector2(40, 59), "L1" if _gamepad else "Q", -1)
	_shift_button(Vector2(260, 59), "R1" if _gamepad else "R", 1)

	var size := 64 + int(14.0 * _pop)
	_text(Vector2(108, 50), str(bike.gear), size, KidTheme.LEAF_RED)
	_text(Vector2(108, 97), "gear", 22, KidTheme.BARK)
	var count := bike.gear_speeds.size()
	for i in count:
		var h := 20.0 + 62.0 * i / maxf(count - 1, 1.0)
		var bar := StyleBoxFlat.new()
		bar.set_corner_radius_all(4)
		bar.bg_color = KidTheme.PUMPKIN if i < bike.gear else KidTheme.CREAM_DARK
		_panel.draw_style_box(bar, Rect2(144 + i * 13.0, 101 - h, 9, h))


func _shift_button(at: Vector2, key: String, way: int) -> void:
	var lit := _hint == way
	var color := KidTheme.CREAM_DARK
	if lit:
		color = KidTheme.PUMPKIN.lerp(Color.WHITE, 0.25 + 0.25 * sin(_time * 9.0))
	var arrow := at + Vector2(0, -26 * way)
	var tall := 15.0 * way
	_panel.draw_colored_polygon(PackedVector2Array([
		arrow + Vector2(-17, tall * 0.5), arrow + Vector2(17, tall * 0.5), arrow + Vector2(0, -tall)]), color)
	_text(at + Vector2(0, 13 * way), key, 28, KidTheme.PUMPKIN_DARK if lit else KidTheme.BARK)


# Text centered on a point.
func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var font := KidTheme.FONT
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := (font.get_ascent(size) - font.get_descent(size)) * 0.5
	_panel.draw_string(font, at + Vector2(-wide * 0.5, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
