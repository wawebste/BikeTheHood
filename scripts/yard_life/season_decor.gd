@tool
class_name SeasonDecor
extends RefCounted
## What the neighbors put out for each season. The YardDresser runs this
## after it dresses the yards, and each decoration only shows in its season:
##
## * Autumn: pumpkins (stacks, trios, jack-o'-lanterns, hay bales) on the
##   porches beside the front door and on the ends of the steps, fall
##   wreaths on doors, corn stalks, hay bales and the odd scarecrow in the
##   yards.
## * Winter: blow-up Santas, snowmen and gingerbread kids on the front lawns.
## * Spring: flower beds along the houses, tulips lining the front walks,
##   daffodils around trees and pots of flowers on the porches.
##
## It reads each house model to find its front door, porch floor and steps,
## so new house models get decorated too.

const SEED := 20261218
const AUTUMN := Season.Kind.AUTUMN
const WINTER := Season.Kind.WINTER
const SPRING := Season.Kind.SPRING
const INFLATABLES := ["inflatable_santa", "inflatable_snowman", "inflatable_gingerbread"]

## How many houses decorate for each season.
var autumn_houses := 0.85
var winter_houses := 0.5
## Near where the bike starts, more houses have inflatables (so you see them right away).
var winter_houses_near_start := 1.0
var spring_houses := 0.9

var d: YardDresser
var rng := RandomNumberGenerator.new()
## Season -> spots used by that season's things: [Vector2, radius].
var _used := {AUTUMN: [], WINTER: [], SPRING: []}
var _porch_info := {}


func _init(dresser: YardDresser) -> void:
	d = dresser


func run() -> void:
	var bike := d.level.get_node_or_null("BikePlayer") as Node3D
	for h in d._houses:
		var house: Node3D = h[0]
		var info: Dictionary = h[1]
		var porch := _porch_for(house.scene_file_path)
		var near := bike != null and bike.global_position.distance_to(house.global_position) < 90.0
		# Each house rolls its own dice for each season, so moving one house
		# (or changing one season) doesn't shuffle all the others.
		_seed(house, AUTUMN)
		if rng.randf() < autumn_houses or near:
			_autumn(house, info, porch)
		_seed(house, WINTER)
		if rng.randf() < (winter_houses_near_start if near else winter_houses):
			_winter(house, info, near)
		_seed(house, SPRING)
		if rng.randf() < spring_houses or near:
			_spring(house, info, porch, near)
	rng.seed = SEED
	_spring_trees()


func _seed(house: Node3D, season: int) -> void:
	var p := house.global_position
	rng.seed = hash([SEED, season, roundi(p.x * 4.0), roundi(p.z * 4.0)])


# --- Placing ---------------------------------------------------------------------

## Decorations are a bit bigger than real life, like the houses ("storybook
## big"), so they read from the street.
const SIZES := {AUTUMN: 1.3, WINTER: 1.15, SPRING: 1.1}


func _put(season: int, prop: String, xf: Transform3D, radius: float) -> void:
	xf.basis = xf.basis * SIZES[season]
	d._put(prop, xf)
	_used[season].append([Vector2(xf.origin.x, xf.origin.z), radius])


## Free of the yard's year-round things and of this season's things.
func _free(season: int, p: Vector3, radius: float, house_margin := -1.0) -> bool:
	var q := Vector2(p.x, p.z)
	for u in _used[season]:
		if q.distance_to(u[0]) < radius + float(u[1]):
			return false
	return d._free_at(p, radius, house_margin)


## A clear spot on the lawn in front of a house (not on paving or the sidewalk).
func _lawn(season: int, info: Dictionary, flat: Transform3D, p: Vector3, radius: float) -> bool:
	if d._d(p) < YardDresser.WALK + radius * 0.8:
		return false
	if d._paved(info, flat.affine_inverse() * p, radius * 0.6):
		return false
	return _free(season, p, radius)


