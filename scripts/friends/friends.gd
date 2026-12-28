class_name Friends
extends Node3D
## Riding with friends. A kid lives in every house but yours. Stop out front
## and ring the bell: one time in three they can play. They ride out from
## behind the house, ride along with you for a few minutes, say goodbye and
## ride home. The other times someone tells you why they can't.
##
## NeighborhoodLife adds this to every level with houses. The kid on the bike
## is RideFriend; the words on the screen are ui/friends_hud.gd. It shares the
## bell with the jobs (see Quests): at your own house the bell is for jobs.

## How often a friend can come out: 1 in 3.
const CHANCE := 1.0 / 3.0
## How long they ride along (seconds), picked between these.
const SHORTEST_RIDE := 150.0
const LONGEST_RIDE := 240.0
## One on each side of you.
const MOST := 2
## The bell reaches this far from the end of the driveway (m), so stopping at
## the curb counts too.
const REACH := 8.0
## After a "no", wait this long before asking there again (seconds).
const ASK_AGAIN := 60.0
## After a ride, they have to do other things for a while (seconds).
const REST := 180.0
## Time between the bell and the answer (seconds).
const ANSWER_AFTER := 1.1

## The kids' models, and the names that go with each.
const KIDS := [
	["kid_bike_blue", ["Leo", "Sam", "Omar", "Ben", "Mateo", "Jay", "Finn", "Theo"]],
	["kid_bike_red", ["Alex", "Charlie", "Riley", "Robin", "Kai", "Sasha", "Jamie", "Casey"]],
	["kid_scooter_pink", ["Mia", "Zoe", "Lily", "Ava", "Nora", "Ruby", "Maya", "Ella"]],
	["kid_scooter_orange", ["Max", "Eli", "Noah", "Ravi", "Hugo", "Andre", "Milo", "Luca"]],
]
const YES := ["Yes! Let me get my %s!", "Sure! I'll grab my %s!", "Wait for me! I'll get my %s!"]
const NO := [
	"Sorry, {name} is doing homework.",
	"{name} is at soccer practice right now.",
	"{name} is helping make dinner. Maybe later!",
	"{name} is at a friend's house today.",
	"{name} has piano lessons right now.",
	"{name} is taking a nap. Try again later!",
	"{name} is cleaning up a very messy room.",
]
const HELLO := ["Let's go!", "Where are we going?", "You lead, I'll follow!"]
const BYE := ["That was fun! I have to go home now.", "Time for me to go home. Bye!", "I have to go. Let's ride again soon!"]

var life: NeighborhoodLife
var player: BikePlayer
var map: StreetMap
var book: AddressBook
## Everyone who's out with you (or on the way there or back).
var riders: Array[RideFriend] = []

# Where the bike has been, for the friends to follow: points, and how far the
# bike had ridden at each (m).
var _trail := PackedVector3Array()
var _odometer := PackedFloat32Array()
var _was_at := Vector3.INF

var _hud: FriendsHud
var _clock := 0.0
var _busy := {}  # address text -> the time (_clock) you can ask there again
var _asked := {}  # the address that's about to answer
var _answer_in := 0.0
var _stood := 0.0


func _ready() -> void:
	name = "Friends"
	life = get_parent()
	player = life.player
	map = life.street_map()
	book = life.address_book()
	if player == null or book.addresses.size() < 2:
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	_hud = FriendsHud.new()
	_hud.friends = self
	add_child(_hud)


func _physics_process(delta: float) -> void:
	if not player.controls_enabled:
		return
	_clock += delta
	_leave_trail()
	riders = riders.filter(func(r): return is_instance_valid(r) and not r.is_queued_for_deletion())
	_stood = _stood + delta if absf(player.speed) < 1.0 else 0.0
	if not _asked.is_empty():
		_answer_in -= delta
		if _answer_in <= 0.0:
			_answer()
	var here := house_here() if _stood > 0.4 and _asked.is_empty() else {}
	_hud.ask_about(kid_at(here).name if not here.is_empty() else "")


