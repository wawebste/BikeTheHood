@tool
class_name Neighborhoods
extends RefCounted
## Finds every neighborhood you can ride in: the two that come with the game,
## then every level in scenes/levels/ (where the Builder saves new ones). A
## level you make shows up by itself; there's no list to keep.
##
## A neighborhood is a Dictionary:
## { path, title, blurb, picture (Texture2D or null), order }

const LEVELS_DIR := "res://scenes/levels"
const BUILT_IN := ["res://scenes/neighborhood.tscn", "res://scenes/test_street.tscn"]
const DEFAULT := "res://scenes/neighborhood.tscn"
## Photos of neighborhoods without a picture, taken on the first ride there.
const PHOTO_DIR := "user://photos"


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for path in paths():
		out.append(about(path))
	out.sort_custom(func(a, b):
		if a.order != b.order:
			return a.order < b.order
		return a.title.naturalnocasecmp_to(b.title) < 0)
	return out


static func paths() -> PackedStringArray:
	var out := PackedStringArray()
	for path in BUILT_IN:
		if ResourceLoader.exists(path):
			out.append(path)
	# Lists the levels in an exported game too, where the files are renamed.
	for file in ResourceLoader.list_directory(LEVELS_DIR):
		if file.get_extension() in ["tscn", "scn"]:
			out.append(LEVELS_DIR.path_join(file))
	return out


static func exists(path: String) -> bool:
	return paths().has(path)


## Files picked in the Inspector may be saved as a uid:// instead of a path.
static func real_path(path: String) -> String:
	if path.begins_with("uid://"):
		var id := ResourceUID.text_to_id(path)
		return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
	return path


static func about(path: String) -> Dictionary:
	var base := path.get_basename()
	var out := {
		"path": path,
		"title": base.get_file().capitalize(),
		"blurb": "",
		"picture": null,
		"order": 100,
	}
	if ResourceLoader.exists(base + "_info.tres"):
		var info := load(base + "_info.tres") as NeighborhoodInfo
		if info:
			if info.title != "":
				out.title = info.title
			out.blurb = info.blurb
			out.picture = info.picture
			out.order = info.order
	if out.picture == null and ResourceLoader.exists(base + "_map.png"):
		out.picture = load(base + "_map.png") as Texture2D
	if out.picture == null and FileAccess.file_exists(photo_path(path)):
		var img := Image.load_from_file(photo_path(path))
		if img:
			out.picture = ImageTexture.create_from_image(img)
	return out


static func photo_path(path: String) -> String:
	return PHOTO_DIR.path_join(path.trim_prefix("res://").get_basename().replace("/", "_") + ".jpg")


## The player's bike in a level. A level without one gets one, so every
## level can be ridden.
static func bike_in(level: Node) -> BikePlayer:
	for n in level.find_children("*", "CharacterBody3D", true, false):
		if n is BikePlayer and n.use_saved_look:
			return n
	var bike: BikePlayer = load("res://scenes/bike_player.tscn").instantiate()
	bike.camera_distance = 3.4
	bike.camera_height = 1.45
	var ground := 0.0
	for c in level.get_children():
		if c is Terrain:
			ground = c.height_at(Vector3.ZERO)
	bike.position.y = ground + 0.1
	level.add_child(bike)
	return bike
