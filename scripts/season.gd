@tool
class_name Season
extends Node
## Gives a whole neighborhood one season: the sky and light, the grass, the
## colors of the tree leaves, and the Christmas lights (winter only). Put one Season node in a level (the test
## street and new neighborhoods have one) and pick a season in the Inspector.
##
## The leaf colors are changed while the game runs and in the editor's 3D
## view, without changing the models or the props/ scenes. Trees placed later
## with the Builder get the season's colors too.
##
## To give another model season colors, add its material names to AUTUMN,
## SUMMER or WINTER below. The colors and why they were picked are in
## docs/style_guide.md.

# The numbers are saved in levels and settings, so new seasons go at the end.
enum Kind { SUMMER, AUTUMN, SPRING, WINTER }

## The seasons in the order the Settings button steps through them.
const ORDER: Array[int] = [Kind.SPRING, Kind.SUMMER, Kind.AUTUMN, Kind.WINTER]
const NAMES := {Kind.SUMMER: "Summer", Kind.AUTUMN: "Autumn", Kind.SPRING: "Spring", Kind.WINTER: "Winter"}

## Which season the neighborhood is in.
@export var season: Kind = Kind.AUTUMN:
	set(value):
		var changed := value != season
		season = value
		if changed and is_inside_tree():
			_apply_look()
			_apply_all()

## Tree leaves sway gently in the wind (in the game and in the editor).
@export var wind := true:
	set(value):
		wind = value
		_made.clear()
		if is_inside_tree():
			_apply_all()
## How far the top of a tree moves, in meters.
@export_range(0.0, 0.5, 0.01) var wind_strength := 0.12:
	set(value):
		wind_strength = value
		for mat in _made.values():
			if mat is ShaderMaterial:
				mat.set_shader_parameter("sway", wind_strength)

## In winter the leafy trees lose their leaves (evergreens keep theirs).
## Turn off to keep brown leaves on them instead.
@export var bare_trees_in_winter := true:
	set(value):
		bare_trees_in_winter = value
		if is_inside_tree():
			_apply_all()

@export_group("Autumn")
## Overcast sky, soft light and a little haze, like the reference photo.
@export var autumn_environment: Environment = preload("res://looks/autumn_overcast.tres")
@export var autumn_sun_color := Color(1.0, 0.93, 0.82)
@export var autumn_sun_energy := 0.9
@export var autumn_grass := Color(0.56, 0.55, 0.32)

@export_group("Spring")
## Spring looks like summer for now. Give it its own sky or grass here.
@export var spring_environment: Environment = preload("res://looks/summer_sunny.tres")
@export var spring_sun_color := Color(1, 1, 1)
@export var spring_sun_energy := 1.0
@export var spring_grass := Color(0.42, 0.62, 0.3)

@export_group("Summer")
## Hot, bright and a little hazy: the beating summer sun.
@export var summer_environment: Environment = preload("res://looks/summer_hot.tres")
@export var summer_sun_color := Color(1.0, 0.97, 0.9)
@export var summer_sun_energy := 1.25
@export var summer_grass := Color(0.42, 0.62, 0.3)
## Sun glare, lens flare and heat shimmer while you play (see scripts/sun_glare.gd).
@export var summer_glare := true:
	set(value):
		summer_glare = value
		if is_inside_tree():
			_update_glare()

@export_group("Winter")
## Cold gray sky, pale light and snow on the ground. Christmas lights on.
@export var winter_environment: Environment = preload("res://looks/winter_overcast.tres")
@export var winter_sun_color := Color(0.88, 0.92, 1.0)
@export var winter_sun_energy := 0.8
@export var winter_grass := Color(0.88, 0.9, 0.94)

# --- Leaf and grass colors (sRGB, as picked in the Inspector) -----------------
# Material name in the .glb -> the color it gets in that season. Materials
# that aren't listed keep their own color (evergreens, shrubs, houses...).

const GOLD := Color(0.87, 0.66, 0.24)
const AMBER := Color(0.88, 0.52, 0.18)
const ORANGE := Color(0.84, 0.45, 0.18)
const RUST := Color(0.68, 0.3, 0.16)
const RED := Color(0.62, 0.24, 0.16)
const DEEP_RED := Color(0.55, 0.17, 0.15)
const OLIVE := Color(0.62, 0.58, 0.28)
const DRY_GRASS := Color(0.66, 0.6, 0.38)
const LAWN_OLIVE := Color(0.5, 0.52, 0.3)
const LAWN_DARK := Color(0.42, 0.45, 0.26)

