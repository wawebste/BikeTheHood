class_name RiderRig
extends RefCounted
## Turns the kid in kid_bmx.glb into a simple puppet, with no skeleton.
##
## The kid is built from separate blocks (hips, thighs, shins, sneakers,
## upper arms, forearms, hands, torso, head), all merged into the bike's frame
## mesh. This splits those blocks into their own nodes, then each frame:
##   * the upper body follows a "body" transform (bob, sway, lean, squash),
##   * the feet and pedals go around the crank,
##   * the hands stay on the handlebar grips,
##   * the thighs, shins, upper arms and forearms are placed with two-bone IK
##     so knees and elbows bend to connect everything,
##   * the feet tip on the pedals as they go around (ankling), and one foot
##     can leave its pedal to stand on the ground when the bike stops,
##   * the head (with the helmet) turns on its own neck pivot, and the
##     backpack swings on its straps.
##
## It finds the parts by material name (Kid_Jeans, Kid_Hoodie, Kid_Skin,
## Kid_Sneakers) and by where they are. If the model changes and the parts
## can't be found, `legs_ok` / `arms_ok` stay false and the rider moves as one
## rigid piece instead.

## Every rider part, wrapped in this pivot. Moves with the body transform.
var body: Node3D
## Holds every rider part (not the pedals). It sits still while riding; the
## crash animation moves it to throw the rider off the bike and back on.
var root: Node3D
## The kid's helmet (rides on the head), or null if the model has none.
var helmet: MeshInstance3D
## Pivot at the top of the neck. The head and helmet ride on it. Turn it with
## `head_turn` in update(). Null if the model has no head piece.
var head: Node3D
## Pivot at the top of the backpack straps, or null if there's no backpack.
var backpack: Node3D
var legs_ok: bool = false
var arms_ok: bool = false

var _frame_xform: Transform3D
var _body_rest: Transform3D
var _crank_center: Vector3
var _legs: Array[Dictionary] = []
var _arms: Array[Dictionary] = []
var _helmet_piece: Dictionary = {}
var _head_rest: Transform3D  # head pivot, in the body's space
var _pack_rest: Transform3D  # backpack pivot, in the body's space
# Foot on the ground: which leg (index into _legs, -1 for none), where the
# foot goes (bike space) and how far it has gone there (0 to 1).
var _plant_leg: int = -1
var _plant_target: Vector3
var _plant_blend: float = 0.0


