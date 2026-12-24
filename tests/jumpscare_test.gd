extends SceneTree
## The Entity's jumpscare: who he appears behind, when he can't, what it costs.
##   godot --headless --fixed-fps 60 -s tests/jumpscare_test.gd

const DT := 1.0 / 60.0
var m: MatchController
var fails := 0
var frames := 0
var e: Fielder
var cut_ticks := -1
var frozen_at := Vector3.ZERO


func _initialize() -> void:
	var ids: Array[StringName] = [&"entity", &"seamus", &"wilbur", &"stilts", &"grok", &"goose", &"barge", &"ghost", &"pierrot"]
	var spots := {"SS": 0, "P": 1, "C": 2, "1B": 3, "2B": 4, "3B": 5, "LF": 6, "CF": 7, "RF": 8}
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, ids, spots)
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11, ids)
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _physics_process(_dt: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	if frames == 5:
		_rules()
		_start_cut()
		return false
	return _watch_cut()


func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", what, detail])
	if not ok:
		fails += 1


## A play with the Entity holding the ball at short. `on` = bases occupied,
## then every runner is put `along` (0..1) of the way from `from` to `to`.
func _play(on: Array, runners: Dictionary, stars := 3) -> void:
	for c in m.get_children():
		if c is JumpscareCut:
			m.process_mode = Node.PROCESS_MODE_INHERIT
			m.remove_child(c)
			c.queue_free()
	m.state.bases = [1 if 1 in on else -1, 2 if 2 in on else -1, 3 if 3 in on else -1]
	m.state.outs = 0
	m.state.stars = [3, stars]
	m._begin_pitch()
	m.play_was_bunt = false
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 15.0, "launch": -5.0, "spray": -20.0, "quality": 0.5})
	m.ball_touched = true
	m.ball.has_bounced = true
	e = m.fielder_by_pos["SS"]
	m._on_catch(e)
	for start: int in runners:
		var s: Array = runners[start]   # [from, heading, how far along]
		var r := _runner(start)
		r.base_from = mini(s[0], s[1]) if s[0] < s[1] else s[1]
		r.heading = s[1]
		r.forced = false
		r.position = m.base_pos(s[0]).lerp(m.base_pos(s[1]), s[2])


func _runner(start: int) -> Runner:
	for r in m.runners:
		if r.start_base == start:
			return r
	return null


func _tick(held := 0, stick := Vector2.ZERO) -> void:
	var f := InputFrame.new()
	f.held = held
	f.pressed = held
	f.stick = stick
	m._tick_in_play(DT, InputFrame.new(), f)


func _behind(r: Runner) -> bool:
	var ahead := m.base_pos(r.heading) - r.position
	ahead.y = 0
	var to := r.position - e.position
	to.y = 0
	return absf(to.length() - Jumpscare.GAP) < 0.05 and to.normalized().dot(ahead.normalized()) > 0.99


func _refused(what: String, was: Vector3, stars: int) -> void:
	_check(what, m._flat_dist(e.position, was) < 0.3 and m.state.stars[1] == stars and m.process_mode == Node.PROCESS_MODE_INHERIT)


