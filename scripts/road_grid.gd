@tool
class_name RoadGrid
extends Node3D
## Keeps every child snapped to a square grid while you edit levels.
##
## Drop road tiles (or anything else) under a RoadGrid node and drag them
## around in the editor. Their X/Z position snaps to the grid and their
## turn snaps to quarter turns. Their height stays at 0, unless the level
## has a Terrain (hills): then they sit on the ground and may tilt up and
## down slopes (the Builder panel sets that for you). Pieces that cover
## an even number of cells (like the 8 m crossroad) set the
## "footprint_cells" metadata so they snap to cell corners instead of
## cell centers.

@export var cell_size: float = 16.0
@export var snap_rotation: bool = true
@export var keep_on_ground: bool = true
## Set once the level uses the wide 16 m roads. Levels made with the old
## 12 m roads don't have it, and get moved onto the wide roads the first
## time they're opened (see road_widener.gd). Save the level to keep that.
@export_storage var wide_roads := false


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		snap_children()


func _ready() -> void:
	if not wide_roads:
		_widen_old_level()
	snap_children()


func _widen_old_level() -> void:
	wide_roads = true
	if get_child_count() == 0:
		return
	RoadWidener.widen(self)
	if Engine.is_editor_hint():
		print_rich("[b]Neighborhood Builder:[/b] %s was made with the old narrow roads. It's been moved onto the new wide roads. Save the level to keep it, then check the props near the roads." % owner.scene_file_path if owner else name)
		var editor := Engine.get_singleton("EditorInterface")
		if editor:
			editor.mark_scene_as_unsaved()


func snap_children() -> void:
	var hilly := _has_terrain()
	for child in get_children():
		if child is Node3D:
			_snap(child, hilly)


func _snap(node: Node3D, hilly: bool) -> void:
	var cells: int = int(node.get_meta("footprint_cells", 1))
	var offset: float = cell_size * 0.5 if cells % 2 == 0 else 0.0
	var p: Vector3 = node.position
	var snapped_pos := Vector3(
		roundf((p.x - offset) / cell_size) * cell_size + offset,
		0.0 if keep_on_ground and not hilly else p.y,
		roundf((p.z - offset) / cell_size) * cell_size + offset
	)
	if not snapped_pos.is_equal_approx(p):
		node.position = snapped_pos
	if snap_rotation:
		var quarter := PI * 0.5
		var r: Vector3 = node.rotation
		var snapped_rot := Vector3(r.x if hilly else 0.0, roundf(r.y / quarter) * quarter, 0.0)
		if not snapped_rot.is_equal_approx(r):
			node.rotation = snapped_rot


func _has_terrain() -> bool:
	var parent := get_parent()
	if parent == null:
		return false
	for sibling in parent.get_children():
		if sibling is Terrain:
			return true
	return false
