class_name DayNight
extends Node
## Turns day into night and back while you play.
##
## Put one in a level (the test street and new neighborhoods have one). It
## moves the sun across the sky, dims the sky and the light at dusk, brings
## out a cool moonlight at night, and turns on the night lights: the string
## lights on the street trees, the lamp posts, the Christmas lights on the
## houses, and any light in the "night_lights" group. A light in that group can
## have its own night brightness in a "night_energy" metadata value.
##
## Press F8 in the game to jump ahead 3 hours (handy to see the night).
##
## It works with the Season node: the daytime sun color and strength come
## from the season, and the sky and fog are dimmed from whatever look the
## season picked.

## The time when the level starts, in hours (14.5 is 2:30 in the afternoon).
@export_range(0.0, 24.0, 0.25) var start_time := 14.5
## Real minutes for the day part (6 AM to 8 PM).
@export_range(0.5, 60.0, 0.5) var day_minutes := 8.0
## Real minutes for the night part (8 PM to 6 AM). Kept short so kids are
## soon back in the daylight.
@export_range(0.5, 60.0, 0.5) var night_minutes := 3.0
## Stop the clock (the time stays at start_time).
@export var paused := false
## Compass direction the sun rises from, in degrees (0 = north, -Z).
@export_range(-180.0, 180.0) var sunrise_direction := 100.0
## How high the sun gets at noon, in degrees.
@export_range(10.0, 90.0) var noon_height := 55.0

@export_group("Night")
## How bright the moonlight is (a cool blue light so you can still see).
@export var moon_energy := 0.22
@export var moon_color := Color(0.62, 0.72, 1.0)
## How much sky and ambient light is left in the middle of the night (0-1).
@export_range(0.0, 1.0) var night_sky := 0.07
## How bright the glowing bulbs (string lights, lamps) get at night.
@export var bulb_glow := 12.0
## Energy of the real lights (OmniLight3D in the "night_lights" group) at night.
@export var night_light_energy := 3.0

## The time of day right now, in hours (0-24).
var time := 14.5

const GLOW_MATERIALS := ["BulbWarm", "LampGlow"]
const DAY_START := 6.0
const DAY_END := 20.0

var _sun: DirectionalLight3D
var _season: Node
var _env_base := {}  # Environment -> its daytime values
var _glow := []  # [material, daytime emission energy]
var _scanned := false


func _ready() -> void:
	time = start_time
	var level := get_parent()
	for n in level.find_children("*", "DirectionalLight3D", true, false):
		_sun = n
		break
	for n in level.find_children("*", "Node", true, false):
		if n.get_script() != null and n.get_script().get_global_name() == "Season":
			_season = n
			break
	get_tree().node_added.connect(_on_node_added)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		time = fmod(time + 3.0, 24.0)


func _process(delta: float) -> void:
	if not _scanned:
		_scanned = true
		_scan(get_parent())
	if not paused:
		var is_day := time >= DAY_START and time < DAY_END
		var hours_per_minute := (DAY_END - DAY_START) / day_minutes if is_day else (24.0 - DAY_END + DAY_START) / night_minutes
		time = fmod(time + hours_per_minute * delta / 60.0, 24.0)
	_apply()


## 1 in full daylight, 0 at night, smooth at dawn and dusk.
func daylight() -> float:
	return clampf(_sun_height() / 12.0 + 0.15, 0.0, 1.0)


## How far the night lights are on (0-1). They come on a bit before dark.
func lights_on() -> float:
	return 1.0 - smoothstep(-2.0, 8.0, _sun_height())


# Sun height above the horizon in degrees (negative at night).
func _sun_height() -> float:
	var day_part := (time - DAY_START) / (DAY_END - DAY_START)  # 0 at sunrise, 1 at sunset
	if time >= DAY_START and time < DAY_END:
		return sin(day_part * PI) * noon_height
	# Night: dip below the horizon and back
	var night_t := fmod(time - DAY_END + 24.0, 24.0) / (24.0 - DAY_END + DAY_START)
	return -sin(night_t * PI) * 30.0


func _apply() -> void:
	var day := daylight()
	var night := lights_on()
	var h := _sun_height()
	if _sun != null:
		var day_part := clampf((time - DAY_START) / (DAY_END - DAY_START), 0.0, 1.0)
		var yaw := deg_to_rad(sunrise_direction) - day_part * PI  # east to west through the south
		var height := deg_to_rad(maxf(h, 4.0))
		var day_color := Color(1, 0.93, 0.82)
		var day_energy := 0.9
		if _season != null:
			var autumn: bool = _season.season == 1
			day_color = _season.autumn_sun_color if autumn else _season.summer_sun_color
			day_energy = _season.autumn_sun_energy if autumn else _season.summer_sun_energy
		# Warmer and dimmer near sunrise and sunset
		var low := 1.0 - smoothstep(0.0, 20.0, h)
		var sun_color := day_color.lerp(Color(1.0, 0.62, 0.38), low * 0.8)
		var sun_energy := day_energy * clampf(h / 10.0, 0.0, 1.0)
		if h > 0.0:
			_sun.rotation = Vector3(-height, yaw, 0.0)
			_sun.light_color = sun_color
			_sun.light_energy = sun_energy
		else:
			# Moonlight from high up across the sky
			_sun.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(sunrise_direction + 160.0), 0.0)
			_sun.light_color = moon_color
			_sun.light_energy = moon_energy * smoothstep(0.0, -6.0, h)
	for env_node in get_parent().find_children("*", "WorldEnvironment", true, false):
		_dim(env_node.environment, day)
	for i in range(_glow.size() - 1, -1, -1):
		var entry: Array = _glow[i]
		var mat: BaseMaterial3D = entry[0]
		if not is_instance_valid(mat):
			_glow.remove_at(i)
			continue
		mat.emission_energy_multiplier = lerpf(entry[1], maxf(entry[1], bulb_glow), night)
	ChristmasLights.set_night(night)
	for light in get_tree().get_nodes_in_group("night_lights"):
		if light is Light3D:
			light.light_energy = float(light.get_meta("night_energy", night_light_energy)) * night
			light.visible = night > 0.01


func _dim(env: Environment, day: float) -> void:
	if env == null:
		return
	if not _env_base.has(env):
		_env_base[env] = {
			"bg": env.background_energy_multiplier,
			"ambient": env.ambient_light_energy,
			"fog": env.fog_light_energy,
			"exposure": env.tonemap_exposure,
		}
	var base: Dictionary = _env_base[env]
	var k := lerpf(night_sky, 1.0, day)
	env.background_energy_multiplier = base.bg * k
	env.ambient_light_energy = base.ambient * lerpf(night_sky * 1.6, 1.0, day)
	env.fog_light_energy = base.fog * k
	# Open the "eyes" up a little at night, so it's dark but still easy to see
	env.tonemap_exposure = base.exposure * lerpf(1.15, 1.0, day)


func _scan(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_add_glow(mi)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		_add_glow.call_deferred(node)


func _add_glow(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi) or mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(s)
		if mat is BaseMaterial3D and mat.resource_name in GLOW_MATERIALS:
			var known := false
			for entry in _glow:
				known = known or entry[0] == mat
			if not known:
				_glow.append([mat, mat.emission_energy_multiplier])
