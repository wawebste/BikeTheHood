@tool
class_name StreetBake
extends Resource
## The built streets of one level (meshes, collision and the ground before
## the streets were cut into it), saved next to the level as
## <level>_streets.res so the game doesn't have to build them every time.
## StreetNetwork makes and saves this by itself.

## Matches StreetNetwork.shape_key() of the streets this was built from.
@export var key := 0
## Matches StreetNetwork.rounded_key(). The level file keeps positions a
## little rounded, so `key` alone often doesn't match after loading.
@export var rounded_key := 0
@export var meshes: Array[ArrayMesh] = []
@export var shapes: Array[ConcavePolygonShape3D] = []
## The ground's heights before the streets were cut in.
@export var natural_heights := PackedFloat32Array()
## The ground's heights right after the streets were cut in. If the ground
## no longer matches, someone shaped the hills since, and those heights
## become the new "before".
@export var carved_heights := PackedFloat32Array()


## True if the ground still is what the streets were cut into (the level
## file keeps heights a little rounded, so this allows for that).
func ground_matches(heights: PackedFloat32Array) -> bool:
	if heights.size() != carved_heights.size() or heights.size() != natural_heights.size():
		return false
	for i in heights.size():
		if absf(heights[i] - carved_heights[i]) > 0.003:
			return false
	return true
