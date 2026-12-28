class_name Quest
extends Resource
## One job the player can get at home: take something to a neighbor, fetch
## something from one, or do a round of a few houses.
##
## The jobs are the files in the quests/ folder, and the game finds them by
## itself. To make a new one, right click that folder in the FileSystem panel,
## pick Create New > Resource > Quest, fill it in and save it. Which house it
## goes to is picked by the game each time.
##
## In the words, {family} turns into the neighbors' name, like "the Garcias".

## DELIVERY: get the thing at home, take it to a house.
## PICKUP: ride to a house, get the thing, bring it home.
## ROUND: get the things at home, drop one off at each of a few houses.
enum Kind { DELIVERY, PICKUP, ROUND }

@export var kind := Kind.DELIVERY
## What's being carried, like "cookies". Used on the screen: "Take the cookies
## to the Garcias".
@export var thing := "package"
## The model that rides in the crate (assets/quest_... or any small prop).
@export var model: PackedScene
## What they ask you at home.
@export_multiline var ask := "Can you take this to {family}?"
## What the neighbor says when you've been there.
@export var thanks := "Thank you!"
## ROUND only: how many houses.
@export_range(2, 6) var houses := 3
## ROUND only: what each house gets, like one newspaper out of the bunch.
## Empty: the same model as the one in the crate.
@export var one_each: PackedScene

const FOLDER := "res://quests"


## Every job in the quests/ folder that can be used.
static func all() -> Array[Quest]:
	var out: Array[Quest] = []
	# Lists the files in an exported game too, where they are renamed.
	for file in ResourceLoader.list_directory(FOLDER):
		if not file.get_extension() in ["tres", "res"]:
			continue
		var q := load(FOLDER.path_join(file)) as Quest
		if q == null:
			continue
		if q.model == null:
			push_warning("The job %s has no model to carry, so it's left out." % file)
			continue
		out.append(q)
	return out


## Puts the family's name in some words.
static func fill(words: String, family: String) -> String:
	var out := words.replace("{family}", family)
	return out.left(1).to_upper() + out.substr(1)
