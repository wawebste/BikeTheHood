class_name PlayGroup
extends Node3D
## A few kids playing one game together. Made by KidsPlaying.
##
## * Catch: two kids toss a ball back and forth (a snowball in winter).
## * Hoops: two kids take turns at a basketball hoop by the driveway.
## * Rope: two kids turn a long rope and one jumps.
## * Chalk: a kid draws on the driveway.
##
## They go inside at night and when it rains. In winter only the snowball
## throwers and the basketball players are out.

enum Game { CATCH, HOOPS, ROPE, CHALK }

const LOOKS := ["kid_play_yellow", "kid_play_green", "kid_play_purple", "kid_play_red"]
const DRAWINGS := ["chalk_rainbow", "chalk_sun_flowers", "chalk_doodles", "chalk_hopscotch"]
const NEAR := 60.0
const ROPE_PIECES := 14
const RIM := Vector3(0, 3.05, 0.88)
const LEAVE_WAIT := 0.8

var game := Game.CATCH
var life: NeighborhoodLife

var _kids: Array[PlayKid] = []
var _crew: Node3D  # the kids and their ball or rope, taken out of the level when they go in
var _ball: MeshInstance3D
var _rope: MultiMesh
var _t := 0.0
var _turn := 0  # whose throw it is
var _from := Vector3.ZERO
var _look := 0.0
var _out := true
var _scored := true
var _snowy := false


func set_up() -> void:
	name = "PlayGroup"
	_crew = Node3D.new()
	_crew.name = "Crew"
	add_child(_crew)
	var x := global_basis.x
	var z := global_basis.z
	match game:
		Game.CATCH:
			_add_kid(global_position - x * 2.3, x)
			_add_kid(global_position + x * 2.3, -x)
			_make_ball(0.1, Color(0.93, 0.3, 0.2))
		Game.HOOPS:
			var hoop: Node3D = (load("res://props/basketball_hoop.tscn") as PackedScene).instantiate()
			add_child(hoop)
			for g: GeometryInstance3D in hoop.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_end = 110.0
			_add_kid(global_position + z * 3.3 + x * 0.6, -z)
			_add_kid(global_position + z * 2.3 - x * 1.6, -z)
			_make_ball(0.13, Color(0.9, 0.45, 0.15))
		Game.ROPE:
			_add_kid(global_position - x * 1.9, x)
			_add_kid(global_position + x * 1.9, -x)
			_add_kid(global_position, z)
			_make_rope()
		Game.CHALK:
			_add_kid(global_position + z * 0.55 + x * 0.5, -z)
			var pick := int(life.roll({"node": self}, 41) * DRAWINGS.size()) % DRAWINGS.size()
			var art: Node3D = (load("res://assets/%s.glb" % DRAWINGS[pick]) as PackedScene).instantiate()
			_crew.add_child(art)
			art.global_transform = _flat(global_position - z * 0.35)
			var bucket: Node3D = (load("res://assets/chalk_bucket.glb") as PackedScene).instantiate()
			_crew.add_child(bucket)
			bucket.global_position = life.ground(global_position + x * 1.15 + z * 0.6)
			for n in [art, bucket]:
				for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
					g.visibility_range_end = 60.0
					g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lying on the driveway's slope.
func _flat(at: Vector3) -> Transform3D:
	var b := global_basis.orthonormalized()
	var x := life.ground(at + b.x * 0.6) - life.ground(at - b.x * 0.6)
	var z := life.ground(at + b.z * 0.6) - life.ground(at - b.z * 0.6)
	var up := z.cross(x).normalized()
	var ax := x.normalized()
	return Transform3D(Basis(ax, up, ax.cross(up)), life.ground(at) + up * 0.015)


func _add_kid(at: Vector3, toward: Vector3) -> void:
	var k := PlayKid.new()
	var first := int(life.roll({"node": self}, 42) * 4.0)
	k.look = LOOKS[(first + _kids.size()) % 4]
	_crew.add_child(k)
	k.start(life.ground(at), toward)
	_kids.append(k)


func _make_ball(radius: float, color: Color) -> void:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 12
	s.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	s.material = mat
	_ball = MeshInstance3D.new()
	_ball.mesh = s
	_ball.visibility_range_end = NEAR
	_crew.add_child(_ball)
	_ball.global_position = _kids[0].global_position + Vector3.UP


func _make_rope() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.016
	c.bottom_radius = 0.016
	c.height = 1.0
	c.radial_segments = 5
	c.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.4, 0.6)
	c.material = mat
	_rope = MultiMesh.new()
	_rope.transform_format = MultiMesh.TRANSFORM_3D
	_rope.mesh = c
	_rope.instance_count = ROPE_PIECES
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _rope
	mmi.visibility_range_end = 45.0
	mmi.custom_aabb = AABB(Vector3(-2.5, -1, -2), Vector3(5, 4, 4))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crew.add_child(mmi)


