@tool
extends RefCounted
## Turns new .glb models in res://assets/ into ready-to-place prop scenes.
##
## For each model that doesn't have a matching res://props/<name>.tscn yet,
## it makes one that:
##   * sits on the ground (the model is lifted so its lowest point is at 0),
##   * has a simple box collision (trees get a trunk-only box so you can
##     ride under the branches; flat things like lawn patches get none),
##   * road tiles are stretched to fill whole 16 m road grid squares and get
##     "footprint_cells" so they snap to the grid.
## Existing prop scenes are never touched.

const Catalog := preload("catalog.gd")
const ASSETS_DIR := "res://assets"
const ROAD_CELL := 16.0
const FLAT_HEIGHT := 0.3
## "Storybook big": houses, trees and cars are made this much bigger than
## real life, so the kid on the bike feels small in a big world.
const STORYBOOK_SCALE := 1.3
const VEHICLE_WORDS := ["car", "wagon", "truck", "van", "bus"]
## Models that are only ever held by someone (not placed on their own).
const HELD_MODELS := ["rake", "acorn",
	# Made and moved by the game itself (scripts/life/ and the Traffic node)
	"ice_cream_cone", "umbrella", "bird_robin", "garage_inside", "truck_ice_cream", "truck_mail", "truck_garbage",
	"kid_play_yellow", "kid_play_green", "kid_play_purple", "kid_play_red"]
## Scripts that make people and animals move, picked by file name.
const PEOPLE_SCRIPTS := {
	"kid_": "res://scripts/people/kid_rider.gd",
	"dog_": "res://scripts/people/pet.gd",
	"cat_": "res://scripts/people/pet.gd",
	"squirrel": "res://scripts/people/squirrel.gd",
	"": "res://scripts/people/neighbor.gd",
}


## Returns the names of the props it made.
static func make_missing_props() -> PackedStringArray:
	var made := PackedStringArray()
	if not DirAccess.dir_exists_absolute(Catalog.PROPS_DIR):
		DirAccess.make_dir_recursive_absolute(Catalog.PROPS_DIR)
	for file in DirAccess.get_files_at(ASSETS_DIR):
		var ext := file.get_extension().to_lower()
		if ext != "glb" and ext != "gltf":
			continue
		var base := file.get_basename()
		if base == "kid_bmx" or base in HELD_MODELS:
			continue  # the player bike / things people hold, not props
		var out_path := Catalog.PROPS_DIR.path_join(base + ".tscn")
		if ResourceLoader.exists(out_path):
			continue
		if make_prop(ASSETS_DIR.path_join(file), out_path):
			made.append(base)
	return made


static func make_prop(model_path: String, out_path: String) -> bool:
	var model_scene := load(model_path) as PackedScene
	if model_scene == null:
		push_warning("Neighborhood Builder: couldn't load %s (has Godot imported it yet?)" % model_path)
		return false
	var base := out_path.get_file().get_basename()
	var category := Catalog.guess_category(base)

	var model := model_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	model.name = "Model"
	var big := category == "Houses" or category == "Trees"
	for w in VEHICLE_WORDS:
		big = big or base.to_lower().contains(w)
	if big:
		model.scale = Vector3.ONE * STORYBOOK_SCALE
	var box := Catalog.compute_aabb(model)  # includes the scale above
	# Road tiles are already built around height 0, so leave them alone.
	var lift := 0.0 if category == "Roads" else -box.position.y
	model.position = Vector3(0, lift, 0)
	box.position.y += lift

	var root: Node3D
	var is_flat := box.size.y < FLAT_HEIGHT
	if category == "People & Pets":
		# They walk about on their own, with no collision (the bike can't
		# bump into them; they get out of its way instead).
		root = Node3D.new()
		for prefix in PEOPLE_SCRIPTS:
			if base.begins_with(prefix):
				root.set_script(load(PEOPLE_SCRIPTS[prefix]))
				break
		if base.begins_with("cat_"):
			root.set("kind", 1)
		root.set_meta("builder_category", category)
	elif category == "Roads" or is_flat:
		root = Node3D.new()
	else:
		root = StaticBody3D.new()
	root.name = base
	if category == "Roads":
		# Stretch the tile (not its height) to fill whole grid squares.
		var longest := maxf(box.size.x, box.size.z)
		var cells := maxi(1, roundi(longest / ROAD_CELL))
		root.set_meta("footprint_cells", cells)
		if longest > 0.01:
			var stretch := cells * ROAD_CELL / longest
			model.scale = Vector3(stretch, 1.0, stretch)
	root.add_child(model)
	model.owner = root

	if root is StaticBody3D:
		var shape := BoxShape3D.new()
		var center := box.get_center()
		if category == "Trees":
			# Trunk only, so the bike can go under branches.
			shape.size = Vector3(0.6, minf(3.0, box.size.y), 0.6)
			center = Vector3(center.x, shape.size.y * 0.5, center.z)
		else:
			shape.size = box.size
		var col := CollisionShape3D.new()
		col.name = "Collision"
		col.shape = shape
		col.position = center
		root.add_child(col)
		col.owner = root

	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()
	if err != OK:
		push_warning("Neighborhood Builder: couldn't pack %s (error %d)" % [base, err])
		return false
	err = ResourceSaver.save(packed, out_path)
	if err != OK:
		push_warning("Neighborhood Builder: couldn't save %s (error %d)" % [out_path, err])
		return false
	return true
