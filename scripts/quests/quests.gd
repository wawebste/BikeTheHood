class_name Quests
extends Node3D
## Delivery and pickup jobs. Your house (see AddressBook) has a glowing ring
## at the end of the driveway. Stop there and someone asks you to do a job;
## ring the bell to say yes. Then ride to the marked house, slow down in its
## ring, and the thing changes hands by itself. There's no clock and nothing
## to lose: riding away from an offer just means "not now".
##
## NeighborhoodLife adds this to every level with houses, so neighborhoods
## you draw yourself have jobs too. The jobs are the files in quests/ (see
## Quest). The map and the words on the screen are in ui/quest_hud.gd.

signal changed

enum State { FREE, OFFER, RIDING }

## The ring counts from this far away (m).
const REACH := 4.5
## Slower than this counts as stopping by (m/s).
const STOPPING := 5.0
## First jobs are this close (m, along the streets). Each job done adds more.
const FIRST_REACH := 140.0
const REACH_PER_JOB := 30.0
const FARTHEST := 650.0
const NEAREST := 45.0

var state := State.FREE
## The job being offered or done.
var job: Quest
## What's left to do: { address, take (get the thing here, or hand it over) }.
var steps: Array[Dictionary] = []
var life: NeighborhoodLife
var map: StreetMap
var book: AddressBook
var player: BikePlayer

var _jobs: Array[Quest] = []
var _last_jobs: Array[Quest] = []
var _last_houses: Array = []
var _spot: QuestSpot
var _people: Array[QuestPerson] = []
var _person: QuestPerson  # the one at the current spot
var _hud: QuestHud
var _wait := 0.0
var _declined := false  # rode away from an offer, or just came from one
var _crate: Node3D
var _cargo: Node3D


func _ready() -> void:
	name = "Quests"
	visible = false  # until the ride starts
	life = get_parent()
	player = life.player
	_jobs = Quest.all()
	map = StreetMap.of(life.level())
	book = AddressBook.of(life, map)
	if player == null or book.addresses.size() < 2 or _jobs.is_empty():
		set_physics_process(false)
		return
	add_to_group("quests")
	_hud = QuestHud.new()
	_hud.quests = self
	add_child(_hud)
	_go_free()


func on_a_job() -> bool:
	return state == State.RIDING


## Where to ride now, or home when there's no job.
func target() -> Dictionary:
	return steps[0].address if state == State.RIDING and not steps.is_empty() else book.home


func at_home() -> bool:
	return _flat(player.global_position, book.home.stop) < REACH


## The job in one line, for the screen.
func goal_text() -> String:
	if state != State.RIDING:
		return "Ride home for a job"
	var step := steps[0]
	if job.kind == Quest.Kind.ROUND:
		return "Drop off the %s (%d to go)" % [job.thing, steps.size()]
	if step.take:
		return "Get the %s from %s" % [job.thing, step.address.family]
	if step.address == book.home:
		return "Bring the %s home" % job.thing
	return "Take the %s to %s" % [job.thing, step.address.family]


func offer_text() -> String:
	return Quest.fill(job.ask, steps[0].address.family) if job != null and not steps.is_empty() else ""


func _physics_process(delta: float) -> void:
	var playing := player.controls_enabled
	visible = playing
	if not playing:
		return
	_wait -= delta
	var away := _flat(player.global_position, target().stop)
	if absf(player.global_position.y - target().stop.y) > 4.0:
		away = INF
	match state:
		State.FREE:
			if away > REACH + 3.0:
				_declined = false
			if away < REACH and absf(player.speed) < 2.0 and _wait <= 0.0 and not _declined:
				_offer()
		State.OFFER:
			if away > REACH + 1.5:
				_go_free()
				_declined = true
		State.RIDING:
			if away < REACH and absf(player.speed) < STOPPING and _wait <= 0.0 and not player.crashed:
				_do_step()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.OFFER and player.controls_enabled and event.is_action_pressed("bike_bell"):
		accept()


# --- Getting a job --------------------------------------------------------------

