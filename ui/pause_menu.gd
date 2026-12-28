extends CanvasLayer
## The pause menu, opened by Game with Esc or the gamepad's Start/Menu button.
## Stops the world while it's open.

var _dim: ColorRect
var _main: PanelContainer
var _settings: SettingsPanel
var _controls: ControlsPanel
var _resume: Button
var _was_mouse_mode: Input.MouseMode


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_was_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = KidTheme.get_theme()
	add_child(root)
	_dim = ColorRect.new()
	_dim.color = Color(0.1, 0.06, 0.03, 0.45)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_main = PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_main.add_child(box)
	var heading := KidTheme.make_heading("Paused", 56)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	_resume = KidTheme.make_button("Keep Riding")
	_resume.pressed.connect(close)
	box.add_child(_resume)
	var quests := get_tree().get_first_node_in_group("quests") as Quests
	if quests != null and quests.on_a_job():
		var drop := KidTheme.make_button("Drop This Job")
		drop.pressed.connect(func():
			quests.drop_job()
			close())
		box.add_child(drop)
	var places := KidTheme.make_button("Neighborhoods")
	places.pressed.connect(func(): Game.open_neighborhoods())
	box.add_child(places)
	var speeds := KidTheme.make_button("")
	var name_speeds := func(): speeds.text = "Bike: " + ("6 speed" if Game.six_speed else "Single speed")
	name_speeds.call()
	speeds.pressed.connect(func():
		Game.set_six_speed(not Game.six_speed)
		name_speeds.call())
	box.add_child(speeds)
	var how := KidTheme.make_button("How to Ride")
	how.pressed.connect(_show_controls)
	box.add_child(how)
	var settings := KidTheme.make_button("Settings")
	settings.pressed.connect(_show_settings)
	box.add_child(settings)
	var title := KidTheme.make_button("Start Screen")
	title.pressed.connect(Game.go_to_title)
	box.add_child(title)
	center.add_child(_main)

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.back_pressed.connect(_show_main)
	center.add_child(_settings)
	_controls = ControlsPanel.new()
	_controls.visible = false
	_controls.back_pressed.connect(_show_main)
	center.add_child(_controls)
	_resume.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not _main.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	get_tree().paused = false
	Input.mouse_mode = _was_mouse_mode
	queue_free()


func _show_settings() -> void:
	_main.visible = false
	_settings.visible = true
	_settings.first_focus.grab_focus()


func _show_controls() -> void:
	_main.visible = false
	_controls.visible = true
	_controls.first_focus.grab_focus()


func _show_main() -> void:
	_settings.visible = false
	_controls.visible = false
	_main.visible = true
	_resume.grab_focus()
