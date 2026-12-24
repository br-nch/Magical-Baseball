extends SceneTree
## Headless checks for the baseball rules around balls in play and baserunning.
## godot --headless --fixed-fps 60 -s tests/rules_test.gd

var m: MatchController
var fails := 0
var frames := 0


func _initialize() -> void:
	m = _new_match()


func _new_match() -> MatchController:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, [&"sonnet"])   # Sonnet beats the usual man to any bag
	var mc := MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	mc.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(mc)
	return mc


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	if not ok:
		fails += 1


## Put runners on the given bases with `outs` and respawn them for a fresh pitch.
func _set_situation(bases: Array, outs: int, strikes := 0) -> void:
	m.state.bases = bases
	m.state.outs = outs
	m.state.strikes = strikes
	m._begin_pitch()


func _hit(speed: float, launch: float, spray: float, bunt := false) -> void:
	m.play_was_bunt = bunt
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": speed, "launch": launch, "spray": spray, "quality": 0.5})


## The shortstop goes for a ball hanging still at `offset` from his feet, with
## `button` pressed (0 = none) and the stick toward it only for a dive.
func _tries_for(offset: Vector3, button: int) -> bool:
	_set_situation([-1, -1, -1], 0)
	_hit(20.0, 15.0, -10.0)
	var f: Fielder = m.fielder_by_pos["SS"]
	f.character.glove = 5
	f.character.reach = 5
	f.character.sure_hands = 10
	m.ball_touched = true   # already touched: no error roll, no fly out
	var hang := f.position + offset
	var frame := InputFrame.new()
	for i in 40:
		m.ball.position = hang
		m.ball.vel = Vector3.ZERO
		m.controlled = f
		frame.pressed = button if i == 0 else 0
		frame.held = button
		frame.stick = Vector2(1, 0) if button == MatchController.DIVE_BUTTON else Vector2.ZERO
		m._tick_in_play(1.0 / 60.0, InputFrame.new(), frame)
		if m.holder != null:
			return m.holder == f
	return false


## Walks a runner over home plate.
func _send_home(r: Runner) -> void:
	r.base_from = 3
	r.heading = 4
	r.position = m.base_pos(4) + Vector3(-0.01, 0, 0)
	m._move_runner(r, 1.0 / 60.0)


## Two outs: the runner from third scores, then the runner who started on
## `from` is tagged between bases. Returns the runs left on the board.
func _tag_for_third_out(bases: Array, from: int) -> int:
	_set_situation(bases, 2)
	m.state.score = [0, 0]
	_hit(15.0, -5.0, 20.0)
	m.ball.has_bounced = true
	m.fair_locked = true
	var tagged: Runner
	for r in m.runners:
		if r.start_base == 3:
			_send_home(r)
		elif r.start_base == from and not r.is_batter:
			tagged = r
	tagged.position = m.base_pos(from).lerp(m.base_pos(from + 1), 0.5)
	var f: Fielder = m.fielder_by_pos["SS"]
	f.position = tagged.position + Vector3(0.3, 0, 0)
	m._on_catch(f)
	m._check_outs()
	return m.state.score[0] if tagged.out and m.state.outs == 3 else -1