func _offer() -> void:
	job = _pick_job()
	steps = _plan(job)
	state = State.OFFER
	_play("job_start")
	changed.emit()


## Says yes to the job on offer.
func accept() -> void:
	if state != State.OFFER:
		return
	state = State.RIDING
	_last_jobs.append(job)
	if _last_jobs.size() > mini(4, _jobs.size() - 1):
		_last_jobs.pop_front()
	_put_crate_on()
	if job.kind != Quest.Kind.PICKUP:
		_hand_over(_person, true, job.model)
	if _person != null:
		_person.done()
	_mark()
	changed.emit()


## Gives up the job (from the pause menu). No harm done.
func drop_job() -> void:
	if state != State.RIDING:
		return
	_take_crate_off()
	_go_free()
	_declined = at_home()


func _go_free() -> void:
	state = State.FREE
	job = null
	steps.clear()
	_mark()
	changed.emit()


func _pick_job() -> Quest:
	var fresh := _jobs.filter(func(q): return not q in _last_jobs)
	return (fresh if not fresh.is_empty() else _jobs).pick_random()


## Which houses the job goes to. The first jobs stay close to home.
func _plan(quest: Quest) -> Array[Dictionary]:
	var reach := minf(FIRST_REACH + REACH_PER_JOB * Game.jobs_done, FARTHEST)
	var others: Array[Dictionary] = []
	for a in book.addresses:
		if a != book.home:
			if not a.has("ride"):
				a.ride = map.route_length(book.home.stop, a.stop)
			others.append(a)
	others.sort_custom(func(a, b): return a.ride < b.ride)
	var fine := others.filter(func(a): return a.ride > NEAREST and a.ride < reach and not a.text in _last_houses)
	if fine.is_empty():
		fine = others.slice(0, 5)
	var first: Dictionary = fine.pick_random()
	_last_houses.append(first.text)
	if _last_houses.size() > 5:
		_last_houses.pop_front()
	var out: Array[Dictionary] = []
	match quest.kind:
		Quest.Kind.DELIVERY:
			out.append({"address": first, "take": false})
		Quest.Kind.PICKUP:
			out.append({"address": first, "take": true})
			out.append({"address": book.home, "take": false})
		Quest.Kind.ROUND:
			# Each next house is one of the nearest to the one before.
			var at := first
			while true:
				out.append({"address": at, "take": false})
				others.erase(at)
				if out.size() >= quest.houses or others.is_empty():
					break
				var from: Vector3 = at.stop
				others.sort_custom(func(a, b): return _flat(a.stop, from) < _flat(b.stop, from))
				at = others[mini(randi_range(0, 2), others.size() - 1)]
	return out


# --- Doing it -------------------------------------------------------------------

func _do_step() -> void:
	var step: Dictionary = steps.pop_front()
	_wait = 0.8
	var at_the_door := _person
	var one: PackedScene = job.one_each if job.kind == Quest.Kind.ROUND and job.one_each != null else job.model
	_hand_over(at_the_door, step.take, one)
	if at_the_door != null:
		at_the_door.done()
	if steps.is_empty():
		_finish()
		return
	_hud.say(job.thanks)
	_play("job_hand_over")
	_mark()
	changed.emit()


func _finish() -> void:
	Game.job_done()
	_hud.say(job.thanks, "Job done!  You've done %d." % Game.jobs_done)
	_play("job_done")
	_take_crate_off()
	_go_free()
	_wait = 4.5  # time to read that before the next job


## The ring, the pin and the person waiting there.
func _mark() -> void:
	if _spot != null:
		_spot.queue_free()
	var a := target()
	var home: bool = a == book.home
	_spot = QuestSpot.new()
	add_child(_spot)
	_spot.setup(life, a.stop, home)
	# Coming home to a job you just turned down: they're still standing there.
	if _person != null and is_instance_valid(_person) and _person.state == QuestPerson.State.WAIT:
		if _person.door == a.door:
			return
		_person.queue_free()
	_person = _make_person(a)
	if state == State.RIDING and steps[0].take:
		_person.hold(_thing(job.model))


