class_name ConeKid
extends Townsperson
## A kid who hears the ice cream truck, runs out to the curb, gets a cone and
## runs home with it. Made by the ice cream truck (ServiceTruck).

var look := "kid_play_yellow"
var truck: ServiceTruck
var place_in_line := 0

enum State { RUN, WAIT, EAT, HOME }

const RUN_SPEED := 3.1

var rig := PersonRig.new()
var state := State.RUN
var _t := 0.0
var _phase := 0.0
var _from := Vector3.ZERO
var _cone: Node3D


func _ready() -> void:
	goes_inside_at_night = false
	var m: Node3D = (load("res://assets/%s.glb" % look) as PackedScene).instantiate()
	m.name = "Model"
	add_child(m)
	super._ready()


func _setup() -> void:
	if not rig.build(model):
		queue_free()


func start_from(p: Vector3) -> void:
	p.y = ground_height(p, 4.0)
	global_position = p
	_from = p


func _line_spot() -> Vector3:
	return truck.window_spot() + truck.forward * (0.9 - 0.95 * place_in_line) + truck.forward.cross(Vector3.UP) * (0.15 * place_in_line)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# Out of sight or the truck is gone: don't stay around forever.
	if player_distance() > active_distance or not is_instance_valid(truck):
		queue_free()


func _tick(delta: float) -> void:
	if not is_instance_valid(truck):
		return
	_t += delta
	make_room(1.2, delta, 2.6)
	match state:
		State.RUN:
			if _go(_line_spot(), delta):
				state = State.WAIT
				_t = 0.0
			elif _t > 9.0:
				state = State.HOME
		State.WAIT:
			rig.stand(clock)
			rig.hips.position.y += absf(sin(clock * 7.0)) * 0.05  # can't wait
			turn_toward(truck.global_position - global_position, 6.0, delta)
			if _t > 1.6 + place_in_line * 1.7:
				_cone = hold_cone(rig)
				state = State.EAT
				_t = 0.0
		State.EAT:
			rig.stand(clock)
			_lick()
			turn_toward(to_player() if player_distance() < 8.0 else truck.forward, 3.0, delta)
			if _t > 3.5 + place_in_line * 0.6:
				state = State.HOME
				_t = 0.0
		State.HOME:
			if _go(_from, delta) or _t > 14.0:
				queue_free()
				return
			if _cone != null:
				_lick()
	snap_to_ground(delta)


func _go(to: Vector3, delta: float) -> bool:
	var d := to - global_position
	d.y = 0.0
	if d.length() < 0.3:
		return true
	turn_toward(d, 9.0, delta)
	global_position += d.normalized() * minf(RUN_SPEED * delta, d.length())
	_phase += delta * 11.0
	rig.walk(_phase, 1.35)
	return false


func _lick() -> void:
	rig.aim_dir(rig.arm_r, Vector3(0.22, 0.28 + sin(clock * 3.0) * 0.06, 0.9))


## Puts a cone in someone's right hand.
static func hold_cone(who: PersonRig) -> Node3D:
	var cone: Node3D = (load("res://assets/ice_cream_cone.glb") as PackedScene).instantiate()
	who.arm_r.add_child(cone)
	# The arm hangs down its own -Y, and points forward while they hold it.
	cone.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -who.arm_len, -0.02)).scaled_local(Vector3.ONE * 0.8)
	return cone


## A cone in a holder on the player's handlebars. It gets eaten after a while.
static func give_player_a_cone(p: BikePlayer) -> void:
	var bars := p.find_child("Handlebars", true, false) as MeshInstance3D
	var mount: Node3D = bars  # turns and leans with them
	if mount == null:
		mount = p
	var old := mount.get_node_or_null("IceCream")
	if old != null:
		old.name = "Eaten"
		old.queue_free()
	var cone: Node3D = (load("res://assets/ice_cream_cone.glb") as PackedScene).instantiate()
	cone.name = "IceCream"
	mount.add_child(cone)
	var spot := p.global_position + Vector3.UP
	if bars != null:
		var box := bars.global_transform * bars.get_aabb()
		spot = Vector3(box.get_center().x, box.end.y - 0.06, box.get_center().z)
	cone.global_transform = Transform3D(Basis(), spot)
	cone.scale = Vector3.ONE * 0.2
	var tw := cone.create_tween()
	tw.tween_property(cone, "scale", Vector3.ONE * 0.95, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(24.0)
	tw.tween_property(cone, "scale", Vector3.ONE * 0.15, 10.0)
	tw.tween_callback(cone.queue_free)
	LifeKit.pop_text(p, "Yum!", Vector3(0, 2.4, 0), Color(1.0, 0.72, 0.84))
	Sound.play_flat("yum", -3.0)