## Standing on the ground (or on a craftsman house's raised lawn), facing the street.
func _yard_xf(house: Node3D, info: Dictionary, p: Vector3, yaw: float) -> Transform3D:
	if info.raised_yard:
		return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, house.global_position.y + 0.01, p.z))
	return d._on_ground(p, yaw, 0.02)


# --- Reading the house: front door, porch floor and steps ---------------------------

## In the house's own space (1.3x size included):
## door: AABB of the front door (or null), floor: porch floor height,
## porch: spots on the porch floor beside the door (nearest first),
## steps: spots on the ends of the front steps (highest first).
func _porch_for(path: String) -> Dictionary:
	if _porch_info.has(path):
		return _porch_info[path]
	var out := {"door": null, "porch": [], "steps": []}
	_porch_info[path] = out
	var inst: Node3D = load(path).instantiate()
	var tris := []  # [a, b, c, flat?]
	var door_pts := PackedVector3Array()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != inst and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			var mat_name := mat.resource_name.to_lower() if mat != null else ""
			var is_door := mat_name.contains("door") and not mat_name.contains("garage")
			var arrays := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var count: int = v.size() if idx == null else (idx as PackedInt32Array).size()
			for t in range(0, count, 3):
				var a := xf * v[t if idx == null else idx[t]]
				var b := xf * v[t + 1 if idx == null else idx[t + 1]]
				var c := xf * v[t + 2 if idx == null else idx[t + 2]]
				if minf(a.y, minf(b.y, c.y)) > 6.0:
					continue
				if is_door:
					door_pts.append_array(PackedVector3Array([a, b, c]))
				var flat := absf((b - a).cross(c - a).normalized().y) > 0.9
				tris.append([a, b, c, flat])
	inst.free()
	if door_pts.is_empty():
		return out
	# The front door: the door part that sits furthest forward (+Z is the front).
	var front := -INF
	for q in door_pts:
		front = maxf(front, q.z)
	var door := AABB()
	var first := true
	for q in door_pts:
		if q.z > front - 0.4:
			door = AABB(q, Vector3.ZERO) if first else door.expand(q)
			first = false
	var floor_y := door.position.y
	# The door's full height and its face (the front-most piece can be just a sill).
	var face := -INF
	for q in door_pts:
		if q.x > door.position.x - 0.1 and q.x < door.end.x + 0.1 and q.z > front - 1.0:
			door = door.expand(Vector3(q.x, q.y, door.position.z))
			if q.y > floor_y + 1.0 and q.y < floor_y + 2.0:
				face = maxf(face, q.z)
	out.door = door
	out.face = face if face > -INF else door.end.z
	out.floor = floor_y
	var cx := door.get_center().x
	var half := door.size.x * 0.5
	# Spots on the porch floor beside the door, out of the way of the door itself.
	var spots := []
	for gap in [0.45, 0.8, 1.2, 1.7, 2.3]:
		for side in [-1.0, 1.0]:
			for dz in [0.4, 0.75]:
				var q := Vector3(cx + side * (half + gap), floor_y, door.end.z + dz)
				if _on_floor(tris, q, 0.3) and _clear(tris, q, 0.28, 1.0):
					spots.append(q)
	out.porch = spots
	# The front steps: flat treads below the porch, in front of the door.
	var treads := {}
	for t in tris:
		if not t[3]:
			continue
		var a: Vector3 = t[0]
		var y := a.y
		var mid: Vector3 = (a + t[1] + t[2]) / 3.0
		if y < 0.3 or y > floor_y - 0.08 or mid.z < door.end.z or absf(mid.x - cx) > 3.0:
			continue
		var key := snappedf(y, 0.02)
		var box := AABB(a, Vector3.ZERO).expand(t[1]).expand(t[2])
		treads[key] = (treads[key] as AABB).merge(box) if treads.has(key) else box
	var keys := treads.keys()
	keys.sort()
	keys.reverse()
	var steps := []
	for key in keys:
		var box: AABB = treads[key]
		if box.size.x < 1.0 or box.size.x > 4.0 or box.size.z > 2.0:
			continue
		for side in [-1.0, 1.0]:
			var x := box.position.x + 0.2 if side < 0.0 else box.end.x - 0.2
			# Toward the front edge of the tread, clear of the next riser up.
			var q := Vector3(x, float(key), box.end.z - 0.11)
			var taken := false
			for o: Vector3 in steps:
				taken = taken or Vector2(o.x, o.z).distance_to(Vector2(q.x, q.z)) < 0.3
			if not taken and _on_floor(tris, q, 0.08) and _clear(tris, q, 0.09, 0.5):
				steps.append(q)
	out.steps = steps
	return out


