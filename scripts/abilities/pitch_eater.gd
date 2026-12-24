class_name PitchEater
extends Power
## Blobber: RB at bat and he swallows the pitch instead of hitting it, wherever
## it is. It always counts as a strike, so with two strikes he is out, but every
## pitch he eats makes him bigger for the rest of the game.
##
## His strike zone grows with his body and his bat grows faster than that. A
## bigger body also covers more in the field. His running speed never changes.

const GROWTH := 0.3            # body size added per pitch, as a share of his starting size
const MAX_SIZE := 3.0
const BAT_GROWTH := 1.25       # the bat's reach grows this much faster than the body
const REACH_GROWTH := 0.35     # field: catch radius (m) for each time his starting size
const HEIGHT_GROWTH := 1.0     # field: catch height (m), the same way: about how tall he stands
const SWALLOW_AT := 0.62       # fraction of the flight when he goes for the ball
const LUNGE := 0.55            # how far he leans in, as a share of the way to the ball
const CPU_EATS := 0.15         # chance the CPU eats a pitch it could have hit

var meals := 0
var hungry := false            # he's going to eat this pitch


func display_name() -> String:
	return AbilityDB.power_name(&"pitch_eater")


func is_active_power() -> bool:
	return true


func body_size() -> float:
	return minf(1.0 + GROWTH * meals, MAX_SIZE)


## The club's length grows on top of the body's, like the art was drawn for.
func bat_stretch() -> float:
	return sqrt(body_size())


func modify_bat_reach(reach: float) -> float:
	return reach * (1.0 + BAT_GROWTH * (body_size() - 1.0))


## Before the pitch RB can be taken back; once the ball is in the air it can't.
func activate(m) -> bool:
	if m.batter_char() != owner_character or not m.phase in [MatchController.Phase.PRE_PITCH, MatchController.Phase.WINDUP, MatchController.Phase.PITCH_FLIGHT]:
		return false
	if hungry:
		if m.phase != MatchController.Phase.PITCH_FLIGHT:
			hungry = false
			m.hud.flash("NOT HUNGRY", Color(0.8, 0.8, 0.8), 0.8)
			m.sound(&"powers/not_hungry")
		return false
	if m.arrived:
		return false
	hungry = true
	m.sound(&"powers/lick")
	return true


func on_batter_ready(_m) -> void:
	hungry = false


func takes_pitch() -> bool:
	return hungry


## He leans in over the plate and the ball bends into his belly.
func pull_pitch(m) -> void:
	var k := smoothstep(float(m.pitch.duration) * SWALLOW_AT, float(m.pitch.duration), m.pitch_t)
	var fig: PlayerFigure = m.batter_fig
	var to_ball: Vector3 = m.ball.position - fig.position
	fig.body_shift = Vector3(to_ball.x, 0, 0) * LUNGE * k
	m.ball.position = m.ball.position.lerp(fig.belly_world(), k)


func on_pitch_taken(m) -> void:
	hungry = false
	meals += 1
	m._log("%s eats the pitch: %d eaten, size %.1f" % [owner_character.display_name, meals, body_size()])
	m.batter_fig.add_meal(meals - 1)
	m.batter_grew()
	m.sound(&"powers/gulp", 0.0, 1.0 / sqrt(body_size()))   # a bigger belly sounds deeper


func dress(fig: PlayerFigure) -> void:
	fig.set_size(body_size(), bat_stretch())
	for i in meals:
		fig.add_meal(i)


## A strike he'd have watched go by costs him nothing to eat.
func cpu_uses_at_bat(m, would_take: bool, looks_strike: bool, rng: RandomNumberGenerator) -> bool:
	if m.state.strikes >= 2 or body_size() >= MAX_SIZE:
		return false
	return looks_strike and (would_take or rng.randf() < CPU_EATS)


func modify_catch_radius(radius: float, _f: Fielder) -> float:
	return radius + REACH_GROWTH * (body_size() - 1.0)


func modify_catch_height(height: float, _f: Fielder) -> float:
	return height + HEIGHT_GROWTH * (body_size() - 1.0)
