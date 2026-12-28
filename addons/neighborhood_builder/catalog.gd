@tool
extends RefCounted
## Finds every prop scene the builder can place and sorts it into a group.
##
## Every .tscn file in res://props/ (and its subfolders) shows up in the
## palette. The group is guessed from the file name. To force a group, add
## metadata named "builder_category" to the prop's root node with one of
## the values in CATEGORIES.

const PROPS_DIR := "res://props"
const CATEGORIES := ["Roads", "Houses", "Places", "Trees", "Plants", "Props", "People & Pets", "Construction"]

## Which node in the level each group's pieces go under.
const GROUP_NODES := {
	"Roads": "RoadGrid",
	"Houses": "Houses",
	"Places": "Places",
	"Trees": "Trees",
	"Plants": "Plants",
	"Props": "Props",
	"People & Pets": "People",
	"Construction": "Construction",
}

const TREE_WORDS := ["tree", "pine", "oak", "maple", "dogwood", "myrtle", "arborvitae", "birch", "palm", "willow", "spruce"]
## Neighbors, kids, pets and squirrels (they move about by themselves).
const PEOPLE_WORDS := ["neighbor", "kid_", "dog_", "cat_", "squirrel", "person", "pet_"]
const PLANT_WORDS := ["bush", "shrub", "hedge", "grass", "lawn", "dirt", "flower", "plant", "weed", "rock"]


## Returns an Array of Dictionaries:
## { path, name, label, category, cells }
static func scan() -> Array:
	var out: Array = []
	_scan_dir(PROPS_DIR, out)
	out.sort_custom(func(a, b): return a.label < b.label)
	return out


static func _scan_dir(dir_path: String, out: Array) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for file in DirAccess.get_files_at(dir_path):
		if file.get_extension() == "tscn":
			out.append(_make_entry(dir_path.path_join(file)))
	for sub in DirAccess.get_directories_at(dir_path):
		if not sub.begins_with("."):
			_scan_dir(dir_path.path_join(sub), out)


static func _make_entry(path: String) -> Dictionary:
	var file_name := path.get_file().get_basename()
	var meta := _root_metadata(path)
	var category: String = meta.get("builder_category", guess_category(file_name))
	if not category in CATEGORIES:
		category = "Props"
	return {
		"path": path,
		"name": file_name,
		"label": pretty_name(file_name),
		"category": category,
		"cells": int(meta.get("footprint_cells", 1)),
	}


static func guess_category(file_name: String) -> String:
	var n := file_name.to_lower()
	if n.begins_with("road_"):
		return "Roads"
	for w in PEOPLE_WORDS:
		if n.begins_with(w) or n.contains("_" + w):
			return "People & Pets"
	if n.contains("house") or n.contains("home") or n.contains("garage") or n.contains("shop"):
		return "Houses"
	for w in TREE_WORDS:
		if n.contains(w):
			return "Trees"
	for w in PLANT_WORDS:
		if n.contains(w):
			return "Plants"
	return "Props"


static func pretty_name(file_name: String) -> String:
	var n := file_name
	for prefix in ["road_", "house_", "tree_"]:
		if n.begins_with(prefix) and n.length() > prefix.length():
			n = n.substr(prefix.length())
	return n.replace("_", " ").capitalize()


## Reads metadata on a scene's root node without making a copy of it.
static func _root_metadata(path: String) -> Dictionary:
	var result := {}
	var scene := load(path) as PackedScene
	if scene == null:
		return result
	var state := scene.get_state()
	if state.get_node_count() == 0:
		return result
	for i in state.get_node_property_count(0):
		var prop_name := String(state.get_node_property_name(0, i))
		if prop_name.begins_with("metadata/"):
			result[prop_name.trim_prefix("metadata/")] = state.get_node_property_value(0, i)
	return result


## Bounding box of everything visible under `node`, in the space that `xf`
## maps into (pass the parent's global transform to get world space).
static func compute_aabb(node: Node, xf: Transform3D = Transform3D.IDENTITY) -> AABB:
	var acc: Array = [null]
	_acc_aabb(node, xf, acc)
	return acc[0] if acc[0] != null else AABB()


static func _acc_aabb(node: Node, xf: Transform3D, acc: Array) -> void:
	var my_xf := xf
	if node is Node3D:
		my_xf = xf * (node as Node3D).transform
	if node is VisualInstance3D and not node is Light3D:  # a light's box is as far as it shines
		var box: AABB = my_xf * (node as VisualInstance3D).get_aabb()
		acc[0] = box if acc[0] == null else (acc[0] as AABB).merge(box)
	for child in node.get_children():
		_acc_aabb(child, my_xf, acc)
