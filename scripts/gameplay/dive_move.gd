class_name DiveMove
extends RefCounted
## What the dive button does. This is the plain dive: a burst along the ground
## with the body laid out ahead of the feet, so the glove covers a stretch in
## front of him. Miss and he is down until he gets back up.
##
## A character with a move of their own instead gets a subclass (override the
## numbers in _init, and speed / catch_center / pose as needed) returned from
## for_character(). The match, the CPU and the animation only go through here.

const DOWN_TO := -0.5     # a bit under his feet: the ground isn't flat

var burst := 2.5          # m/s on top of his running speed
var catch_time := 0.42    # s from the button the ball can still be taken
var fall := FielderAnim.DIVE_FALL   # s until he is laid out
var get_up := FielderAnim.DIVE_UP   # s at the end spent getting back on his feet
var total_time := FielderAnim.DIVE_TIME   # s until he can move or throw again
var ahead := 0.9          # m the glove is in front of his feet, laid out
var glove := 0.25         # m added to the catch radius
var max_height := 1.1     # m he can reach up to meanwhile
var tilt := 1.35          # how flat he ends up (radians from upright)
var lead_min := 0.15      # the CPU dives when the ball is this many seconds away ...
var lead_max := 0.4       # ... to this many
var hop := 0.35           # leap at the start, as a fraction of his leg length
## Seconds it costs him to go down for a ball he can't take on his feet, when
## the match works out who should go for it. Only matters with a power whose
## can_catch() turns low balls down.
var low_ball_delay := 0.8
var auto := true          # teammates nobody is steering lay out for show when a ball just misses them
var lays_out := true      # the whole body goes down (false: he stays on his feet)
var ends_on_catch := false   # free to move and throw as soon as he has it


static func for_character(_c: CharacterData) -> DiveMove:
	return DiveMove.new()


## He is leaving his feet, going for f.dive_dir (which this may change).
func launch(_f: Fielder) -> void:
	pass


## How fast he goes until he hits the ground.
func top_speed(f: Fielder) -> float:
	return f.speed_toward(f.dive_dir) + burst


## Ground speed `t` seconds in: the launch, then a belly slide dying out.
func speed(f: Fielder, t: float) -> float:
	var top := top_speed(f)
	if t < fall:
		return top
	return top * maxf(0.0, 1.0 - (t - fall) / (catch_time - fall))


## Middle of the catch circle on the ground, for a ball at `_ball_pos`.
func catch_center(f: Fielder, t: float, _ball_pos: Vector3) -> Vector3:
	return f.position + f.dive_dir * ahead * f.character.model_scale * clampf(t / fall, 0.0, 1.0)


## Lowest he can take the ball `t` seconds in, for a fielder who can't reach
## the ground on his feet (`floor`): anyone laid out can.
func catch_floor(floor: float, t: float) -> float:
	return lerpf(floor, DOWN_TO, clampf(t / fall, 0.0, 1.0))


## For the CPU: would a dive now take a low ball `dist` metres away in `t`
## seconds? `r` is his catch radius, `run` the ground he covers by then.
func covers(dist: float, _t: float, r: float, run: float) -> bool:
	return dist < r + run + ahead


## How far down the body is, 0 to 1, `k` of the way through the fall.
func fall_curve(k: float) -> float:
	return smoothstep(0.0, 1.0, k)


## Catch radius meanwhile, from what it would be standing.
func catch_radius(standing: float) -> float:
	return standing + glove


## Starts the animation.
func start_pose(a: FielderAnim) -> void:
	a.fig.play("catch", 0.2)


## Where the glove stretches to `t` seconds in, when the ball isn't close.
func glove_target(f: Fielder) -> Vector3:
	var p := f.figure.proportions()
	return f.position + f.dive_dir * (p.shoulder + p.arm * 0.95) + Vector3.UP * p.hip * 0.3
