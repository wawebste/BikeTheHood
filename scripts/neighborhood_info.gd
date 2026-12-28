@tool
class_name NeighborhoodInfo
extends Resource
## What a neighborhood's card shows on the "Where to ride?" screen.
##
## Optional: a neighborhood without one uses its file name. To make one, right
## click the level's folder in the FileSystem panel, pick Create New >
## Resource > NeighborhoodInfo, and save it next to the level as
## <level>_info.tres (maple_street.tscn goes with maple_street_info.tres).

## The name on the card, like "Acorn Hills".
@export var title := ""
## One short line about the place.
@export var blurb := ""
## The picture on the card. Without one, the card uses <level>_map.png if
## there is one, then a photo taken the first time you ride there.
@export var picture: Texture2D
## Cards are sorted by this, lowest first, then by name.
@export var order := 100
