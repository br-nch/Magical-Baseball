extends SceneTree
## Powers live as long as the game and their hooks reach the rules. Run:
##   godot --headless --fixed-fps 60 -s tests/power_test.gd

## Remembers how often it was asked and changes every fielding number.
class TestPower extends Power:
	var uses := 0
	var resets := 0
	var catches := 0
	var own_dive := DiveMove.new()

	func is_active_power() -> bool: return true
	func activate(_m) -> bool:
		uses += 1
		return true
	func modify_run_speed(s: float, _r: Runner) -> float: return s * 2.0
	func on_fielder_reset(_f: Fielder) -> void: resets += 1
	func modify_field_speed(s: float, f: Fielder) -> float: return s * (3.0 if f.has_ball else 1.0)
	func steer(want: Vector3, _f: Fielder, _dt: float) -> Vector3: return want * 0.5
	func dive_move() -> DiveMove: return own_dive
	func modify_catch_radius(r: float, _f: Fielder) -> float: return r + 1.0
	func modify_catch_height(h: float, _f: Fielder) -> float: return h + 1.0
	func can_catch(up: float, _f: Fielder) -> bool: return up > 0.5
	func on_catch(_f: Fielder, _m) -> void: catches += 1
	func modify_throw_speed(s: float, _f: Fielder) -> float: return s * 0.5


var m: MatchController
var fails := 1   # taken back at the end of _run, so a script error can't pass


func _initialize() -> void:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, away.ids())
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	_run()
	print("power_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


## A ball hanging still `up` metres over the shortstop's feet: does he take it?
func _takes(f: Fielder, up: float) -> bool:
	m._begin_pitch()
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 20.0, "launch": 15.0, "spray": -10.0, "quality": 0.5})
	m.ball_touched = true   # no error roll, no fly out
	for i in 5:
		m.ball.position = f.position + Vector3(0, up, 0)
		m.ball.vel = Vector3.ZERO
		m.controlled = f
		m._tick_in_play(1.0 / 60.0, InputFrame.new(), InputFrame.new())
		if m.holder == f:
			return true
	return false


func _run() -> void:
	var ss := m.teams[1].player_at("SS")
	var pw := TestPower.new()
	pw.owner_character = ss
	m._powers[ss] = pw
	m._start_half_inning()   # top: the home team fields, now with the test power
	var f: Fielder = m.fielder_by_pos["SS"]
	_check(f.power == pw and m.power_of(ss) == pw, "the fielder carries the character's power")
	_check(f.dive_move == pw.own_dive, "his own dive")
	var resets := pw.resets
	m._begin_pitch()
	_check(pw.resets == resets + 1, "reset once per pitch")
	m._use_power(ss)
	m._use_power(ss)
	_check(pw.uses == 2, "the same power object is used every time (uses %d)" % pw.uses)
	f.has_ball = false
	var plain := f.run_speed()
	f.has_ball = true
	_check(is_equal_approx(f.run_speed(), plain * 3.0), "field speed hook sees the ball")
	f.has_ball = false
	var from := f.position
	f.move_dir(Vector3.RIGHT, 0.1)
	_check(is_equal_approx(f.position.distance_to(from), f.speed_toward(Vector3.RIGHT) * 0.05), "steer hook moves him")
	_check(is_equal_approx(f.throw_speed(20.0), 20.0 * ss.arm_mult() * 0.5), "throw hook")
	_check(is_equal_approx(f.catch_height(2.0), ss.catch_height(2.0) + 1.0), "catch height hook")
	_check(is_equal_approx(f.catch_radius(1.0, 1.0), ss.glove_mult() + 1.0), "catch radius hook")
	_check(not _takes(f, 0.2), "can_catch false lets a low ball by")
	_check(_takes(f, 1.0) and pw.catches == 1, "a ball he can reach is caught, on_catch once (%d)" % pw.catches)
	# the other half: the same man, the same power, on the bases
	m.state.top = false
	m._start_half_inning()
	var r := m._spawn_runner(m.teams[1].lineup.find(ss), 1)
	_check(r.power == pw and is_equal_approx(r.current_speed(), r.speed * 2.0), "the power follows him to the bases")
	_check(pw.uses == 2, "and still remembers")
	fails -= 1
