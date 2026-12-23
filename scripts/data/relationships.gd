class_name Relationships
extends RefCounted
## Who likes whom, and what it does in a game.
##
## The pairs live in res://data/relationships.json: "friends" and "enemies" are
## lists of [id, id] character pairs. A pair always goes both ways, so list it
## once. Everyone not listed is neutral.
##
## The match asks batting() before each pitch and throwing() for each throw, and
## multiplies the numbers in. Retune the effects in the tables below.

enum Kind { NEUTRAL, FRIEND, ENEMY }

const FILE := "res://data/relationships.json"

## Batting multipliers. contact: swing ring, timing window and bunt reach.
## power: exit speed on a swing.
const BAT_FRIEND_ON_BASE := {"contact": 1.1, "power": 1.06}
const BAT_ENEMY_ON_BASE := {"contact": 0.9, "power": 0.94}
const BAT_ENEMY_PITCHING := {"contact": 1.08, "power": 1.06}
## Throwing multipliers. speed: how fast the throw is. scatter: how far it can
## miss by. error: chance of a wild throw.
const THROW_TO_FRIEND := {"speed": 1.12, "scatter": 0.6, "error": 0.5}
const THROW_TO_ENEMY := {"speed": 0.9, "scatter": 1.4, "error": 1.6}

static var _pairs := {}        # "a|b" (ids sorted) -> Kind
static var _loaded := false


static func between(a: StringName, b: StringName) -> Kind:
	if not _loaded:
		reload()
	return _pairs.get(_key(a, b), Kind.NEUTRAL)


static func friends_of(id: StringName) -> Array[StringName]:
	return _linked(id, Kind.FRIEND)


static func enemies_of(id: StringName) -> Array[StringName]:
	return _linked(id, Kind.ENEMY)


## Multipliers for an at-bat. Runners count once however many there are: more
## friends than enemies on base is the boost, more enemies the penalty, a tie
## cancels out. An enemy on the mound is a bonus on top.
static func batting(batter: CharacterData, on_base: Array[CharacterData], pitcher: CharacterData) -> Dictionary:
	var out := {"contact": 1.0, "power": 1.0}
	var mood := 0
	for r in on_base:
		match between(batter.id, r.id):
			Kind.FRIEND: mood += 1
			Kind.ENEMY: mood -= 1
	if mood > 0:
		_apply(out, BAT_FRIEND_ON_BASE)
	elif mood < 0:
		_apply(out, BAT_ENEMY_ON_BASE)
	if between(batter.id, pitcher.id) == Kind.ENEMY:
		_apply(out, BAT_ENEMY_PITCHING)
	return out


## Multipliers for a throw from one fielder to another.
static func throwing(from: CharacterData, to: CharacterData) -> Dictionary:
	var out := {"speed": 1.0, "scatter": 1.0, "error": 1.0}
	match between(from.id, to.id):
		Kind.FRIEND: _apply(out, THROW_TO_FRIEND)
		Kind.ENEMY: _apply(out, THROW_TO_ENEMY)
	return out


## Reads the file again.
static func reload() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if data is Dictionary:
		use(data)
	else:
		push_error("Can't read %s" % FILE)
		use({})


## Swaps in other pairs, in the file's format (tests).
static func use(data: Dictionary) -> void:
	_loaded = true
	_pairs.clear()
	for pair in data.get("friends", []):
		_pairs[_key(pair[0], pair[1])] = Kind.FRIEND
	for pair in data.get("enemies", []):
		_pairs[_key(pair[0], pair[1])] = Kind.ENEMY


static func _linked(id: StringName, kind: Kind) -> Array[StringName]:
	var out: Array[StringName] = []
	for c in CharacterDB.all():
		if between(id, c.id) == kind:
			out.append(c.id)
	return out


static func _key(a: String, b: String) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])


static func _apply(to: Dictionary, effect: Dictionary) -> void:
	for k in effect:
		to[k] *= effect[k]
