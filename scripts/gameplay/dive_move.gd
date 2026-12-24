class_name DiveMove
extends RefCounted
## What the dive button does. This is the plain dive: a burst along the ground
## with the body laid out ahead of the feet, so the glove covers a stretch in
## front of him. Miss and he is down until he gets back up.
##
## A character with a move of their own instead gets a subclass (override the
## numbers in _init, and speed / catch_center / pose as needed) returned from
## for_character(). The match, the CPU and the animation only go through here.

var burst := 2.5          # m/s on top of his running speed
var catch_time := 0.42    # s from the button the ball can still be taken
var total_time := FielderAnim.DIVE_TIME   # s until he can move or throw again
var ahead := 0.9          # m the glove is in front of his feet, laid out
var glove := 0.25         # m added to the catch radius
var max_height := 1.1     # m he can reach up to meanwhile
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
	if t < FielderAnim.DIVE_FALL:
		return top
	return top * maxf(0.0, 1.0 - (t - FielderAnim.DIVE_FALL) / (catch_time - FielderAnim.DIVE_FALL))


## Middle of the catch circle on the ground, for a ball at `_ball_pos`.
func catch_center(f: Fielder, t: float, _ball_pos: Vector3) -> Vector3:
	return f.position + f.dive_dir * ahead * f.character.model_scale * clampf(t / FielderAnim.DIVE_FALL, 0.0, 1.0)


## Catch radius meanwhile, from what it would be standing.
func catch_radius(standing: float) -> float:
	return standing + glove


## Whether the CPU goes for a ball that will be `away` metres off and `up`
## metres high in `t` seconds; `run` is how far he could cover by then on foot.
func cpu_goes(_f: Fielder, away: float, up: float, t: float, run: float) -> bool:
	return up < max_height and t >= 0.15 and t <= 0.4 and away < run + ahead


## Starts the animation.
func start_pose(a: FielderAnim) -> void:
	a.fig.play("catch", 0.2)


## Where the glove stretches to `t` seconds in, when the ball isn't close.
func glove_target(f: Fielder) -> Vector3:
	var p := f.figure.proportions()
	return f.position + f.dive_dir * (p.shoulder + p.arm * 0.95) + Vector3.UP * p.hip * 0.3
