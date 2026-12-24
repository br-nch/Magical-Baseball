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


## How likely the CPU is to press the power button before this pitch (0..1).
func cpu_chance(_match) -> float:
	return 0.0


## A new body for him was just built (batting, fielding or running): make it
## look the part.
func dress(_fig: PlayerFigure) -> void:
	pass


# ---- batting and pitching

## The batter's: true if the call on this pitch gets turned round should he
## take it (a strike counts as a ball, a ball as a strike).
func flips_call() -> bool:
	return false


## The batter's: the pitch has reached the plate, swung at or not.
func on_pitch_over() -> void:
	pass


## He's in the box, waiting for the next pitch.
func on_batter_ready(_match) -> void:
	pass


## He put it in play and is on his way: r is him as a runner.
func on_batter_runs(_r: Runner, _match) -> void:
	pass


## His at-bat is finished, however it went (after any runs are counted).
func on_at_bat_over(_match) -> void:
	pass


## Extra runs when he hits a home run.
func home_run_bonus(_match) -> int:
	return 0


## How big he is next to his normal self. His strike zone follows.
func body_size() -> float:
	return 1.0


## Extra length of a bat that is part of his body, on top of body_size().
func bat_stretch() -> float:
	return 1.0


## How far from the aim the bat still makes contact (swings and bunts).
func modify_bat_reach(reach: float) -> float:
	return reach


## True while he means to deal with this pitch himself: no swing, no bunt. Then
## pull_pitch() runs every tick after the ball has moved, and on_pitch_taken()
## when it arrives. It counts as a strike.
func takes_pitch() -> bool:
	return false


func pull_pitch(_match) -> void:
	pass


func on_pitch_taken(_match) -> void:
	pass


## The CPU at bat has read the pitch: should it press RB now?
func cpu_uses_at_bat(_match, _would_take: bool, _looks_strike: bool, _rng: RandomNumberGenerator) -> bool:
	return false


## Every tick he's at bat while the pitcher still has the ball.
func tick_at_bat(_match) -> void:
	pass


func modify_hit(_hit: Dictionary) -> void:
	pass


## `pitch` is one from PitchTypes.make. It can also be given a `bow`: metres
## it swings out sideways mid-flight before coming back to where it was going.
func modify_pitch(_pitch: Dictionary) -> void:
	pass


## He was pitching and the batter got a hit off him: no error, nobody forced
## out instead. Called once the play is over.
func on_hit_allowed(_pitcher: Fielder, _match) -> void:
	pass


## He was pitching and struck the batter out.
func on_strikeout(_pitcher: Fielder, _match) -> void:
	pass


# ---- running the bases

func modify_run_speed(speed: float, _runner: Runner) -> float:
	return speed


## The clip his body plays while he runs.
func run_clip(_runner: Runner) -> String:
	return "sprint"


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


## Seconds he takes to reach full speed, or to stop from it, when steer() makes
## him skid (0 = he doesn't). The CPU handles skidders worse than the rest.
func skid_time() -> float:
	return 0.0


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


## A live ball is going by at a height can_catch() turned down (called every
## tick, wherever the ball is).
func on_cant_catch(_f: Fielder, _match) -> void:
	pass


## He has just caught or picked up the ball.
func on_catch(_f: Fielder, _match) -> void:
	pass


func modify_throw_speed(speed: float, _f: Fielder) -> float:
	return speed


## True if the power button does something while he holds a fielded ball: the
## button strip shows it then.
func used_with_ball() -> bool:
	return false


## The CPU is holding a fielded ball with him and may act. Steer with
## input.stick and return the buttons to press; leave both alone to let the
## CPU play on as usual.
func cpu_with_ball(_f: Fielder, _match, _input: InputFrame) -> int:
	return 0