## frame: the merged BikeFrameAndKid mesh. Its rider surfaces are removed.
## Returns false if it found no rider surfaces at all.
func build(frame: MeshInstance3D, prefix: String) -> bool:
	var source := frame.mesh as ArrayMesh
	if source == null:
		return false
	var parent: Node3D = frame.get_parent()
	_frame_xform = frame.transform

	# Sort every surface's pieces into bike parts and rider parts.
	var bike_mesh := ArrayMesh.new()
	var rider := {}  # material name -> Array of pieces
	var bike_pieces: Array[Dictionary] = []  # pieces that might be pedals
	for i in source.get_surface_count():
		var mat: Material = frame.get_surface_override_material(i)
		if mat == null:
			mat = source.surface_get_material(i)
		var mat_name: String = mat.resource_name if mat and mat.resource_name != "" else source.surface_get_name(i)
		var pieces: Array[Dictionary] = _split_pieces(source.surface_get_arrays(i))
		for piece in pieces:
			piece["material"] = mat
		if mat_name.begins_with(prefix):
			rider[mat_name.trim_prefix(prefix)] = pieces
		else:
			bike_pieces.append_array(pieces)
	if rider.is_empty():
		return false

	var all_rider: Array[Dictionary] = []
	for list in rider.values():
		all_rider.append_array(list)

	# The upper body pivots around the bottom of the hips (on the seat).
	var hips: Dictionary = _largest(rider.get("Jeans", []))
	var pivot_at: Vector3
	if hips.is_empty():
		var box := _bounds(all_rider)
		pivot_at = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	else:
		pivot_at = Vector3(hips.center.x, hips.aabb.position.y, hips.center.z)
	root = Node3D.new()
	root.name = "Rider"
	parent.add_child(root)
	body = Node3D.new()
	body.name = "RiderBody"
	root.add_child(body)
	_body_rest = _frame_xform * Transform3D(Basis.IDENTITY, pivot_at)
	body.transform = _body_rest

	var limb_parts: Array = []
	var feet: Array[Dictionary] = _pick_side_pair(rider.get("Sneakers", []), 0.03)
	var leg_blocks: Array[Dictionary] = _without(rider.get("Jeans", []), hips)
	var torso: Dictionary = _largest(rider.get("Hoodie", []))
	var arm_blocks: Array[Dictionary] = _without(rider.get("Hoodie", []), torso)
	var hands: Array[Dictionary] = []
	for p in rider.get("Skin", []):
		if absf(p.center.x) > 0.15:
			hands.append(p)
	hands = _pick_side_pair(hands, 0.15)

	# Legs: two jeans blocks per side (thigh above shin) plus a sneaker.
	if feet.size() == 2 and leg_blocks.size() == 4 and not hips.is_empty():
		_crank_center = (feet[0].center + feet[1].center) * 0.5
		_crank_center.x = 0.0
		for side in [-1.0, 1.0]:
			var blocks := leg_blocks.filter(func(p): return signf(p.center.x) == side)
			var foot: Dictionary = feet[0] if signf(feet[0].center.x) == side else feet[1]
			if blocks.size() != 2:
				break
			blocks.sort_custom(func(a, b): return a.center.y > b.center.y)
			var leg := _make_chain(blocks[0], blocks[1], hips.center)
			leg["end_piece"] = foot
			leg["crank_offset"] = Vector3(0.0, foot.center.y - _crank_center.y, foot.center.z - _crank_center.z)
			leg["pedals"] = bike_pieces.filter(func(p): return p.center.distance_to(foot.center) < 0.12 and absf(p.center.x) > 0.05)
			_legs.append(leg)
		legs_ok = _legs.size() == 2
		if legs_ok:
			# Pedals come out of the frame so they can go around with the feet.
			for leg in _legs:
				for pedal in leg.pedals:
					bike_pieces.erase(pedal)
					limb_parts.append(pedal)
		else:
			_legs.clear()

	# Arms: two hoodie blocks per side (upper arm nearer the torso) and a hand.
	if hands.size() == 2 and arm_blocks.size() == 4 and not torso.is_empty():
		for side in [-1.0, 1.0]:
			var blocks := arm_blocks.filter(func(p): return signf(p.center.x) == side)
			var hand: Dictionary = hands[0] if signf(hands[0].center.x) == side else hands[1]
			if blocks.size() != 2:
				break
			blocks.sort_custom(func(a, b): return a.center.distance_to(torso.center) < b.center.distance_to(torso.center))
			var arm := _make_chain(blocks[0], blocks[1], torso.center)
			arm["end_piece"] = hand
			_arms.append(arm)
		arms_ok = _arms.size() == 2
		if not arms_ok:
			_arms.clear()

	# Make the nodes. Limb pieces sit in bike space; everything else rides on the body.
	var moving: Array = []
	for chain in _legs + _arms:
		moving.append_array([chain.upper, chain.lower, chain.end_piece])
		chain["upper_node"] = _add_piece(root, chain.upper, "Upper")
		chain["lower_node"] = _add_piece(root, chain.lower, "Lower")
		chain["end_node"] = _add_piece(root, chain.end_piece, "End")
		chain["pedal_nodes"] = []
		for pedal in chain.get("pedals", []):
			chain.pedal_nodes.append(_add_piece(parent, pedal, "Pedal"))
	var helmet_pieces: Array = rider.get("Helmet", [])
	# The head: the biggest skin piece near the middle (the hands are off to
	# the sides). It pivots at the top of the neck, the next skin piece down.
	var head_pieces: Array = []
	var middle_skin: Array = rider.get("Skin", []).filter(func(p): return absf(p.center.x) < 0.1)
	var head_piece: Dictionary = _largest(middle_skin)
	if not head_piece.is_empty():
		head_pieces.append(head_piece)
		head_pieces.append_array(helmet_pieces)
		var neck_top := Vector3(head_piece.center.x, head_piece.aabb.position.y, head_piece.center.z)
		for p in middle_skin:
			if p != head_piece and p.center.y < head_piece.center.y:
				neck_top = Vector3(p.center.x, p.aabb.end.y - p.aabb.size.y * 0.25, p.center.z)
		head = Node3D.new()
		head.name = "Head"
		body.add_child(head)
		_head_rest = _body_rest.affine_inverse() * _frame_xform * Transform3D(Basis.IDENTITY, neck_top)
		head.transform = _head_rest
	# The backpack hangs from the top of its straps, at the kid's back.
	var pack: Dictionary = _largest(rider.get("Backpack", []))
	if not pack.is_empty() and not torso.is_empty():
		var toward_back: float = signf(pack.center.z - torso.center.z)
		var strap := Vector3(pack.center.x, pack.aabb.end.y - pack.aabb.size.y * 0.1, pack.center.z - toward_back * pack.aabb.size.z * 0.5)
		backpack = Node3D.new()
		backpack.name = "Backpack"
		body.add_child(backpack)
		_pack_rest = _body_rest.affine_inverse() * _frame_xform * Transform3D(Basis.IDENTITY, strap)
		backpack.transform = _pack_rest
	for piece in all_rider:
		if not moving.has(piece):
			var is_helmet: bool = helmet_pieces.has(piece)
			var holder: Node3D = body
			var rest: Transform3D = _body_rest
			if head and head_pieces.has(piece):
				holder = head
				rest = _body_rest * _head_rest
			elif backpack and piece == pack:
				holder = backpack
				rest = _body_rest * _pack_rest
			var n := _add_piece(holder, piece, "Helmet" if is_helmet else "Rider")
			n.transform = rest.affine_inverse() * _frame_xform
			if is_helmet and helmet == null:
				helmet = n
				_helmet_piece = piece

	for piece in bike_pieces:
		bike_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.arrays)
		bike_mesh.surface_set_material(bike_mesh.get_surface_count() - 1, piece.material)
	frame.mesh = bike_mesh
	for i in bike_mesh.get_surface_count():
		frame.set_surface_override_material(i, null)
	return true


