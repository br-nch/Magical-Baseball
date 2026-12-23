class_name TongueMove
extends DiveMove
## Gremlin's dive button (power `tongue_grab`): he plants his feet and shoots
## his tongue out the way the stick points, and anything it touches sticks to
## it. It reaches further than a dive and gets there sooner, but it is a thin
## line that has to be aimed and timed, and he can't move while it is out. A
## ball on it comes straight back to his hand, with no wait on top of an
## ordinary catch.

const OUT := 0.14          # s to shoot out to full length
const HOLD := 0.16         # s it stays out, still sticky
const BACK := 0.3          # s to come back empty
const LENGTH := 4.5        # m from his feet to the tip
const WIDTH := 0.6         # m either side of it that sticks
const AIM_WIDTH := 1.2     # m either side in which it tilts up or down to the ball


func _init() -> void:
	burst = 0.0
	catch_time = OUT + HOLD
	total_time = OUT + HOLD + BACK
	ahead = LENGTH
	max_height = 2.2
	lays_out = false
	ends_on_catch = true


## Skids to a stop.
func speed(f: Fielder, t: float) -> float:
	return f.speed_toward(f.dive_dir) * 0.5 * maxf(0.0, 1.0 - t / OUT)


## How far out it is `t` seconds in.
static func length(t: float) -> float:
	if t < OUT + HOLD:
		return LENGTH * clampf(t / OUT, 0.0, 1.0)
	return LENGTH * clampf(1.0 - (t - OUT - HOLD) / BACK, 0.0, 1.0)


## The whole tongue catches, so: the point along it nearest the ball.
func catch_center(f: Fielder, t: float, ball_pos: Vector3) -> Vector3:
	var along := (ball_pos - f.position).dot(f.dive_dir)
	return f.position + f.dive_dir * clampf(along, 0.0, length(t))


func catch_radius(_standing: float) -> float:
	return WIDTH


## Worth it for the CPU: the ball crosses the tongue's reach as it gets there.
func cpu_goes(_f: Fielder, away: float, up: float, t: float, _run: float) -> bool:
	return t >= 0.1 and t <= OUT + HOLD and away < LENGTH and up < max_height


func start_pose(a: FielderAnim) -> void:
	a.fig.play("idle")


## Where the tip is, `t` seconds in: out along dive_dir from the mouth, tilted
## to the height of a ball that is close to its line.
func tip(f: Fielder, t: float, mouth: Vector3, ball: Ball) -> Vector3:
	var end := f.position + f.dive_dir * LENGTH
	end.y = mouth.y
	if ball:
		var to := ball.position - f.position
		var along := to.dot(f.dive_dir)
		var off := Vector2(to.x, to.z).distance_to(Vector2(f.dive_dir.x, f.dive_dir.z) * along)
		if along > 0.5 and off < AIM_WIDTH and to.y < max_height:
			end.y = mouth.y + (ball.position.y - mouth.y) * LENGTH / maxf(along, 1.0)
	end.y = clampf(end.y, f.position.y + Ball.RADIUS, f.position.y + max_height)
	return mouth.lerp(end, length(t) / LENGTH)
