extends SceneTree
## Sterling's platter run: ordinary without the ball, very fast once it's on
## the platter, and the platter goes away when he throws.
##   godot --headless --fixed-fps 60 -s tests/platter_run_test.gd

const DT := 1.0 / 60.0
var m: MatchController
var fails := 0
var frames := 0


func _initialize() -> void:
	var ids: Array = [&"sterling", &"seamus", &"wilbur", &"stilts", &"grok", &"goose", &"barge", &"ghost", &"pierrot"]
	var spots := {"SS": 0, "P": 1, "C": 2, "1B": 3, "2B": 4, "3B": 5, "LF": 6, "CF": 7, "RF": 8}
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, ids, spots)
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	_run()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
	return true


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	if not ok:
		fails += 1


## The fielder catches a grounder and runs with it; returns his speed after `t` s.
func _carry(pos: String, t: float) -> float:
	m.state.bases = [-1, -1, -1]
	m.state.outs = 0
	m._begin_pitch()
	m.play_was_bunt = false
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 15.0, "launch": -5.0, "spray": -20.0, "quality": 0.5})
	m.ball_touched = true
	m.ball.has_bounced = true
	var f: Fielder = m.fielder_by_pos[pos]
	m._on_catch(f)
	var steer := InputFrame.new()
	steer.stick = Vector2(0.0, -1.0)   # toward home
	for i in int(t / DT):
		m._tick_in_play(DT, InputFrame.new(), steer)
		m._animate_fielders(DT)
	return f.last_speed


func _run() -> void:
	var s: Fielder = m.fielder_by_pos["SS"]
	_check("sterling is the shortstop", s.character.id == &"sterling")
	_check("no ball, no boost", is_equal_approx(s.speed_toward(Vector3(0, 0, 1)), s.speed))
	var early := _carry("SS", 0.2)
	_check("no boost before the ball is on the platter", early <= s.speed + 0.01 and not s.figure.platter_out, "%.1f m/s" % early)
	var fast := _carry("SS", 0.8)
	_check("far faster with the platter up", fast > s.speed * 2.0, "%.1f m/s, plain %.1f" % [fast, s.speed])
	_check("faster than an ordinary runner", fast > 6.2 * 1.22)
	_check("the ball rides on the platter", s.figure.platter_out and s.anim.hold == FielderAnim.Hold.PLATTER)
	m._throw_to(1)
	_check("the platter goes away for a throw", not s.figure.platter_out)
	for i in 10:
		m._tick_pending_throw(DT)
	_check("back to normal after the throw", m.holder == null and s.speed_toward(Vector3(0, 0, 1)) <= s.speed)
	var other: Fielder = m.fielder_by_pos["3B"]
	var plain := _carry("3B", 0.8)
	_check("others don't speed up with the ball", plain <= other.speed + 0.01, "%.1f m/s" % plain)