## True if there's flat floor at q's height under q and around it.
func _on_floor(tris: Array, q: Vector3, reach: float) -> bool:
	for off in [Vector2.ZERO, Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
		var p := Vector2(q.x + off.x, q.z + off.y)
		var hit := false
		for t in tris:
			if not t[3]:
				continue
			var a: Vector3 = t[0]
			if absf(a.y - q.y) > 0.06:
				continue
			var b: Vector3 = t[1]
			var c: Vector3 = t[2]
			if Geometry2D.point_is_inside_triangle(p, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
				hit = true
				break
		if not hit:
			return false
	return true


## True if nothing of the house is in the way above q (posts, rails, walls).
func _clear(tris: Array, q: Vector3, radius: float, height: float) -> bool:
	var area := Rect2(q.x - radius, q.z - radius, radius * 2.0, radius * 2.0)
	for t in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var lo := minf(a.y, minf(b.y, c.y))
		var hi := maxf(a.y, maxf(b.y, c.y))
		if hi < q.y + 0.04 or lo > q.y + height:
			continue
		var box := Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
		if box.intersects(area):
			return false
	return true


func _to_world(house: Node3D, local: Vector3) -> Vector3:
	return house.global_transform * local


## Picks spots from a list, at least `apart` meters from each other.
func _pick_spots(spots: Array, n: int, apart: float) -> Array:
	var out := []
	var order := spots.duplicate()
	# Mostly the ones closest to the door, but not always the same.
	for i in order.size():
		var j := mini(order.size() - 1, i + rng.randi() % 3)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	for q: Vector3 in order:
		if out.size() >= n:
			break
		var ok := true
		for o: Vector3 in out:
			if Vector2(o.x, o.z).distance_to(Vector2(q.x, q.z)) < apart:
				ok = false
		if ok:
			out.append(q)
	return out


# --- Autumn ----------------------------------------------------------------------

func _autumn(house: Node3D, info: Dictionary, porch: Dictionary) -> void:
	var yaw := house.global_rotation.y
	var flat := Transform3D(Basis(Vector3.UP, yaw), house.global_position)
	# On the porch beside the front door
	var porch_kinds := ["pumpkin_stack", "pumpkin_trio", "jack_o_lantern", "pumpkin_stack", "pumpkin_trio", "pumpkin_big"]
	for q: Vector3 in _pick_spots(porch.porch, rng.randi_range(2, 4), 1.1):
		var kind: String = porch_kinds[rng.randi() % porch_kinds.size()]
		var w := _to_world(house, q)
		_put(AUTUMN, kind, Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.4, 0.4)), w), 0.45)
	# Pumpkins on the ends of the steps, going down
	if not porch.steps.is_empty() and rng.randf() < 0.75:
		var both := rng.randf() < 0.5
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var placed := 0
		for q: Vector3 in porch.steps:
			if placed >= 4:
				break
			var cx: float = porch.door.get_center().x
			if not both and signf(q.x - cx) != side:
				continue
			var kind: String = ["pumpkin_small", "pumpkin_big", "jack_o_lantern", "pumpkin_small"][rng.randi() % 4]
			_put(AUTUMN, kind, Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.5, 0.5)), _to_world(house, q)), 0.3)
			placed += 1
	# A fall wreath on the front door
	if porch.door != null and rng.randf() < 0.5:
		var door: AABB = porch.door
		var local := Vector3(door.get_center().x, porch.floor + 2.05 * 1.3 * 0.62 - 0.39, float(porch.face) + 0.05)
		d._put("wreath_fall", Transform3D(Basis(Vector3.UP, yaw) * 1.3, _to_world(house, local)))
	# In the yard: corn stalks, a hay bale, sometimes a scarecrow
	var box: AABB = info.box
	var hw := box.size.x * 0.5
	var cx := box.get_center().x
	var front: float = info.front
	var yard := []
	if rng.randf() < 0.35:
		yard.append("corn_stalks")
	if rng.randf() < 0.3:
		yard.append("hay_bale_pumpkins")
	if rng.randf() < 0.14:
		yard.append("scarecrow")
	for kind: String in yard:
		var radius := 0.9 if kind == "scarecrow" else 0.6
		for tries in 10:
			var local := Vector3(cx + rng.randf_range(-hw, hw), 0.0, front + rng.randf_range(0.8, 5.0))
			if kind == "corn_stalks":
				local = Vector3(cx + (hw - 0.5) * (1.0 if rng.randf() < 0.5 else -1.0), 0.0, front + rng.randf_range(0.5, 1.0))
			if info.raised_yard:
				local = Vector3(rng.randf_range(2.0, 4.8) * (1.0 if rng.randf() < 0.5 else -1.0), 0.0, rng.randf_range(4.0, 7.0))
			var p := flat * local
			if not _lawn(AUTUMN, info, flat, p, radius):
				continue
			_put(AUTUMN, kind, _yard_xf(house, info, p, yaw + rng.randf_range(-0.35, 0.35)), radius)
			break