## Paints the helmet and adds a row of spikes along its top, front to back,
## like a mohawk. The spikes are children of the helmet, so they follow the
## head through every bob, lean and squash.
func style_helmet(helmet_color: Color, spike_color: Color, spike_count: int, spike_height: float) -> void:
	if helmet == null:
		return
	var paint := helmet.material_override as StandardMaterial3D
	if paint == null:
		paint = StandardMaterial3D.new()
		paint.roughness = 0.45
		helmet.material_override = paint
	paint.albedo_color = helmet_color

	# Calling this again (the bike picker does) recolors the spikes already
	# there, or swaps them for new ones if the count changed.
	var old_spikes := helmet.get_children().filter(func(n): return n.name.begins_with("Spike"))
	if old_spikes.size() == spike_count:
		for spike in old_spikes:
			(spike.mesh.material as StandardMaterial3D).albedo_color = spike_color
		return
	for old in old_spikes:
		helmet.remove_child(old)
		old.queue_free()
	if spike_count <= 0:
		return

	var verts: PackedVector3Array = _helmet_piece.arrays[Mesh.ARRAY_VERTEX]
	var box: AABB = _helmet_piece.aabb
	var center: Vector3 = box.get_center()
	var mid_x: float = center.x
	var spike_mat := StandardMaterial3D.new()
	spike_mat.albedo_color = spike_color
	spike_mat.roughness = 0.6
	var base_radius: float = box.size.x * 0.17

	# Spread the spikes over the middle 80% of the helmet, back to front.
	for i in spike_count:
		var t: float = (float(i) + 0.5) / float(spike_count)
		var z: float = lerpf(box.position.z + box.size.z * 0.1, box.end.z - box.size.z * 0.1, t)
		# Highest helmet point near the center line at this depth.
		var top := Vector3(mid_x, -INF, z)
		var band: float = box.size.z / float(spike_count)
		for v in verts:
			if absf(v.x - mid_x) < box.size.x * 0.2 and absf(v.z - z) < band and v.y > top.y:
				top.y = v.y
		if top.y == -INF:
			continue
		# Taller in the middle, shorter at the ends.
		var h: float = spike_height * lerpf(0.65, 1.0, sin(t * PI))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = base_radius
		cone.height = h
		cone.radial_segments = 4
		cone.rings = 0
		cone.material = spike_mat
		var spike := MeshInstance3D.new()
		spike.name = "Spike%d" % i
		spike.mesh = cone
		# Point straight out from the helmet's center, sunk a little into the shell.
		var out: Vector3 = Vector3(0.0, top.y - center.y, z - center.z).normalized()
		var side := Vector3.RIGHT
		var fwd: Vector3 = side.cross(out).normalized()
		var base: Vector3 = top - out * base_radius * 0.6
		spike.transform = Transform3D(Basis(side, out, fwd), base + out * h * 0.5)
		helmet.add_child(spike)


