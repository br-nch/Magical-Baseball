extends SceneTree
## Home Run's donut: when he can eat it, what it pays, how he runs after it.
##   godot --headless --fixed-fps 60 -s tests/donut_power_test.gd

var m: MatchController
var hr: CharacterData
var other: CharacterData
var pw: DonutPower
var fails := 0


func _initialize() -> void:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11, [&"home_run"])
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, away.ids())
	hr = CharacterDB.get_character(&"home_run").duplicate()
	other = away.lineup[1]
	away.lineup[0] = hr
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	_run()
	print("donut_power_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


## Home Run up with nobody on, a fresh at-bat.
func _up(bases := [-1, -1, -1]) -> void:
	m.state.batter_idx[0] = 0
	m.state.bases = bases.duplicate()
	m.state.outs = 0
	m.state.reset_count()
	pw.fed = false
	m._begin_pitch()


func _hit(speed: float, launch: float) -> void:
	m.plate_pos = Vector3(0, 0.8, 0)
	m.play_was_bunt = false
	m._launch_hit({"speed": speed, "launch": launch, "spray": 8.0, "quality": 0.8})


## Hits one out and returns the runs it scored.
func _homer() -> int:
	var before: int = m.state.score[0]
	_hit(48.0, 38.0)
	for i in 600:
		if m.phase != MatchController.Phase.IN_PLAY:
			break
		m.ball_touched = false
		m._tick_in_play(1.0 / 60.0, InputFrame.new(), InputFrame.new())
	_check(m.last_play_hr, "that was a homer")
	return m.state.score[0] - before


func _run() -> void:
	pw = m.power_of(hr) as DonutPower
	_check(pw != null, "Home Run has the donut")
	var stars: int = m.state.stars[0]

	# plain homer, then one after a donut, then with a man on
	_up()
	var plain := _homer()
	_up()
	m._use_power(hr)
	_check(pw.fed, "RB before the pitch feeds him")
	_check(not pw.activate(m), "one donut per at-bat")
	_check(m.batter_fig.current == DonutSnack.CLIP, "he eats it")
	_check(_homer() == plain + 1, "a homer pays one extra run")
	_check(not pw.fed, "used up with the at-bat")
	_up([1, -1, -1])
	m._use_power(hr)
	_check(_homer() == plain + 2, "man on: both of them and the extra one")
	_check(m.state.stars[0] == stars, "costs no star")

	# it lasts through strikes, balls and fouls, not past the at-bat
	_up()
	m._use_power(hr)
	m._strike("test")
	m._begin_pitch()
	m._ball()
	m._begin_pitch()
	m._foul_ball()
	m._begin_pitch()
	_check(pw.fed and m.batter_fig.skeleton.has_node("Frosting"), "still fed, frosting still on his face")
	m._strike("test")
	_check(not pw.fed, "a strikeout ends it")
	_up()
	m._use_power(hr)
	for i in 4:
		m._ball()
	_check(not pw.fed, "a walk ends it")

	# not once the pitcher has started, not while loading up, not for anyone else
	_up()
	m._start_windup("control")
	m._use_power(hr)
	_check(not pw.fed, "too late in the windup")
	_up()
	m.charging = true
	_check(not pw.activate(m), "not while charging a swing")
	m.charging = false
	m.state.batter_idx[0] = 1
	m._begin_pitch()
	_check(not pw.activate(m), "not when somebody else is batting")

	# strolls to first, then runs like normal
	_up()
	_hit(20.0, -5.0)
	var r: Runner = m.runners[-1]
	var normal := r.current_speed()
	_check(r.is_batter and r.run_clip() == "sprint", "no donut: runs it out")
	m._batter_done()
	_up()
	m._use_power(hr)
	_hit(20.0, -5.0)
	r = m.runners[-1]
	_check(is_equal_approx(r.current_speed(), normal * DonutPower.STROLL_SPEED), "donut: strolls")
	_check(r.figure.skeleton.has_node("Frosting"), "frosting on the runner too")
	m._move_runner(r, 1.0 / 60.0)
	_check(r.figure.current == "stroll", "and looks it")
	r.base_from = 1
	r.heading = 2
	_check(is_equal_approx(r.current_speed(), normal) and r.run_clip() == "sprint", "past first he runs")
	m._batter_done()
