extends Node
## Sound effects for the whole game (an autoload called "Sound").
##
## * Menu sounds: every button, check button and slider in any menu clicks,
##   pops and dings by itself. Nothing to set up.
## * Bike sounds: every BikePlayer gets a BikeSounds node (tires, pedaling,
##   coasting, skids, hops, landings, crashes and the bell).
## * Leaf piles crunch when you ride through them, and dogs say "woof" when
##   they run along with you.
## * The neighborhood's own sounds (birds and a far-off dog by day,
##   crickets and an owl at night, a breeze when the wind is on) come from
##   the Ambience node, which follows the time of day of the level's
##   DayNight node.
## * Driving cars hum and honk, and people shout "CAR!!!" (see Traffic).
## * The ice cream truck's tune, wind chimes, sprinklers, rain and the rest
##   of the neighborhood's little noises (see scripts/life/).
##
## * The little tunes when you get a job, hand something over and finish
##   (see scripts/quests/).
##
## The sounds are in sounds/ and are made by tools/audio/make_sounds.py.
## How loud everything is comes from the Volume setting (Game.volume), which
## turns the Master bus up and down.

const STREAMS := {
	"roll_asphalt": "res://sounds/roll_asphalt.wav",
	"roll_grass": "res://sounds/roll_grass.wav",
	"roll_wood": "res://sounds/roll_wood.wav",
	"freewheel": "res://sounds/freewheel.wav",
	"chain": "res://sounds/chain.wav",
	"skid": "res://sounds/skid.wav",
	"shift": "res://sounds/shift.wav",
	"hop": "res://sounds/hop.wav",
	"land": "res://sounds/land.wav",
	"crash": "res://sounds/crash.wav",
	"bell": "res://sounds/bell.wav",
	"leaves_1": "res://sounds/leaves_1.wav",
	"leaves_2": "res://sounds/leaves_2.wav",
	"leaves_3": "res://sounds/leaves_3.wav",
	"wind": "res://sounds/wind.wav",
	"crickets": "res://sounds/crickets.wav",
	"bird_1": "res://sounds/bird_1.wav",
	"bird_2": "res://sounds/bird_2.wav",
	"bird_3": "res://sounds/bird_3.wav",
	"bird_4": "res://sounds/bird_4.wav",
	"dog_far": "res://sounds/dog_far.wav",
	"dog_woof": "res://sounds/dog_woof.wav",
	"owl": "res://sounds/owl.wav",
	"ui_move": "res://sounds/ui_move.wav",
	"ui_select": "res://sounds/ui_select.wav",
	"ui_back": "res://sounds/ui_back.wav",
	"ui_toggle": "res://sounds/ui_toggle.wav",
	"ui_ride": "res://sounds/ui_ride.wav",
	"ui_pause": "res://sounds/ui_pause.wav",
	"car_engine": "res://sounds/car_engine.wav",
	"car_horn": "res://sounds/car_horn.wav",
	"shout_car_kid1": "res://sounds/shout_car_kid1.wav",
	"shout_car_kid2": "res://sounds/shout_car_kid2.wav",
	"shout_car_adult": "res://sounds/shout_car_adult.wav",
	"ice_cream_jingle": "res://sounds/ice_cream_jingle.wav",
	"chime_1": "res://sounds/chime_1.wav",
	"chime_2": "res://sounds/chime_2.wav",
	"chime_3": "res://sounds/chime_3.wav",
	"sprinkler": "res://sounds/sprinkler.wav",
	"flutter": "res://sounds/flutter.wav",
	"splash": "res://sounds/splash.wav",
	"rain": "res://sounds/rain.wav",
	"trash_dump": "res://sounds/trash_dump.wav",
	"yum": "res://sounds/yum.wav",
	"job_start": "res://sounds/job_start.wav",
	"job_hand_over": "res://sounds/job_hand_over.wav",
	"job_done": "res://sounds/job_done.wav",
}

## Most one-shot sounds in the world at once (Steam Deck friendly).
const MAX_ONE_SHOTS := 10