func _process(_dt: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	_run()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
	return true


func _run() -> void:
	m.rng.seed = 7   # no surprise wild throws
	# infield fly: pop-up with runners on 1st and 2nd, nobody out
	_set_situation([0, 1, -1], 0)
	_hit(17.0, 72.0, 8.0)
	_check("infield fly declared", m.infield_fly, "land=%s" % m.ball.predict_landing())
	_check("infield fly: batter out", m.state.outs == 1)
	var forced := false
	for r in m.runners:
		if r.live() and r.forced:
			forced = true
	_check("infield fly: runners not forced", not forced)
	# foul takes it back
	m._foul_ball()
	_check("infield fly, foul: out taken back", m.state.outs == 0)

	# not with two outs
	_set_situation([0, 1, -1], 2)
	_hit(17.0, 72.0, 8.0)
	_check("no infield fly with two outs", not m.infield_fly)
	# not with only a runner on first
	_set_situation([0, -1, -1], 0)
	_hit(17.0, 72.0, 8.0)
	_check("no infield fly with only first occupied", not m.infield_fly)
	# not on a line drive
	_set_situation([0, 1, -1], 0)
	_hit(22.0, 15.0, 8.0)
	_check("no infield fly on a liner", not m.infield_fly)

	# foul bunt with two strikes is a strikeout
	_set_situation([-1, -1, -1], 0, 2)
	_hit(5.0, -3.0, 70.0, true)
	m._foul_ball()
	_check("two-strike foul bunt: strikeout", m.state.outs == 1 and m.state.strikes == 0)
	_set_situation([-1, -1, -1], 0, 2)
	_hit(20.0, 20.0, 70.0)
	m._foul_ball()
	_check("two-strike foul swing: still alive", m.state.outs == 0 and m.state.strikes == 2)

	# foul tips: held by the catcher it's a strike, even strike three
	_set_situation([-1, -1, -1], 0, 0)
	m._foul_tip_held()
	_check("foul tip: a strike", m.state.strikes == 1 and m.state.outs == 0)
	_set_situation([-1, -1, -1], 0, 2)
	m._foul_tip_held()
	_check("two-strike foul tip held: strikeout", m.state.outs == 1 and m.state.strikes == 0)
	_check("held tip: ball shown going to the mitt", m.ball.visible and m.tip_t == 0.0)
	_set_situation([-1, -1, -1], 0, 2)
	m._foul_tip_dropped()
	_check("two-strike foul tip dropped: just a foul", m.state.outs == 0 and m.state.strikes == 2)
	_set_situation([-1, -1, -1], 0, 1)
	m._foul_tip_dropped()
	_check("one-strike foul tip dropped: strike two", m.state.strikes == 2)

	# fielded in foul ground before it passed a base: foul
	_set_situation([-1, -1, -1], 0, 0)
	_hit(10.0, -5.0, 40.0)
	m.ball.position = Vector3(-6.0, 0.1, -3.0)
	m.ball.has_bounced = true
	m._on_catch(m.fielder_by_pos["3B"])
	_check("fielded on foul ground before the base: foul", m.phase == MatchController.Phase.PITCH_RESULT and m.state.strikes == 1)
	# fielded in fair ground in the infield: in play
	_set_situation([-1, -1, -1], 0, 0)
	_hit(10.0, -5.0, 40.0)
	m.ball.position = Vector3(-3.0, 0.1, -6.0)
	m.ball.has_bounced = true
	m._on_catch(m.fielder_by_pos["3B"])
	_check("fielded on fair ground in the infield: in play", m.phase == MatchController.Phase.IN_PLAY and m.ball_touched)
	# caught on the fly in foul ground: out
	_set_situation([-1, -1, -1], 0, 0)
	_hit(10.0, 40.0, 40.0)
	m.ball.position = Vector3(-6.0, 1.2, -3.0)
	m._on_catch(m.fielder_by_pos["3B"])
	_check("foul fly caught: out", m.state.outs == 1)
	# bobbled on foul ground before it passed a base: foul, not a live ball
	var bobbled := false
	for i in 400:
		_set_situation([-1, -1, -1], 0, 0)
		_hit(25.0, -5.0, 40.0)
		m.ball.position = Vector3(-6.0, 0.1, -3.0)
		m.ball.has_bounced = true
		if m._rolls_error(m.fielder_by_pos["3B"], 1.0):
			bobbled = true
			break
	_check("bobbled on foul ground: foul", bobbled and m.phase == MatchController.Phase.PITCH_RESULT and not m.ball_touched)

	# runs on the third out: none on a caught fly, even with the batter already past first
	_set_situation([-1, -1, 2], 2)
	m.state.score = [0, 0]
	_hit(25.0, 60.0, 0.0)
	for r in m.runners:
		if r.is_batter:
			r.base_from = 1
			r.heading = 1
			r.position = m.base_pos(1)
		else:
			_send_home(r)
	_check("run is on the board before the catch", m.state.score[0] == 1)
	m._on_catch(m.fielder_by_pos["CF"])
	_check("caught fly for the third out: no run", m.state.outs == 3 and m.state.score[0] == 0, str(m.state.score))
	# none when a forced runner is tagged for the third out
	_check("forced runner tagged for the third out: no run", _tag_for_third_out([0, -1, 2], 1) == 0)
	# but it stands when the tagged runner wasn't forced
	_check("unforced runner tagged for the third out: run counts", _tag_for_third_out([-1, 1, 2], 2) == 1)

	# a throw button close to the bag: he steps on it himself
	for dist in [1.3, 2.0, 2.4]:
		_set_situation([-1, -1, -1], 0)
		_hit(15.0, -5.0, 30.0)
		m.ball.has_bounced = true
		m.fair_locked = true
		var near_bag: Fielder = m.fielder_by_pos["1B"]
		near_bag.position = m.base_pos(1) + Vector3(-0.3, 0, -1).normalized() * dist
		m._on_catch(near_bag)
		m.transfer_time = 0.0
		var press := InputFrame.new()
		press.held = InputFrame.B
		press.pressed = InputFrame.B
		for i in 120:
			if m.phase != MatchController.Phase.IN_PLAY or m.state.outs > 0:
				break
			m._tick_in_play(1.0 / 60.0, InputFrame.new(), press)
			press.pressed = 0
		_check("throw to first from %.1f m: he runs it to the bag" % dist, m.state.outs == 1)

	# the CPU's throw: the lead runner if he can be had, else one who can
	_set_situation([0, 1, -1], 0)
	_hit(15.0, -5.0, 10.0)
	m.ball.has_bounced = true
	m.fair_locked = true
	m._on_catch(m.fielder_by_pos["SS"])
	_check("CPU goes for the lead runner it can get", m.best_throw_base() == 3, str(m.best_throw_base()))
	for r in m.runners:
		if r.heading >= 2:
			r.position = m.base_pos(r.start_base).lerp(m.base_pos(r.heading), 0.95)
	_check("CPU takes the out at first when the others are nearly in", m.best_throw_base() == 1, str(m.best_throw_base()))

	# runner passing the runner ahead is out
	_set_situation([0, -1, -1], 0)
	_hit(15.0, -5.0, -10.0)
	var lead: Runner
	var trail: Runner
	for r in m.runners:
		if r.is_batter:
			trail = r
		else:
			lead = r
	lead.base_from = 1
	lead.heading = 2
	lead.position = m.base_pos(1).lerp(m.base_pos(2), 0.1)
	trail.base_from = 1
	trail.heading = 2
	trail.position = m.base_pos(1).lerp(m.base_pos(2), 0.3)
	m._check_passing()
	_check("passing runner is out", trail.out and not lead.out)

	# fair batted ball hits a runner off the base
	_set_situation([0, -1, -1], 0)
	_hit(15.0, -5.0, 20.0)
	var on_first: Runner
	for r in m.runners:
		if not r.is_batter:
			on_first = r
	on_first.position = m.base_pos(1).lerp(m.base_pos(2), 0.2)
	m.ball.position = Vector3(on_first.position.x, 0.3, on_first.position.z)
	var hit := m._check_runner_hit()
	_check("runner hit by batted ball is out", hit and on_first.out and m.state.outs == 1)
	_check("batter awarded first", m.state.bases[0] != -1 and m.state.bases[1] == -1, str(m.state.bases))

	# walk-off single with the bases loaded: only the winning run counts
	m.state.top = false
	m.state.inning = m.state.innings_total
	m.state.score = [3, 5]
	m.last_play_hr = false
	m._after_play()
	_check("walk-off: only the winning run counts", m.state.score[1] == 4, str(m.state.score))

	# a throw that leaves the field of play: two bases for everybody
	m.state.top = true
	m.state.score = [0, 0]
	_set_situation([0, -1, -1], 0)
	_hit(15.0, -5.0, 20.0)
	var f1: Fielder = m.fielder_by_pos["1B"]
	m.ball.has_bounced = true   # fielded on a hop, not a catch
	m.fair_locked = true
	m._on_catch(f1)
	m.transfer_time = 0.0
	m.coverage = m._compute_coverage()
	m._throw_to(2)
	m._tick_pending_throw(1.0)
	m.ball.position = Vector3(45, 0.12, 10)   # into the right-side yards
	m.ball.on_ground = true
	m.ball.has_bounced = true
	var gone := m._check_out_of_play()
	_check("thrown ball out of play ends the play", gone and m.phase == MatchController.Phase.PLAY_OVER)
	_check("two bases each: runners on 2nd and 3rd", m.state.bases[1] != -1 and m.state.bases[2] != -1 and m.state.bases[0] == -1, str(m.state.bases))

	# a batted ball that bounces fair and out of play is a ground rule double
	_set_situation([-1, -1, -1], 0)
	_hit(15.0, 10.0, 40.0)
	m.ball.position = Vector3(45, 0.12, 10)
	m.ball.has_bounced = true
	m.fair_locked = true
	m._check_out_of_play()
	_check("fair ball out of play: ground rule double", m.state.bases[1] != -1, str(m.state.bases))

	# nobody covering first: the first baseman carries it there himself
	_set_situation([-1, -1, -1], 0)
	_hit(15.0, -5.0, 30.0)
	f1 = m.fielder_by_pos["1B"]
	f1.position = m.base_pos(1) + Vector3(-5, 0, -3)
	m._on_catch(f1)
	m.coverage = m._compute_coverage()
	(m.fielder_by_pos["P"] as Fielder).position = m.stage.mound_position()
	_check("first baseman runs it to the bag instead of throwing", m._should_run_it(1))

	# a throw goes to the man closest to covering, led toward the bag
	_set_situation([-1, -1, -1], 0)
	_hit(15.0, -5.0, -20.0)
	m.ball.has_bounced = true
	var ss: Fielder = m.fielder_by_pos["SS"]
	m._on_catch(ss)
	f1 = m.fielder_by_pos["1B"]
	f1.position = m.base_pos(1) + Vector3(-6, 0, -4)   # pulled off the bag
	m._throw_to(1)
	m._tick_pending_throw(1.0)   # the ball leaves the hand at the release
	_check("throw goes to the closest cover man", m.throw_receiver == f1, m.throw_receiver.pos_name)

	# while a throw is in the air nobody is controlled; the receiver takes it himself
	var no_control_in_flight := true
	var ticks := 0
	while m.holder == null and m.phase == MatchController.Phase.IN_PLAY and ticks < 240:
		m._physics_process(1.0 / 60.0)
		if m.holder == null and m.controlled != null:
			no_control_in_flight = false
		ticks += 1
	_check("no fielder under your control while the throw is in the air", no_control_in_flight)
	_check("receiver catches the throw on his own", m.holder == f1, "holder=%s after %d ticks" % [m.holder.pos_name if m.holder else "none", ticks])
	_check("you get the receiver once he has it", m.controlled == f1)

	# holding X: runners keep going base to base; B sends them back
	_set_situation([-1, -1, -1], 0)
	_hit(20.0, 12.0, -30.0)
	var batter_r: Runner
	for r in m.runners:
		if r.is_batter:
			batter_r = r
	var go := InputFrame.new()
	go.held = InputFrame.X
	go.pressed = InputFrame.X
	m.hold_go = false
	m._tick_in_play(1.0 / 60.0, go, InputFrame.new())
	go.pressed = 0
	for i in 600:
		if batter_r.base_from >= 2 or m.phase != MatchController.Phase.IN_PLAY:
			break
		m._tick_in_play(1.0 / 60.0, go, InputFrame.new())
	_check("holding X: batter keeps going past first", batter_r.base_from >= 2 or batter_r.heading >= 2, "base %d heading %d" % [batter_r.base_from, batter_r.heading])
	var back := InputFrame.new()
	back.held = InputFrame.X | InputFrame.B
	back.pressed = InputFrame.B
	m._tick_in_play(1.0 / 60.0, back, InputFrame.new())
	back.pressed = 0
	m._tick_in_play(1.0 / 60.0, back, InputFrame.new())
	_check("B cancels the held go-ahead", not m.hold_go and batter_r.heading == batter_r.base_from)

	# an ordinary shortstop for these: the roster is random, and some powers change the dive or the reach
	var imp: Fielder = m.fielder_by_pos["SS"]
	imp.character = CharacterDB.instance(&"seamus")
	imp.power = null
	imp.dive_move = DiveMove.new()
	# dive: takes a low ball he can't reach standing, then he's down a moment
	_check("standing: ball 2 m away is out of reach", not _tries_for(Vector3(2.0, 0.5, 0), 0))
	_check("dive reaches it", _tries_for(Vector3(2.0, 0.5, 0), MatchController.DIVE_BUTTON))
	var diver := m.holder
	_check("after a dive he gets up before he can throw", diver != null and diver.diving() and m.transfer_time > 0.4, "%.2f" % m.transfer_time)
	_check("dive doesn't take a high ball", not _tries_for(Vector3(2.0, 1.9, 0), MatchController.DIVE_BUTTON))
	# Gremlin's dive button is his tongue: longer, but thin, and quick to throw from
	var plain := imp.dive_move
	imp.dive_move = AbilityDB.create_power(CharacterDB.instance(&"gremlin").power_id).dive_move()
	_check("Gremlin's dive is his tongue", imp.dive_move is TongueMove and CharacterDB.instance(&"gremlin").pull_catch_range == 0.0)
	_check("tongue reaches 4 m", _tries_for(Vector3(4.0, 0.5, 0), MatchController.DIVE_BUTTON))
	_check("no extra wait to throw after the tongue", m.transfer_time <= 0.4, "%.2f" % m.transfer_time)
	m._tick_in_play(1.0 / 60.0, InputFrame.new(), InputFrame.new())
	_check("free to run once the tongue has it", not imp.busy())
	_check("a badly aimed tongue misses", not _tries_for(Vector3(3.0, 0.5, 1.2), MatchController.DIVE_BUTTON))
	_check("the tongue only goes out on the button", not _tries_for(Vector3(2.3, 0.5, 0), 0))
	imp.dive(Vector3.RIGHT)
	var stood := imp.position
	for i in 24:
		imp.tick_move(1.0 / 60.0)
	_check("a miss leaves him stuck while it reels in", imp.busy() and not imp.going_for_it() and imp.position.distance_to(stood) < 0.5)
	imp.dive_move = plain
	# jump: takes a ball over his head
	_check("standing: ball over his head is out of reach", not _tries_for(Vector3(0, 2.7, 0), 0))
	_check("jump reaches it", _tries_for(Vector3(0, 2.7, 0), MatchController.JUMP_BUTTON))
	var jumper := m.holder
	for i in 90:
		if jumper and jumper.busy():
			jumper.tick_move(1.0 / 60.0)
	_check("jumper lands", jumper != null and not jumper.busy() and jumper.air == 0.0)

	# fielders stay out of the yards beyond the foul boundary
	var p := m.stage.clamp_in_play(Vector3(-40, 0, -5))
	_check("fielder clamped inside the foul boundary", Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), m.stage.play_area), str(p))
	var q := m.stage.clamp_in_play(Vector3(5, 0, -20))
	_check("fielder in fair ground untouched", q.is_equal_approx(Vector3(5, 0, -20)))
