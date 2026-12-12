class_name TeamData
extends Resource
## A drafted team: batting order plus who plays where.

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
