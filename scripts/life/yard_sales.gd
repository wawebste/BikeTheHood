class_name YardSales
extends Node3D
## A yard sale or two on nice days: tables of toys and odds and ends, a rack
## of clothes, a sign with balloons, and neighbors having a look around.
##
## Which houses have one changes every morning. They pack up before dark and
## when it rains, and there are none in winter.

const TABLES := ["yard_sale_table_toys", "yard_sale_table_stuff", "yard_sale_rack", "yard_sale_rug"]
const SHOPPERS := ["neighbor_mom", "neighbor_grandpa", "neighbor_dad", "neighbor_grandma", "neighbor_teen"]
## Houses that could have one, and how many do each day.
const CANDIDATES := 5
const EACH_DAY := 2

var life: NeighborhoodLife
var _sales: Array[Node3D] = []
var _today: Array[Node3D] = []
var _was_out := false
var _first := true
var _check := 0.0


func _ready() -> void:
	life = get_parent()
	name = "YardSales"
	var near := 0
	for h in life.houses:
		if _sales.size() >= CANDIDATES:
			break
		# One close to where the ride starts, the rest spread out.
		if near > 0 and (h.near < 110.0 or life.roll(h, 21) > 0.2):
			continue
		var spot = life.lawn_spot(h, 2.6)
		if spot == null:
			continue
		life.claim(spot, 3.0)
		near += 1
		_sales.append(_make(h, spot, _sales.size()))


func _make(h: Dictionary, middle: Vector3, n: int) -> Node3D:
	var sale := Node3D.new()
	sale.name = "YardSale"
	var turn: Basis = h.node.global_basis.orthonormalized()
	var things := []  # [model, x, z, turn]
	things.append([TABLES[0], -1.3, -0.5, 0.12])
	things.append([TABLES[1], 1.3, -0.4, -0.15])
	things.append([TABLES[2], 0.1 if n % 2 == 0 else -0.3, -2.0, 0.0])
	things.append([TABLES[3], 0.0, 1.5, 0.05])
	for t: Array in things:
		var mesh := LifeKit.mesh_of("res://assets/%s.glb" % t[0])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.visibility_range_end = 95.0
		var at := life.ground(middle + turn * Vector3(t[1], 0, t[2]))
		sale.add_child(mi)
		mi.transform = Transform3D(_lie(at, turn * Basis(Vector3.UP, t[3])), at)
	# The sign goes out by the sidewalk.
	var sign_at := middle
	for k in 12:
		var p := middle + turn * Vector3(-1.9, 0, 0.5 * k)
		if life.from_street(p) < StreetNetwork.WALK + 0.8:
			break
		sign_at = p
	var board := MeshInstance3D.new()
	board.mesh = LifeKit.mesh_of("res://assets/yard_sale_sign.glb")
	board.transform = Transform3D(turn * Basis(Vector3.UP, -0.35), life.ground(sign_at))
	board.visibility_range_end = 110.0
	sale.add_child(board)
	for i in 2:
		var who: Neighbor = (load("res://props/%s.tscn" % SHOPPERS[(n * 2 + i) % SHOPPERS.size()]) as PackedScene).instantiate()
		who.activity = Neighbor.Activity.STAND
		who.goes_inside_at_night = false  # the whole sale packs up instead
		var at := life.ground(middle + turn * [Vector3(-1.2, 0, 0.65), Vector3(1.5, 0, 0.75)][i])
		who.transform = Transform3D(turn * Basis(Vector3.UP, PI + [0.3, -0.35][i]), at)
		sale.add_child(who)
	return sale


## Upright on flat ground, leaning a little with a slope.
func _lie(at: Vector3, turn: Basis) -> Basis:
	var x := life.ground(at + turn.x * 0.6) - life.ground(at - turn.x * 0.6)
	var z := life.ground(at + turn.z * 0.5) - life.ground(at - turn.z * 0.5)
	var up := z.cross(x).normalized()
	if up.y < 0.8:
		return turn
	var ax := x.normalized()
	return Basis(ax, up, ax.cross(up))


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.7
	var out := life.hour() > 8.0 and life.hour() < 18.0 and not life.is_raining() and life.kind() != Season.Kind.WINTER
	if out == _was_out:
		return
	_was_out = out
	if out and (_first or life.hour() < 10.0):
		_pick()
	for s in _sales:
		var show: bool = out and s in _today
		# Taken out of the level when packed up, so the shoppers rest too.
		if show and s.get_parent() == null:
			add_child(s)
		elif not show and s.get_parent() != null:
			remove_child(s)


func _pick() -> void:
	_today = _sales.duplicate()
	if _first and not _today.is_empty():
		_first = false
		var close: Node3D = _today.pop_front()
		_today.shuffle()
		_today.push_front(close)
	else:
		_today.shuffle()
	_today.resize(mini(EACH_DAY, _today.size()))


func _exit_tree() -> void:
	for s in _sales:
		if s.get_parent() == null:
			s.queue_free()