func _make_person(a: Dictionary) -> QuestPerson:
	var p := QuestPerson.new()
	# The same people live there every time.
	p.look = QuestPerson.LOOKS[hash(a.text) % (2 if a == book.home else QuestPerson.LOOKS.size())]
	p.door = a.door
	var side: Vector3 = a.out.cross(Vector3.UP)
	var best := Vector3.INF
	for way: Vector3 in [side * 2.3 - a.out * 0.8, side * -2.3 - a.out * 0.8, side * 1.6 - a.out * 1.8, side * -1.6 - a.out * 1.8]:
		if life.free_at(a.stop + way, 0.4):
			best = a.stop + way
			break
	if best == Vector3.INF:
		best = a.stop + side * 2.0
	p.position = life.ground(best)
	p.rotation.y = atan2(a.out.x, a.out.z)
	add_child(p)
	return p


## The thing hops from the person's hands into the crate (`to_bike`), or back.
func _hand_over(person: QuestPerson, to_bike: bool, scene: PackedScene) -> void:
	var there := person != null and is_instance_valid(person)
	var thing: Node3D
	if to_bike:
		thing = person.let_go() if there else null
		if thing != null:
			thing.get_parent().remove_child(thing)
		else:
			thing = _thing(scene)
		if _cargo != null:
			_cargo.queue_free()
		_cargo = thing
	else:
		thing = _thing(scene)
		if steps.is_empty() or job.kind != Quest.Kind.ROUND:
			if _cargo != null:
				_cargo.queue_free()
			_cargo = null
	add_child(thing)
	# Both ends can move, or be gone, before it lands.
	var trip := {"thing": thing, "person": person, "crate": _crate, "to_bike": to_bike,
		"hand": person.hands_in_world() if there else player.global_position + Vector3.UP,
		"bike": player.global_position + Vector3.UP}
	_fly(0.0, trip)
	var tw := thing.create_tween()
	tw.tween_method(_fly.bind(trip), 0.0, 1.0, 0.6)
	tw.tween_callback(_land.bind(trip))


func _fly(t: float, trip: Dictionary) -> void:
	if is_instance_valid(trip.crate):
		trip.bike = trip.crate.global_transform * Vector3(0, 0.05, 0)
	if is_instance_valid(trip.person):
		trip.hand = trip.person.hands_in_world()
	var from: Vector3 = trip.hand if trip.to_bike else trip.bike
	var to: Vector3 = trip.bike if trip.to_bike else trip.hand
	trip.thing.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.9
	trip.thing.rotation.y = t * TAU


func _land(trip: Dictionary) -> void:
	var thing: Node3D = trip.thing
	if trip.to_bike and is_instance_valid(trip.crate):
		remove_child(thing)
		trip.crate.add_child(thing)
		thing.transform = Transform3D(Basis(), Vector3(0, 0.025, 0))
	elif not trip.to_bike and is_instance_valid(trip.person):
		trip.person.hold(thing)
	else:
		thing.queue_free()


func _thing(scene: PackedScene) -> Node3D:
	return scene.instantiate() as Node3D


# --- The crate on the back of the bike -------------------------------------------

func _put_crate_on() -> void:
	_take_crate_off()
	var lean := player.find_child("Lean", true, false) as Node3D
	_crate = (load("res://assets/quest_crate.glb") as PackedScene).instantiate()
	(lean if lean != null else player).add_child(_crate)
	_crate.position = Vector3(0, 0.6, 0.68)  # over the back wheel
	_crate.scale = Vector3.ONE * 0.2
	var tw := _crate.create_tween()
	tw.tween_property(_crate, "scale", Vector3.ONE * 0.86, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _take_crate_off() -> void:
	_cargo = null
	if _crate == null or not is_instance_valid(_crate):
		return
	var old := _crate
	_crate = null
	var tw := old.create_tween()
	tw.tween_interval(0.7)  # until the thing is out of it
	tw.tween_property(old, "scale", Vector3.ONE * 0.05, 0.25)
	tw.tween_callback(old.queue_free)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _play(key: String) -> void:
	Sound.play_flat(key, -2.0)
