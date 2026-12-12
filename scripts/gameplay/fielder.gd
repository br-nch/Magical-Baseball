class_name Fielder
extends Node3D

var character: CharacterData
var pos_name := ""
var home_spot := Vector3.ZERO
var has_ball := false
var no_catch_time := 0.0
var speed := 5.6
var figure: PlayerFigure
var last_speed := 0.0


func setup(c: CharacterData, pos: String, spot: Vector3, team: TeamData) -> void:
	character = c
	pos_name = pos
	home_spot = spot
	speed = 5.6 * c.speed
	name = "Fielder_" + pos
	figure = PlayerFigure.new()
	add_child(figure)
	figure.build(team.primary, team.secondary, c.skin_color, false, true, c.model_scale)
	reset_position()


func reset_position() -> void:
	position = home_spot
	has_ball = false
	no_catch_time = 0.0
	face_point(Vector3.ZERO)


func face_point(p: Vector3) -> void:
	figure.face(p - position)


## Move by a stick direction (world XZ, length <= 1).
func move_dir(dir: Vector3, dt: float) -> void:
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	position += dir * speed * dt
	last_speed = dir.length() * speed
	if dir.length() > 0.1:
		figure.face(dir)
	figure.locomotion(last_speed)


func move_to(p: Vector3, dt: float) -> void:
	var d := p - position
	d.y = 0
	if d.length() < 0.12:
		last_speed = 0.0
		figure.locomotion(0.0)
		return
	var step := minf(d.length(), speed * dt)
	position += d.normalized() * step
	last_speed = step / dt
	figure.face(d)
	figure.locomotion(last_speed)


func hand_pos() -> Vector3:
	return position + Vector3(0, 1.3, 0)
