@tool
extends Node3D
## Flat things on the ground (leaves, rocks, drains, sidewalk seams) don't
## need to cast shadows. Put this script on a prop's root and its meshes
## skip the shadow pass, which keeps the game smooth on a Steam Deck.


func _ready() -> void:
	for g in find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
