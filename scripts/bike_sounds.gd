class_name BikeSounds
extends Node
## The bike's sounds. The Sound autoload puts one of these on every
## BikePlayer (as a child called "Sounds"), so there is nothing to set up.
##
## * Tires rolling: a hum on the street and sidewalks, a swish on grass and
##   dirt, hollow knocks on wood. Louder and higher the faster you go.
## * Pedaling: a soft chain whir. Coasting: the tick-tick-tick of the hub.
## * A click for every gear change.
## * Skids (louder and lower the longer the brake is held), bunny hops, landings (bigger drop, bigger thump) and crashes.
## * The bell: E on the keyboard, Y on a gamepad.

enum Ground { STREET, GRASS, WOOD }

## Overall loudness of the bike's sounds, in dB.
@export var volume_db := 0.0
## The speed (m/s) where the tires are at full loudness.
@export var loud_speed := 7.0

var ground: Ground = Ground.STREET

var _bike: BikePlayer
var _roll := {}  # Ground -> AudioStreamPlayer
var _freewheel: AudioStreamPlayer
var _chain: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _rush: AudioStreamPlayer
var _shots: AudioStreamPlayer
var _bell: AudioStreamPlayer
var _on_floor := true
var _road_grids: Array = []
var _road_grids_scene: Node


func _ready() -> void:
	_bike = get_parent() as BikePlayer
	if _bike == null:
		set_physics_process(false)
		return
	_roll[Ground.STREET] = _loop("roll_asphalt")
	_roll[Ground.GRASS] = _loop("roll_grass")
	_roll[Ground.WOOD] = _loop("roll_wood")
	_freewheel = _loop("freewheel")
	_chain = _loop("chain")
	_skid = _loop("skid")
	_rush = _loop("wind")
	_shots = AudioStreamPlayer.new()
	_shots.max_polyphony = 3
	add_child(_shots)
	_bell = AudioStreamPlayer.new()
	_bell.stream = _sound("bell")
	add_child(_bell)
	_bike.hopped.connect(_on_hopped)
	_bike.landed.connect(_on_landed)
	_bike.gear_changed.connect(_on_gear_changed)
	_bike.crash_started.connect(_on_crash)
	_setup_bell_input()


func _sound(key: String) -> AudioStream:
	var s := get_node_or_null("/root/Sound")
	return s.stream(key) if s else null


