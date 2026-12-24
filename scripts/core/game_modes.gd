class_name GameModes
extends RefCounted
## Every way into the game, in main-menu order, plus the saved settings.
##
## Adding a mode: add an entry here and handle its id in Main._launch().

const MENU := [
	{"id": "cpu", "title": "1 Player"},
	{"id": "2p", "title": "2 Players"},
	{"id": "tutorial", "title": "How to Play"},
	{"id": "options", "title": "Options"},
	{"id": "quit", "title": "Quit"},
]

## The two clubs, always the same two: away (player 1), home. The short name
## is what the score bug and the park scoreboard show, and names the logo file
## (assets/teams/<short>.png, drawn by tools/teams/draw.py). primary and
## secondary color the uniforms (TeamPrimary / TeamSecondary materials).
const TEAMS := [
	{"name": "Larch County Surveyors", "short": "LCS", "primary": Color(0.12, 0.42, 0.43), "secondary": Color(0.78, 0.64, 0.29)},
	{"name": "Eastvale Night Shift", "short": "ENS", "primary": Color(0.15, 0.18, 0.29), "secondary": Color(0.94, 0.71, 0.29)},
]

## The parks to choose from: id and the name players see. "Classic" is the
## sandlot field (SandlotPark).
const PARKS := ["sandlot"]
const PARK_NAMES := {"sandlot": "Classic"}
const SETTINGS_PATH := "user://settings.cfg"


static func default_settings() -> Dictionary:
	return {"innings": 3, "park": "sandlot", "sound": 8, "crowd": 8}


static func load_settings() -> Dictionary:
	var s := default_settings()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in s.keys():
			s[k] = cfg.get_value("game", k, s[k])
	if not s.park in PARKS:  # saved when there was another park to pick
		s.park = PARKS[0]
	return s


static func save_settings(s: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for k in s.keys():
		cfg.set_value("game", k, s[k])
	cfg.save(SETTINGS_PATH)
