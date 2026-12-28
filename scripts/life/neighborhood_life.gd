class_name NeighborhoodLife
extends Node3D
## Brings a neighborhood to life while you play: lit windows at dusk,
## neighbors on their porches, sprinklers, kids playing outside, flags and
## wind chimes, birds and butterflies, fireflies, chimney smoke, clouds, rain
## showers, open garages and yard sales. The delivery and pickup jobs are
## part of it too (scripts/quests/), and so are the friends who ride along with
## you (scripts/friends/).
##
## You don't need to add it: the Life autoload puts one in every level that
## has a Season node, so neighborhoods drawn in the Map tab get all of this
## too. Nothing is saved into the level. To turn parts off or change how
## much there is, add a NeighborhoodLife node to a level yourself and set it
## up in the Inspector; the autoload then leaves that level alone.
##
## The trucks (ice cream, mail, garbage) belong to the Traffic node.

@export var window_lights := true
@export var porches := true
@export var sprinklers := true
@export var kids_playing := true
@export var wind_things := true
@export var birds_and_butterflies := true
@export var fireflies := true
@export var chimney_smoke := true
@export var clouds := true
@export var rain := true
@export var garages := true
@export var yard_sales := true
## Delivery and pickup jobs, starting from the player's house.
@export var quests := true
## Ring the bell at a house, and a friend might come out to ride with you.
@export var friends := true

## Houses in the level: { node, model (HouseModel), dice (0-1), near (to the start) }.
var houses: Array[Dictionary] = []
var season: Season
var day_night: DayNight
var player: BikePlayer
var terrain: Terrain
var weather: Weather
## The street's middle lines: Array of PackedVector3Array.
var streets: Array = []
## True once everything is in place.
var ready_done := false

var _map: StreetMap
var _book: AddressBook
var _taken: Array = []  # [Vector2, radius]: spots on the lawns already used
var _cells := {}  # Vector2i -> Array of street segments [a, b]
var _bulbs: Array = []  # the round ends of dead-end streets: [middle, radius]
var _ray := PhysicsRayQueryParameters3D.new()

const CELL := 24.0


func _ready() -> void:
	# Wait until the streets and yards are solid, so things stand on them.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_look_around()
	if window_lights:
		add_child(WindowLights.new())
	if porches:
		add_child(PorchLife.new())
	if yard_sales:
		add_child(YardSales.new())
	if kids_playing:
		add_child(KidsPlaying.new())
	if sprinklers:
		add_child(Sprinklers.new())
	if wind_things:
		add_child(WindThings.new())
	if garages:
		add_child(OpenGarages.new())
	if birds_and_butterflies or fireflies:
		add_child(Flyers.new())
	if chimney_smoke or clouds:
		add_child(SkyLife.new())
	if rain:
		weather = Weather.new()
		add_child(weather)
	ready_done = true
	if quests:
		add_child(Quests.new())
	if friends:
		add_child(Friends.new())


func level() -> Node:
	return get_parent()


## The streets as lines, for finding the way. Made once, when first needed.
func street_map() -> StreetMap:
	if _map == null:
		_map = StreetMap.of(level())
	return _map


## Every house's address and family.
func address_book() -> AddressBook:
	if _book == null:
		_book = AddressBook.of(self, street_map())
	return _book


func _look_around() -> void:
	_ray.collision_mask = 1 | Townsperson.WALK_LAYER
	for n in level().find_children("*", "", true, false):
		if n is Season and season == null:
			season = n
		elif n is DayNight and day_night == null:
			day_night = n
		elif n is BikePlayer and player == null:
			player = n
		elif n is Terrain and terrain == null:
			terrain = n
		elif n is Street:
			var line: PackedVector3Array = n.centerline(3.0)
			streets.append(line)
			if n.start_end == Street.End.CUL_DE_SAC:
				_bulbs.append(_bulb(line[0], line[1], n.culdesac_radius))
			if n.finish_end == Street.End.CUL_DE_SAC:
				_bulbs.append(_bulb(line[line.size() - 1], line[line.size() - 2], n.culdesac_radius))
		elif n is PropScatter:
			_note_scatter(n)
		elif n is Node3D and n.scene_file_path != "":
			_note(n)
	for line: PackedVector3Array in streets:
		for i in line.size() - 1:
			var key := Vector2i(floori(line[i].x / CELL), floori(line[i].z / CELL))
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append([line[i], line[i + 1]])
	if player != null:
		_ray.exclude = [player.get_rid()]
	# The start of the ride is where people look first.
	houses.sort_custom(func(a, b): return a.near < b.near)


## Same place as StreetNetwork puts it: a little past the end.
func _bulb(end: Vector3, before: Vector3, radius: float) -> Array:
	var way := end - before
	way.y = 0.0
	return [end + way.normalized() * (radius - StreetNetwork.ROAD) * 0.5, radius]


func _note(n: Node3D) -> void:
	if not n.scene_file_path.ends_with(".tscn"):
		return  # the model inside a prop, not the prop
	var file := n.scene_file_path.get_file().get_basename()
	if file.begins_with("house_"):
		if file.begins_with("house_frame"):
			return
		var hm := HouseModel.of(n.scene_file_path)
		var p := n.global_position
		var start := p.distance_to(_start())
		houses.append({"node": n, "model": hm, "near": start,
			"dice": fposmod(sin(p.x * 12.9898 + p.z * 78.233) * 43758.5453, 1.0)})
		return
	if file.begins_with("leaf_") and not file.begins_with("leaf_pile"):
		return
	for flat in ["lawn_", "dirt_bare", "road_", "sidewalk_"]:
		if file.begins_with(flat):
			return
	var r := 0.8
	if file.begins_with("car_") or file == "station_wagon":
		r = 2.6
	elif file.contains("oak") or file.begins_with("tree_"):
		r = 1.1
	elif file.begins_with("hedge") or file.begins_with("fence") or file.contains("fence"):
		r = 1.8
	elif file in ["corner_store", "school", "skate_park", "playground_ground", "pond", "bmx_dirt_jumps", "treehouse", "backyard_fort"]:
		r = 14.0
	_taken.append([Vector2(n.global_position.x, n.global_position.z), r])


