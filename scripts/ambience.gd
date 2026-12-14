extends Node
## The neighborhood's background sounds. Made by the Sound autoload, so
## every level gets them without adding anything.
##
## By day: birds singing in the trees around you, now and then a dog barking
## down the street. At night: crickets and, once in a while, an owl. When the
## level's Season node has the wind on, a soft breeze plays too.
##
## It follows the level's DayNight node (no DayNight means always day) and
## pauses with the game.

## Seconds between bird songs in full daylight (random, between these).
const BIRD_GAP := Vector2(2.5, 7.0)
## Seconds between far-off dog barks.
const DOG_GAP := Vector2(25.0, 60.0)
## Seconds between owl hoots at night.
const OWL_GAP := Vector2(18.0, 40.0)
## How loud the loops are at full strength (dB).
const WIND_DB := -14.0
const CRICKETS_DB := -12.0

var _wind: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _day_night: Node
var _season: Node
var _scene: Node
var _bird_in := 2.0
var _dog_in := 15.0
var _owl_in := 10.0
var _wind_level := 0.0
var _pets: Array = []  # [weakref to Pet, was following, seconds to next woof]
var _pet_check := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_wind = _loop("wind")
	_crickets = _loop("crickets")


func _loop(key: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = get_parent().stream(key)
	p.volume_db = -80.0
	add_child(p)
	return p


## Lets a dog say "woof" when it runs along with the bike.
func add_pet(pet: Node) -> void:
	_pets.append([weakref(pet), false, 0.0])


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_fade(_wind, 0.0, delta)
		_fade(_crickets, 0.0, delta)
		return
	_find_level_nodes()
	var day := 1.0
	if _day_night and _day_night.has_method("daylight"):
		day = _day_night.daylight()
	var windy := true
	if _season and "wind" in _season:
		windy = _season.wind

	_wind_level = move_toward(_wind_level, 1.0 if windy else 0.25, delta * 0.3)
	_fade(_wind, _wind_level, delta, WIND_DB)
	_fade(_crickets, clampf(1.0 - day * 1.6, 0.0, 1.0), delta, CRICKETS_DB)

	var here := cam.global_position
	_bird_in -= delta * day
	if _bird_in <= 0.0:
		_bird_in = randf_range(BIRD_GAP.x, BIRD_GAP.y)
		if day > 0.3:
			var key := "bird_%d" % randi_range(1, 4)
			get_parent().play_at(key, _around(here, 10.0, 28.0, 6.0), -4.0, randf_range(0.92, 1.1), 12.0)
	_dog_in -= delta * day
	if _dog_in <= 0.0:
		_dog_in = randf_range(DOG_GAP.x, DOG_GAP.y)
		get_parent().play_at("dog_far", _around(here, 30.0, 50.0, 0.5), -2.0, randf_range(0.9, 1.15), 20.0)
	_owl_in -= delta * (1.0 - day)
	if _owl_in <= 0.0:
		_owl_in = randf_range(OWL_GAP.x, OWL_GAP.y)
		if day < 0.3:
			get_parent().play_at("owl", _around(here, 20.0, 35.0, 8.0), -2.0, randf_range(0.95, 1.05), 18.0)

	_pet_check -= delta
	if _pet_check <= 0.0:
		_check_pets(0.25 - _pet_check)
		_pet_check = 0.25


func _check_pets(step: float) -> void:
	var keep: Array = []
	for entry in _pets:
		var pet: Node = entry[0].get_ref()
		if pet == null:
			continue
		keep.append(entry)
		if not pet.is_inside_tree() or not pet.visible or pet.get("kind") != Pet.Kind.DOG:
			continue
		var following: bool = pet.get("state") == Pet.State.FOLLOW
		entry[2] -= step
		# A woof when the dog starts running along, then now and then.
		if following and (not entry[1] or entry[2] <= 0.0):
			if not entry[1] or randf() < 0.5:
				get_parent().play_at("dog_woof", pet.global_position + Vector3.UP * 0.5, -3.0, randf_range(0.9, 1.2), 8.0)
			entry[2] = randf_range(4.0, 8.0)
		entry[1] = following
	_pets = keep


# A random spot around the listener, between near and far meters away.
func _around(center: Vector3, near: float, far: float, up: float) -> Vector3:
	var a := randf() * TAU
	var r := randf_range(near, far)
	return center + Vector3(cos(a) * r, up, sin(a) * r)


func _fade(p: AudioStreamPlayer, level: float, delta: float, full_db := 0.0) -> void:
	var cur := db_to_linear(p.volume_db) / db_to_linear(full_db)
	cur = move_toward(cur, level, delta * 0.5)
	if cur <= 0.001:
		p.volume_db = -80.0
		if p.playing:
			p.stop()
		return
	p.volume_db = full_db + linear_to_db(cur)
	if not p.playing:
		p.play(randf() * 2.0)


func _find_level_nodes() -> void:
	var scene := get_tree().current_scene
	if scene == _scene and (_day_night == null or is_instance_valid(_day_night)):
		return
	_scene = scene
	_day_night = null
	_season = null
	if scene == null:
		return
	for n in scene.find_children("*", "Node", true, false):
		if _day_night == null and n is DayNight:
			_day_night = n
		elif _season == null and n is Season:
			_season = n
