class_name DrawDistance
extends Node
## Stops drawing small things when they're far away, so a big neighborhood
## stays smooth on the Steam Deck. Mailboxes and bushes go first, then cars
## and trees; houses stay in view much longer.
##
## Put one in a level. It looks at everything under the parent node when the
## level starts (and anything added later). Anything that already has its
## own "Visibility Range End" is left alone.

## Things smaller than these sizes (meters) stop being drawn at these
## distances (meters). Bigger things use the last distance.
@export var sizes := PackedFloat32Array([1.6, 4.0, 9.0, 20.0])
@export var distances := PackedFloat32Array([55.0, 110.0, 190.0, 300.0, 420.0])
## Things smaller than this (meters) cast no shadow at all.
@export var no_shadow_below := 0.9

var _factor := 1.0


func _ready() -> void:
	var graphics := get_node_or_null("/root/Graphics")
	if graphics != null:
		match int(graphics.get("quality")):
			0: _factor = 0.7
			1: _factor = 0.85
	get_tree().node_added.connect(_on_node_added)
	_apply_under.call_deferred(get_parent())


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D and get_parent().is_ancestor_of(node):
		_apply.call_deferred(node)


func _apply_under(root: Node) -> void:
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		_apply(g)


func _apply(g: GeometryInstance3D) -> void:
	if not is_instance_valid(g) or g.visibility_range_end > 0.0 or g is MultiMeshInstance3D:
		return
	if g is GPUParticles3D or g is CPUParticles3D:
		return
	var box := g.get_aabb()
	var s := g.global_basis.get_scale()
	var size := maxf(maxf(box.size.x * s.x, box.size.y * s.y), box.size.z * s.z)
	if size > 60.0:
		return  # the ground, the streets
	var i := 0
	while i < sizes.size() and size >= sizes[i]:
		i += 1
	g.visibility_range_end = distances[mini(i, distances.size() - 1)] * _factor
	g.visibility_range_end_margin = 6.0
	if size < no_shadow_below:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
