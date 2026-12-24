class_name RidiculousSpeed
extends Power
## Sonnet: stupidly fast everywhere. On the bases that's all there is to it.
## In the field he is as fast, but he runs like he's on ice: the stick only
## pushes him around, so he needs room to get going, to stop and to turn.

const BOOST := 2.5        # times his running speed, bases and field alike
const SKID_TIME := 0.6    # s from standing to flat out, and back to a stop

var _vel := Vector3.ZERO         # his momentum while a player steers him
var _heading_for := Vector3.INF  # where the last step should have left him


## The dive bends his momentum instead of replacing it.
class SkidDive extends DiveMove:
	const PUSH_OFF := Fielder.BASE_SPEED   # m/s his legs add, on top of the burst
	var top := 0.0

	func launch(f: Fielder) -> void:
		var go: Vector3 = (f.power as RidiculousSpeed).momentum(f) + f.dive_dir * (PUSH_OFF + burst)
		top = go.length()
		if top > 0.1:
			f.dive_dir = go / top

	func top_speed(_f: Fielder) -> float:
		return top


func display_name() -> String:
	return AbilityDB.power_name(&"ridiculous_speed")


func modify_run_speed(speed: float, _runner: Runner) -> float:
	return speed * BOOST


func modify_field_speed(speed: float, _f: Fielder) -> float:
	return speed * BOOST


func skid_time() -> float:
	return SKID_TIME


func dive_move() -> DiveMove:
	return SkidDive.new()


func on_fielder_reset(_f: Fielder) -> void:
	_vel = Vector3.ZERO
	_heading_for = Vector3.INF


## How he's really moving. Dives, jumps and runs to a base go on without
## steer(), so after one of those it's read off the fielder instead.
func momentum(f: Fielder) -> Vector3:
	if absf(f.last_speed - _vel.length()) > 0.5:
		_vel = f.figure.global_transform.basis.z.normalized() * f.last_speed
		_heading_for = Vector3.INF
	return _vel


func steer(want: Vector3, f: Fielder, dt: float) -> Vector3:
	var v := momentum(f)
	# a wall held him back last step: the speed he had into it is gone
	if _heading_for != Vector3.INF:
		var held := Vector3(f.position.x - _heading_for.x, 0, f.position.z - _heading_for.z)
		if held.length() > 0.001:
			var n := held.normalized()
			v -= n * minf(0.0, v.dot(n))
	_vel = v.move_toward(want, f.run_speed() / SKID_TIME * dt)
	_heading_for = f.position + _vel * dt
	return _vel
