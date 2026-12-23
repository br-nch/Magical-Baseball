class_name Power
extends RefCounted
## Base class for a character's power. Override what you need.
##
## The match makes one Power per character the first time it needs it
## (MatchController.power_of) and keeps it until the game ends, so anything
## stored in here is remembered all game, on both sides of the ball.
##
## Passive hooks are called every time; activate() runs when the player
## presses the power button (RB) while this character is the one in use.
## Hooks that return a value get the ordinary one and return what to use
## instead. The CPU asks through the same hooks, so it plans around them.

var owner_character: CharacterData


func display_name() -> String:
	return "Power"


func is_active_power() -> bool:
	return false


## Return true if the power was used.
func activate(_match) -> bool:
	return false


## True to say nothing on screen when it's used, so the other side can't tell.
func is_secret() -> bool:
	return false


## Before each pitch: should the CPU batter use it now?
func cpu_wants(_match) -> bool:
	return false


# ---- batting and pitching

## The batter's: true if the call on this pitch gets turned round should he
## take it (a strike counts as a ball, a ball as a strike).
func flips_call() -> bool:
	return false


## The batter's: the pitch has reached the plate, swung at or not.
func on_pitch_over() -> void:
	pass


## Every tick he's at bat while the pitcher still has the ball.
func tick_at_bat(_match) -> void:
	pass


func modify_hit(_hit: Dictionary) -> void:
	pass


func modify_pitch(_pitch: Dictionary) -> void:
	pass


# ---- running the bases

func modify_run_speed(speed: float, _runner: Runner) -> float:
	return speed


# ---- fielding

## Back at his spot, ready for a new pitch.
func on_fielder_reset(_f: Fielder) -> void:
	pass


## Running speed in the field, with or without the ball (see f.has_ball).
func modify_field_speed(speed: float, _f: Fielder) -> float:
	return speed


## How fast he'll cover ground with a ball he has fielded, for judging whether
## to run it or throw it.
func carry_speed(f: Fielder) -> float:
	return f.speed


## Player-controlled movement: `want` is the velocity the stick asks for this
## tick, and what's returned is how he really moves (skidding, wide turns...).
func steer(want: Vector3, _f: Fielder, _dt: float) -> Vector3:
	return want


## His own version of the dive (see DiveMove), or null for the ordinary one.
func dive_move() -> DiveMove:
	return null


func modify_catch_radius(radius: float, _f: Fielder) -> float:
	return radius


## Highest catch, in metres above his feet.
func modify_catch_height(height: float, _f: Fielder) -> float:
	return height


## False for balls that get past him however close he is. `up` is the ball's
## height above his feet. Covers hits and throws alike.
func can_catch(_up: float, _f: Fielder) -> bool:
	return true


## He has just caught or picked up the ball.
func on_catch(_f: Fielder, _match) -> void:
	pass


func modify_throw_speed(speed: float, _f: Fielder) -> float:
	return speed
