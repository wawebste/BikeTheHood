class_name Traffic
extends Node3D
## Cars that drive around the neighborhood's streets, and the grown-ups and
## kids who shout "CAR!!!" when one comes near you.
##
## Put one Traffic node in a level that has a StreetNetwork (the curvy
## streets). It finds the streets by itself and keeps a few cars driving
## near the player: they stay in the right-hand lane, turn at corners and
## side streets, go round cul-de-sacs, slow down for bends and stop for the
## bike, kids, neighbors and pets in front of them. Cars that end up far
## away come back somewhere out of sight, so there is always traffic around.
##
## When the bike gets within `shout_distance` of a moving car, the nearest
## neighbor or kid shouts "CAR!!!" (a speech bubble and their voice). If
## nobody is around (or they are out of sight), a friend off screen shouts
## it and "CAR!!!" pops up on the screen, so you see it with the sound off
## too.
##
## The cars are the models made by tools/blender (cars.py). Their wheels are
## the parts WheelFL, WheelFR, WheelBL and WheelBR.
##
## Settings: the player can turn cars off (Settings > Cars driving).

## How many cars drive around at once (fewer on Low graphics).
@export_range(0, 20) var car_count := 7
## The car models to pick from (files in assets/, without ".glb").
@export var car_models: PackedStringArray = [
	"car_sedan_white", "station_wagon", "car_pickup_red", "car_pickup_black",
	"car_minivan_blue", "car_hatchback_yellow", "car_suv_green"]
## Normal driving speed on a straight street (m/s). 7 m/s is about 25 km/h
## (15 mph): neighborhood slow.
@export_range(2.0, 15.0, 0.5) var cruise_speed := 7.0
## Someone shouts "CAR!!!" when the bike gets this close to a moving car.
@export_range(4.0, 40.0, 0.5) var shout_distance := 16.0
## Seconds before anyone shouts again.
@export_range(1.0, 30.0, 0.5) var shout_cooldown := 6.0
## How far from the player cars are kept. Farther ones come back nearer.
@export_range(60.0, 400.0, 10.0) var keep_within := 170.0
## Size of the cars, like the parked ones and the houses ("storybook big").
@export var car_scale := 1.3

## Lanes, measured from the middle of the street to the right of the way a
## car is going. Parked cars sit 3.55 m out on the right of a street's own
## direction, so cars going that way keep to the middle (1.0) and cars going
## the other way use the far lane (2.6), away from the parked cars.
const LANE_WITH := 1.0
const LANE_AGAINST := 2.6
## Ends of streets this close (m) to another street's middle join it.
const JOIN := 6.5
## Cars start turning this far (m) before a corner.
const TURN_LEAD := 12.0
## Physics layer of the streets and the ground (cars sit on them).
const GROUND_MASK := 1

## Trucks with a job that drive around too, one of each: the ice cream
## truck, the mail truck and the garbage truck (see service_truck.gd).
@export var service_trucks := true

var lines: Array = []  # { street, pts, s, length, branches: [{s, to, to_end}], ends: [{kind, ...}, ...] }
var cars: Array[TrafficCar] = []
var player: Node3D
var people: Array = []
var _ready_done := false
var _shout_wait := 0.0
var _people_timer := 0.0
var _hud: CanvasLayer
var _hud_label: Label
var _hud_tween: Tween
var _rng := RandomNumberGenerator.new()
var _scenes := {}
var trucks: Array[ServiceTruck] = []
var _truck_check := 0.0
var _parked: Array[Vector3] = []
var _season: Season


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_rng.randomize()
	# Wait for the streets' collision to be in the physics world.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_build_lines()
	if lines.is_empty():
		return
	player = _find_player()
	_find_people()
	_find_parked()
	_ready_done = true
	set_enabled(_wanted())


func _wanted() -> bool:
	var game := get_node_or_null("/root/Game")
	return game == null or not ("cars" in game) or game.cars


func _count() -> int:
	var g := get_node_or_null("/root/Graphics")
	if g != null and g.quality == 0:
		return mini(car_count, 4)
	return car_count


## Turns the cars on or off (Settings > Cars driving).
func set_enabled(on: bool) -> void:
	if not _ready_done:
		return
	if not on:
		for c in cars:
			c.queue_free()
		for t in trucks:
			if not t in cars:
				t.queue_free()
		cars.clear()
		trucks.clear()
		return
	while cars.size() < _count():
		var c := _make_car()
		if c == null:
			break
		if not _place(c, true):
			c.queue_free()
			break
		cars.append(c)
	if service_trucks and trucks.is_empty():
		for job in [ServiceTruck.Job.ICE_CREAM, ServiceTruck.Job.MAIL, ServiceTruck.Job.GARBAGE]:
			var t := _make_truck(job)
			if t != null:
				trucks.append(t)
		_check_trucks(true)


