extends SceneTree
## Pierrot's heartbreak: hits make him sadder and his pitches bend more, up to
## a cap; errors and force outs don't count; a strikeout starts him over.
##   godot --headless --fixed-fps 60 -s tests/heartbreak_test.gd

var m: MatchController
var pw: Heartbreak
var fails := 0
var frames := 0


func _initialize() -> void:
	var ids: Array = [&"pierrot", &"seamus", &"wilbur", &"stilts", &"grok", &"goose", &"barge", &"ghost", &"sterling"]
	var spots := {"P": 0, "SS": 1, "C": 2, "1B": 3, "2B": 4, "3B": 5, "LF": 6, "CF": 7, "RF": 8}
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, ids, spots)
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11, home.ids())
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	_run()
	print("heartbreak_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


## A ball in play with nobody on; returns the batter as a runner.
func _in_play() -> Runner:
	m.state.outs = 0
	m.state.bases = [-1, -1, -1]
	m._begin_pitch()
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 20.0, "launch": 15.0, "spray": -10.0, "quality": 0.5})
	for r in m.runners:
		if r.is_batter:
			return r
	return null


func _single() -> void:
	var r := _in_play()
	r.base_from = 1
	m._end_play(false)


func _pitch(kind := "control") -> Dictionary:
	m._begin_pitch()
	m._start_windup(kind, 1.0)
	return m.pitch


func _run() -> void:
	m._start_half_inning()
	pw = m.power_of(m.pitcher().character) as Heartbreak
	_check(pw != null and m.pitcher().character.id == &"pierrot", "Pierrot pitches and has the power")
	var plain := _pitch()
	_check(not plain.has("bow"), "no hits yet: an ordinary pitch")
	_single()
	_check(pw.sadness == 1, "a single makes him sadder")
	var sad := _pitch()
	_check(sad.break_accel > plain.break_accel and absf(sad.bow) > 0.0, "and his pitches bend more")
	_check(signf(_pitch().bow) == -signf(sad.bow), "swinging out the other way each time")

	m.pitch = sad
	m.aim = Vector2(0.1, 0.8)
	m.break_off = Vector2.ZERO
	m.pitch_start = Vector3(0, 1.4, -14)
	_check(m._pitch_position(sad.duration).distance_to(Vector3(0.1, 0.8, 0)) < 0.001, "a bowed pitch still crosses where it was aimed")
	var mid: Vector3 = m._pitch_position(sad.duration * 0.5)
	_check(absf(mid.x - 0.05 - sad.bow) < 0.001, "and is out by the bow halfway there")

	var r := _in_play()
	m._make_out(r, "out", true)
	m._end_play(false)
	_check(pw.sadness == 1, "an out is no hit")
	r = _in_play()
	m.clean_hit = false   # what an error or a force out elsewhere does
	r.base_from = 1
	m._end_play(false)
	_check(pw.sadness == 1, "neither is reaching on an error or a fielder's choice")
	r = _in_play()
	var lead := m._spawn_runner(3, 1)
	lead.forced = true
	r.base_from = 1
	m._make_out(lead, "FORCE OUT!", true)
	m._end_play(false)
	_check(pw.sadness == 1, "a real force out is a fielder's choice")
	m.state.outs = 0
	m._begin_pitch()
	m._ball()
	_check(pw.sadness == 1, "a ball changes nothing")

	_in_play()
	m._home_run()
	_check(pw.sadness == 2, "a homer counts once")
	_in_play()
	m._ground_rule_double()
	_check(pw.sadness == 3, "so does a ground rule double")
	for i in 6:
		_single()
	_check(pw.sadness == Heartbreak.MAX_SADNESS, "he can only get so sad")
	var worst := _pitch()
	_check(worst.break_accel <= plain.break_accel * 1.51 and absf(worst.bow) <= 0.41, "so the bend is capped")
	_check(SadMood.of(m.pitcher().figure).amount == 1.0, "he looks it")

	m._start_half_inning()   # new figures, same game
	_check(pw.sadness == Heartbreak.MAX_SADNESS and SadMood.of(m.pitcher().figure).amount == 1.0, "still sad next inning")

	m._begin_pitch()
	m.state.strikes = 1
	m._strike("STRIKE")
	_check(pw.sadness == Heartbreak.MAX_SADNESS, "strike two doesn't help")
	m._strike("STRIKE")
	_check(pw.sadness == 0 and SadMood.of(m.pitcher().figure).amount == 0.0, "a strikeout cheers him up")
	_check(not _pitch().has("bow"), "and his pitches are ordinary again")
	_single()
	_in_play()
	m.play_was_bunt = true
	m.state.strikes = 2
	m._foul_ball()
	_check(pw.sadness == 0, "a foul bunt on strike two is a strikeout too")
