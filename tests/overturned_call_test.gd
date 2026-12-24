extends SceneTree
## Grok's overturned call: what it does to the count, when it can be used,
## when it's wasted, and that nothing on screen gives it away. Run:
##   godot --headless --fixed-fps 60 -s tests/overturned_call_test.gd

## Counts the private buzzes.
class TestInput extends InputSource:
	var nudges := 0
	func nudge() -> void: nudges += 1

const DT := 1.0 / 60.0

var m: MatchController
var pad := TestInput.new()
var grok: CharacterData
var fails := 0


func _initialize() -> void:
	var ids: Array[StringName] = [&"grok", &"seamus", &"goose", &"gremlin", &"stilts", &"wilbur", &"barge", &"ghost", &"sonnet"]
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, ids)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, away.ids())
	m = MatchController.new()
	var sources: Array[InputSource] = [pad, InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	_run()
	print("overturned_call_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


## Grok up with this count and her power fresh.
func _at_bat(balls: int, strikes: int, fresh := true) -> void:
	if fresh:
		m._powers.erase(grok)
	m.state.batter_idx[0] = m.teams[0].lineup.find(grok)
	m.state.balls = balls
	m.state.strikes = strikes
	m.state.outs = 0
	m.state.bases = [-1, -1, -1]
	m._begin_pitch()


## Throws one: over the middle or well outside. Returns the review, if any.
func _pitch(strike: bool, swing := false, bunt := false) -> CallReview:
	m._start_windup("control")
	m._release_pitch()
	m.aim = m.zone_center() if strike else m.zone_center() + Vector2(1.0, 0)
	m.pitch_t = m.pitch.duration
	m.plate_pos = Vector3(m.aim.x, m.aim.y, 0)
	m.cursor = m.zone_center() + Vector2(0, 5.0)   # nowhere near it
	m.bunting = bunt
	m.swing_time = 0.1 if swing else -1.0
	m._resolve_pitch()
	for n in m.get_children():
		if n is CallReview and not n.is_queued_for_deletion():
			return n
	return null


func _finish(r: CallReview) -> void:
	var guard := 0
	while not r.is_queued_for_deletion() and guard < 1000:
		m._physics_process(DT)
		r._physics_process(DT)
		guard += 1
	_check(guard < 1000, "the review ends")


func _run() -> void:
	m._start_half_inning()
	grok = CharacterDB.instance(&"grok")
	for c in m.teams[0].lineup:
		if c.id == &"grok":
			grok = c

	# a strike becomes a ball, on the board only once she has answered
	_at_bat(1, 1)
	m.hud.flash("", Color.WHITE, 0.0)
	m._use_power(grok)
	var pw := m.power_of(grok) as OverturnedCall
	_check(pw != null and pw.flips_call(), "armed before the pitch")
	_check(m.hud.center_label.text == "", "nothing on screen when it's armed")
	_check(pad.nudges == 1, "the batter feels it")
	m._use_power(grok)
	_check(pad.nudges == 1 and m.hud.center_label.text == "", "a second press does and says nothing")
	var r := _pitch(true)
	_check(r != null, "the review plays")
	_check(m.state.balls == 1 and m.state.strikes == 1, "no call before the answer")
	_check(m.hud.center_label.text == "", "the ordinary call isn't shown")
	_finish(r)
	_check(m.state.balls == 2 and m.state.strikes == 1, "strike -> ball (%d-%d)" % [m.state.balls, m.state.strikes])
	_check(not pw.flips_call(), "only that pitch")
	_check(m.camera.mode == BroadcastCamera.Mode.PITCH, "back to the plate")
	_check(m.pitch_mark.visible, "the dot shows where it crossed")
	for i in 90:
		m._physics_process(DT)
	_check(m.phase == MatchController.Phase.PRE_PITCH, "the game goes on")

	# as often as she likes, but it has to be called for every pitch
	_at_bat(0, 0, false)
	_check(_pitch(true) == null and m.state.strikes == 1, "an ordinary strike when she doesn't call it")
	for i in 3:
		_at_bat(0, 0, false)
		m._use_power(grok)
		_check(pw.flips_call() and pad.nudges == 2 + i, "works again (%d)" % i)
		_finish(_pitch(true))
		_check(m.state.balls == 1 and m.state.strikes == 0, "and turns the call again (%d)" % i)
	_at_bat(0, 0, false)
	m._use_power(grok)
	m._begin_pitch()
	_check(not pw.flips_call(), "a call that never got its pitch doesn't carry over")

	# the backfire, and the counts that end the at-bat
	_at_bat(0, 0)
	m._use_power(grok)
	_finish(_pitch(false))
	_check(m.state.balls == 0 and m.state.strikes == 1, "ball -> strike")
	_at_bat(3, 2)
	m._use_power(grok)
	_finish(_pitch(true))
	_check(m.state.bases[0] == m.teams[0].lineup.find(grok) and m.state.outs == 0, "strike three -> walk")
	_check(m.state.balls == 0 and m.state.strikes == 0, "count reset after the walk")
	_at_bat(3, 2)
	m._use_power(grok)
	_finish(_pitch(false))
	_check(m.state.outs == 1 and m.state.bases[0] == -1, "ball four -> strikeout")
	_check(CallReview.ruling(true, 3, 0) == "WALK" and CallReview.ruling(true, 2, 2) == "BALL"
		and CallReview.ruling(false, 3, 2) == "OUT" and CallReview.ruling(false, 3, 1) == "STRIKE", "the stamp matches")

	# swinging or bunting wastes it
	for bunt in [false, true]:
		_at_bat(0, 0)
		m._use_power(grok)
		_check(_pitch(true, not bunt, bunt) == null and m.state.strikes == 1, "a miss is a strike (bunt %s)" % bunt)
		pw = m.power_of(grok)
		_check(not pw.flips_call(), "and it is wasted")
		_at_bat(0, 0, false)
		_check(_pitch(true) == null, "the next pitch is called as usual")

	# timing: fine in the windup, too late once it's thrown
	_at_bat(0, 0)
	m._start_windup("control")
	m._use_power(grok)
	_check(m.power_of(grok).flips_call(), "allowed in the windup")
	_at_bat(0, 0)
	m._start_windup("control")
	m._release_pitch()
	m._use_power(grok)
	_check(not m.power_of(grok).flips_call(), "not once it's in the air")

	# only while she's the one batting
	_at_bat(0, 0)
	m.state.batter_idx[0] = (m.teams[0].lineup.find(grok) + 1) % 9
	m._begin_pitch()
	m._use_power(grok)
	_check(not m.power_of(grok).flips_call(), "not when somebody else bats")
	_check(_pitch(true) == null, "other batters get ordinary calls")
