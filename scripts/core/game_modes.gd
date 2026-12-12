class_name GameModes
extends RefCounted
## Every way into the game, in main-menu order, plus the saved settings.
##
## Adding a mode: add an entry here and handle its id in Main._launch().
## The draft is listed but closed: when it exists it should produce two
## TeamData and hand them to Main._start_game(mode, away, home).

const MENU := [
	{"id": "cpu", "title": "VERSUS CPU", "enabled": true,
		"blurb": "Pick your nine, then play the computer."},
	{"id": "2p", "title": "TWO PLAYERS", "enabled": true,
		"blurb": "Two controllers, one screen. Both pick a lineup of nine; player 1 is the away side."},
	{"id": "tutorial", "title": "TUTORIAL", "enabled": true,
		"blurb": "Every control on one card, then a practice game."},
	{"id": "draft", "title": "DRAFT", "enabled": false,
		"blurb": "Both managers pick their teams from the full player pool before the first pitch. Not open yet."},
	{"id": "options", "title": "OPTIONS", "enabled": true,
		"blurb": "Game length, park and roster."},
	{"id": "quit", "title": "QUIT", "enabled": true,
		"blurb": ""},
]

## The two sides until teams can be named: away (player 1), home.
const TEAMS := [
	{"name": "Thunder Socks", "short": "SOX", "primary": Color(0.86, 0.22, 0.2), "secondary": Color(0.98, 0.95, 0.88)},
	{"name": "Moon Pickles", "short": "PKL", "primary": Color(0.22, 0.5, 0.28), "secondary": Color(0.95, 0.9, 0.4)},
]

const PARKS := ["sandlot", "classic"]
const PARK_NAMES := {"sandlot": "SANDLOT PARK", "classic": "CLASSIC PARK"}
const SETTINGS_PATH := "user://settings.cfg"


static func default_settings() -> Dictionary:
	return {"innings": 3, "park": "sandlot", "test_chars": false}


static func load_settings() -> Dictionary:
	var s := default_settings()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in s.keys():
			s[k] = cfg.get_value("game", k, s[k])
	return s


static func save_settings(s: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for k in s.keys():
		cfg.set_value("game", k, s[k])
	cfg.save(SETTINGS_PATH)