## Where the upper body pivots, in bike space (on the seat).
func body_pivot() -> Vector3:
	return _body_rest.origin


## The crank angle (radians, 0 to PI) where both feet are level, front and
## back, the way kids stand on the pedals when coasting. The other level spot
## is this plus PI.
func level_crank_angle() -> float:
	if _legs.is_empty():
		return 0.0
	var off: Vector3 = _legs[0].crank_offset
	if absf(off.z) < 0.0001:
		return PI * 0.5
	return fposmod(atan(off.y / off.z), PI)


## Where a foot is on its pedal at this crank angle, in bike space.
func foot_on_pedal(leg_index: int, crank: float) -> Vector3:
	if leg_index < 0 or leg_index >= _legs.size():
		return Vector3.ZERO
	return _crank_center + Basis(Vector3.RIGHT, crank) * _legs[leg_index].crank_offset


## Where a leg's hip joint is at rest, in bike space.
func hip_position(leg_index: int) -> Vector3:
	if leg_index < 0 or leg_index >= _legs.size():
		return Vector3.ZERO
	return _frame_xform * _legs[leg_index].root


## The leg whose foot is lowest at this crank angle (the one a kid puts down
## when stopping), or -1 if the legs don't move.
func lower_leg(crank: float) -> int:
	if _legs.size() != 2:
		return -1
	return 0 if foot_on_pedal(0, crank).y < foot_on_pedal(1, crank).y else 1


## The crank angle that puts this leg's foot `above_front` radians up from
## the front of the crank: the "ready" pedal a kid pushes off from.
func crank_for_foot(leg_index: int, above_front: float) -> float:
	if leg_index < 0 or leg_index >= _legs.size():
		return 0.0
	var off: Vector3 = _legs[leg_index].crank_offset
	return fposmod(atan2(off.y, off.z) - above_front, TAU)


## Takes one foot off its pedal and puts it at `target` (bike space).
## blend goes from 0 (on the pedal) to 1 (on the ground); in between the foot
## swings over in a little arc. leg_index -1 keeps both feet on the pedals.
func set_foot_plant(leg_index: int, target: Vector3, blend: float) -> void:
	_plant_leg = leg_index
	_plant_target = target
	_plant_blend = clampf(blend, 0.0, 1.0)


## body_delta: how the upper body moved from rest (in bike space).
## crank: crank angle in radians. bars_delta: how the handlebars turned from
## rest (in bike space). ankle: how far the toes tip down at the bottom of
## the stroke (radians). head_turn / pack_swing: rotations for the head and
## the backpack around their pivots.
func update(body_delta: Transform3D, crank: float, bars_delta: Transform3D, ankle: float = 0.0,
		head_turn: Basis = Basis.IDENTITY, pack_swing: Basis = Basis.IDENTITY) -> void:
	body.transform = body_delta * _body_rest
	if head:
		head.transform = _head_rest * Transform3D(head_turn, Vector3.ZERO)
	if backpack:
		backpack.transform = _pack_rest * Transform3D(pack_swing, Vector3.ZERO)
	for i in _legs.size():
		var leg: Dictionary = _legs[i]
		var foot_pos: Vector3 = foot_on_pedal(i, crank)
		var pedal_move := Transform3D(Basis.IDENTITY, foot_pos - leg.end_piece.center)
		for n in leg.pedal_nodes:
			n.transform = pedal_move * _frame_xform
		# Ankling: the heel drops over the top of the stroke and the toes
		# point down as the foot pushes through the bottom and back.
		var rel: Vector3 = foot_pos - _crank_center
		var around: float = atan2(rel.y, rel.z)  # 0 = front, PI/2 = top
		var rest_rel: Vector3 = leg.crank_offset
		var rest_tip: float = 0.5 + 0.5 * sin(atan2(rest_rel.y, rest_rel.z) - PI * 0.75)
		var tip: float = (0.5 + 0.5 * sin(around - PI * 0.75) - rest_tip) * ankle
		var on_pedal: Vector3 = foot_pos
		var flat_tip: float = tip
		if i == _plant_leg and _plant_blend > 0.0:
			# Swing the foot from the pedal to the ground in a small arc, and
			# set it down flat.
			var k: float = _plant_blend
			on_pedal = foot_pos.lerp(_plant_target, k) + Vector3.UP * sin(k * PI) * 0.08
			flat_tip = lerpf(tip, 0.0, k)
		# Turn the foot around the ball of the foot (where it sits on the pedal).
		var ball: Vector3 = _frame_xform * leg.end_piece.center
		var move := Transform3D(Basis.IDENTITY, on_pedal) * Transform3D(Basis(Vector3.RIGHT, flat_tip), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -ball)
		leg.end_node.transform = move * _frame_xform
		_pose_chain(leg, body_delta, move)
	for arm in _arms:
		arm.end_node.transform = bars_delta * _frame_xform
		_pose_chain(arm, body_delta, bars_delta)


