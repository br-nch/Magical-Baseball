class_name OverturnedCall
extends Power
## Grok's power: before the pitch is thrown she decides the umpire is about to
## be wrong. If she takes that pitch the call is turned round, whatever it was:
## a strike counts as a ball, but a ball counts as a strike. Swing or bunt and
## it's wasted. Once a game.
##
## Nothing on screen gives it away (see is_secret); the batter only feels a
## short buzz in their own controller. CallReview plays the reveal.

var used := false
var _armed := false   # for the next pitch she sees


func display_name() -> String:
	return "Overturned call"


func is_active_power() -> bool:
	return true


func is_secret() -> bool:
	return true


func activate(m) -> bool:
	if used or m.batter_char() != owner_character:
		return false
	if not m.phase in [MatchController.Phase.PRE_PITCH, MatchController.Phase.WINDUP]:
		return false   # too late once the ball is in the air
	used = true
	_armed = true
	m.inputs[m.bat_team()].nudge()
	return true


func flips_call() -> bool:
	return _armed


func on_pitch_over() -> void:
	_armed = false


## With three balls a strike becomes a walk; late on, it's worth it to stay alive.
func cpu_chance(m) -> float:
	if used:
		return 0.0
	return 1.0 if m.state.balls == 3 or (m.state.strikes == 2 and m.state.inning >= m.state.innings_total) else 0.0
