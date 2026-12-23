class_name TeamData
extends Resource
## A drafted team: batting order plus who plays where. Name, short name, colors
## and logo are the club's; see GameModes.TEAMS.

const POSITIONS := ["P", "C", "1B", "2B", "3B", "SS", "LF", "CF", "RF"]

@export var team_name := "Team"
@export var short_name := "TM"
@export var primary := Color(0.8, 0.2, 0.2)
@export var secondary := Color(0.95, 0.95, 0.9)
@export var lineup: Array[CharacterData] = []
## position code -> lineup index
@export var positions := {}


func player_at(pos: String) -> CharacterData:
	return lineup[positions[pos]]


## Character ids in batting order.
func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for c in lineup:
		out.append(c.id)
	return out


## The team's pixel logo (16x16), named after the short name: assets/teams/kab.png.
func logo_path() -> String:
	return "res://assets/teams/%s.png" % short_name.to_lower()