func _should_be_out() -> bool:
	if life.is_night() or life.hour() < 7.0 or life.is_raining():
		return false
	return life.kind() != Season.Kind.WINTER or game == Game.CATCH or game == Game.HOOPS


func _physics_process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LEAVE_WAIT
		var out := _should_be_out()
		if out != _out:
			_out = out
			if out:
				add_child(_crew)
			else:
				remove_child(_crew)
		var snow := life.kind() == Season.Kind.WINTER
		if game == Game.CATCH and snow != _snowy:
			_snowy = snow
			(_ball.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.97, 0.98, 1.0) if snow else Color(0.93, 0.3, 0.2)
	if not _out or life.player_at().distance_to(global_position) > NEAR:
		return
	_t += delta
	# Kids are posed by their own _physics_process first (they're children,
	# so they run after this one): do our part once they're done.
	_play.call_deferred(delta)


func _play(delta: float) -> void:
	if not _out or not is_inside_tree():
		return
	match game:
		Game.CATCH: _play_catch()
		Game.HOOPS: _play_hoops()
		Game.ROPE: _play_rope()
		Game.CHALK: _play_chalk()


# --- Catch -----------------------------------------------------------------------------

func _play_catch() -> void:
	var a := _kids[_turn]
	var b := _kids[1 - _turn]
	if _t < 0.9:
		# Wind up: the throwing arm goes back, then over the top.
		var k := smoothstep(0.35, 0.75, _t) - 2.5 * smoothstep(0.75, 0.9, _t)
		a.rig.aim_dir(a.rig.arm_r, Vector3(-0.25, 0.35 + 0.3 * absf(k), 0.4 - k * 0.75))
		_ready_hands(b, 0.4)
		_ball.global_position = a.hand()
		_from = _ball.global_position
		return
	var fly := 0.95
	var u := (_t - 0.9) / fly
	if u < 1.0:
		_ready_hands(b, 1.0)
		var to := (b.hand(true) + b.hand(false)) * 0.5
		_ball.global_position = _from.lerp(to, u) + Vector3.UP * 1.1 * 4.0 * u * (1.0 - u)
		a.rig.aim_dir(a.rig.arm_r, Vector3(-0.1, 0.1, 0.9).lerp(Vector3(-0.06, -1, 0), smoothstep(0.1, 0.6, u)))
		return
	_ready_hands(b, 1.0 - smoothstep(0.2, 0.9, _t - 0.9 - fly))
	_ball.global_position = (b.hand(true) + b.hand(false)) * 0.5
	if _t > 0.9 + fly + 0.9:
		_t = 0.0
		_turn = 1 - _turn


func _ready_hands(k: PlayKid, amount: float) -> void:
	k.rig.aim_dir(k.rig.arm_l, Vector3(0.05, -1, 0).lerp(Vector3(-0.12, 0.1, 0.9), amount))
	k.rig.aim_dir(k.rig.arm_r, Vector3(-0.05, -1, 0).lerp(Vector3(0.12, 0.1, 0.9), amount))


# --- Hoops ----------------------------------------------------------------------------------

