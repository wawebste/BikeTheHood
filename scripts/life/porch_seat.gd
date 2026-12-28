class_name PorchSeat
extends Townsperson
## A rocking chair or a porch swing, and maybe the neighbor who sits in it.
## They rock back and forth and wave when the bike goes by.

## A swing for two instead of a rocking chair.
var swing := false
## The neighbor model that sits here (a file in assets/), or "" for nobody.
var sitter := ""

const SIZE := 1.12

var rig := PersonRig.new()
var _rock: Node3D
var _seat: Node3D
var _has_person := false
var _wave := -1.0
var _wave_wait := 0.0
var _seat_at := Vector3.ZERO  # where they sit, in the seat's own space
var _feet := Vector3.ZERO


func _ready() -> void:
	name = "PorchSwing" if swing else "RockingChair"
	_seat = (load(PorchLife.SWING if swing else PorchLife.CHAIR) as PackedScene).instantiate()
	_seat.name = "Seat"
	_seat.scale = Vector3.ONE * SIZE
	add_child(_seat)
	_rock = _seat.find_child("Swing" if swing else "Rock", true, false)
	_seat_at = Vector3(-0.3 if swing else 0.0, 0.6, 0.0) * SIZE
	if sitter != "":
		var m: Node3D = (load("res://assets/%s.glb" % sitter) as PackedScene).instantiate()
		m.name = "Model"
		add_child(m)
	super._ready()


func _setup() -> void:
	_has_person = model != null and rig.build(model)
	_pose(0.0)


## Nobody sits out in the snow.
func _too_cold() -> bool:
	var life := get_parent().get_parent() as NeighborhoodLife
	return life != null and life.kind() == Season.Kind.WINTER


func _tick(delta: float) -> void:
	if _has_person:
		model.visible = not night and not _too_cold()
	var busy := _has_person and model.visible
	# An empty seat only moves a little, in the breeze.
	var angle := sin(clock * (1.5 if swing else 1.9)) * ((0.13 if swing else 0.1) if busy else 0.015)
	_pose(angle)
	if not busy:
		return
	var d := player_distance()
	_wave_wait -= delta
	if _wave < 0.0 and d < 13.0 and _wave_wait <= 0.0:
		_wave = 0.0
	if _wave >= 0.0:
		_wave += delta
		var up := clampf(_wave * 4.0, 0.0, 1.0) * clampf((2.6 - _wave) * 4.0, 0.0, 1.0)
		if up > 0.0:
			rig.wave(_wave, true, up)
		if _wave > 2.6:
			_wave = -1.0
			_wave_wait = 14.0
	rig.look_at_point(player.global_position + Vector3.UP if player != null else global_position, 1.0 if d < 18.0 else 0.0, delta)


func _pose(angle: float) -> void:
	if _rock == null:
		return
	_rock.rotation.x = angle
	if not _has_person:
		return
	# The sitter moves with the seat, around the point it rocks or hangs from.
	var pivot := _rock.position * SIZE
	var turn := Transform3D(Basis(Vector3.RIGHT, angle), pivot) * Transform3D(Basis(), -pivot)
	model.transform = turn * Transform3D(Basis(), Vector3(_seat_at.x, 0.0, -0.05))
	rig.hips.position = Vector3(0.0, _seat_at.y + 0.03, 0.0)
	rig.hips.rotation = Vector3.ZERO
	rig.torso.rotation = Vector3(-0.12, 0.0, 0.0)
	for side in [1.0, -1.0]:
		# Feet out front, just touching the floor
		var foot := Vector3(side * 0.1, 0.1, 0.44 + rig.thigh_len * 0.12)
		if side > 0.0:
			rig.foot_to(rig.leg_l, rig.shin_l, foot)
		else:
			rig.foot_to(rig.leg_r, rig.shin_r, foot)
	# Hands on the knees
	rig.reach(rig.arm_l, Vector3(0.15, _seat_at.y + 0.12, 0.34))
	rig.reach(rig.arm_r, Vector3(-0.15, _seat_at.y + 0.12, 0.34))


## At night the person goes in; the seat stays on the porch.
func _on_night_changed() -> void:
	if _has_person and night:
		model.visible = false