func _pose_chain(chain: Dictionary, root_delta: Transform3D, end_delta: Transform3D) -> void:
	var root: Vector3 = root_delta * (_frame_xform * chain.root)
	var target: Vector3 = end_delta * (_frame_xform * chain.end)
	var bend_hint: Vector3 = root_delta.basis * (_frame_xform.basis * chain.bend)
	var a: float = chain.len_a
	var b: float = chain.len_b
	var reach: float = root.distance_to(target)
	var mid: Vector3
	if reach >= a + b:
		# Too far to reach: straighten the limb and stretch it a little.
		# (Some of the kid's limbs are shorter than the pedal stroke needs.)
		mid = root.lerp(target, a / (a + b))
	else:
		mid = _solve_two_bone(root, target, a, b, bend_hint)
	chain.upper_node.transform = _segment(_frame_xform * chain.root, _frame_xform * chain.mid, root, mid) * _frame_xform
	chain.lower_node.transform = _segment(_frame_xform * chain.mid, _frame_xform * chain.end, mid, target) * _frame_xform


## Transform that takes the rest segment a0-b0 onto a1-b1, stretching it
## along its length if a1-b1 is longer.
static func _segment(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3) -> Transform3D:
	var from: Vector3 = (b0 - a0).normalized()
	var to: Vector3 = (b1 - a1).normalized()
	var rot := Basis.IDENTITY
	if from.dot(to) < 0.9999:
		rot = Basis(Quaternion(from, to))
	var stretch: float = maxf(a1.distance_to(b1) / maxf(a0.distance_to(b0), 0.001), 1.0)
	var scale := Basis.IDENTITY
	if stretch > 1.0001:
		# Scale only along the segment: I + (k - 1) * from * from^T.
		var k: float = stretch - 1.0
		scale = Basis(Vector3.RIGHT + from * from.x * k, Vector3.UP + from * from.y * k, Vector3.BACK + from * from.z * k)
	return Transform3D(rot * scale, a1) * Transform3D(Basis.IDENTITY, -a0)


## Where the knee or elbow goes, given the two lengths and a bend direction.
static func _solve_two_bone(root: Vector3, target: Vector3, a: float, b: float, bend: Vector3) -> Vector3:
	var to_target: Vector3 = target - root
	var d: float = clampf(to_target.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir: Vector3 = to_target.normalized()
	var side: Vector3 = (bend - dir * bend.dot(dir)).normalized()
	var along: float = (a * a - b * b + d * d) / (2.0 * d)
	var height: float = sqrt(maxf(a * a - along * along, 0.0))
	return root + dir * along + side * height


## Joint positions for a two-block limb, in the mesh's own space.
func _make_chain(upper: Dictionary, lower: Dictionary, anchor: Vector3) -> Dictionary:
	var u_ends: Array = _ends(upper, anchor)
	var l_ends: Array = _ends(lower, u_ends[1])
	var root: Vector3 = u_ends[0]
	var mid: Vector3 = (u_ends[1] + l_ends[0]) * 0.5
	var end: Vector3 = l_ends[1]
	var line: Vector3 = (end - root).normalized()
	var bend: Vector3 = (mid - root) - line * (mid - root).dot(line)
	return {
		"upper": upper, "lower": lower, "root": root, "mid": mid, "end": end,
		"len_a": root.distance_to(mid), "len_b": mid.distance_to(end), "bend": bend.normalized(),
	}


## The two ends of a block along its long axis, the one nearest `anchor` first.
func _ends(piece: Dictionary, anchor: Vector3) -> Array:
	var verts: PackedVector3Array = piece.arrays[Mesh.ARRAY_VERTEX]
	var c: Vector3 = piece.center
	# Long axis by power iteration on the spread of the points.
	var axis := Vector3(0.3, 1.0, 0.2).normalized()
	for _i in 12:
		var next := Vector3.ZERO
		for v in verts:
			var p: Vector3 = v - c
			next += p * p.dot(axis)
		if next.length() < 0.000001:
			break
		axis = next.normalized()
	var lo: float = INF
	var hi: float = -INF
	for v in verts:
		var t: float = (v - c).dot(axis)
		lo = minf(lo, t)
		hi = maxf(hi, t)
	var a: Vector3 = c + axis * lo
	var b: Vector3 = c + axis * hi
	return [a, b] if a.distance_to(anchor) <= b.distance_to(anchor) else [b, a]


func _add_piece(parent: Node3D, piece: Dictionary, label: String) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.arrays)
	mesh.surface_set_material(0, piece.material)
	var n := MeshInstance3D.new()
	n.name = label
	n.mesh = mesh
	parent.add_child(n)
	n.transform = _frame_xform
	return n