func _unhandled_input(event: InputEvent) -> void:
	if player.controls_enabled and event.is_action_pressed("bike_bell"):
		ring()


# --- At the door --------------------------------------------------------------------

## The house whose bell you can ring from here, or {}.
func house_here() -> Dictionary:
	if absf(player.speed) > 2.0 or player.crashed or together() >= MOST:
		return {}
	var at := player.global_position
	# Around home the bell is for taking jobs.
	if _flat(at, book.home.stop) < Quests.REACH + 2.0:
		return {}
	var best := {}
	var near := REACH
	for a in book.addresses:
		var d := _flat(at, a.stop)
		if d < near and absf(at.y - a.stop.y) < 4.0:
			near = d
			best = a
	if best.is_empty() or best == book.home or _busy.get(best.text, 0.0) > _clock:
		return {}
	if riders.any(func(r): return r.address == best):
		return {}
	return best


## How many are riding with you, or coming out to.
func together() -> int:
	return riders.filter(func(r): return r.state != RideFriend.State.HOME).size()


## The kid who lives at an address: { look (model), name }. Always the same one.
func kid_at(address: Dictionary) -> Dictionary:
	var dice := absi(hash(address.text))
	var kid: Array = KIDS[dice % KIDS.size()]
	return {"look": kid[0], "name": kid[1][(dice / KIDS.size()) % kid[1].size()]}


## Asks at the house you've stopped at.
func ring() -> void:
	if not _asked.is_empty():
		return
	_asked = house_here()
	_answer_in = ANSWER_AFTER


func _answer() -> void:
	var a := _asked
	_asked = {}
	var kid := kid_at(a)
	if randf() < CHANCE:
		come_out(a)
		var ride := "scooter" if String(kid.look).contains("scooter") else "bike"
		_hud.say(kid.name, (YES.pick_random() as String) % ride)
	else:
		_busy[a.text] = _clock + ASK_AGAIN
		_hud.say("", (NO.pick_random() as String).format({"name": kid.name}))


## The kid from this address comes out to ride with you.
func come_out(address: Dictionary) -> RideFriend:
	var kid := kid_at(address)
	var r := RideFriend.new()
	r.friends = self
	r.address = address
	r.look = kid.look
	r.nickname = kid.name
	r.ride_time = randf_range(SHORTEST_RIDE, LONGEST_RIDE)
	r.side = -1.0 if riders.any(func(o): return o.side > 0.0 and o.state != RideFriend.State.HOME) else 1.0
	r.way_out = _way_out(address)
	add_child(r)
	riders.append(r)
	# Cars stop for them, and they shout "CAR!!!" like the other kids.
	for t in life.level().find_children("*", "", true, false):
		if t is Traffic:
			t.people.append(r)
			r.tree_exiting.connect(t.forget.bind(r))
	return r


## From out of sight behind the house, around its side, to the end of the
## driveway: a side with lots of room, or else one they can squeeze through.
## From the front door if both sides are fenced off.
func _way_out(address: Dictionary) -> Array[Vector3]:
	var node: Node3D = address.house
	var hm: HouseModel = address.model
	var flat := Transform3D(Basis(Vector3.UP, node.global_rotation.y), node.global_position)
	var stop_x: float = (flat.affine_inverse() * (address.stop as Vector3)).x
	var near_side := 1.0 if stop_x > 0.0 else -1.0
	for has_room: Callable in [clear_lane, func(a, b): return not solid_between(a, b)]:
		for side: float in [near_side, -near_side]:
			var x := side * (hm.half_width + 1.3)
			var out: Array[Vector3] = []
			for p: Vector3 in [Vector3(x * 0.5, 0, -hm.front - 1.5), Vector3(x, 0, -hm.front - 1.0), Vector3(x, 0, hm.front + 1.5)]:
				out.append(life.ground(flat * p))
			out.append(address.stop)
			if range(out.size() - 1).all(func(i): return has_room.call(out[i], out[i + 1])):
				return out
	return [address.door, address.stop]