func _physics_process(delta: float) -> void:
	if not _ready_done or (cars.is_empty() and trucks.is_empty()):
		return
	if player == null or not is_instance_valid(player):
		player = _find_player()
	_people_timer -= delta
	if _people_timer <= 0.0:
		_people_timer = 0.5
		_find_people_near()
	for c in cars:
		c.drive(delta)
	_truck_check -= delta
	if _truck_check <= 0.0:
		_truck_check = 1.0
		_check_trucks(false)
	_check_far()
	_check_shout(delta)


# --- Streets -------------------------------------------------------------------

func _find_net() -> Node:
	var level := get_parent()
	for n in level.find_children("*", "", true, false):
		if n is StreetNetwork:
			return n
	return null


func _build_lines() -> void:
	var net := _find_net()
	if net == null:
		return
	for st in net.get_children():
		if not (st is Street):
			continue
		var pts: PackedVector3Array = st.centerline(2.0)
		if pts.size() < 3:
			continue
		var s := PackedFloat32Array()
		s.resize(pts.size())
		for i in range(1, pts.size()):
			s[i] = s[i - 1] + _flat(pts[i] - pts[i - 1]).length()
		lines.append({"street": st, "pts": pts, "s": s, "length": s[s.size() - 1], "branches": [], "ends": [{}, {}]})
	# How each end finishes: a cul-de-sac, joined to another street, or a dead end.
	for li in lines.size():
		var a: Dictionary = lines[li]
		var st: Street = a.street
		for e in 2:
			var idx: int = 0 if e == 0 else a.pts.size() - 1
			var kind: int = st.start_end if e == 0 else st.finish_end
			if kind == Street.End.CUL_DE_SAC:
				var other: Vector3 = a.pts[1] if e == 0 else a.pts[idx - 1]
				var out := _flat(a.pts[idx] - other).normalized()
				var c: Vector3 = a.pts[idx] + out * (st.culdesac_radius - 5.0) * 0.5
				var island: float = 4.0 if st.culdesac_island else 0.0
				a.ends[e] = {"kind": "bulb", "c": c, "r": (st.culdesac_radius - 0.5 + island) * 0.5}
				continue
			var best := JOIN
			var hit := {}
			for lj in lines.size():
				if lj == li:
					continue
				var near := _nearest(lines[lj], a.pts[idx])
				if near.x < best:
					best = near.x
					hit = {"kind": "join", "to": lj, "s": near.y}
			if hit.is_empty():
				var other2: Vector3 = a.pts[1] if e == 0 else a.pts[idx - 1]
				var out2 := _flat(a.pts[idx] - other2).normalized()
				a.ends[e] = {"kind": "bulb", "c": a.pts[idx] + out2 * 2.0, "r": 4.5}
			else:
				a.ends[e] = hit
				# The street it joins can turn into this one there.
				var to: Dictionary = lines[hit.to]
				to.branches.append({"s": hit.s, "to": li, "to_end": e})


## Distance (flat) from p to a line's middle, and how far along the line that is.
func _nearest(line: Dictionary, p: Vector3) -> Vector2:
	var pts: PackedVector3Array = line.pts
	var s: PackedFloat32Array = line.s
	var best := Vector2(1.0e9, 0.0)
	for i in pts.size() - 1:
		var a := Vector2(pts[i].x, pts[i].z)
		var b := Vector2(pts[i + 1].x, pts[i + 1].z)
		var q := Vector2(p.x, p.z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var d := q.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, s[i] + (s[i + 1] - s[i]) * t)
	return best


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The middle of a line at distance s along it, and its direction.
func _at(line: Dictionary, s_at: float) -> Array:
	var pts: PackedVector3Array = line.pts
	var s: PackedFloat32Array = line.s
	s_at = clampf(s_at, 0.0, line.length)
	var i := s.bsearch(s_at)
	i = clampi(i, 1, pts.size() - 1)
	var t := (s_at - s[i - 1]) / maxf(s[i] - s[i - 1], 1e-6)
	var p := pts[i - 1].lerp(pts[i], t)
	var dir := _flat(pts[i] - pts[i - 1]).normalized()
	return [p, dir]