var _streams := {}
var _ui_players: Array[AudioStreamPlayer] = []
var _ui_next := 0
var _ui_quiet_until := 0
var _one_shots := 0
var _ambience: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in STREAMS:
		var s = load(STREAMS[key])
		if s:
			_streams[key] = s
	# A few players for menu sounds, so quick clicks don't cut each other off.
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_ui_players.append(p)
	_ambience = preload("res://scripts/ambience.gd").new()
	_ambience.name = "Ambience"
	add_child(_ambience)
	get_tree().node_added.connect(_on_node_added)


## The sound called key (see STREAMS), or null.
func stream(key: String) -> AudioStream:
	return _streams.get(key)


## Plays a menu sound: "move", "select", "back", "toggle", "ride" or "pause".
func play_ui(key: String) -> void:
	var s: AudioStream = _streams.get("ui_" + key)
	if s == null:
		return
	# Opening a menu moves the focus to its first button: no tick for that.
	if key == "move" and Time.get_ticks_msec() < _ui_quiet_until:
		return
	var p := _ui_players[_ui_next]
	_ui_next = (_ui_next + 1) % _ui_players.size()
	p.stream = s
	p.pitch_scale = 1.0
	p.volume_db = 0.0
	p.play()
	if key != "move":
		_ui_quiet_until = Time.get_ticks_msec() + 120


## Plays a sound once at a spot in the world, then cleans up after itself.
## It belongs to the level, so it pauses with the game.
func play_at(key: String, where: Vector3, volume_db := 0.0, pitch := 1.0, unit_size := 10.0) -> void:
	var s: AudioStream = _streams.get(key)
	var scene := get_tree().current_scene
	if s == null or scene == null or _one_shots >= MAX_ONE_SHOTS:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = unit_size
	p.max_distance = unit_size * 12.0
	p.attenuation_filter_cutoff_hz = 12000.0
	p.attenuation_filter_db = -8.0
	scene.add_child(p)
	p.global_position = where
	_one_shots += 1
	p.finished.connect(func():
		_one_shots -= 1
		p.queue_free())
	p.play()


## Plays a sound once, the same loudness wherever the camera is.
func play_flat(key: String, volume_db := 0.0, pitch := 1.0) -> void:
	var s: AudioStream = _streams.get(key)
	var scene := get_tree().current_scene
	if s == null or scene == null or _one_shots >= MAX_ONE_SHOTS:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	scene.add_child(p)
	_one_shots += 1
	p.finished.connect(func():
		_one_shots -= 1
		p.queue_free())
	p.play()


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node)
	elif node is Slider:
		_hook_slider(node)
	elif node is BikePlayer:
		if node.get_node_or_null("Sounds") == null:
			var bs := preload("res://scripts/bike_sounds.gd").new()
			bs.name = "Sounds"
			node.add_child.call_deferred(bs)
	elif node is LeafPile:
		node.scattered.connect(func():
			if is_instance_valid(node) and node.is_inside_tree():
				var key := "leaves_%d" % randi_range(1, 3)
				play_at(key, node.global_position + Vector3.UP * 0.3, -2.0, randf_range(0.9, 1.1), 6.0))
	elif node is Pet:
		_ambience.add_pet(node)


func _hook_button(b: BaseButton) -> void:
	b.focus_entered.connect(func(): play_ui("move"))
	if b.toggle_mode:
		b.toggled.connect(func(_on): play_ui("toggle"))
		return
	b.pressed.connect(func():
		var text := ""
		if b is Button:
			text = (b as Button).text.to_lower()
		if text.begins_with("ride"):
			play_ui("ride")
		elif text.contains("back") or text.contains("done") or text.contains("close"):
			play_ui("back")
		else:
			play_ui("select"))


func _hook_slider(s: Slider) -> void:
	s.focus_entered.connect(func(): play_ui("move"))
	# Tick as the slider moves; for the volume slider this also lets you
	# hear how loud it is now.
	s.value_changed.connect(func(_v): play_ui("toggle"))