const AUTUMN := {
	# oak_tree
	"OakLeafBright": GOLD, "OakLeafDark": AMBER,
	# tree_white_oak
	"WhiteOakOlive": OLIVE, "WhiteOakEmerald": ORANGE, "WhiteOakGold": GOLD,
	# tree_red_oak
	"RedOakGreen": AMBER, "RedOakRusset": RUST, "RedOakScarlet": RED,
	# tree_crepe_myrtle: no flowers in the fall, just orange and red leaves
	"CrepeMyrtleLeaf": ORANGE, "CrepeBlossomPink": AMBER, "CrepeBlossomMagenta": RED,
	# tree_dogwood: deep red leaves
	"DogwoodLeaf": DEEP_RED, "DogwoodWhite": RUST, "DogwoodBractTint": RED,
	# treehouse
	"CanopyGreen": AMBER, "CanopyLight": GOLD,
	# Lawn patches and grass
	"LawnTurfGreen": LAWN_OLIVE, "LawnTurfDry": DRY_GRASS, "GrassBladeTip": DRY_GRASS,
	"GrassBladeDark": LAWN_DARK, "GrassBladeMid": LAWN_OLIVE, "GrassBladeBright": DRY_GRASS,
	"EdgeGrass": LAWN_OLIVE, "GrassBank": LAWN_OLIVE,
}

# tree_street_oak is made in autumn colors, so summer turns it green.
const SUMMER := {
	"StreetOakGold": Color(0.42, 0.66, 0.3),
	"StreetOakAmber": Color(0.34, 0.58, 0.26),
	"StreetOakRust": Color(0.27, 0.5, 0.24),
	"StreetOakOlive": Color(0.5, 0.66, 0.32),
}

# Winter: snow on the grass, and the fallen leaves (litter, drifts, piles)
# turn into snow drifts. Leafy trees go bare (see BARE), or brown if
# bare_trees_in_winter is off.
const SNOW := Color(0.88, 0.9, 0.94)
## Bare dirt on the construction site (Terrain.bare_color).
const BARE_DIRT := Color(0.55, 0.40, 0.26)
const SNOW_SHADE := Color(0.76, 0.8, 0.88)
const DEAD_LEAF := Color(0.5, 0.36, 0.22)
const DEAD_LEAF_DARK := Color(0.4, 0.29, 0.19)
const WINTER := {
	"LawnTurfGreen": SNOW, "LawnTurfDry": SNOW_SHADE, "GrassBladeTip": SNOW,
	"GrassBladeDark": SNOW_SHADE, "GrassBladeMid": SNOW, "GrassBladeBright": SNOW,
	"EdgeGrass": SNOW, "GrassBank": SNOW,
	"LitterGold": SNOW, "LitterOrange": SNOW, "LitterRust": SNOW_SHADE,
	"LitterBrown": SNOW_SHADE, "LitterTan": SNOW, "DriftShade": SNOW_SHADE,
	"LeafBrown": SNOW_SHADE, "LeafOrange": SNOW, "LeafRed": SNOW_SHADE, "LeafYellow": SNOW,
	# Only used when bare_trees_in_winter is off
	"OakLeafBright": DEAD_LEAF, "OakLeafDark": DEAD_LEAF_DARK,
	"WhiteOakOlive": DEAD_LEAF, "WhiteOakEmerald": DEAD_LEAF_DARK, "WhiteOakGold": DEAD_LEAF,
	"RedOakGreen": DEAD_LEAF, "RedOakRusset": DEAD_LEAF_DARK, "RedOakScarlet": DEAD_LEAF,
	"CrepeMyrtleLeaf": DEAD_LEAF, "CrepeBlossomPink": DEAD_LEAF, "CrepeBlossomMagenta": DEAD_LEAF_DARK,
	"DogwoodLeaf": DEAD_LEAF_DARK, "DogwoodWhite": DEAD_LEAF, "DogwoodBractTint": DEAD_LEAF,
	"MapleCrimson": DEAD_LEAF, "MapleScarlet": DEAD_LEAF_DARK, "MapleAmber": DEAD_LEAF,
	"StreetOakGold": DEAD_LEAF, "StreetOakAmber": DEAD_LEAF_DARK,
	"StreetOakRust": DEAD_LEAF_DARK, "StreetOakOlive": DEAD_LEAF,
	"CanopyGreen": DEAD_LEAF_DARK, "CanopyLight": DEAD_LEAF,
}