## A point in the lane of a car going dir (+1 along the street, -1 back).
func _lane_point(line: Dictionary, s_at: float, dir: int) -> Vector3:
	var pd := _at(line, s_at)
	var fwd: Vector3 = pd[1] * dir
	var right := fwd.cross(Vector3.UP)
	return pd[0] + right * (LANE_WITH if dir > 0 else LANE_AGAINST)


func _lane_dir(line: Dictionary, s_at: float, dir: int) -> Vector3:
	return _at(line, s_at)[1] * dir


func _ground_y(p: Vector3, guess: float, known: bool) -> float:
	var space := get_world_3d().direct_space_state
	var top := guess + 8.0 if known else 500.0
	var bottom := guess - 40.0 if known else -500.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, bottom, p.z), GROUND_MASK)
	var skip: Array[RID] = []
	for c in cars:
		skip.append(c.get_rid())
	for _try in 8:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		# Only streets and the ground count (not parked cars, trees, the bike...).
		if hit.collider is Node and _is_ground(hit.collider):
			return hit.position.y
		skip.append(hit.rid)
	if not known:
		return p.y
	return guess


func _is_ground(body: Node) -> bool:
	var n := body
	while n != null:
		if n is StreetNetwork or n is Terrain:
			return true
		n = n.get_parent()
	return false


# --- Routes ---------------------------------------------------------------------

## Where a car goes next. A route piece is a list of points; when a car gets
## to the end of one, it asks for the next. Returns { pts, line, dir, s_end }.
func next_route(car: TrafficCar) -> PackedVector3Array:
	var line: Dictionary = lines[car.line]
	var dir := car.dir
	var s0 := car.s
	# The next side street or end in the way the car is going.
	var dec_s: float = line.length if dir > 0 else 0.0
	var branch = null
	for b in line.branches:
		var ahead: float = (b.s - s0) * dir
		if ahead > TURN_LEAD + 2.0 and ahead < (dec_s - s0) * dir:
			# Don't turn back into the street we just left (no U-turns there).
			dec_s = b.s
			branch = b
	var run_to: float = dec_s - dir * TURN_LEAD
	if (run_to - s0) * dir > 1.0:
		# Drive along the street up to the next corner.
		var pts := _run(line, s0, run_to, dir)
		car.s = run_to
		car.pending = branch if branch != null else line.ends[1 if dir > 0 else 0]
		car.pending_is_branch = branch != null
		return pts
	# At a corner: decide.
	var p: Dictionary = car.pending if car.pending != null else line.ends[1 if dir > 0 else 0]
	var is_branch := car.pending_is_branch
	car.pending = null
	car.pending_is_branch = false
	if is_branch:
		if _rng.randf() < 0.45:
			return _turn_into(car, line, dir, p.to, p.to_end)
		# Go straight on past the side street (it is too close now to be
		# picked again).
		return next_route(car)
	if p.kind == "join":
		var to: Dictionary = lines[p.to]
		var options := []
		if p.s + 25.0 < to.length:
			options.append(1)
		if p.s - 25.0 > 0.0:
			options.append(-1)
		if options.is_empty():
			return _u_turn(car, line, dir, {"c": line.pts[0 if dir < 0 else line.pts.size() - 1], "r": 4.5})
		var to_dir: int = options[_rng.randi() % options.size()]
		return _turn(car, line, dir, p.to, p.s + to_dir * TURN_LEAD, to_dir)
	return _u_turn(car, line, dir, p)


