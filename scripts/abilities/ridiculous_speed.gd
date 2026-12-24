class_name RidiculousSpeed
extends Power
## Sonnet: stupidly fast everywhere. On the bases that's all there is to it.
## In the field he is as fast, but he runs like he's on ice: the stick only
## pushes him around, so he needs room to get going, to stop and to turn.

const BOOST := 2.5        # times his running speed, bases and field alike
const SKID_TIME := 0.6    # s from standing to flat out, and back to a stop
const ZOOM_AT := 0.5      # share of his top speed at which you hear him take off
const SKID_FROM := 5.0    # m/s: slower than this his shoes don't squeal
const SKID_EVERY := 0.6   # s between squeals

var _vel := Vector3.ZERO         # his momentum while a player steers him
var _heading_for := Vector3.INF  # where the last step should have left him
# for the sounds: the body he was in last tick, where, how fast, and what's been heard
var _body: Node3D
var _was_at := Vector3.ZERO
var _was_going := 0.0
var _zoomed := false
var _skid_wait := 0.0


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


## Off he goes: a zoom each time he takes off, and squealing shoes when he
## turns or brakes on the slide.
func on_play_tick(body: Node3D, m, dt: float) -> void:
	var step := body.position - _was_at
	step.y = 0.0
	var fresh := body != _body or step.length() > 2.0   # put somewhere new for this play
	_body = body
	_was_at = body.position
	if fresh:
		_was_going = 0.0
		_zoomed = false
		return
	var going := step.length() / dt
	var top: float = body.run_speed() if body is Fielder else body.current_speed()
	if not _zoomed and going > top * ZOOM_AT:
		_zoomed = true
		m.sound(&"powers/zoom", 0.0, 1.0, body.position)
	elif going < top * 0.1:
		_zoomed = false
	_skid_wait = maxf(0.0, _skid_wait - dt)
	if body is Fielder and going > SKID_FROM and _skid_wait == 0.0 and not body.busy():
		var facing: Vector3 = body.figure.global_transform.basis.z.normalized()
		var sideways := step.normalized().dot(facing) < 0.3
		var braking := (_was_going - going) / dt > top / SKID_TIME * 0.5
		if sideways or braking:
			_skid_wait = SKID_EVERY
			m.sound(&"powers/skid", 0.0, randf_range(0.93, 1.07), body.position)
	_was_going = going
