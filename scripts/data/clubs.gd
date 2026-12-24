class_name Clubs
extends RefCounted
## Every club a side can play as, and the parts a made-up team is built from.
## A club is a Dictionary: name, short, primary, secondary. The short name is
## also the logo file (assets/teams/<short>.png, drawn by tools/teams).
##
## A made-up team is a place, a nickname (which brings its logo and short name)
## and two colours. Each player has one, kept in CUSTOM_PATH.

const ALL := [
	{"name": "Larch County Surveyors", "short": "LCS", "primary": Color(0.12, 0.42, 0.43), "secondary": Color(0.78, 0.64, 0.29)},
	{"name": "Eastvale Night Shift", "short": "ENS", "primary": Color(0.15, 0.18, 0.29), "secondary": Color(0.94, 0.71, 0.29)},
	{"name": "Saltwick Lobsters", "short": "SAL", "primary": Color(0.13, 0.49, 0.80), "secondary": Color(0.93, 0.30, 0.22)},
	{"name": "Brinetown Pickles", "short": "BTP", "primary": Color(0.14, 0.45, 0.22), "secondary": Color(0.80, 0.90, 0.45)},
	{"name": "Route 9 Raccoons", "short": "RT9", "primary": Color(0.91, 0.43, 0.13), "secondary": Color(0.22, 0.23, 0.29)},
	{"name": "Dunmoor Lunch Ladies", "short": "DLL", "primary": Color(0.94, 0.45, 0.65), "secondary": Color(0.98, 0.96, 0.92)},
	{"name": "Mudport Plungers", "short": "MUD", "primary": Color(0.96, 0.77, 0.16), "secondary": Color(0.80, 0.18, 0.15)},
	{"name": "St. Agnes Bingo Club", "short": "BNG", "primary": Color(0.42, 0.24, 0.70), "secondary": Color(0.99, 0.81, 0.25)},
]

## Where the clubs above are from: their names split here on the team screen.
const CLUB_PLACES := ["Larch County", "Eastvale", "Saltwick", "Brinetown", "Route 9", "Dunmoor", "Mudport", "St. Agnes"]

const PLACES := ["Soup City", "Exit 12", "Boggy Creek", "Dusty Flats", "Gull Island", "Lost Valley",
	"Moose Falls", "Mount Ham", "Old Quarry", "Upper Nowhere", "Tall Pines", "Crab Bay"]
const NICKNAMES := [
	{"name": "Snails", "short": "SNL"}, {"name": "UFOs", "short": "UFO"},
	{"name": "Hot Dogs", "short": "DOG"}, {"name": "Mushrooms", "short": "MSH"},
	{"name": "Fried Eggs", "short": "EGG"}, {"name": "Bees", "short": "BEE"},
	{"name": "Cactuses", "short": "CAC"}, {"name": "Toasters", "short": "TST"},
]
const COLORS := [
	Color(0.86, 0.18, 0.18), Color(0.95, 0.48, 0.12), Color(0.98, 0.80, 0.18), Color(0.55, 0.80, 0.22),
	Color(0.12, 0.52, 0.28), Color(0.10, 0.60, 0.62), Color(0.35, 0.72, 0.95), Color(0.16, 0.32, 0.78),
	Color(0.50, 0.26, 0.76), Color(0.95, 0.45, 0.68), Color(0.96, 0.95, 0.90), Color(0.16, 0.16, 0.20),
]
const CUSTOM_PATH := "user://teams.cfg"
const CUSTOM_DEFAULTS := [
	{"place": 0, "nickname": 0, "main": 3, "trim": 9},
	{"place": 1, "nickname": 1, "main": 11, "trim": 5},
]
## Main colours closer than this look like one team on the field.
const TOO_CLOSE := 0.28


## How many choices a made-up team's part has.
static func choices(part: String) -> int:
	match part:
		"place":
			return PLACES.size()
		"nickname":
			return NICKNAMES.size()
	return COLORS.size()


static func from_parts(p: Dictionary) -> Dictionary:
	var nick: Dictionary = NICKNAMES[p.nickname]
	return {"name": "%s %s" % [PLACES[p.place], nick.name], "short": nick.short,
		"primary": COLORS[p.main], "secondary": COLORS[p.trim]}


static func load_custom(path := CUSTOM_PATH) -> Array[Dictionary]:
	var cfg := ConfigFile.new()
	cfg.load(path)   # no file yet: the defaults
	var out: Array[Dictionary] = []
	for i in CUSTOM_DEFAULTS.size():
		var p := {}
		for k in CUSTOM_DEFAULTS[i]:
			p[k] = clampi(int(cfg.get_value("team%d" % (i + 1), k, CUSTOM_DEFAULTS[i][k])), 0, choices(k) - 1)
		out.append(p)
	return out


static func save_custom(teams: Array[Dictionary], path := CUSTOM_PATH) -> void:
	var cfg := ConfigFile.new()
	for i in teams.size():
		for k in teams[i]:
			cfg.set_value("team%d" % (i + 1), k, teams[i][k])
	cfg.save(path)


## The two clubs as they take the field, away then home. When the main colours
## are too alike the home side wears its colours the other way round, or
## white (black against white) if that is no better.
static func matchup(away: Dictionary, home: Dictionary) -> Array[Dictionary]:
	var h := home.duplicate()
	if _close(away.primary, h.primary):
		h.primary = home.secondary
		h.secondary = home.primary
		if _close(away.primary, h.primary):
			h.primary = COLORS[11] if _close(away.primary, COLORS[10]) else COLORS[10]
	return [away.duplicate(), h]


static func _close(a: Color, b: Color) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < TOO_CLOSE