func _loop(key: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _sound(key)
	p.volume_db = -80.0
	add_child(p)
	return p


func _unhandled_input(event: InputEvent) -> void:
	if _bike and _bike.controls_enabled and event.is_action_pressed("bike_bell"):
		_bell.pitch_scale = randf_range(0.98, 1.02)
		_bell.volume_db = volume_db - 4.0
		_bell.play()


# BikePlayer moves first (parents run before children), so the floor it
# touched this tick is ready to look at.
func _physics_process(delta: float) -> void:
	_on_floor = _bike.is_on_floor()
	if _on_floor:
		ground = _ground_under()
	var speed := absf(_bike.speed)
	var moving := clampf(speed / loud_speed, 0.0, 1.0)
	var rolling := moving if _on_floor and not _bike.crashed else 0.0
	if _bike.wheelie > 0.5:
		rolling *= 0.7  # only the back wheel is on the ground

	for g in _roll:
		var p: AudioStreamPlayer = _roll[g]
		var level := rolling if g == ground else 0.0
		if g == Ground.GRASS:
			level *= 0.85
		_set_level(p, pow(level, 0.8), delta, 6.0, -6.0)
		p.pitch_scale = 0.75 + 0.45 * moving

	# Pedaling whirs the chain; rolling without pedaling ticks the hub.
	var pedaling := _bike.pedal_input > 0.05 and speed > 0.5 and not _bike.crashed
	_set_level(_chain, (0.5 + 0.5 * _bike.pedal_input) * minf(speed / 3.0, 1.0) if pedaling else 0.0, delta, 5.0, -10.0)
	_chain.pitch_scale = clampf(0.7 + speed * _bike.pedal_ratio() / 8.0, 0.7, 1.9)
	var coasting := not pedaling and speed > 0.8 and not _bike.crashed
	_set_level(_freewheel, minf(speed / 3.0, 1.0) if coasting else 0.0, delta, 8.0, -12.0)
	_freewheel.pitch_scale = clampf(speed / 4.0, 0.45, 2.4)

	var skid := maxf(_bike.skid_amount, _bike.front_skid)
	_set_level(_skid, lerpf(0.35, 1.0, skid) if skid > 0.0 else 0.0, delta, 12.0, -5.0)
	_skid.pitch_scale = lerpf(1.2, 0.9, skid)
	# Air rushing past when going fast (downhill).
	_set_level(_rush, clampf((speed - 6.0) / 5.0, 0.0, 1.0), delta, 2.0, -10.0)
	_rush.pitch_scale = 1.4 + clampf((speed - 6.0) / 10.0, 0.0, 0.4)


func _set_level(p: AudioStreamPlayer, level: float, delta: float, rate: float, full_db: float) -> void:
	var full := full_db + volume_db
	var cur := db_to_linear(p.volume_db) / db_to_linear(full)
	cur = move_toward(cur, clampf(level, 0.0, 1.0), delta * rate)
	if cur <= 0.001:
		p.volume_db = -80.0
		if p.playing:
			p.stop()
		return
	p.volume_db = full + linear_to_db(cur)
	if not p.playing:
		p.play(randf() * 1.0)


func _play(key: String, db: float, pitch := 1.0) -> void:
	_shots.stream = _sound(key)
	_shots.volume_db = db + volume_db
	_shots.pitch_scale = pitch
	_shots.play()


func _on_hopped() -> void:
	_play("hop", -4.0, randf_range(0.95, 1.08))


func _on_landed(fall_speed: float) -> void:
	# A little drop is a soft tap, a big jump a solid thump.
	var hard := clampf((fall_speed - 1.5) / 6.0, 0.0, 1.0)
	_play("land", lerpf(-16.0, -1.0, hard), lerpf(1.15, 0.9, hard))


func _on_gear_changed(gear: int) -> void:
	# Higher gears click a little higher.
	_play("shift", -6.0, 0.9 + 0.04 * gear)


func _on_crash() -> void:
	_play("crash", -2.0, randf_range(0.96, 1.04))


# ------------------------------------------------------------ what's below

func _ground_under() -> Ground:
	var floor_body: Object = null
	for i in _bike.get_slide_collision_count():
		var hit := _bike.get_slide_collision(i)
		if hit.get_normal().y > 0.6:
			floor_body = hit.get_collider()
			break
	if floor_body == null:
		return ground
	if floor_body is Terrain:
		# The old road tiles have no collision of their own: the bike rides
		# on the ground under them.
		return Ground.STREET if _on_road_tile() else Ground.GRASS
	if floor_body is Node:
		var n := floor_body as Node
		if n.get_parent() is StreetNetwork or String(n.name).begins_with("StreetBody"):
			return Ground.STREET
		var what := _scene_name(n)
		for word in ["bridge", "dock", "deck", "ramp", "porch", "picnic", "bench", "wood", "plank"]:
			if what.contains(word):
				return Ground.WOOD
		for word in ["dirt", "bmx", "sand", "grass", "lawn", "garden", "mulch"]:
			if what.contains(word):
				return Ground.GRASS
	return Ground.STREET


# The model or scene a body came from, in lower case (for guessing what
# it is made of).
static func _scene_name(n: Node) -> String:
	var at := n
	for i in 4:
		if at == null:
			break
		if at.scene_file_path != "":
			return at.scene_file_path.get_file().to_lower()
		at = at.get_parent()
	return String(n.name).to_lower()


func _on_road_tile() -> bool:
	var scene := get_tree().current_scene
	if scene != _road_grids_scene:
		_road_grids_scene = scene
		_road_grids = scene.find_children("*", "RoadGrid", true, false) if scene else []
	var p := _bike.global_position
	for grid in _road_grids:
		if not is_instance_valid(grid):
			continue
		var half: float = grid.cell_size * 0.5
		for tile in grid.get_children():
			if not tile is Node3D:
				continue
			var cells: int = int(tile.get_meta("footprint_cells", 1))
			var d: Vector3 = (tile as Node3D).global_position - p
			if absf(d.x) <= half * cells and absf(d.z) <= half * cells:
				return true
	return false


func _setup_bell_input() -> void:
	if InputMap.has_action("bike_bell"):
		return
	InputMap.add_action("bike_bell")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	InputMap.action_add_event("bike_bell", key)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	InputMap.action_add_event("bike_bell", pad)