# --- Hello and goodbye (called by RideFriend) -------------------------------------------

func joined(who: RideFriend) -> void:
	_hud.say(who.nickname, HELLO.pick_random())
	Sound.play_at("bell", who.global_position + Vector3.UP, -4.0, 1.12)


func leaving(who: RideFriend) -> void:
	_hud.say(who.nickname, BYE.pick_random())
	_busy[who.address.text] = _clock + REST


## The way home from where they are: back along the ridden trail to a street
## (so not through a fence or a house), down the right side of the streets,
## and around the back of the house.
func way_home(who: RideFriend) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var from := who.global_position
	var along := who.along
	while map.distance(from) > StreetNetwork.ROAD and along > _odometer[0]:
		along -= 3.0
		from = trail_at(along)
		out.append(from)
	var line := map.route(from, who.address.stop)
	for i in range(1, line.size() - 1):
		var way := line[i + 1] - line[i - 1]
		way.y = 0.0
		out.append(line[i] + way.normalized().cross(Vector3.UP) * 1.3)
	var house := who.way_out.duplicate()
	house.reverse()
	out.append_array(house)
	return out


# --- The trail to follow ------------------------------------------------------------------

func _leave_trail() -> void:
	var at := player.global_position
	var moved := _was_at.distance_to(at)
	_was_at = at
	if _trail.is_empty() or moved > 2.0:
		# The start, or the bike was put somewhere else (friends come along).
		_odometer = PackedFloat32Array([_odometer[-1] if not _odometer.is_empty() else 0.0])
		_trail = PackedVector3Array([at])
		for r in riders:
			if is_instance_valid(r) and r.state == RideFriend.State.RIDING:
				r.catch_up()
		return
	# After backing up (away from a wall, say), forget the bit that led there.
	while _trail.size() > 2 and _trail[-2].distance_to(at) < _trail[-1].distance_to(at):
		_trail.resize(_trail.size() - 1)
		_odometer.resize(_odometer.size() - 1)
	# Backing up doesn't count, or they'd follow you backward.
	if player.speed < 0.0 or not player.is_on_floor() or _trail[-1].distance_to(at) < 0.5:
		return
	_odometer.append(_odometer[-1] + _trail[-1].distance_to(at))
	_trail.append(at)
	if _trail.size() > 800:
		_trail = _trail.slice(400)
		_odometer = _odometer.slice(400)


## How far the bike has ridden (m).
func ridden() -> float:
	return _odometer[-1] + maxf(0.0, (player.global_position - _trail[-1]).dot(-player.global_basis.z))


## This far back along the trail, or its start if it isn't that long yet.
func trail_start(back: float) -> float:
	return maxf(ridden() - back, _odometer[0])


## Where the bike was when it had ridden this far. Past the bike it goes on
## straight ahead.
func trail_at(along: float) -> Vector3:
	if along >= _odometer[-1] or _trail.size() < 2:
		return _trail[-1] - player.global_basis.z * maxf(along - _odometer[-1], 0.0)
	var i := clampi(_odometer.bsearch(along), 1, _trail.size() - 1)
	return _trail[i - 1].lerp(_trail[i], clampf(inverse_lerp(_odometer[i - 1], _odometer[i], along), 0.0, 1.0))


## A wall, tree, fence or car between two points on the ground? (Not a slope.)
func solid_between(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, 1, [player.get_rid()])
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y < 0.5


## Room for a kid on a bike all the way from one point to the other?
func clear_lane(a: Vector3, b: Vector3) -> bool:
	var side := (b - a).cross(Vector3.UP).normalized() * 0.45
	return not solid_between(a, b) and not solid_between(a + side, b + side) and not solid_between(a - side, b - side)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