func _rules() -> void:
	_play([1], {1: [1, 2, 0.5], 0: [0, 1, 0.4]})
	_check("he has the power", e.power is Jumpscare)
	_tick(InputFrame.RB)
	_check("behind the lead runner", _behind(_runner(1)))
	_check("costs one star", m.state.stars == [3, 2])
	_check("nobody is out yet", m.state.outs == 0 and m.phase == MatchController.Phase.IN_PLAY)
	_check("still holding the ball", m.holder == e and m._flat_dist(m.ball.position, e.position) < 1.5)
	_check("the match is stopped for the cut", m.process_mode == Node.PROCESS_MODE_DISABLED and m.get_children().any(func(c: Node) -> bool: return c is JumpscareCut))
	var lead := _runner(1)
	var at := lead.position
	for i in 20:
		_tick()
	_check("no tag without a move", lead.live())
	_check("the runner is frozen", lead.position == at)
	var n := 0
	while lead.live() and n < 60:
		n += 1
		var to := lead.position - e.position
		_tick(0, Vector2(to.x, -to.z).normalized())
	_check("one step and he's tagged", lead.out and n < 20, "%d ticks" % n)

	# straight away from home, the slow way for a fielder to run
	_play([2], {2: [1, 2, 0.5], 0: [0, 1, 0.05]})
	_tick(InputFrame.RB)
	n = 0
	while _runner(2).live() and n < 60:
		n += 1
		var to := _runner(2).position - e.position
		_tick(0, Vector2(to.x, -to.z).normalized())
	_check("tagged running away from home too", n < 20, "%d ticks" % n)

	_play([1], {1: [1, 2, 0.5], 0: [0, 1, 0.4]})
	_tick(InputFrame.RB)
	for i in int(Jumpscare.STARTLE / DT) + 10:
		_tick()
	_check("then he runs again", _runner(1).position.distance_to(m.base_pos(2)) < 10.0 - 0.3 and _runner(1).live())

	_play([1], {1: [2, 1, 0.5], 0: [0, 1, 0.4]})
	_tick(InputFrame.RB)
	_check("behind a runner heading back", _behind(_runner(1)))

	_play([1, 3], {3: [3, 4, 0.95], 1: [1, 2, 0.4], 0: [0, 1, 0.3]})
	_tick(InputFrame.RB)
	_check("skips a lead runner nearly home", _behind(_runner(1)))

	_play([1, 2], {2: [2, 3, 0.0], 1: [1, 2, 0.94], 0: [0, 1, 0.5]})
	_tick(InputFrame.RB)
	_check("skips runners on or nearly on a base", _behind(_runner(0)))

	_play([3], {3: [3, 4, 0.5], 0: [0, 1, 0.5]})
	_runner(3).out = true
	_tick(InputFrame.RB)
	_check("skips a runner who is out", _behind(_runner(0)))

	_play([1], {1: [1, 2, 0.5], 0: [1, 2, 0.2]})
	_tick(InputFrame.RB)
	for i in 50:
		_tick()
	_check("a runner close behind isn't sent past him", _runner(0).live() and _runner(1).live())

	_play([1], {1: [1, 2, 0.7], 0: [0, 1, 0.9]})
	_runner(0).speed = 25.0   # as quick as Sonnet, and well back
	_tick(InputFrame.RB)
	for i in 50:
		_tick()
	_check("nor is a very fast one from further back", _runner(0).live() and _runner(1).live())

	# every spot a runner can be caught at: he never lands on a bag
	m.hud.visible = false   # no need to film each one
	var worst := INF
	for leg in 4:
		for k in 41:
			for back in [false, true]:
				_play([3], {3: [leg + 1, leg, k / 40.0] if back else [leg, leg + 1, k / 40.0], 0: [0, 1, 0.0]})
				if Jumpscare.find_prey(m) == null:
					continue
				_tick(InputFrame.RB)
				for b in 4:
					worst = minf(worst, m._flat_dist(e.position, m.base_pos(b)))
	_check("no scare without a HUD (the game behind the menus)", m.process_mode == Node.PROCESS_MODE_INHERIT)
	m.hud.visible = true
	_check("never lands on a bag", worst > MatchController.BASE_TOUCH, "closest %.2f m" % worst)

	_play([], {0: [0, 1, 0.95]})
	var was := e.position
	_tick(InputFrame.RB)
	_refused("no runner to scare: nothing happens, no star", was, 3)

	_play([1], {1: [1, 2, 0.5]}, 0)
	was = e.position
	_tick(InputFrame.RB)
	_refused("no stars left", was, 0)

	_play([1], {1: [1, 2, 0.5]})
	m._throw_to(1)
	was = e.position
	_tick(InputFrame.RB)
	_refused("not while he's throwing", was, 3)

	_play([1], {1: [1, 2, 0.5]})
	m.holder = null
	e.has_ball = false
	m.ball.launch(e.position + Vector3(0, 1, -8), Vector3(0, 6, -4))
	m.controlled = e
	was = e.position
	_tick(InputFrame.RB)
	_refused("not without the ball", was, 3)

	# as the pitcher he holds the ball between plays too
	m._begin_pitch()
	m.holder = e
	_check("not before the pitch", not e.power.activate(m) and m.state.stars[1] == 3)

	# a dive catch: he's on his feet when he appears
	_play([1], {1: [1, 2, 0.5]})
	e.has_ball = false
	e.dive(Vector3.RIGHT)
	e.has_ball = true
	_tick(InputFrame.RB)
	_check("on his feet after a dive", _behind(_runner(1)) and not e.busy() and e.figure.body_tilt == Vector2.ZERO)

	# the CPU: scares, then tags him by itself
	_play([1], {1: [1, 2, 0.6], 0: [0, 1, 0.86]})
	e.position = Vector3(-14, 0, -42)
	var bot := BotInput.new(1, 7)
	bot._last_phase = m.phase
	for i in 90:
		m._tick_in_play(DT, InputFrame.new(), bot.poll(m))
		if m.phase != MatchController.Phase.IN_PLAY or _runner(1).out:
			break
	_check("the CPU uses it and makes the tag", m.state.stars[1] == 2 and _runner(1).out)


## The real thing, with the match running by itself.
func _start_cut() -> void:
	_play([1], {1: [1, 2, 0.5], 0: [0, 1, 0.4]})
	_tick(InputFrame.RB)
	frozen_at = _runner(0).position
	cut_ticks = 0


func _watch_cut() -> bool:
	cut_ticks += 1
	if cut_ticks == int(JumpscareCut.CLEAR_AT / DT):
		_check("nothing moves during the cut", _runner(0).position == frozen_at)
	if cut_ticks == int(JumpscareCut.LUNGE_AT / DT) - 6:
		_check("only static before he's there", Sfx.last_played != &"powers/scream")
	if cut_ticks == int(JumpscareCut.LUNGE_AT / DT) + 6:
		_check("then the scream", Sfx.last_played == &"powers/scream")
	if cut_ticks < int(JumpscareCut.END_AT / DT) + 12:
		return false
	_check("play goes on after it", m.process_mode == Node.PROCESS_MODE_INHERIT and _runner(0).position != frozen_at)
	_check("the picture is gone", not m.get_children().any(func(c: Node) -> bool: return c is JumpscareCut))
	print("jumpscare_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true
