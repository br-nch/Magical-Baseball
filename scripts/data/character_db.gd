class_name CharacterDB
extends RefCounted
## Every character, one file each in res://data/characters/<id>.tres.
## Adding a character = adding a file; the select screen and draft pick it up.
## Order on the select screen is by name.

const DIR := "res://data/characters"
## Character categories, id -> name, in the order the select screen lists them.
## A category nobody is in doesn't show.
const CATEGORIES := {"power": "Power", "speed": "Speed", "technique": "Technique",
	"balance": "Balance", "defense": "Defense", "special": "Special"}

static var _all: Array[CharacterData] = []


static func all() -> Array[CharacterData]:
	if _all.is_empty():
		_load()
	return _all


static func in_category(category: String) -> Array[CharacterData]:
	return all().filter(func(c: CharacterData) -> bool: return c.category == category)


static func get_character(id: StringName) -> CharacterData:
	for c in all():
		if c.id == id:
			return c
	return null


## A fresh copy for a team, so live tuning or a game's state never leaks
## back into the file or onto the other team's copy.
static func instance(id: StringName) -> CharacterData:
	var c := get_character(id)
	return c.duplicate_for_team() if c else null


static func reload() -> void:
	_all.clear()
	_load()


static func _load() -> void:
	var files := ResourceLoader.list_directory(DIR)
	for f in files:
		# exported builds list "x.tres.remap"
		var file := f.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var c := ResourceLoader.load(DIR + "/" + file) as CharacterData
		if c == null:
			push_warning("Not a character: %s" % file)
			continue
		if c.id == &"":
			c.id = StringName(file.get_basename())
		_all.append(c)
	_all.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0)
