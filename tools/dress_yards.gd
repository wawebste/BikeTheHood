extends SceneTree
## Dresses the yards and streets of a level that's already made (mulch,
## flower beds, fall leaves, kids' bikes and toys, chalk drawings) and
## writes the new YardLife node into the level file, without saving the rest
## of the level again. Nothing else in the file changes, except the places of
## plants, mailboxes and bins that had to move off a driveway.
##
## Run it from the project folder:
##     godot --headless -s tools/dress_yards.gd
##     godot --headless -s tools/dress_yards.gd -- res://scenes/levels/my_street.tscn
##
## In the editor, the Builder's "Dress the yards" button does the same for
## the open level. tools/make_neighborhood.gd dresses the neighborhood it
## builds by itself.

const DEFAULT := "res://scenes/neighborhood.tscn"
const TMP := "user://yard_life_tmp.tscn"

var _done := false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		var args := OS.get_cmdline_user_args()
		_dress(args[0] if not args.is_empty() else DEFAULT)
		quit()
	return true


func _dress(path: String) -> void:
	var level: Node3D = load(path).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	get_root().add_child(level)
	# Leave out an old YardLife (it's replaced below).
	for n in level.get_children():
		if n is YardLife:
			level.remove_child(n)
			n.free()
	var dresser := YardDresser.new()
	var life := dresser.run(level)
	# Save just the YardLife node, then splice it into the level's text.
	for c in life.get_children():
		c.owner = life
	var packed := PackedScene.new()
	var err := packed.pack(life)
	if err == OK:
		err = ResourceSaver.save(packed, TMP)
	if err != OK:
		push_error("couldn't save the yard life (%d)" % err)
		return
	var text := FileAccess.get_file_as_string(path)
	var piece := FileAccess.get_file_as_string(TMP)
	text = _without_old(text)
	text = _splice(text, piece)
	for n in dresser.moved:
		text = _move(text, level, n)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("dressed ", path)


## Takes out an old YardLife node and its children (and their resources).
func _without_old(text: String) -> String:
	var out := PackedStringArray()
	var skipping := false
	for line in text.split("\n"):
		if line.begins_with("["):
			skipping = line.contains("id=\"yl_") or (line.begins_with("[node ") and (line.contains("name=\"YardLife\" type") or line.contains("parent=\"YardLife\"")))
		if not skipping:
			out.append(line)
	var result := "\n".join(out)
	while result.contains("\n\n\n"):
		result = result.replace("\n\n\n", "\n\n")
	return result


## Writes a moved node's new place into the level's text.
func _move(text: String, level: Node, n: Node3D) -> String:
	var parent := String(level.get_path_to(n.get_parent()))
	var at := text.find("[node name=\"%s\" parent=\"%s\"" % [n.name, parent])
	if at < 0:
		push_error("couldn't find %s in the level file" % n.name)
		return text
	var start := text.find("\n", at) + 1
	var end := text.find("\n[", at)
	var body := text.substr(start, end - start)
	var line := "transform = " + var_to_str(n.transform)
	var out := PackedStringArray([line])
	for l in body.split("\n"):
		if not l.begins_with("transform = "):
			out.append(l)
	return text.substr(0, start) + "\n".join(out) + text.substr(end)


func _splice(text: String, piece: String) -> String:
	var ext := PackedStringArray()
	var nodes := PackedStringArray()
	var in_node := false
	for line in piece.split("\n"):
		if line.begins_with("[gd_scene"):
			continue
		if line.begins_with("[ext_resource"):
			ext.append(line.replace("id=\"", "id=\"yl_"))
			continue
		if line.begins_with("[node "):
			in_node = true
			if line.contains("parent=\".\""):
				line = line.replace("parent=\".\"", "parent=\"YardLife\"")
			elif not line.contains("parent="):
				line = line.replace("]", " parent=\".\"]")
		if in_node:
			nodes.append(line.replace("ExtResource(\"", "ExtResource(\"yl_"))
	var lines := text.split("\n")
	var last_ext := -1
	var bike := -1
	for i in lines.size():
		if lines[i].begins_with("[ext_resource"):
			last_ext = i
		if lines[i].begins_with("[node name=\"BikePlayer\""):
			bike = i
	var node_text := "\n".join(nodes).strip_edges() + "\n"
	var out := PackedStringArray()
	for i in lines.size():
		if i == bike:
			out.append(node_text)
		out.append(lines[i])
		if i == last_ext:
			for e in ext:
				out.append(e)
	if bike < 0:
		out.append(node_text)
	var result := "\n".join(out)
	# One more load step for each new resource.
	var re := RegEx.create_from_string("load_steps=(\\d+)")
	var m := re.search(result)
	if m != null:
		var steps := 0
		for l in result.split("\n"):
			if l.begins_with("[ext_resource") or l.begins_with("[sub_resource"):
				steps += 1
		result = result.substr(0, m.get_start()) + "load_steps=%d" % (steps + 1) + result.substr(m.get_end())
	return result
