class_name Fielder
extends Node3D

var character: CharacterData
var power: Power   # his power for this game, or null (set before setup)
var pos_name := ""
var home_spot := Vector3.ZERO
var has_ball := false
var carry_time := 0.0          # s since the ball was out of the glove (negative: not yet)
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

## The jump: straight up, keeping the run he had. The whole body rises, so the
## catch height rises with it.
const JUMP_TIME := 0.62
const JUMP_HEIGHT := 0.95
const JUMP_LAND := 0.14        # s planted on landing

var dive_move: DiveMove        # what the dive button does for this character
var dive_t := -1.0
var dive_dir := Vector3.FORWARD
var jump_t := -1.0
var jump_vel := Vector3.ZERO
var air := 0.0                 # m off the ground right now


func setup(c: CharacterData, pos: String, spot: Vector3, team: TeamData) -> void:
	character = c
	pos_name = pos
	home_spot = spot
	speed = BASE_SPEED * c.speed_mult() * _pos_mult()
	name = "Fielder_" + pos
	figure = PlayerFigure.new()
	add_child(figure)
	figure.build(team.primary, team.secondary, c.skin_color, c.fields_with_bat, not (c.fields_with_bat or c.barehanded), c.model_scale, c.model_id, c.bat_id)
	if power:
		power.dress(figure)
	if c.never_seen_moving:
		gimmick = NeverSeenMoving.new(self, figure)
		add_child(gimmick)
	dive_move = power.dive_move() if power else null
	if dive_move == null:
		dive_move = DiveMove.for_character(c)
	anim = FielderAnim.new(self)
	reset_position()


func reset_position() -> void:
	speed = BASE_SPEED * character.speed_mult() * _pos_mult()
	position = home_spot
	has_ball = false
	carry_time = 0.0
	no_catch_time = 0.0
	dive_t = -1.0
	jump_t = -1.0
	air = 0.0
	last_speed = 0.0
	if power:
		power.on_fielder_reset(self)
	if anim:
		anim.reset()
	face_point(Vector3.ZERO)


func face_point(p: Vector3) -> void:
	figure.face(p - position)


## In a dive or a jump: he can't be steered or start another one.
func busy() -> bool:
	return dive_t >= 0.0 or jump_t >= 0.0


## Laid out (or getting up again).
func diving() -> bool:
	return dive_t >= 0.0


## Off the ground.
func airborne() -> bool:
	return jump_t >= 0.0 and jump_t < JUMP_TIME


## The part of a dive or jump in which the ball can still be caught.
func going_for_it() -> bool:
	return airborne() or (diving() and dive_t < dive_move.catch_time)


## Seconds until a diving fielder is back on his feet.
func recover_left() -> float:
	if not diving() or (has_ball and dive_move.ends_on_catch):
		return 0.0
	return maxf(0.0, dive_move.total_time - dive_t)


## Lay out along `dir` (world XZ), or the way he faces if the stick is centred.
func dive(dir: Vector3) -> void:
	if busy() or has_ball:
		return
	dir.y = 0.0
	dive_dir = dir.normalized() if dir.length() > 0.1 else figure.global_transform.basis.z.normalized()
	dive_move.launch(self)
	dive_t = 0.0
	anim.start_dive(dive_dir)


func jump(dir: Vector3) -> void:
	if busy() or has_ball:
		return
	dir.y = 0.0
	jump_vel = dir.limit_length(1.0) * speed_toward(dir) * 0.7
	if power:
		jump_vel = power.steer(jump_vel, self, 1.0 / 60.0)
	jump_t = 0.0
	figure.locomotion(0.0)


## Out of any dive or jump and straight onto his feet.
func stand_up() -> void:
	dive_t = -1.0
	jump_t = -1.0
	air = 0.0
	last_speed = 0.0
	anim.stand_up()
	figure.locomotion(0.0)


## One tick of a dive or jump.
func tick_move(dt: float) -> void:
	if diving():
		dive_t += dt
		var spd := dive_move.speed(self, dive_t)
		position += dive_dir * spd * dt
		last_speed = spd
		if dive_t >= dive_move.total_time or (has_ball and dive_move.ends_on_catch):
			dive_t = -1.0
	elif jump_t >= 0.0:
		jump_t += dt
		var k := clampf(jump_t / JUMP_TIME, 0.0, 1.0)
		air = 4.0 * JUMP_HEIGHT * k * (1.0 - k)
		if airborne():
			position += jump_vel * dt
			last_speed = jump_vel.length()
		else:
			last_speed = 0.0
			if jump_t >= JUMP_TIME + JUMP_LAND:
				jump_t = -1.0


## Middle of his catch circle on the ground for a ball at `ball_pos`: ahead of
## his feet in a dive.
func catch_center(ball_pos: Vector3) -> Vector3:
	return dive_move.catch_center(self, dive_t, ball_pos) if diving() and going_for_it() else position


## Catch radius for a ball at `ball_speed`: hot shots are harder to reach.
func catch_radius(base: float, ball_speed: float) -> float:
	var r := base * character.glove_mult() * clampf(14.0 / maxf(ball_speed, 1.0), 0.45, 1.0)
	if diving():
		r = dive_move.catch_radius(r)
	return power.modify_catch_radius(r, self) if power else r


## How high above his feet he can catch it.
func catch_height(base: float) -> float:
	var h := character.catch_height(base)
	if diving():
		h = minf(h, dive_move.max_height * character.model_scale)
	return power.modify_catch_height(h, self) if power else h


## The height the match plans his route with: plain, unless his power changes it.
func plan_height(base: float) -> float:
	return power.modify_catch_height(base, self) if power else base


## Whether a ball `up` metres above his feet can be caught at all.
func can_catch(up: float) -> bool:
	return power == null or power.can_catch(up, self)


## Top running speed right now, before the slow-down for running backwards.
func run_speed() -> float:
	var spd := speed * (gimmick.speed_scale() if gimmick else 1.0)
	return power.modify_field_speed(spd, self) if power else spd


## Speed of his throws, from the speed of an average arm.
func throw_speed(base: float) -> float:
	var spd := base * character.arm_mult()
	return power.modify_throw_speed(spd, self) if power else spd


## Move by a stick direction (world XZ, length <= 1).
func move_dir(dir: Vector3, dt: float) -> void:
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var v := dir * speed_toward(dir)
	if power:
		v = power.steer(v, self, dt)
	position += v * dt
	last_speed = v.length()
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


## How fast he'll cover ground once he has the ball in hand.
func carry_speed() -> float:
	return power.carry_speed(self) if power else speed


## Running back (away from home plate) is slower than running in, like Statcast shows.
func speed_toward(dir: Vector3) -> float:
	var spd := run_speed()
	if has_ball and carry_speed() > speed:
		return spd   # sprinting with it (Sterling), not backing up under a ball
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
