class_name FriendsHud
extends CanvasLayer
## The words for riding with friends, low in the middle of the screen: "Ring
## your bell" when you stop at a house, and what the friend (or someone at the
## door) says. Made by Friends.

var friends: Friends

var _root: Control
var _ask: PanelContainer
var _ask_text: Label
var _said: PanelContainer
var _said_name: Label
var _said_text: Label
var _said_left := 0.0
var _who := ""
var _gamepad := false
var _hidden_for_photo := false


func _ready() -> void:
	layer = 6
	# Hides with the gear display while Game takes a neighborhood's picture.
	add_to_group("gear_badge")
	_gamepad = Graphics.is_steam_deck() or not Input.get_connected_joypads().is_empty()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = KidTheme.get_theme()
	add_child(_root)
	_ask = _card()
	_ask_text = _label(28, KidTheme.LEAF_RED)
	_ask.add_child(_ask_text)
	_said = _card()
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -4)
	_said.add_child(words)
	_said_name = _label(22, KidTheme.PUMPKIN_DARK)
	_said_text = _label(32, KidTheme.BARK)
	words.add_child(_said_name)
	words.add_child(_said_text)
	visible = false


func hide_for_photo(on: bool) -> void:
	_hidden_for_photo = on
	visible = false


# Show the button of whatever is being used: keyboard or gamepad.
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_gamepad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_gamepad = true


func _process(delta: float) -> void:
	visible = friends.player.controls_enabled and not _hidden_for_photo
	_said_left -= delta
	_said.visible = _said_left > 0.0
	_said.modulate.a = clampf(_said_left * 3.0, 0.0, 1.0)
	_ask.visible = _who != "" and not _said.visible
	_ask_text.text = "Ring your bell (%s) to see if %s can ride" % ["Y" if _gamepad else "E", _who]


## The kid you could ask here, or "" for nobody.
func ask_about(who: String) -> void:
	_who = who


## Words from a friend, or from someone at the door (no name).
func say(who: String, words: String) -> void:
	_said_name.text = who
	_said_name.visible = who != ""
	_said_text.text = "\"%s\"" % words
	_said_left = 4.0


## A card in the middle, near the bottom, whatever the screen's size.
func _card() -> PanelContainer:
	var row := CenterContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -140
	row.offset_bottom = -36
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	row.add_child(p)
	return p


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