func _run(line: Dictionary, s_from: float, s_to: float, dir: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var length := absf(s_to - s_from)
	var n := maxi(1, ceili(length / 2.0))
	for i in n + 1:
		out.append(_lane_point(line, s_from + (s_to - s_from) * float(i) / n, dir))
	return out


## Into a side street that starts (to_end 0) or ends (to_end 1) here.
func _turn_into(car: TrafficCar, line: Dictionary, dir: int, to: int, to_end: int) -> PackedVector3Array:
	var to_line: Dictionary = lines[to]
	var to_dir := 1 if to_end == 0 else -1
	var s_in: float = TURN_LEAD if to_end == 0 else to_line.length - TURN_LEAD
	return _turn(car, line, dir, to, s_in, to_dir)


func _turn(car: TrafficCar, line: Dictionary, dir: int, to: int, to_s: float, to_dir: int) -> PackedVector3Array:
	var to_line: Dictionary = lines[to]
	to_s = clampf(to_s, 0.0, to_line.length)
	var p0 := _lane_point(line, car.s, dir)
	var d0 := _lane_dir(line, car.s, dir)
	var p3 := _lane_point(to_line, to_s, to_dir)
	var d3 := _lane_dir(to_line, to_s, to_dir)
	var k := p0.distance_to(p3) * 0.45
	var p1 := p0 + d0 * k
	var p2 := p3 - d3 * k
	var out := PackedVector3Array()
	var n := maxi(4, ceili(p0.distance_to(p3) / 1.5))
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	car.line = to
	car.dir = to_dir
	car.s = to_s
	return out


## Round a cul-de-sac (or turn around at a dead end), then back the other way.
func _u_turn(car: TrafficCar, line: Dictionary, dir: int, bulb: Dictionary) -> PackedVector3Array:
	var c: Vector3 = bulb.c
	var r: float = bulb.r
	var p_in := _lane_point(line, car.s, dir)
	var p_out := _lane_point(line, car.s, -dir)
	var fwd := _lane_dir(line, car.s, dir)
	var a_in := atan2(p_in.z - c.z, p_in.x - c.x)
	var a_out := atan2(p_out.z - c.z, p_out.x - c.x)
	# Keep the middle on the car's left: pick the way round that does that.
	var sgn := 1.0
	var at := c + Vector3(cos(a_in), 0.0, sin(a_in)) * r
	var tangent := Vector3(-sin(a_in), 0.0, cos(a_in))
	if (c - at).dot(Vector3.UP.cross(tangent)) < 0.0:
		sgn = -1.0
	var sweep := fposmod((a_out - a_in) * sgn, TAU)
	if sweep < PI:
		sweep += TAU
	var out := PackedVector3Array()
	out.append(p_in)
	out.append(p_in + fwd * 3.0)
	var steps := maxi(8, ceili(sweep * r / 1.5))
	for i in range(1, steps):
		var a := a_in + sgn * sweep * float(i) / steps
		out.append(c + Vector3(cos(a), 0.0, sin(a)) * r)
	out.append(p_out + fwd * 3.0)
	out.append(p_out)
	car.dir = -dir
	return _smooth(out, 2)


static func _smooth(pts: PackedVector3Array, passes: int) -> PackedVector3Array:
	for _p in passes:
		var out := PackedVector3Array()
		out.append(pts[0])
		for i in pts.size() - 1:
			out.append(pts[i].lerp(pts[i + 1], 0.25))
			out.append(pts[i].lerp(pts[i + 1], 0.75))
		out.append(pts[pts.size() - 1])
		pts = out
	return pts


## Gives route points their height on the street. `from` is the height of
## the point just before them (or NAN when not known).
func set_heights(pts: PackedVector3Array, from: float) -> PackedVector3Array:
	var guess := from
	for i in pts.size():
		var known := not is_nan(guess)
		pts[i].y = _ground_y(pts[i], guess if known else 0.0, known)
		guess = pts[i].y
	return pts


# --- Cars -------------------------------------------------------------------------

func _make_car() -> TrafficCar:
	if car_models.is_empty():
		return null
	var model_name: String = car_models[_rng.randi() % car_models.size()]
	# Mix the models up: prefer one that isn't driving yet.
	for _try in 4:
		var used := false
		for c in cars:
			if c.model_name == model_name:
				used = true
		if not used:
			break
		model_name = car_models[_rng.randi() % car_models.size()]
	return _build_car(TrafficCar.new(), model_name)


func _build_car(car: TrafficCar, model_name: String) -> TrafficCar:
	var path := "res://assets/%s.glb" % model_name
	if not _scenes.has(path):
		_scenes[path] = load(path)
	if _scenes[path] == null:
		car.free()
		return null
	car.name = "Car"
	car.traffic = self
	car.model_name = model_name
	car.cruise = cruise_speed * _rng.randf_range(0.85, 1.1)
	var model: Node3D = _scenes[path].instantiate()
	model.name = "Model"
	model.scale = Vector3.ONE * car_scale
	car.add_child(model)
	add_child(car)
	car.setup()
	return car


func _make_truck(job: ServiceTruck.Job) -> ServiceTruck:
	var t := ServiceTruck.new()
	t.job = job
	t = _build_car(t, ServiceTruck.MODELS[job]) as ServiceTruck
	if t != null:
		t.name = "Truck"
		t.cruise = cruise_speed * (0.55 if job == ServiceTruck.Job.ICE_CREAM else 0.75)
		t.go_off_duty()
	return t


## Sends the trucks out in the morning and home at night.
func _check_trucks(first: bool) -> void:
	for t in trucks:
		var work := t.has_work()
		if work and not t.on_duty:
			if _place(t, first):
				cars.append(t)
				t.go_on_duty()
		elif not work and t.on_duty:
			# Not right in front of the player's eyes.
			var cam := get_viewport().get_camera_3d()
			if cam == null or not cam.is_position_in_frustum(t.global_position) or cam.global_position.distance_to(t.global_position) > 90.0:
				cars.erase(t)
				t.go_off_duty()


func _find_parked() -> void:
	_parked.clear()
	for n in get_parent().find_children("*", "Node3D", true, false):
		var file := String(n.scene_file_path).get_file()
		if file.begins_with("car_") or file.begins_with("station_wagon"):
			if n.scene_file_path.begins_with("res://props/"):
				_parked.append(n.global_position)


## Is a car parked by the curb close to a point?
func car_parked_near(p: Vector3, within: float) -> bool:
	for q in _parked:
		if _flat(q - p).length() < within:
			return true
	return false


## The level's season (Season.Kind), autumn when it has no Season node.
func season_kind() -> int:
	if _season == null or not is_instance_valid(_season):
		_season = null
		for n in get_parent().find_children("*", "Node", true, false):
			if n is Season:
				_season = n
				break
	return _season.season if _season != null else Season.Kind.AUTUMN


## Puts a car on a street somewhere near the player but out of sight.
func _place(car: TrafficCar, first: bool) -> bool:
	var cam := get_viewport().get_camera_3d()
	var center := player.global_position if player != null else Vector3.ZERO
	for _try in 60:
		var li := _rng.randi() % lines.size()
		var line: Dictionary = lines[li]
		var s := _rng.randf_range(TURN_LEAD + 4.0, maxf(TURN_LEAD + 5.0, line.length - TURN_LEAD - 4.0))
		var dir := 1 if _rng.randf() < 0.5 else -1
		var p := _lane_point(line, s, dir)
		var d := _flat(p - center).length()
		var near := 25.0 if first else 70.0
		if d < near or d > keep_within * 0.8:
			continue
		if not first and cam != null and cam.is_position_in_frustum(p) and d < 160.0:
			continue
		var crowded := false
		for other in cars:
			if other != car and other.global_position.distance_to(p) < 30.0:
				crowded = true
				break
		if crowded:
			continue
		car.line = li
		car.dir = dir
		car.s = s
		car.pending = null
		car.pending_is_branch = false
		car.start_route()
		return true
	return false


func _check_far() -> void:
	if player == null:
		return
	var center := player.global_position
	for c in cars:
		if _flat(c.global_position - center).length() > keep_within:
			_place(c, false)


# --- Stopping for things in the way ------------------------------------------------

func _find_player() -> Node3D:
	for n in get_parent().find_children("*", "CharacterBody3D", true, false):
		if n is BikePlayer:
			return n
	return null


func _find_people() -> void:
	people.clear()
	for n in get_parent().find_children("*", "Node3D", true, false):
		if n is Townsperson:
			people.append(n)


## Someone who's leaving the level (a friend who rode home).
func forget(who: Townsperson) -> void:
	people.erase(who)
	_near_people.erase(who)


var _near_people: Array = []


func _find_people_near() -> void:
	_near_people.clear()
	for p in people:
		if not is_instance_valid(p) or p.inside or not p.visible:
			continue
		for c in cars:
			if c.global_position.distance_squared_to(p.global_position) < 30.0 * 30.0:
				_near_people.append(p)
				break


## How far ahead of the car (m) something is in its way, or a big number.
func blocked_ahead(car: TrafficCar, look: float) -> float:
	var pos := car.global_position
	var fwd := car.forward
	var right := fwd.cross(Vector3.UP)
	var best := 1.0e9
	var things: Array = [player] if player != null else []
	things.append_array(_near_people)
	for t in things:
		var rel: Vector3 = _flat(t.global_position - pos)
		var ahead := rel.dot(fwd)
		if ahead > 0.0 and ahead < look and absf(rel.dot(right)) < 2.1:
			best = minf(best, ahead)
	for o in cars:
		if o == car:
			continue
		var rel2 := _flat(o.global_position - pos)
		var ahead2 := rel2.dot(fwd)
		# Only cars going roughly the same way (oncoming ones are in their own lane).
		if ahead2 > 0.0 and ahead2 < look and absf(rel2.dot(right)) < 2.2 and o.forward.dot(fwd) > 0.2:
			best = minf(best, ahead2 - 3.5 - maxf(0.0, o.half_length + car.half_length - 4.8))
	return best


func is_player_ahead(car: TrafficCar, look: float) -> bool:
	if player == null:
		return false
	var rel := _flat(player.global_position - car.global_position)
	var ahead := rel.dot(car.forward)
	return ahead > 0.0 and ahead < look and absf(rel.dot(car.forward.cross(Vector3.UP))) < 2.1


# --- "CAR!!!" -----------------------------------------------------------------------

func _check_shout(delta: float) -> void:
	_shout_wait -= delta
	if player == null:
		return
	var game := get_node_or_null("/root/Game")
	if game != null and game.in_title_menu:
		return  # nobody shouts behind the start screen
	var ppos := player.global_position
	var closest: TrafficCar = null
	for c in cars:
		var d := c.global_position.distance_to(ppos)
		if d > shout_distance + 12.0:
			c.shouted = false
		elif d < shout_distance and c.speed > 1.5 and not c.shouted:
			closest = c
	if closest == null or _shout_wait > 0.0:
		return
	closest.shouted = true
	_shout_wait = shout_cooldown
	shout(closest)


## Someone near the player shouts "CAR!!!".
func shout(car: Node3D = null) -> void:
	var ppos := player.global_position if player != null else Vector3.ZERO
	var who: Townsperson = null
	var best := 45.0
	for p in people:
		if not is_instance_valid(p) or p.inside or not p.visible:
			continue
		if not (p is Neighbor or p is KidRider):
			continue
		var d: float = p.global_position.distance_to(ppos)
		if d < best:
			best = d
			who = p
	var voice := "shout_car_kid1" if _rng.randf() < 0.5 else "shout_car_kid2"
	var pitch := _rng.randf_range(0.96, 1.06)
	var sound := get_node_or_null("/root/Sound")
	if who != null:
		var file := String(who.scene_file_path).get_file().to_lower()
		if who is Neighbor:
			voice = "shout_car_adult"
			if file.contains("mom") or file.contains("grandma") or file.contains("teen"):
				voice = "shout_car_kid1"
				pitch = 0.62 if not file.contains("teen") else 0.75
		var head := who.global_position + Vector3.UP * 2.6
		_bubble(who, head)
		if sound != null:
			sound.play_at(voice, head, 6.0, pitch, 18.0)
		# Also on the screen when the one shouting is out of sight.
		var cam := get_viewport().get_camera_3d()
		if cam == null or not cam.is_position_in_frustum(head):
			_show_hud()
		return
	if sound != null:
		sound.play_flat(voice, -2.0, pitch)
	_show_hud()


func _bubble(who: Node3D, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = "CAR!!!"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = false
	label.pixel_size = 0.012
	label.font_size = 96
	label.outline_size = 28
	label.modulate = Color(1.0, 0.9, 0.2)
	label.outline_modulate = Color(0.1, 0.05, 0.0)
	label.render_priority = 10
	label.outline_render_priority = 9
	who.add_child(label)
	label.global_position = at
	var tw := label.create_tween()
	label.scale = Vector3.ONE * 0.3
	tw.tween_property(label, "scale", Vector3.ONE * 1.15, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector3.ONE, 0.1)
	tw.tween_interval(1.4)
	tw.tween_property(label, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.35)
	tw.tween_callback(label.queue_free)


func _show_hud() -> void:
	if _hud == null:
		_hud = CanvasLayer.new()
		_hud.layer = 5
		add_child(_hud)
		_hud_label = Label.new()
		_hud_label.text = "CAR!!!"
		_hud_label.add_theme_font_size_override("font_size", 88)
		_hud_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.15))
		_hud_label.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.0))
		_hud_label.add_theme_constant_override("outline_size", 22)
		_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hud_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_hud_label.offset_top = 40
		_hud_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_hud.add_child(_hud_label)
	_hud_label.pivot_offset = _hud_label.size * 0.5
	if _hud_tween != null:
		_hud_tween.kill()
	_hud_label.visible = true
	_hud_label.modulate.a = 1.0
	_hud_label.scale = Vector2.ONE * 0.4
	_hud_tween = _hud_label.create_tween()
	_hud_tween.tween_property(_hud_label, "scale", Vector2.ONE * 1.1, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hud_tween.tween_property(_hud_label, "scale", Vector2.ONE, 0.1)
	_hud_tween.tween_interval(1.2)
	_hud_tween.tween_property(_hud_label, "modulate:a", 0.0, 0.4)