func _play_hoops() -> void:
	var a := _kids[_turn]
	var b := _kids[1 - _turn]
	var rim := global_transform * RIM
	a.face = -global_basis.z
	b.face = a.global_position - b.global_position
	var dribble := 1.9
	if _t < dribble:
		# Three bounces
		var k := absf(cos(_t / dribble * PI * 3.0))
		a.rig.aim_dir(a.rig.arm_r, Vector3(-0.1, -0.75 + 0.35 * k, 0.6))
		var h := a.hand()
		var low := a.global_position.y + 0.13
		_ball.global_position = Vector3(h.x, lerpf(low, h.y - 0.1, k), h.z) + a.facing() * 0.06
		return
	var u := _t - dribble
	if u < 0.6:
		# Bend, jump and push it up
		a.lift = 0.22 * smoothstep(0.3, 0.6, u)
		var up := smoothstep(0.0, 0.5, u)
		for arm in [a.rig.arm_l, a.rig.arm_r]:
			var side: float = 1.0 if arm == a.rig.arm_l else -1.0
			a.rig.aim_dir(arm, Vector3(-side * 0.15, -0.3 + 1.2 * up, 0.8 - 0.35 * up))
		_ball.global_position = (a.hand(true) + a.hand(false)) * 0.5 + Vector3.UP * 0.1
		_from = _ball.global_position
		_scored = randf() < 0.65
		return
	u -= 0.6
	a.lift = 0.22 * maxf(0.0, 1.0 - u * 3.5)
	var target := rim if _scored else rim + global_basis.x * 0.28 + Vector3.UP * 0.08
	if u < 0.95:
		var k := u / 0.95
		_ball.global_position = _from.lerp(target, k) + Vector3.UP * 1.3 * 4.0 * k * (1.0 - k)
		return
	u -= 0.95
	# Down through the net (or off the rim), bouncing over to the other kid
	var catch := b.global_position + Vector3.UP * 0.75
	var land := global_position + global_basis.z * (1.05 if _scored else 1.5) + global_basis.x * (0.0 if _scored else 0.9)
	land.y = b.global_position.y + 0.13
	if u < 0.62:
		var k := u / 0.62
		_ball.global_position = target.lerp(land, k)
		_ball.global_position.y = lerpf(target.y, land.y, k * k)
		return
	u -= 0.62
	if u < 0.75:
		var k := u / 0.75
		_ready_hands(b, 1.0)
		_ball.global_position = land.lerp(catch + b.facing() * 0.3, k) + Vector3.UP * 0.75 * 4.0 * k * (1.0 - k)
		return
	_t = 0.0
	a.lift = 0.0
	_turn = 1 - _turn
	# The next one steps up to shoot, the other steps aside.
	var z := global_basis.z
	var x := global_basis.x
	b.spot = global_position + z * randf_range(2.9, 3.6) + x * randf_range(-0.7, 0.9)
	a.spot = global_position + z * 2.2 - x * 1.7


# --- Jump rope ------------------------------------------------------------------------------

func _play_rope() -> void:
	var a := _kids[0]
	var b := _kids[1]
	var c := _kids[2]
	var spin := _t * TAU * 0.95
	# The rope is lowest when the angle is 0; the jumper is up then.
	var low := cos(spin)
	c.lift = maxf(0.0, low - 0.25) / 0.75 * 0.24
	c.rig.aim_dir(c.rig.arm_l, Vector3(0.35, -0.8, 0.45))
	c.rig.aim_dir(c.rig.arm_r, Vector3(-0.35, -0.8, 0.45))
	if c.lift > 0.02:
		c.rig.shin_l.rotation.x = 0.7 * c.lift / 0.24
		c.rig.shin_r.rotation.x = 0.7 * c.lift / 0.24
	for k: PlayKid in [a, b]:
		var way := 1.0 if k == a else -1.0
		k.rig.aim_dir(k.rig.arm_r, Vector3(-0.1 + sin(spin) * 0.2 * way, -0.1 - low * 0.2, 0.9))
	var h0 := a.hand()
	var h1 := b.hand()
	var round_way := global_basis.z * sin(spin) + Vector3.DOWN * low
	var ends := (h0 + h1) * 0.5
	var drop := ends.y - c._floor - 0.04
	var prev := h0
	var mine := (_crew.get_child(_crew.get_child_count() - 1) as Node3D).global_transform.affine_inverse()
	for i in ROPE_PIECES:
		var u := (i + 1.0) / ROPE_PIECES
		var p := h0.lerp(h1, u) + round_way * drop * pow(sin(u * PI), 0.75)
		var d := p - prev
		var y := d.normalized()
		var x := y.cross(global_basis.z).normalized()
		_rope.set_instance_transform(i, mine * Transform3D(Basis(x, d, x.cross(y)), (p + prev) * 0.5))
		prev = p


# --- Chalk ------------------------------------------------------------------------------------

func _play_chalk() -> void:
	var k := _kids[0]
	if k.walking > 0.05:
		return
	var r := k.rig
	# Kneeling, leaning over the drawing
	r.hips.position = Vector3(0, r.shin_len * 0.55 + 0.1, -0.12)
	r.hips.rotation = Vector3.ZERO
	r.torso.rotation = Vector3(0.75, 0, 0)
	for leg in [r.leg_l, r.leg_r]:
		leg.rotation = Vector3(-0.95, 0, 0.1 if leg == r.leg_l else -0.1)
	for shin in [r.shin_l, r.shin_r]:
		shin.rotation = Vector3(2.45, 0, 0)
	var busy := fmod(_t, 7.0) < 5.2
	var s := sin(_t * 7.0) * 0.1 if busy else 0.0
	r.reach(r.arm_r, Vector3(-0.12 + s, 0.02, 0.5 + cos(_t * 2.3) * 0.08))
	r.reach(r.arm_l, Vector3(0.2, 0.0, 0.35))
	r.head_pitch(0.15 if busy else -0.6)


func _exit_tree() -> void:
	if _crew != null and _crew.get_parent() == null:
		_crew.queue_free()