## Splits one surface into its separate connected pieces.
static func _split_pieces(arrays: Array) -> Array[Dictionary]:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if indices.is_empty():
		indices.resize(verts.size())
		for i in verts.size():
			indices[i] = i
	var parent := []  # a plain Array, so the find() lambda below can change it
	parent.resize(verts.size())
	for i in verts.size():
		parent[i] = i
	var find := func(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	for t in range(0, indices.size(), 3):
		var r0: int = find.call(indices[t])
		parent[find.call(indices[t + 1])] = r0
		parent[find.call(indices[t + 2])] = find.call(indices[t])
	# Vertices at the same spot (split for flat shading) belong together.
	var seen := {}
	for i in verts.size():
		var key: Vector3i = Vector3i((verts[i] * 10000.0).round())
		if seen.has(key):
			parent[find.call(i)] = find.call(seen[key])
		else:
			seen[key] = i

	var groups := {}  # root -> triangle starts
	for t in range(0, indices.size(), 3):
		var r: int = find.call(indices[t])
		if not groups.has(r):
			groups[r] = []
		groups[r].append(t)

	var result: Array[Dictionary] = []
	for tris in groups.values():
		var remap := {}
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var used := PackedInt32Array()
		var new_idx := PackedInt32Array()
		for t in tris:
			for k in 3:
				var old: int = indices[t + k]
				if not remap.has(old):
					remap[old] = used.size()
					used.append(old)
				new_idx.append(remap[old])
		for slot in Mesh.ARRAY_MAX:
			if slot == Mesh.ARRAY_INDEX or arrays[slot] == null:
				continue
			out[slot] = _pick(arrays[slot], used, verts.size())
		out[Mesh.ARRAY_INDEX] = new_idx
		var box := AABB(out[Mesh.ARRAY_VERTEX][0], Vector3.ZERO)
		for v in out[Mesh.ARRAY_VERTEX]:
			box = box.expand(v)
		result.append({"arrays": out, "aabb": box, "center": box.get_center(), "size": used.size()})
	return result


## Copies the per-vertex values for `used` out of a mesh array slot.
static func _pick(data, used: PackedInt32Array, count: int):
	var per: int = data.size() / count if count > 0 else 1
	var out = data.duplicate()
	out.resize(used.size() * per)
	for i in used.size():
		for k in per:
			out[i * per + k] = data[used[i] * per + k]
	return out


static func _largest(pieces: Array) -> Dictionary:
	var best := {}
	for p in pieces:
		if best.is_empty() or p.size > best.size:
			best = p
	return best


static func _without(pieces: Array, skip: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in pieces:
		if p != skip:
			out.append(p)
	return out


## One piece on each side of the bike (x below and above zero), or nothing.
static func _pick_side_pair(pieces: Array, min_x: float) -> Array[Dictionary]:
	var left := pieces.filter(func(p): return p.center.x < -min_x)
	var right := pieces.filter(func(p): return p.center.x > min_x)
	if left.size() != 1 or right.size() != 1:
		return []
	return [left[0], right[0]]


static func _bounds(pieces: Array) -> AABB:
	var box: AABB = pieces[0].aabb
	for p in pieces:
		box = box.merge(p.aabb)
	return box
