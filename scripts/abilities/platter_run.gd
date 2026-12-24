class_name PlatterRun
extends Power
## Sterling: once a fielded ball is out of the glove and on his silver platter
## he sprints with it, far faster than anyone runs the bases. Always on. The
## catch is his arm (his Arm stat): what he can't deliver himself gets there
## late. The platter itself is drawn by FielderAnim and PlayerFigure.

const BOOST := 3.0         # times his ordinary running speed
const RAMP := 0.25         # s from picking up the platter to full speed

var _ringing := false       # this ball has rung on the platter already


func display_name() -> String:
	return AbilityDB.power_name(&"platter_run")


## How fast he runs `t` seconds after the ball reached the platter (negative:
## still in the glove).
static func boost(t: float) -> float:
	return lerpf(1.0, BOOST, clampf(t / RAMP, 0.0, 1.0))


func modify_field_speed(speed: float, f: Fielder) -> float:
	return speed * boost(f.carry_time) if f.has_ball else speed


func carry_speed(f: Fielder) -> float:
	return f.speed * BOOST


## The ball lands on the silver.
func on_play_tick(body: Node3D, m, _dt: float) -> void:
	var f := body as Fielder
	if f == null:
		return
	var up := f.has_ball and f.figure.platter_out
	if up and not _ringing:
		m.sound(&"powers/platter", 0.0, 1.0, f.position)
	_ringing = up