# Leaves that drop off in winter. The treehouse keeps its canopy (it would
# look odd floating on bare branches).
const BARE := [
	"OakLeafBright", "OakLeafDark", "WhiteOakOlive", "WhiteOakEmerald", "WhiteOakGold",
	"RedOakGreen", "RedOakRusset", "RedOakScarlet", "CrepeMyrtleLeaf", "CrepeBlossomPink",
	"CrepeBlossomMagenta", "DogwoodLeaf", "DogwoodWhite", "DogwoodBractTint",
	"MapleCrimson", "MapleScarlet", "MapleAmber",
	"StreetOakGold", "StreetOakAmber", "StreetOakRust", "StreetOakOlive",
]

# String lights made as part of a tree model (WireBlack/BulbWarm) hang inside the leaves, so they
# go too when that tree is bare (only on trees: utility poles keep their wires).
const BARE_WITH_LEAVES := ["WireBlack", "BulbWarm"]

# Leaf materials of every tree (and the treehouse). With wind on, these sway.
const LEAVES := [
	"OakLeafBright", "OakLeafDark", "WhiteOakOlive", "WhiteOakEmerald", "WhiteOakGold",
	"RedOakGreen", "RedOakRusset", "RedOakScarlet", "CrepeMyrtleLeaf", "CrepeBlossomPink",
	"CrepeBlossomMagenta", "DogwoodLeaf", "DogwoodWhite", "DogwoodBractTint",
	"CanopyGreen", "CanopyLight",
	"StreetOakGold", "StreetOakAmber", "StreetOakRust", "StreetOakOlive",
]

const SWAY_SHADER := preload("res://shaders/leaf_sway.gdshader")
const HIDDEN_SHADER := preload("res://shaders/hidden.gdshader")

var _made := {}  # "season/material" -> recolored (and swaying) copy of the material
var _glare: Node


func _ready() -> void:
	ChristmasLights.show_all(get_tree(), season == Kind.WINTER)
	get_tree().node_added.connect(_on_node_added)
	_apply_all.call_deferred()
	_update_glare.call_deferred()


## Summer glare is only added while the game runs (not in the editor).
func _update_glare() -> void:
	var want := season == Kind.SUMMER and summer_glare and not Engine.is_editor_hint()
	if want and (_glare == null or not is_instance_valid(_glare)):
		_glare = SunGlare.new()
		_glare.name = "SunGlare"
		add_child(_glare, false, Node.INTERNAL_MODE_BACK)
	elif not want and _glare != null and is_instance_valid(_glare):
		_glare.queue_free()
		_glare = null


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


## The part of the scene this node looks after: its parent (the level).
func _scope() -> Node:
	return get_parent() if get_parent() != null else self


## The sky and fog for the season.
func environment() -> Environment:
	match season:
		Kind.SPRING: return spring_environment
		Kind.SUMMER: return summer_environment
		Kind.WINTER: return winter_environment
	return autumn_environment


## The daytime sun color for the season (DayNight uses this).
func sun_color() -> Color:
	match season:
		Kind.SPRING: return spring_sun_color
		Kind.SUMMER: return summer_sun_color
		Kind.WINTER: return winter_sun_color
	return autumn_sun_color


## The daytime sun strength for the season (DayNight uses this).
func sun_energy() -> float:
	match season:
		Kind.SPRING: return spring_sun_energy
		Kind.SUMMER: return summer_sun_energy
		Kind.WINTER: return winter_sun_energy
	return autumn_sun_energy


## The ground color for the season (grass, or snow in winter).
func grass() -> Color:
	match season:
		Kind.SPRING: return spring_grass
		Kind.SUMMER: return summer_grass
		Kind.WINTER: return winter_grass
	return autumn_grass


func _table() -> Dictionary:
	match season:
		Kind.AUTUMN: return AUTUMN
		Kind.WINTER: return WINTER
	return SUMMER  # spring is like summer for now


## True if this leaf material should be gone (bare trees in winter).
func _bare(mat_name: String) -> bool:
	return season == Kind.WINTER and bare_trees_in_winter and mat_name in BARE


