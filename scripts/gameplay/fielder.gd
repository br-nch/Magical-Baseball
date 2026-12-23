class_name Fielder
extends Node3D

var character: CharacterData
var pos_name := ""
var home_spot := Vector3.ZERO
var has_ball := false
var no_catch_time := 0.0
## Base sprint speed (m/s) before the Speed stat. Kept below big-league
## range on purpose: even a perfect read leaves some balls uncatchable.
const BASE_SPEED := 4.5
const INFIELD_SPEED_MULT := 1.0   # infielders cover less ground than outfielders

var speed := BASE_SPEED
## Set by the park: how much ground its outfielders cover (1 = the tuning park).
var outfield_range := 1.0
var figure: PlayerFigure
var gimmick: NeverSeenMoving
var anim: FielderAnim   # glove, hands and body on top of the clips
var last_speed := 0.0


func setup(c: CharacterData, pos: String, spot: Vector3, team: TeamData) -> void:
	character = c
	pos_name = pos
	home_spot = spot
	speed = BASE_SPEED * c.speed_mult() * _pos_mult()
	name = "Fielder_" + pos
	figure = PlayerFigure.new()
	add_child(figure)
	figure.build(team.primary, team.secondary, c.skin_color, c.fields_with_bat, not (c.fields_with_bat or c.barehanded), c.model_scale, c.model_id, c.bat_id)
	if c.never_seen_moving:
		gimmick = NeverSeenMoving.new(self, figure)
		add_child(gimmick)
	anim = FielderAnim.new(self)
	reset_position()


func reset_position() -> void:
	speed = BASE_SPEED * character.speed_mult() * _pos_mult()
	position = home_spot
	has_ball = false
	no_catch_time = 0.0
	if anim:
		anim.reset()
	face_point(Vector3.ZERO)


func face_point(p: Vector3) -> void:
	figure.face(p - position)


## Move by a stick direction (world XZ, length <= 1).
func move_dir(dir: Vector3, dt: float) -> void:
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var s := speed_toward(dir)
	position += dir * s * dt
	last_speed = dir.length() * s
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
	var step := minf(d.length(), speed_toward(d) * dt)
	position += d.normalized() * step
	last_speed = step / dt
	figure.face(d)
	figure.locomotion(last_speed)


## Running back (away from home plate) is slower than running in, like Statcast shows.
func speed_toward(dir: Vector3) -> float:
	var spd := speed * (gimmick.speed_scale() if gimmick else 1.0)
	var out := Vector3(position.x, 0, position.z)
	if out.length() < 1.0 or dir.length() < 0.01:
		return spd
	var away := maxf(0.0, dir.normalized().dot(out.normalized()))
	var back_mult := 0.8 if pos_name in ["LF", "CF", "RF"] else 0.6
	return spd * lerpf(1.0, back_mult, away)


## Where the ball is when he has it: in the glove on the catch, in the
## throwing hand after the transfer (and where throws leave from). When he
## doesn't have it, where a pull-catch draws the ball to.
func hand_pos() -> Vector3:
	var p := anim.ball_anchor() if anim else position + Vector3(0, 1.3, 0)
	p.y = maxf(p.y, position.y + Ball.RADIUS)   # a low scoop or dive never takes the ball under the dirt
	return p


func _pos_mult() -> float:
	return outfield_range if pos_name in ["LF", "CF", "RF"] else INFIELD_SPEED_MULT
