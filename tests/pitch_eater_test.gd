extends SceneTree
## Blobber eating pitches, played through the real pitch loop. Run:
##   godot --headless --fixed-fps 60 -s tests/pitch_eater_test.gd

## Presses the buttons it is told to, once.
class Pad extends InputSource:
	var press := 0
	var hold := 0

	func poll(_m) -> InputFrame:
		var f := InputFrame.new()
		var now := press | hold
		press = 0
		return finish(f, now)


var m: MatchController
var pads := [Pad.new(), Pad.new()]
var pw: PitchEater
var fails := 1   # taken back at the end of _run, so a script error can't pass
const DT := 1.0 / 60.0


func _initialize() -> void:
	var ids: Array[StringName] = [&"blobber", &"stilts", &"gremlin", &"sonnet", &"seamus", &"occasius", &"ghost", &"grok", &"wilbur"]
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, ids)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, away.ids())
	m = MatchController.new()
	var sources: Array[InputSource] = [pads[0], pads[1]]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)
	m.set_physics_process(false)   # ticked by hand below


func _process(_dt: float) -> bool:
	_run()
	print("pitch_eater_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _tick_until(done: Callable, limit := 600) -> bool:
	for i in limit:
		if done.call():
			return true
		m._physics_process(DT)
	return false


func _in(p: MatchController.Phase) -> bool:
	return m.phase == p


## One pitch at `target` that Blobber answers with `press` partway in.
func _pitch(target: Vector2, press: int, hold := 0) -> void:
	_tick_until(func() -> bool: return _in(MatchController.Phase.PRE_PITCH) and m.phase_time > 0.5)
	pads[1].press = InputFrame.A
	_tick_until(func() -> bool: return _in(MatchController.Phase.PITCH_FLIGHT))
	m.aim = target
	pads[0].hold = hold
	_tick_until(func() -> bool: return m.pitch_t > float(m.pitch.duration) * 0.4)
	pads[0].press = press
	_tick_until(func() -> bool: return not _in(MatchController.Phase.PITCH_FLIGHT))
	pads[0].hold = 0


func _run() -> void:
	m._begin_pitch()
	pw = m.power_of(m.batter_char()) as PitchEater
	_check(pw != null, "Blobber has his power")
	var zone0 := m.zone_max.y - m.zone_min.y
	var reach0 := m.swing_reach()
	var bunt0 := m.bunt_reach()
	_check(is_equal_approx(absf(m.batter_fig.position.x), MatchController.BATTER_X), "starts in the usual spot")

	# way outside: a ball if he let it go, a strike because he ate it
	var wide := Vector2(1.5, m.zone_max.y + 0.8)
	_pitch(wide, 0)
	_check(m.state.balls == 1 and m.state.strikes == 0 and pw.meals == 0, "left alone it's a ball")
	_pitch(wide, InputFrame.RB)
	_check(m.state.balls == 1 and m.state.strikes == 1 and pw.meals == 1, "eaten it's a strike and a meal")
	_tick_until(func() -> bool: return _in(MatchController.Phase.PRE_PITCH))
	var zone1 := m.zone_max.y - m.zone_min.y
	_check(zone1 > zone0 * 1.2, "zone grew (%.2f to %.2f)" % [zone0, zone1])
	_check(m.swing_reach() / reach0 > zone1 / zone0, "swing reach grew faster")
	_check(m.bunt_reach() / bunt0 > zone1 / zone0, "bunt reach grew faster")

	# before the pitch he can change his mind
	pads[0].press = InputFrame.RB
	m._physics_process(DT)
	_check(pw.takes_pitch(), "RB before the pitch")
	m._physics_process(DT)
	pads[0].press = InputFrame.RB
	m._physics_process(DT)
	_check(not pw.takes_pitch(), "RB again takes it back")

	# a swing already under way can't turn into a meal, nor a meal into a swing
	_pitch(m.zone_center(), InputFrame.RB | InputFrame.A)
	_check(m.swing_time < 0.0 and m.state.strikes == 2 and pw.meals == 2, "eating wins over swinging")

	# strike three: out, next batter up, still bigger
	_pitch(m.zone_center(), InputFrame.RB, InputFrame.B)
	_check(m.state.outs == 1 and m.state.strikes == 0 and m.state.batter_idx[0] == 1, "eating with two strikes is an out")
	_check(pw.meals == 3, "but he still grows")

	# the same body in the field, and later on the bases
	m.state.top = false
	m._start_half_inning()
	var f: Fielder = null
	for g in m.fielders:
		if g.character == pw.owner_character:
			f = g
	_check(is_equal_approx(f.figure.model.scale.x, pw.body_size()), "still big in the field")
	var speed := f.run_speed()
	pw.meals = 0
	_check(is_equal_approx(f.run_speed(), speed), "size doesn't change his speed")
	pw.meals = 50
	_check(is_equal_approx(pw.body_size(), PitchEater.MAX_SIZE), "there's a biggest size")
	m.state.top = true
	m._start_half_inning()
	m.state.batter_idx[0] = 0
	m.state.reset_count()
	m._begin_pitch()
	_check(absf(m.batter_fig.position.x) > MatchController.BATTER_X + 1.0, "a huge one stands off the plate (%.2f)" % m.batter_fig.position.x)
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 20.0, "launch": -5.0, "spray": 0.0, "quality": 0.5})
	var r: Runner = m.runners[-1]
	_check(absf(r.position.x) <= MatchController.BATTER_X and r.figure.body_size() == PitchEater.MAX_SIZE, "runs from the usual spot at full size")
	fails -= 1
