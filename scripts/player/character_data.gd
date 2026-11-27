extends RefCounted
## Which visitor the player walks the museum as. The choice is stored in
## user://character.json so it survives reinstalls of the game files and
## applies to every new visit. Change it on the "New visit" screen.
const Store = preload("res://scripts/saves/save_store.gd")

const PATH := "user://character.json"
const DEFAULT := "male"
const CHOICES := ["male", "female"]

static func load_choice() -> String:
	var data: Variant = Store.read_json(PATH, 1024)
	if data is Dictionary and CHOICES.has(str(data.get("character", ""))):
		return str(data.character)
	return DEFAULT

static func save_choice(choice: String) -> String:
	if not CHOICES.has(choice):
		return "Unknown character: %s" % choice
	return Store.write_json(PATH, {"character": choice})

static func display_name(choice: String) -> String:
	return "Female visitor" if choice == "female" else "Male visitor"

## The character the player did NOT pick: the one standing at the entrance.
static func other_choice(choice: String) -> String:
	return "male" if choice == "female" else "female"

static func blurb(choice: String) -> String:
	if choice == "female":
		return "Long dark hair, rose top, cream dress. Height 1.68 m."
	return "Short dark hair, teal shirt, dark trousers. Height 1.78 m."
