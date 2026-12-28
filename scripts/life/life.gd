extends Node
## Puts a NeighborhoodLife node in every level (an autoload called "Life").
## A level is anything with a Season node; a level that already has its own
## NeighborhoodLife keeps that one.


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Season:
		_add_to.call_deferred(node)


func _add_to(season: Node) -> void:
	if not is_instance_valid(season) or not season.is_inside_tree():
		return
	var level := season.get_parent()
	if not (level is Node3D):
		return
	for n in level.get_children():
		if n is NeighborhoodLife:
			return
	var life := NeighborhoodLife.new()
	life.name = "NeighborhoodLife"
	level.add_child(life)
