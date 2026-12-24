class_name OverturnedCall
extends Power
## Grok's power: before the pitch is thrown she decides the umpire is about to
## be wrong. If she takes that pitch the call is turned round, whatever it was:
## a strike counts as a ball, but a ball counts as a strike. Swing or bunt and
## it's wasted on that pitch. She can do it on every pitch.
##
## Nothing on screen gives it away (see is_secret); the batter only feels a
## short buzz in their own controller. CallReview plays the reveal.

var _armed := false   # for the pitch about to be thrown


func display_name() -> String:
	return "Overturned call"


func is_active_power() -> bool:
	return true


func is_secret() -> bool:
	return true


func activate(m) -> bool:
	if _armed or m.batter_char() != owner_character:
		return false
	if not m.phase in [MatchController.Phase.PRE_PITCH, MatchController.Phase.WINDUP]:
		return false   # too late once the ball is in the air
	_armed = true
	m.inputs[m.bat_team()].nudge()
	return true


func flips_call() -> bool:
	return _armed


func on_batter_ready(_match) -> void:
	_armed = false


func on_pitch_over() -> void:
	_armed = false


## Most often when a strike would hurt or a ball would walk her, but never
## every time, so the pitcher has to keep guessing.
func cpu_chance(m) -> float:
	if m.state.balls == 3:
		return 0.5
	return 0.35 if m.state.strikes == 2 else 0.12
