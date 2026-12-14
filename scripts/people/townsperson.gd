class_name Townsperson
extends Node3D
## What every neighbor, kid, pet and squirrel has in common.
##
## * Finds the player's bike and keeps out of its way (nobody here has a
##   collision shape, so the bike can never crash into them; they step,
##   steer or scamper aside instead).
## * Stands on the ground (follows hills, curbs and sidewalks).
## * Goes indoors at night when the level has a DayNight node, and comes
##   back out in the morning.
## * Stops thinking when the player is far away, and isn't drawn past
##   `active_distance`, so a busy street stays fast on the Steam Deck.
##
## The model (a .glb from tools/blender, people.py) is the child called
## "Model". Its parts are found by name (Hips, Torso, LegL, Body, Tail...).

## Go home and inside when it gets dark, and come back out in the morning.
@export var goes_inside_at_night := true
## Past this distance from the player they stop moving and aren't drawn.
@export var active_distance := 55.0

## Where they were placed. They go back here at night.
var home: Transform3D
var player: Node3D
var model: Node3D
## True while it's night (with a little overlap so dusk doesn't flicker).
var night := false
## True while they're indoors (hidden) for the night.
var inside := false
## Seconds since the level started (drives idle wiggles).
var clock := 0.0

## Physics layer (20) for the invisible copies of the road tiles that people
## walk on. Road tiles have no collision (the bike rides on the terrain), but
## their sidewalks and curbs are raised, so people need something to stand on.
## Only these rays look at this layer, so the bike never feels it.
const WALK_LAYER := 1 << 19

const SHADOW_PARTS := ["Torso", "Hips", "Head", "LegL", "LegR", "Body", "Bike", "Scooter"]

static var _cache := {}  # scene -> { player, day_night, trees }

var _ray := PhysicsRayQueryParameters3D.new()
var _check_timer := 0.0
var _player_prev := Vector3.ZERO
## How fast the player is moving (m/s), measured here.
var player_speed := 0.0
var player_velocity := Vector3.ZERO


func _ready() -> void:
	home = global_transform
	model = get_node_or_null("Model")
	clock = randf() * 10.0
	_ray.collision_mask = 1 | WALK_LAYER
	_ray.hit_back_faces = false
	for gi in find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		g.visibility_range_end = active_distance
		g.visibility_range_end_margin = 4.0
		if g is MeshInstance3D:
			_merge_colors(g as MeshInstance3D)
		# Only the big parts cast shadows: the shadow still reads as a person
		# or a dog, for far fewer draw calls (shadows are drawn 2-4 times).
		if not String(g.name) in SHADOW_PARTS:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_setup()


## Called once at the start (for subclasses).
func _setup() -> void:
	pass


## Called every physics tick while the player is near enough (for subclasses).
func _tick(_delta: float) -> void:
	pass


## Called when night falls / morning comes (for subclasses).
func _on_night_changed() -> void:
	pass


func _physics_process(delta: float) -> void:
	clock += delta
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 0.5
		_find_things()
		_check_night()
	if player != null:
		var p := player.global_position
		var v := (p - _player_prev) / maxf(delta, 0.0001)
		_player_prev = p
		player_velocity = player_velocity.lerp(Vector3(v.x, 0, v.z), clampf(delta * 8.0, 0.0, 1.0))
		player_speed = player_velocity.length()
		if global_position.distance_to(p) > active_distance:
			return
	if inside:
		return
	_tick(delta)


# --- Finding the player, the clock and the trees -----------------------------

func _level() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else get_tree().root


func _shared() -> Dictionary:
	var level := _level()
	var key := level.get_instance_id()
	if not _cache.has(key):
		_cache.clear()  # a new level: forget the old one
		_cache[key] = {}
	return _cache[key]


func _find_things() -> void:
	var shared := _shared()
	if not is_instance_valid(shared.get("player")):
		shared["player"] = null
		for n in _level().find_children("*", "CharacterBody3D", true, false):
			if n is BikePlayer:
				shared["player"] = n
				break
		if shared["player"] != null:
			_player_prev = shared["player"].global_position
	player = shared["player"]
	if not is_instance_valid(shared.get("day_night")):
		shared["day_night"] = null
		for n in _level().find_children("*", "Node", true, false):
			if n is DayNight:
				shared["day_night"] = n
				break
	if player != null:
		_ray.exclude = [player.get_rid()]
	if not shared.has("walk_surfaces"):
		shared["walk_surfaces"] = true
		_make_walk_surfaces.call_deferred()


func _make_walk_surfaces() -> void:
	var grid := _level().find_child("RoadGrid", true, false)
	if grid == null:
		return
	var shapes := {}  # mesh -> shape, shared by every copy of a tile
	for mi in grid.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		if not shapes.has(mesh):
			shapes[mesh] = mesh.create_trimesh_shape()
		var body := StaticBody3D.new()
		body.name = "WalkSurface"
		body.collision_layer = WALK_LAYER
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = shapes[mesh]
		body.add_child(col)
		mi.add_child(body)


func day_night() -> DayNight:
	return _shared().get("day_night")


func _check_night() -> void:
	var dn := day_night()
	var was := night
	if dn == null or not goes_inside_at_night:
		night = false
	elif night:
		night = dn.lights_on() > 0.3
	else:
		night = dn.lights_on() > 0.75
	if night != was:
		_on_night_changed()
	if not night and inside:
		come_out()