# --- Winter ----------------------------------------------------------------------

func _winter(house: Node3D, info: Dictionary, near_start := false) -> void:
	var yaw := house.global_rotation.y
	var flat := Transform3D(Basis(Vector3.UP, yaw), house.global_position)
	var box: AABB = info.box
	var hw := box.size.x * 0.5
	var cx := box.get_center().x
	var front: float = info.front
	var kinds := INFLATABLES.duplicate()
	kinds.shuffle()
	var r := rng.randf()
	var n := 1 if r < 0.5 else 2 if r < 0.85 else 3
	if near_start:
		n = maxi(n, 2)
	var placed := 0
	for tries in 24:
		if placed >= n:
			break
		var local := Vector3(cx + rng.randf_range(-hw + 0.5, hw + 0.5), 0.0, front + rng.randf_range(1.8, 6.5))
		if info.raised_yard:
			local = Vector3(rng.randf_range(2.2, 5.0) * (1.0 if rng.randf() < 0.5 else -1.0), 0.0, rng.randf_range(4.0, 7.0))
		var p := flat * local
		if not _lawn(WINTER, info, flat, p, 1.1):
			continue
		# Inflatables face the street, turned a little toward the middle of the yard.
		var turn := clampf(-(local.x - cx) * 0.06, -0.4, 0.4) + rng.randf_range(-0.15, 0.15)
		_put(WINTER, kinds[placed], _yard_xf(house, info, p, yaw + turn), 1.2)
		placed += 1


# --- Spring ----------------------------------------------------------------------

