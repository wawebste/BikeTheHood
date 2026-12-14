class_name KidTheme
extends RefCounted
## The look of every menu: big rounded buttons in autumn colors and the
## round, friendly Fredoka font. Made in code so all menus share one place to
## change it. Colors come from docs/style_guide.md (warm cream, pumpkin
## orange, bark brown).

const FONT := preload("res://ui/fonts/Fredoka-SemiBold.ttf")

const CREAM := Color("fff4e0")
const CREAM_DARK := Color("e8d2ad")
const PUMPKIN := Color("f2862b")
const PUMPKIN_DARK := Color("b85a12")
const BARK := Color("4a2e1a")
const LEAF_RED := Color("c8452c")
const PANEL := Color(1.0, 0.957, 0.878, 0.93)

const BUTTON_FONT_SIZE := 38
const LABEL_FONT_SIZE := 30

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _make()
	return _theme


static func _box(bg: Color, border: Color, radius: int, bottom: int = 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_corner_radius_all(radius)
	box.border_width_bottom = bottom
	box.set_content_margin_all(14)
	box.content_margin_left = 30
	box.content_margin_right = 30
	box.anti_aliasing = true
	return box


static func _make() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = LABEL_FONT_SIZE

	# Buttons: cream with a darker "lip" underneath, orange when picked.
	var normal := _box(CREAM, CREAM_DARK, 22)
	var hover := _box(PUMPKIN, PUMPKIN_DARK, 22)
	var focus := _box(PUMPKIN, PUMPKIN_DARK, 22)
	focus.border_width_left = 4
	focus.border_width_right = 4
	focus.border_width_top = 4
	focus.border_color = Color.WHITE
	focus.border_width_bottom = 8
	var pressed := _box(PUMPKIN_DARK, PUMPKIN_DARK, 22, 0)
	pressed.content_margin_top = 20
	for kind in ["Button", "CheckButton"]:
		t.set_stylebox("normal", kind, normal)
		t.set_stylebox("hover", kind, hover)
		t.set_stylebox("pressed", kind, pressed)
		t.set_stylebox("hover_pressed", kind, hover)
		t.set_stylebox("focus", kind, focus)
		t.set_stylebox("disabled", kind, normal)
		t.set_color("font_color", kind, BARK)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_focus_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color.WHITE)
		t.set_color("font_hover_pressed_color", kind, Color.WHITE)
		t.set_font_size("font_size", kind, BUTTON_FONT_SIZE)

	# Panels behind the pickers and settings.
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL
	panel.set_corner_radius_all(30)
	panel.set_content_margin_all(28)
	panel.shadow_color = Color(0, 0, 0, 0.25)
	panel.shadow_size = 12
	panel.shadow_offset = Vector2(0, 6)
	panel.anti_aliasing = true
	t.set_stylebox("panel", "PanelContainer", panel)

	t.set_color("font_color", "Label", BARK)

	# Volume slider: a fat track and a big round knob.
	var track := StyleBoxFlat.new()
	track.bg_color = CREAM_DARK
	track.set_corner_radius_all(10)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var fill := track.duplicate()
	fill.bg_color = PUMPKIN
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _knob(BARK))
	t.set_icon("grabber_highlight", "HSlider", _knob(PUMPKIN_DARK))
	var slider_focus := StyleBoxFlat.new()
	slider_focus.draw_center = false
	slider_focus.set_border_width_all(4)
	slider_focus.border_color = PUMPKIN
	slider_focus.set_corner_radius_all(14)
	slider_focus.expand_margin_left = 8
	slider_focus.expand_margin_right = 8
	slider_focus.expand_margin_top = 6
	slider_focus.expand_margin_bottom = 6
	t.set_stylebox("focus", "HSlider", slider_focus)
	return t


static func _knob(color: Color) -> Texture2D:
	var size := 40
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(size * 0.5 - d, 0.0, 1.0)
			var px := Color.WHITE if d < size * 0.5 - 6.0 else color
			px.a = a
			img.set_pixel(x, y, px)
	return ImageTexture.create_from_image(img)


## Makes a control grow a little when it is picked, so kids can see which
## one is chosen from across the room.
static func add_bounce(control: Control, mouse_picks := true) -> void:
	control.resized.connect(func(): control.pivot_offset = control.size * 0.5)
	control.focus_entered.connect(func(): _scale_to(control, 1.06))
	control.focus_exited.connect(func(): _scale_to(control, 1.0))
	# The mouse picks what it points at, so mouse and gamepad agree.
	if not mouse_picks:
		return
	control.mouse_entered.connect(func():
		if control.focus_mode != Control.FOCUS_NONE:
			control.grab_focus())


static func _scale_to(control: Control, s: float) -> void:
	if not control.is_inside_tree():
		return
	var tw := control.create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "scale", Vector2(s, s), 0.15)


## A big button with the bounce, for menus.
static func make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 0)
	add_bounce(b)
	return b


## A heading label.
static func make_heading(text: String, size: int = 44) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", LEAF_RED)
	return l
