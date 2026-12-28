class_name WindThings
extends Node3D
## Flags on the porches and in the yards, pinwheels in the flower beds and
## wind chimes you can hear when you're close. They all move with the wind
## (the "Windy trees" setting) in shaders/life_prop.gdshader.

const FLAG := "res://assets/flag_porch.glb"
const GARDEN := "res://assets/flag_garden.glb"
const CHIME := "res://assets/wind_chime.glb"
const PINWHEEL := "res://assets/pinwheel.glb"

var life: NeighborhoodLife
var _chimes: Array[Vector3] = []
var _pinwheels: Node3D
var _next_chime := 2.0
var _check := 0.0


func _ready() -> void:
	life = get_parent()
	name = "WindThings"
	var flags := []
	var garden := []
	var chimes := []
	var chime_top := LifeKit.mount_of(CHIME)
	var flag_foot := LifeKit.mount_of(FLAG)
	for h in life.houses:
		var hm: HouseModel = h.model
		var node: Node3D = h.node
		var turn := node.global_basis.orthonormalized()
		var lucky: float = 0.2 if h.near < 90.0 else 0.0
		if hm.flag != null and life.roll(h, 51) < 0.4 + lucky:
			flags.append(Transform3D(turn, node.global_transform * hm.flag - turn * flag_foot))
		if hm.chime != null and life.roll(h, 52) < 0.4 + lucky:
			var xf := Transform3D(turn, node.global_transform * hm.chime - turn * chime_top)
			chimes.append(xf)
			_chimes.append(xf * (chime_top * 0.5))
		if life.roll(h, 53) < 0.3 + lucky:
			var spot = life.lawn_spot(h, 0.45)
			if spot != null:
				life.claim(spot, 0.4)
				garden.append(Transform3D(turn, spot))
	# LINE is the edge the cloth hangs from: the pole for porch flags.
	LifeKit.scatter(self, LifeKit.mesh_of(FLAG, Vector3(0, 0.67, 0.74)), flags, 120.0)
	LifeKit.scatter(self, LifeKit.mesh_of(CHIME), chimes, 40.0)
	_pinwheels = Node3D.new()  # these go away in winter
	add_child(_pinwheels)
	LifeKit.scatter(_pinwheels, LifeKit.mesh_of(GARDEN), garden, 65.0)
	LifeKit.scatter(_pinwheels, LifeKit.mesh_of(PINWHEEL), _pinwheel_spots(), 55.0)
	_process(0.0)


## Some of the flower beds get one or two.
func _pinwheel_spots() -> Array:
	var out := []
	for sc: PropScatter in life.level().find_children("*", "PropScatter", true, false):
		if sc.prop == null or not sc.prop.resource_path.get_file().contains("bed"):
			continue
		for i in sc.count():
			var xf := sc.transform_at(i)
			var dice := fposmod(sin(xf.origin.x * 7.31 + xf.origin.z * 41.7) * 9137.3, 1.0)
			if dice > 0.16:
				continue
			for k in (2 if dice < 0.08 else 1):
				var p := life.ground(xf.origin + xf.basis.x.normalized() * (0.35 - 0.8 * k) + xf.basis.z.normalized() * 0.15)
				out.append(Transform3D(xf.basis.orthonormalized() * Basis(Vector3.UP, 0.4 - k), p))
	return out


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		LifeKit.set_breeze(life.windy())
		_pinwheels.visible = life.kind() != Season.Kind.WINTER
	_next_chime -= delta
	if _next_chime > 0.0:
		return
	_next_chime = randf_range(1.4, 4.5) / maxf(life.windy(), 0.3)
	if Game.in_title_menu:
		return
	var me := life.player_at()
	var best := 16.0
	var where := Vector3.ZERO
	for c in _chimes:
		var d := c.distance_to(me)
		if d < best:
			best = d
			where = c
	if best < 16.0:
		Sound.play_at("chime_%d" % randi_range(1, 3), where, -9.0, randf_range(0.97, 1.04), 4.0)