func _start() -> Vector3:
	if player == null:
		for n in level().find_children("*", "CharacterBody3D", true, false):
			if n is BikePlayer:
				player = n
				break
	return player.global_position if player != null else Vector3.ZERO


## Bushes, bikes left on the lawn, pumpkins... (flat things don't count).
func _note_scatter(sc: PropScatter) -> void:
	if sc.prop == null:
		return
	var file := sc.prop.resource_path.get_file().get_basename()
	for flat in ["chalk_", "leaf_", "mulch_", "concrete_"]:
		if file.begins_with(flat) and file != "chalk_bucket":
			return
	var r := 1.0 if file.contains("bed") or file.begins_with("inflatable") or file == "scarecrow" else 0.45
	for i in sc.count():
		var p := sc.transform_at(i).origin
		_taken.append([Vector2(p.x, p.z), r])


# --- Asking about the level ----------------------------------------------------------

## Dice for one house, the same every time (salt gives different rolls).
func roll(house: Dictionary, salt: int) -> float:
	var p: Vector3 = house.node.global_position
	return fposmod(sin(p.x * 12.9898 + p.z * 78.233 + salt * 37.719) * 43758.5453, 1.0)


## Nothing else within `radius` of a spot?
func free_at(p: Vector3, radius: float) -> bool:
	var q := Vector2(p.x, p.z)
	for t in _taken:
		if q.distance_squared_to(t[0]) < (radius + float(t[1])) * (radius + float(t[1])):
			return false
	return true


func claim(p: Vector3, radius: float) -> void:
	_taken.append([Vector2(p.x, p.z), radius])


## The ground (or sidewalk) under a point.
func ground(p: Vector3) -> Vector3:
	var guess := terrain.height_at(p) if terrain != null else p.y
	_ray.from = Vector3(p.x, guess + 1.5, p.z)
	_ray.to = Vector3(p.x, guess - 3.0, p.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return Vector3(p.x, hit.position.y if hit else guess, p.z)


## Distance (flat) from the middle of the nearest street, up to about 24 m.
func from_street(p: Vector3) -> float:
	var best := 1.0e6
	var cx := floori(p.x / CELL)
	var cz := floori(p.z / CELL)
	var q := Vector2(p.x, p.z)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for seg in _cells.get(Vector2i(cx + dx, cz + dz), []):
				var a := Vector2(seg[0].x, seg[0].z)
				var b := Vector2(seg[1].x, seg[1].z)
				best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
	for b in _bulbs:
		var away := q.distance_to(Vector2(b[0].x, b[0].z)) - (float(b[1]) - StreetNetwork.ROAD)
		best = minf(best, maxf(away, 0.0))
	return best


## A clear round spot on a house's front lawn, away from the driveway, the
## front walk and the sidewalk, or null when there isn't one.
func lawn_spot(house: Dictionary, radius: float) -> Variant:
	var hm: HouseModel = house.model
	if hm.lawn_y > 0.0:
		return null  # raised yards are small and full of steps
	var node: Node3D = house.node
	var turn := roll(house, 91)
	for ring in 8:
		for k in 13:
			var x := lerpf(-hm.half_width + 0.5, hm.half_width - 0.5, fposmod(k / 13.0 + turn, 1.0))
			var local := Vector3(x, 0.0, hm.front + radius * 0.8 + 0.6 + ring * 1.0)
			if _on_paving(hm, x, radius * 0.8):
				continue
			var p := node.global_transform * local
			if from_street(p) < StreetNetwork.WALK + radius or not free_at(p, radius):
				continue
			var hit := ground(p)
			if absf(hit.y - node.global_position.y) > 2.5:
				continue
			return hit
	return null


## How far out (z, house space) the driveway or yard goes before the sidewalk.
func yard_end(house: Dictionary, x: float) -> float:
	var z: float = house.model.front
	for k in 40:
		if from_street(house.node.global_transform * Vector3(x, 0, z + 0.5)) < StreetNetwork.WALK + 0.2:
			break
		z += 0.5
	return z


func _on_paving(hm: HouseModel, x: float, radius: float) -> bool:
	for strip in hm.paths:
		if x > strip.x - radius and x < strip.y + radius:
			return true
	return false


## The season (Season.Kind), autumn when the level has no Season node.
func kind() -> int:
	return season.season if season != null else Season.Kind.AUTUMN


func is_night() -> bool:
	return day_night != null and day_night.lights_on() > 0.6


func is_raining() -> bool:
	return weather != null and weather.amount > 0.25


## The clock (0-24 hours).
func hour() -> float:
	return day_night.time if day_night != null else 14.0


func windy() -> float:
	return 1.0 if season == null or season.wind else 0.2


func player_at() -> Vector3:
	return player.global_position if player != null else Vector3.ZERO


## Low graphics: fewer moving things.
func low_quality() -> bool:
	var g := get_node_or_null("/root/Graphics")
	return g != null and int(g.quality) == 0
