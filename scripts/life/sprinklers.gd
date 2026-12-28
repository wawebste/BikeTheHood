class_name Sprinklers
extends Node3D
## Lawn sprinklers that spray a fan of water back and forth. Ride through
## one and you get splashed.
##
## They run by day in spring, summer and fall, and take a break in the rain.
## Only the ones near you spray, so a whole street of them costs little.

const PROP := "res://assets/sprinkler.glb"
## How many houses have one.
const HOUSES := 0.3
const REACH := 3.6
const NEAR := 48.0

var life: NeighborhoodLife
var _all: Array[Dictionary] = []  # { node, bar, water, sound, wet_wait }
var _splash: GPUParticles3D
var _check := 0.0


func _ready() -> void:
	life = get_parent()
	name = "Sprinklers"
	for h in life.houses:
		var close: bool = h.near < 90.0
		if life.roll(h, 11) > (0.65 if close else HOUSES):
			continue
		var spot = life.lawn_spot(h, 1.1)
		if spot == null:
			continue
		life.claim(spot, 1.2)
		_make(spot, h.node.global_rotation.y)
	_splash = LifeKit.water(40, 0.7, Vector2(1.5, 3.6), 70.0)
	_splash.one_shot = true
	_splash.explosiveness = 0.9
	_splash.emitting = false
	add_child(_splash)


func _make(spot: Vector3, yaw: float) -> void:
	var node: Node3D = (load(PROP) as PackedScene).instantiate()
	add_child(node)
	node.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.3), spot)
	for g: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = 40.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_all.append({"node": node, "bar": node.find_child("SprayBar", true, false), "water": null, "sound": null, "wait": 0.0, "beat": randf() * TAU})


func running() -> bool:
	return life.kind() != Season.Kind.WINTER and not life.is_raining() and life.hour() > 7.0 and life.hour() < 19.0


func _physics_process(delta: float) -> void:
	_check -= delta
	var look := _check <= 0.0
	if look:
		_check = 0.4
	var me := life.player_at()
	var on := running()
	for s in _all:
		if look:
			s.node.visible = life.kind() != Season.Kind.WINTER
			_switch(s, on and s.node.global_position.distance_to(me) < NEAR)
		if s.water == null or not s.water.emitting:
			continue
		s.beat += delta * 0.9
		var tilt := sin(s.beat) * 0.85
		if s.bar != null:
			s.bar.rotation.x = tilt
		s.water.rotation.x = tilt
		s.wait -= delta
		var flat: Vector3 = me - s.node.global_position
		var high := absf(flat.y) > 3.0
		flat.y = 0.0
		if s.wait <= 0.0 and not high and flat.length() < REACH and life.player != null:
			s.wait = 2.5
			splash_player()


## Drops fly off the bike and it goes "splash".
func splash_player() -> void:
	_splash.global_position = life.player_at() + Vector3.UP * 0.7
	_splash.restart()
	_splash.emitting = true
	Sound.play_at("splash", _splash.global_position, -4.0, randf_range(0.95, 1.15), 8.0)


## The water and its sound are only made for sprinklers you come near.
func _switch(s: Dictionary, on: bool) -> void:
	if on and s.water == null:
		var w := LifeKit.water(420 if not life.low_quality() else 160, 1.25, Vector2(4.6, 5.6), 5.0, Vector3.UP, 0.05)
		var m := w.process_material as ParticleProcessMaterial
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(0.18, 0.0, 0.0)
		# Fan the streams out along the bar.
		m.spread = 24.0
		m.flatness = 0.75
		w.emitting = false
		s.node.add_child(w)
		w.position = Vector3(0, 0.12, 0)
		s.water = w
		var a := AudioStreamPlayer3D.new()
		a.stream = Sound.stream("sprinkler")
		a.unit_size = 3.0
		a.max_distance = 30.0
		a.volume_db = -6.0
		s.node.add_child(a)
		s.sound = a
	if s.water == null or s.water.emitting == on:
		return
	s.water.emitting = on
	if on:
		s.sound.play(randf())
	else:
		s.sound.stop()
