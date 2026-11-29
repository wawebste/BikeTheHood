@tool
class_name RoadGrid
extends Node3D
## Keeps every child snapped to a square grid while you edit levels.
##
## Drop road tiles (or anything else) under a RoadGrid node and drag them
## around in the editor. Their X/Z position snaps to the grid, their height
## stays at 0, and their rotation snaps to quarter turns. Pieces that cover
## an even number of cells (like the 8 m crossroad) set the
## "footprint_cells" metadata so they snap to cell corners instead of
## cell centers.

@export var cell_size: float = 4.0
@export var snap_rotation: bool = true
@export var keep_on_ground: bool = true


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		snap_children()


func _ready() -> void:
	snap_children()


func snap_children() -> void:
	for child in get_children():
		if child is Node3D:
			_snap(child)


func _snap(node: Node3D) -> void:
	var cells: int = int(node.get_meta("footprint_cells", 1))
	var offset: float = cell_size * 0.5 if cells % 2 == 0 else 0.0
	var p: Vector3 = node.position
	var snapped_pos := Vector3(
		roundf((p.x - offset) / cell_size) * cell_size + offset,
		0.0 if keep_on_ground else p.y,
		roundf((p.z - offset) / cell_size) * cell_size + offset
	)
	if not snapped_pos.is_equal_approx(p):
		node.position = snapped_pos
	if snap_rotation:
		var quarter := PI * 0.5
		var r: Vector3 = node.rotation
		var snapped_rot := Vector3(0.0, roundf(r.y / quarter) * quarter, 0.0)
		if not snapped_rot.is_equal_approx(r):
			node.rotation = snapped_rot
