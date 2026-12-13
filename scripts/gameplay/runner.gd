class_name Runner
extends Node3D
## A baserunner. base_from is the last base legally touched (0 home .. 4 scored),
## heading is where it is running now. Runners never stop between bases.

var character: CharacterData
var lineup_idx := 0
var is_batter := false
var start_base := 0
var base_from := 0
var heading := 0
var forced := false
var must_retag := false
var out := false
var scored := false
var speed := 6.2
var figure: PlayerFigure


func setup(c: CharacterData, idx: int, base: int, team: TeamData, pos: Vector3) -> void:
	character = c
	lineup_idx = idx
	start_base = base
	base_from = base
	heading = base
	speed = 6.2 * c.speed_mult()
	position = pos
	figure = PlayerFigure.new()
	add_child(figure)
	figure.build(team.primary, team.secondary, c.skin_color, false, false, c.model_scale, c.model_id)
	figure.lean_into_turns = true


func live() -> bool:
	return not out and not scored


func advance() -> void:
	if not live() or must_retag:
		return
	if heading == base_from:
		heading = mini(base_from + 1, 4)


func retreat() -> void:
	if not live() or forced:
		return
	heading = base_from
