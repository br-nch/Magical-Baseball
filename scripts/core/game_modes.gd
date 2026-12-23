class_name GameModes
extends RefCounted
## Every way into the game, in main-menu order, plus the saved settings.
##
## Adding a mode: add an entry here and handle its id in Main._launch().
## The draft is listed but closed: when it exists it should produce two
## TeamData and hand them to Main._start_game(mode, away, home).

const MENU := [
	{"id": "cpu", "title": "VERSUS CPU", "enabled": true,
		"blurb": "Take turns with the computer picking players, nine each, then play it."},
	{"id": "2p", "title": "TWO PLAYERS", "enabled": true,
		"blurb": "Two controllers, one screen. Take turns picking players, nine each; nobody plays for both teams. Player 1 is the away side and picks first."},
	{"id": "tutorial", "title": "TUTORIAL", "enabled": true,
		"blurb": "Every control on one card, then a practice game."},
	{"id": "draft", "title": "DRAFT", "enabled": false,
		"blurb": "Both managers pick their teams from the full player pool before the first pitch. Not open yet."},
	{"id": "options", "title": "OPTIONS", "enabled": true,
		"blurb": "Game length and park."},
	{"id": "quit", "title": "QUIT", "enabled": true,
		"blurb": ""},
]

## The two clubs playing now: away (player 1), home. TeamSelect sets them from
## Clubs; anything that skips it (quick starts, the first game behind the menu)
## gets the first two. The short name is what the score bug and the park
## scoreboard show, and names the logo file (assets/teams/<short>.png, drawn by
## tools/teams). primary and secondary color the uniforms (TeamPrimary /
## TeamSecondary materials).
static var TEAMS: Array[Dictionary] = Clubs.matchup(Clubs.ALL[0], Clubs.ALL[1])

const PARKS := ["sandlot", "classic"]
const PARK_NAMES := {"sandlot": "SANDLOT PARK", "classic": "CLASSIC PARK"}
const SETTINGS_PATH := "user://settings.cfg"


static func default_settings() -> Dictionary:
	return {"innings": 3, "park": "sandlot"}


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