## Every tree in the level: Array of { "pos": base position, "radius": trunk radius }.
## Found once and shared by all the squirrels.
func trees() -> Array:
	var shared := _shared()
	if not shared.has("trees"):
		var out: Array = []
		for n in _level().find_children("*", "Node3D", true, false):
			var file: String = n.scene_file_path.get_file().to_lower()
			if file == "" or not _is_tree(file):
				continue
			var radius := 0.25
			for c in n.get_children():
				if c is CollisionShape3D and c.shape is BoxShape3D:
					radius = minf(c.shape.size.x, c.shape.size.z) * 0.5 * n.global_basis.get_scale().x * 0.8
			out.append({"pos": n.global_position, "radius": clampf(radius, 0.1, 0.6)})
		shared["trees"] = out
	return shared["trees"]


static func _is_tree(file: String) -> bool:
	for w in ["tree", "oak", "maple", "dogwood", "myrtle", "pine"]:
		if file.contains(w) and not file.contains("arborvitae") and not file.contains("house"):
			return true
	return false


# --- Moving about --------------------------------------------------------------

## Height of the ground under a point (or the point's own height if nothing is there).
func ground_height(at: Vector3, from_above := 1.2) -> float:
	_ray.from = at + Vector3.UP * from_above
	_ray.to = at + Vector3.DOWN * 3.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.position.y if hit else at.y


## Something solid in the way between two points (at knee height)?
func blocked(from: Vector3, to: Vector3, height := 0.5) -> Dictionary:
	_ray.from = from + Vector3.UP * height
	_ray.to = to + Vector3.UP * height
	return get_world_3d().direct_space_state.intersect_ray(_ray)


## Keep the feet on the ground, smoothly.
func snap_to_ground(delta: float, from_above := 1.2) -> void:
	var y := ground_height(global_position, from_above)
	global_position.y = lerpf(global_position.y, y, clampf(delta * 14.0, 0.0, 1.0))


## Which way the model looks, flat (models face +Z).
func facing() -> Vector3:
	var f := global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD


## Turn to face a flat direction, at most `rate` radians per second.
func turn_toward(dir: Vector3, rate: float, delta: float) -> float:
	dir.y = 0.0
	if dir.length() < 0.001:
		return 0.0
	var want := atan2(dir.x, dir.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	var step := clampf(diff, -rate * delta, rate * delta)
	rotation.y += step
	return diff


## Flat distance and direction to the player (INF when there is no player).
func player_distance() -> float:
	if player == null:
		return INF
	var d := player.global_position - global_position
	d.y = 0.0
	return d.length()


func to_player() -> Vector3:
	if player == null:
		return Vector3.ZERO
	var d := player.global_position - global_position
	d.y = 0.0
	return d


## Gently get out of the bike's way: slide away when it's closer than
## `radius`. Returns true while moving aside.
func make_room(radius: float, delta: float, push_speed := 2.5) -> bool:
	var d := player_distance()
	if d >= radius:
		return false
	var away := -to_player().normalized()
	if away.length() < 0.5:
		away = -facing()
	# Step to the side of the bike's path rather than straight ahead of it
	if player_speed > 1.0:
		var side := player_velocity.normalized().cross(Vector3.UP)
		away = (away + side * signf(side.dot(away) + 0.001) * 0.8).normalized()
	global_position += away * push_speed * (1.0 - d / radius) * delta
	return true


# --- Night ----------------------------------------------------------------------

## Hide for the night (they're inside the house).
func go_inside() -> void:
	inside = true
	visible = false


## Morning: back where they started.
func come_out() -> void:
	inside = false
	visible = true
	global_transform = home
	_on_came_out()


func _on_came_out() -> void:
	pass


# --- Fewer draw calls ------------------------------------------------------------

static var _merged := {}  # source mesh -> merged mesh (shared by every copy)
static var _shared_material: StandardMaterial3D


## Every color of a part is its own surface in the .glb (one draw call each).
## Fold them into one surface with the colors stored on the vertices, so each
## part draws once. Done once per model and shared by every copy of it.
static func _merge_colors(mi: MeshInstance3D) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null or src.get_surface_count() < 2:
		return
	if not _merged.has(src):
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for i in src.get_surface_count():
			var arrays := src.surface_get_arrays(i)
			var mat := src.surface_get_material(i) as BaseMaterial3D
			var col := mat.albedo_color if mat else Color.WHITE
			var base := verts.size()
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			verts.append_array(v)
			normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			for _k in v.size():
				colors.append(col)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null or idx.is_empty():
				idx = PackedInt32Array(range(v.size()))
			for k in idx:
				indices.append(base + k)
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = verts
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_INDEX] = indices
		var merged := ArrayMesh.new()
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		if _shared_material == null:
			_shared_material = StandardMaterial3D.new()
			_shared_material.vertex_color_use_as_albedo = true
			_shared_material.vertex_color_is_srgb = true
			_shared_material.roughness = 0.8
		merged.surface_set_material(0, _shared_material)
		_merged[src] = merged
	mi.mesh = _merged[src]


## Find a model part by name, or null.
func part(part_name: String) -> Node3D:
	if model == null:
		return null
	return model.find_child(part_name, true, false) as Node3D
