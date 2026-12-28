class_name DayNight
extends Node
## Turns day into night and back while you play.
##
## Put one in a level (the test street and new neighborhoods have one). It
## moves the sun across the sky, dims the sky and the light at dusk, brings
## out a cool moonlight at night, and turns on the night lights: the string
## lights on the street trees, the lamp posts, the Christmas lights on the
## houses, and any light in the "night_lights" group. A light in that group can
## have its own night brightness in a "night_energy" metadata value. At night
## the player's bike gets a small headlight too (see bike_light).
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
## How bright the moonlight is (a faint cool blue light, just enough to
## make out the street).
@export var moon_energy := 0.1
@export var moon_color := Color(0.62, 0.72, 1.0)
## How much sky and ambient light is left in the middle of the night (0-1).
## Low, so it really feels like being out on the street at night: you see
## mostly what the street lamps, porch lights and string lights light up.
@export_range(0.0, 1.0) var night_sky := 0.035
## The night sky's colors (top and down by the trees) and the night haze.
@export var night_sky_top := Color(0.035, 0.05, 0.11)
@export var night_sky_horizon := Color(0.09, 0.1, 0.16)
@export var night_fog := Color(0.1, 0.12, 0.2)
## How bright the glowing bulbs (string lights, lamps) get at night.
@export var bulb_glow := 12.0
## Energy of the real lights (OmniLight3D in the "night_lights" group) at night.
@export var night_light_energy := 3.0
## Give the player's bike a little headlight at night (and a faint glow on
## the kid), so you can see where you're going on a dark street.
@export var bike_light := true

## How gray the weather is (0-1): Weather turns this up in the rain.
var weather_dim := 0.0

## The time of day right now, in hours (0-24).
var time := 14.5

const GLOW_MATERIALS := ["BulbWarm", "LampGlow"]
const DAY_START := 6.0
const DAY_END := 20.0

var _sun: DirectionalLight3D
var _season: Node
var _env_base := {}  # Environment -> its daytime values
var _sky_base := {}  # ProceduralSkyMaterial -> its daytime colors
var _glow := []  # [material, daytime emission energy]
var _scanned := false
var _bike_lights: Array[Light3D] = []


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
			day_color = _season.sun_color()
			day_energy = _season.sun_energy()
		# Warmer and dimmer near sunrise and sunset
		var low := 1.0 - smoothstep(0.0, 20.0, h)
		var sun_color := day_color.lerp(Color(1.0, 0.62, 0.38), low * 0.8)
		var sun_energy := day_energy * clampf(h / 10.0, 0.0, 1.0) * (1.0 - 0.7 * weather_dim)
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
	PropScatter.set_night(night)
	for i in range(_bike_lights.size() - 1, -1, -1):
		var bl := _bike_lights[i]
		if not is_instance_valid(bl):
			_bike_lights.remove_at(i)
			continue
		bl.light_energy = float(bl.get_meta("night_energy")) * night
		bl.visible = night > 0.01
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
			"fog_color": env.fog_light_color,
		}
	var base: Dictionary = _env_base[env]
	var k := lerpf(night_sky, 1.0, day)
	var gray := 1.0 - 0.2 * weather_dim * day
	env.background_energy_multiplier = base.bg * k * gray
	env.ambient_light_energy = base.ambient * lerpf(night_sky, 1.0, day) * gray
	env.fog_light_energy = base.fog * k * gray
	env.fog_light_color = night_fog.lerp(base.fog_color, day)
	env.tonemap_exposure = base.exposure
	# Turn the sky from daytime grey/blue to a deep night blue
	var sky_mat := env.sky.sky_material if env.sky != null else null
	if sky_mat is ProceduralSkyMaterial:
		if not _sky_base.has(sky_mat):
			_sky_base[sky_mat] = [sky_mat.sky_top_color, sky_mat.sky_horizon_color,
				sky_mat.ground_horizon_color, sky_mat.ground_bottom_color]
		var sb: Array = _sky_base[sky_mat]
		var dusk := smoothstep(0.0, 0.6, day)
		var rain_sky := Color(0.5, 0.54, 0.6)
		sky_mat.sky_top_color = night_sky_top.lerp(sb[0].lerp(rain_sky, weather_dim * 0.85), dusk)
		sky_mat.sky_horizon_color = night_sky_horizon.lerp(sb[1].lerp(rain_sky * 1.15, weather_dim * 0.85), dusk)
		sky_mat.ground_horizon_color = night_sky_horizon.lerp(sb[2], dusk)
		sky_mat.ground_bottom_color = night_sky_top.lerp(sb[3], dusk)


func _scan(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_add_glow(mi)
	for b in root.find_children("*", "BikePlayer", true, false):
		_add_bike_light(b)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		_add_glow.call_deferred(node)
	elif node is BikePlayer:
		_add_bike_light.call_deferred(node)


# A headlight on the handlebars (it leans with the bike) and a soft glow
# around the kid. Added while playing, so the bike scene itself isn't changed.
func _add_bike_light(bike: Node) -> void:
	if not bike_light or not is_instance_valid(bike) or bike.has_meta("night_lights_added"):
		return
	var mount: Node = bike.get_node_or_null("Lean/Visual")
	if mount == null:
		mount = bike
	var head := SpotLight3D.new()
	head.name = "NightHeadlight"
	head.light_color = Color(1.0, 0.95, 0.82)
	head.spot_range = 16.0
	head.spot_angle = 28.0
	head.spot_attenuation = 0.8
	head.position = Vector3(0, 1.0, -0.7)
	head.rotation = Vector3(deg_to_rad(-9.0), 0, 0)
	head.set_meta("night_energy", 3.0)
	mount.add_child(head)
	var glow := OmniLight3D.new()
	glow.name = "NightGlow"
	glow.light_color = Color(0.75, 0.8, 1.0)
	glow.omni_range = 3.0
	glow.position = Vector3(0, 2.2, 0.6)
	glow.set_meta("night_energy", 0.35)
	mount.add_child(glow)
	for l: Light3D in [head, glow]:
		l.shadow_enabled = false
		l.light_energy = 0.0
		l.visible = false
		_bike_lights.append(l)
	bike.set_meta("night_lights_added", true)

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
