class_name AddressBook
extends RefCounted
## Gives every house in a level an address and a family, so jobs can send you
## there. Nothing is written on the houses themselves.
##
## An address is a Dictionary:
## { house (the house's node), model (HouseModel), street, number,
##   text ("14 Maple Way"), family ("the Garcias"),
##   stop (where the bike pulls up, at the end of the driveway),
##   door (in front of the front door), out (the way the house faces) }
##
## The same house gets the same address every time, as long as the streets and
## houses don't move. To choose the family yourself, click a house in the
## level, and in the Inspector add Metadata called "family" with their last
## name. To choose the player's house, add Metadata called "player_home"
## (a bool, ticked) to it. Without one, it's the house nearest to where the
## bike starts.

const NAMES := [
	"Garcia", "Johnson", "Nguyen", "Miller", "Patel", "Brown", "Kim", "Lopez", "Baker", "Cohen",
	"Murphy", "Ali", "Wilson", "Rivera", "Chen", "Taylor", "Okafor", "Rossi", "Clark", "Singh",
	"Bell", "Santos", "Hall", "Novak", "Turner", "Diaz", "Park", "Young", "Haddad", "Reed",
	"Walker", "Sato", "Cooper", "Ortiz", "Gray", "Kelly", "Shah", "Fisher", "Ramirez", "Wood",
	"Larsen", "Carter", "Wong", "Mitchell", "Mendoza", "Hughes", "Khan", "Parker", "Silva", "Stone",
	"Ito", "Foster", "Moreno", "Ward", "Abebe", "Cook", "Tran", "Bailey", "Romano", "Price",
	"Gupta", "Hill", "Castillo", "Morgan", "Weiss", "Jordan", "Cruz", "Porter", "Ivanov", "Banks",
	"Reyes", "Fox", "Mensah", "Butler", "Lin", "Page", "Vargas", "Hart", "Dubois", "Marsh",
	"Aziz", "Perry", "Flores", "Webb", "Yamada", "Burke", "Molina", "Dean", "Olsen", "Pope",
	"Medina", "Lane", "Bakshi", "Rhodes", "Costa", "Flynn", "Herrera", "Snow", "Osei", "Potter",
	"Vega", "Barker", "Choi", "Finch", "Salazar", "Holt", "Kaya", "Bishop", "Pena", "Sutton",
	"Moss", "Ramos", "Dunn", "Farah", "Winter", "Soto", "Little", "Berg", "Acosta", "Swan",
	"Das", "Tucker", "Leon", "Frost", "Mora", "Day", "Kowalski", "Rose", "Luna", "Archer",
]

var addresses: Array[Dictionary] = []
var home := {}


## `life` knows the level's houses, `map` its streets.
static func of(life: NeighborhoodLife, map: StreetMap) -> AddressBook:
	var book := AddressBook.new()
	book._write(life, map)
	return book


func _write(life: NeighborhoodLife, map: StreetMap) -> void:
	var taken := {}
	for h in life.houses:
		var node: Node3D = h.node
		var a := _pull_up(life, map, h)
		a.house = node
		a.model = h.model
		var near := map.nearest(node.global_position)
		a.street = map.lines[near.line].name if not near.is_empty() else "Main Street"
		# Numbers go up along the street, even on one side and odd on the other.
		var along: float = near.along if not near.is_empty() else float(addresses.size()) * 20.0
		a.number = 2 + 2 * int(along / 8.0) + (1 if int(near.get("side", 1)) > 0 else 0)
		while taken.has("%d %s" % [a.number, a.street]):
			a.number += 2
		a.text = "%d %s" % [a.number, a.street]
		taken[a.text] = true
		addresses.append(a)
	_name_families()
	for a in addresses:
		if home.is_empty() or bool(a.house.get_meta("player_home", false)):
			home = a  # the houses are sorted: the first is nearest the start


func _name_families() -> void:
	# In order of address, so a house keeps its family wherever the bike starts.
	var sorted := addresses.duplicate()
	sorted.sort_custom(func(a, b): return a.text.naturalnocasecmp_to(b.text) < 0)
	var used := {}
	for a in sorted:
		if a.house.has_meta("family"):
			a.name = str(a.house.get_meta("family"))
			used[a.name] = true
	var i := 0
	for a in sorted:
		if not a.has("name"):
			while used.has(NAMES[i % NAMES.size()]) and i < NAMES.size():
				i += 1
			a.name = NAMES[i % NAMES.size()]
			i += 1
		a.family = "the " + plural(a.name)


static func plural(last_name: String) -> String:
	for end in ["s", "x", "z", "ch", "sh"]:
		if last_name.to_lower().ends_with(end):
			return last_name + "es"
	return last_name + "s"


## The end of the driveway (or the front walk), just off the sidewalk.
func _pull_up(life: NeighborhoodLife, map: StreetMap, h: Dictionary) -> Dictionary:
	var hm: HouseModel = h.model
	var node: Node3D = h.node
	var flat := Transform3D(Basis(Vector3.UP, node.global_rotation.y), node.global_position)
	var door_x: float = (hm.door as AABB).get_center().x if hm.door != null else 0.0
	var x: float = (hm.drive as AABB).get_center().x if hm.drive != null else door_x
	var z := hm.front + 1.0
	var best := z
	var nearest := 1.0e6
	for k in 50:
		var d := map.distance(flat * Vector3(x, 0, z))
		if d < nearest:
			nearest = d
			best = z
		if d < StreetNetwork.WALK + 0.8:
			break
		z += 0.5
	if nearest > StreetNetwork.WALK + 6.0:
		best = hm.front + 4.0  # the house doesn't face a street
	return {
		"stop": life.ground(flat * Vector3(x, 0, best)),
		"door": life.ground(flat * Vector3(door_x, 0, hm.front + 0.8)),
		"out": flat.basis.z,
	}
