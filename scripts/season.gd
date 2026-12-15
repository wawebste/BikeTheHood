@tool
class_name Season
extends Node
## Gives a whole neighborhood one season: the sky and light, the grass, and
## the colors of the tree leaves. Put one Season node in a level (the test
## street and new neighborhoods have one) and pick a season in the Inspector.
##
## The leaf colors are changed while the game runs and in the editor's 3D
## view, without changing the models or the props/ scenes. Trees placed later
## with the Builder get the season's colors too.
##
## To give another model season colors, add its material names to AUTUMN or
## SUMMER below. The colors and why they were picked are in
## docs/style_guide.md.

enum Kind { SUMMER, AUTUMN }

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

## Christmas lights on the houses (turn off for the rest of the year).
@export var christmas_lights := true:
	set(value):
		christmas_lights = value
		ChristmasLights.show_all(get_tree() if is_inside_tree() else null, value)

@export_group("Autumn")
## Overcast sky, soft light and a little haze, like the reference photo.
@export var autumn_environment: Environment = preload("res://looks/autumn_overcast.tres")
@export var autumn_sun_color := Color(1.0, 0.93, 0.82)
@export var autumn_sun_energy := 0.9
@export var autumn_grass := Color(0.56, 0.55, 0.32)

@export_group("Summer")
@export var summer_environment: Environment = preload("res://looks/summer_sunny.tres")
@export var summer_sun_color := Color(1, 1, 1)
@export var summer_sun_energy := 1.0
@export var summer_grass := Color(0.42, 0.62, 0.3)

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

# Leaf materials of every tree (and the treehouse). With wind on, these sway.
const LEAVES := [
	"OakLeafBright", "OakLeafDark", "WhiteOakOlive", "WhiteOakEmerald", "WhiteOakGold",
	"RedOakGreen", "RedOakRusset", "RedOakScarlet", "CrepeMyrtleLeaf", "CrepeBlossomPink",
	"CrepeBlossomMagenta", "DogwoodLeaf", "DogwoodWhite", "DogwoodBractTint",
	"CanopyGreen", "CanopyLight",
	"StreetOakGold", "StreetOakAmber", "StreetOakRust", "StreetOakOlive",
]

const SWAY_SHADER := preload("res://shaders/leaf_sway.gdshader")

var _made := {}  # "season/material" -> recolored (and swaying) copy of the material


func _ready() -> void:
	ChristmasLights.show_all(get_tree(), christmas_lights)
	get_tree().node_added.connect(_on_node_added)
	_apply_all.call_deferred()


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


## The part of the scene this node looks after: its parent (the level).
func _scope() -> Node:
	return get_parent() if get_parent() != null else self


## Sky, sun and grass. Only done when the season is changed, because these
## are saved in the level (you can see and tweak them in the Inspector).
func _apply_look() -> void:
	var autumn := season == Kind.AUTUMN
	var scope := _scope()
	for env_node in scope.find_children("*", "WorldEnvironment", true, false):
		env_node.environment = autumn_environment if autumn else summer_environment
		var graphics := get_node_or_null("/root/Graphics")
		if graphics != null and graphics.has_method("apply_to_environment"):  # in the game: keep the quality setting
			graphics.apply_to_environment(env_node.environment)
	for sun in scope.find_children("*", "DirectionalLight3D", true, false):
		sun.light_color = autumn_sun_color if autumn else summer_sun_color
		sun.light_energy = autumn_sun_energy if autumn else summer_sun_energy
	for terrain in scope.find_children("*", "", true, false):
		if terrain is Terrain:
			terrain.grass_color = autumn_grass if autumn else summer_grass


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
	var table: Dictionary = AUTUMN if season == Kind.AUTUMN else SUMMER
	for s in mi.mesh.get_surface_count():
		if mi.get_surface_override_material(s) != null:
			continue  # someone picked a material by hand: leave it alone
		var base := mi.mesh.surface_get_material(s)
		var override := RID()
		if base is BaseMaterial3D:
			var mat_name := base.resource_name
			var sways := wind and mat_name in LEAVES
			if mat_name == "DevilStripGrass":  # the grass strip in the road tiles matches the terrain
				override = _recolored(base, autumn_grass if season == Kind.AUTUMN else summer_grass).get_rid()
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
		var table: Dictionary = AUTUMN if season == Kind.AUTUMN else SUMMER
		var mat_name := base.resource_name
		var sways := wind and mat_name in LEAVES
		if table.has(mat_name) or sways:
			override = _recolored(base, table.get(mat_name, base.albedo_color), sways)
	mmi.material_override = override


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