## Sky, sun and grass. Only done when the season is changed, because these
## are saved in the level (you can see and tweak them in the Inspector).
func _apply_look() -> void:
	ChristmasLights.show_all(get_tree(), season == Kind.WINTER)
	_update_glare()
	var scope := _scope()
	for env_node in scope.find_children("*", "WorldEnvironment", true, false):
		env_node.environment = environment()
		var graphics := get_node_or_null("/root/Graphics")
		if graphics != null and graphics.has_method("apply_to_environment"):  # in the game: keep the quality setting
			graphics.apply_to_environment(env_node.environment)
	for sun in scope.find_children("*", "DirectionalLight3D", true, false):
		sun.light_color = sun_color()
		sun.light_energy = sun_energy()
	for terrain in scope.find_children("*", "", true, false):
		if terrain is Terrain:
			terrain.grass_color = grass()
			# Bare dirt (the construction site) is muddy brown, or mostly snowed over.
			terrain.bare_color = BARE_DIRT.lerp(SNOW, 0.7) if season == Kind.WINTER else BARE_DIRT


func _apply_all() -> void:
	if not is_inside_tree():
		return
	for mi in _scope().find_children("*", "MeshInstance3D", true, false):
		_apply(mi)
	for mmi in _scope().find_children("*", "MultiMeshInstance3D", true, false):
		_apply_multi(mmi)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D and _scope().is_ancestor_of(node):
		_apply.call_deferred(node)
	elif node is MultiMeshInstance3D and _scope().is_ancestor_of(node):
		_apply_multi.call_deferred(node)


func _apply(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi) or not mi.is_inside_tree() or mi.mesh == null:
		return
	var table := _table()
	var bare_tree := false
	if season == Kind.WINTER and bare_trees_in_winter:
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m != null and m.resource_name in BARE:
				bare_tree = true
				break
	for s in mi.mesh.get_surface_count():
		if mi.get_surface_override_material(s) != null:
			continue  # someone picked a material by hand: leave it alone
		var base := mi.mesh.surface_get_material(s)
		var override := RID()
		if base is BaseMaterial3D:
			var mat_name := base.resource_name
			var sways := wind and mat_name in LEAVES
			if mat_name == "DevilStripGrass":  # the grass strip in the road tiles matches the terrain
				override = _recolored(base, grass()).get_rid()
			elif _bare(mat_name) or (bare_tree and mat_name in BARE_WITH_LEAVES):
				override = _hidden().get_rid()
			elif table.has(mat_name) or sways:
				override = _recolored(base, table.get(mat_name, base.albedo_color), sways).get_rid()
		# Set straight on the renderer, so nothing gets saved into the scenes.
		RenderingServer.instance_set_surface_override_material(mi.get_instance(), s, override)


## Batches of trees (TreeScatter): one material each, recolored the same way.
func _apply_multi(mmi: MultiMeshInstance3D) -> void:
	if not is_instance_valid(mmi) or mmi.multimesh == null or mmi.multimesh.mesh == null:
		return
	var mesh := mmi.multimesh.mesh
	if mesh.get_surface_count() != 1:
		return
	var base := mesh.surface_get_material(0)
	var override: Material = null
	if base is BaseMaterial3D:
		var table := _table()
		var mat_name := base.resource_name
		var sways := wind and mat_name in LEAVES
		if _bare(mat_name):
			override = _hidden()
		elif table.has(mat_name) or sways:
			override = _recolored(base, table.get(mat_name, base.albedo_color), sways)
	mmi.material_override = override


func _hidden() -> Material:
	if not _made.has("hidden"):
		var mat := ShaderMaterial.new()
		mat.shader = HIDDEN_SHADER
		_made["hidden"] = mat
	return _made["hidden"]


func _recolored(base: BaseMaterial3D, color: Color, sways := false) -> Material:
	var key := "%d/%s/%s" % [season, base.resource_name, sways]
	if not _made.has(key):
		if sways:
			var mat := ShaderMaterial.new()
			mat.shader = SWAY_SHADER
			mat.set_shader_parameter("albedo", color)
			mat.set_shader_parameter("roughness", base.roughness)
			mat.set_shader_parameter("metallic", base.metallic)
			mat.set_shader_parameter("sway", wind_strength)
			_made[key] = mat
		else:
			var copy: BaseMaterial3D = base.duplicate()
			copy.albedo_color = color
			_made[key] = copy
	return _made[key]
