class_name HonkPower
extends Power
## Goose at bat: a honk that makes the pitcher throw right now. Whatever he was
## charging goes as it is; if he wasn't charging, out comes a plain control
## pitch from wherever he stands. The pitcher gets GRACE seconds first, every
## pitch, so only dawdling is punished. Costs nothing.

const GRACE := 3.0   # s from when the pitcher may throw until Goose may honk


func display_name() -> String:
	return AbilityDB.power_name(&"honk")


func is_active_power() -> bool:
	return true


## Goose is up and the pitcher is still standing there with the ball.
func _waiting(m: MatchController) -> bool:
	return m.phase == MatchController.Phase.PRE_PITCH and m.batter_char() == owner_character


func ready(m: MatchController) -> bool:
	return _waiting(m) and m.phase_time >= MatchController.PITCH_READY_AT + GRACE


func tick_at_bat(m) -> void:
	if ready(m):
		m.hud.sub_label.text = "Honk ready"


func activate(m) -> bool:
	if not _waiting(m):
		return false
	if not ready(m):
		m.hud.flash("NOT YET", Color(0.8, 0.8, 0.8), 0.5)
		m.sound(&"ui/deny")
		return false
	m.force_pitch()
	HonkFx.start(m, m.batter_fig, m.pitcher())
	return true