func _spring(house: Node3D, info: Dictionary, porch: Dictionary, near_start := false) -> void:
	var yaw := house.global_rotation.y
	var flat := Transform3D(Basis(Vector3.UP, yaw), house.global_position)
	var box: AABB = info.box
	var hw := box.size.x * 0.5
	var cx := box.get_center().x
	var front: float = info.front
	# Flower beds along the front of the house
	var spots := []
	var x := cx - hw + 1.6
	while x < cx + hw - 1.5:
		spots.append(x)
		x += 0.5
	spots.shuffle()
	var beds := 0
	for bx: float in spots:
		if beds >= 2:
			break
		var z := front + 0.55
		var ok := true
		for fx in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			for fz in [-0.5, 0.5]:
				var local := Vector3(bx + fx * 3.0, 0.0, z + fz * 1.0)
				if d._paved(info, local, 0.15) or d._d(flat * local) < YardDresser.WALK + 0.5:
					ok = false
		if not ok or not _free(SPRING, flat * Vector3(bx, 0, z), 1.35, 0.0):
			continue
		var p := flat * Vector3(bx, 0.0, z)
		var xf := _yard_xf(house, info, p, yaw)
		_put(SPRING, "spring_flower_bed", xf, 1.5)
		beds += 1
	# Tulips lining the front walk (and the concrete out to the sidewalk)
	if info.walk != null and (rng.randf() < 0.75 or near_start):
		var walk: AABB = info.walk
		for side: float in [-1.0, 1.0]:
			var wx := walk.position.x - 0.35 if side < 0.0 else walk.end.x + 0.35
			var z := walk.position.z + 1.1
			while z < walk.end.z + 12.0:
				var p := flat * Vector3(wx, 0.0, z)
				if d._d(p) < YardDresser.WALK + 0.7:
					break
				var ends_ok := true
				for dz in [-0.9, 0.0, 0.9]:
					var e := flat * Vector3(wx, 0.0, z + dz)
					if d._paved(info, Vector3(wx, 0.0, z + dz), -0.25) or not _free(SPRING, e, 0.3):
						ends_ok = false
				if ends_ok:
					# The row runs along the walk (its long side is model X).
					_put(SPRING, "tulip_row", _yard_xf(house, info, p, yaw + PI * 0.5), 0.3)
				z += 2.2
	# Daffodils by the corners of the house
	for k in rng.randi_range(1, 3):
		var sx := 1.0 if rng.randf() < 0.5 else -1.0
		var p := flat * Vector3(cx + sx * (hw + rng.randf_range(-0.8, 0.6)), 0.0, front + rng.randf_range(0.4, 2.5))
		if _lawn(SPRING, info, flat, p, 0.4):
			_put(SPRING, "daffodil_clump", _yard_xf(house, info, p, rng.randf() * TAU), 0.4)
	# Tulips along the top of a craftsman house's front wall
	if info.raised_yard:
		for side: float in [-1.0, 1.0]:
			var x0 := 1.9
			while x0 < 6.0:
				var p := flat * Vector3(side * (x0 + 1.0), 0.0, 8.55)
				if _free(SPRING, p, 0.3) and d._d(p) > YardDresser.WALK + 0.5:
					_put(SPRING, "tulip_row", _yard_xf(house, info, p, yaw), 0.3)
				x0 += 2.2
	# Pots of flowers on the porch
	if not porch.porch.is_empty() and rng.randf() < 0.65:
		for q: Vector3 in _pick_spots(porch.porch, rng.randi_range(1, 2), 1.4):
			_put(SPRING, "spring_pots", Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.5, 0.5)), _to_world(house, q)), 0.45)


## Daffodils come up around the yard trees.
func _spring_trees() -> void:
	for t: Node3D in d._trees():
		var p := t.global_position
		if d._d(p) < YardDresser.WALK + 1.5 or rng.randf() > 0.35:
			continue
		var near_house := false
		for h in d._houses:
			if (h[0] as Node3D).global_position.distance_to(p) < 6.0:
				near_house = true
		if near_house:
			continue
		var a0 := rng.randf() * TAU
		for k in rng.randi_range(2, 3):
			var a := a0 + k * TAU / 3.0 + rng.randf_range(-0.3, 0.3)
			var q := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.5, 2.0)
			if d._d(q) > YardDresser.WALK + 0.5 and _free(SPRING, q, 0.35):
				_put(SPRING, "daffodil_clump", d._on_ground(q, rng.randf() * TAU, 0.02), 0.35)
