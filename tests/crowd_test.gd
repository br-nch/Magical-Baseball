extends SceneTree
## What the crowd makes of a game: the right noise for each moment, the
## biggest one when several come at once, and restless when it's tense. Run:
##   godot --headless --fixed-fps 60 -s tests/crowd_test.gd

var m: MatchController
var fails := 0


func _initialize() -> void:
	m = _new_match(true)
	_run()


func _new_match(audible: bool) -> MatchController:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22)
	var mc := MatchController.new()
	mc.audible = audible
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	mc.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(mc)
	return mc


func _run() -> void:
	await physics_frame
	for n: Array in Crowd.NOISES.values():
		_check("there is a %s sound" % n[0], Sfx.stream(n[0]) != null)
	var loops := m.get_children().filter(func(n: Node) -> bool:
		return n is AudioStreamPlayer and n.stream is AudioStreamOggVorbis and n.stream.loop)
	_check("the murmur and the restless murmur both loop", loops.size() == 2)
	_check("on the crowd's own volume", loops.all(func(p: AudioStreamPlayer) -> bool: return p.bus == Sfx.CROWD))

	await _expect("play ball", &"cheer", func() -> void: pass)
	await _expect("strike three", &"big_cheer", func() -> void:
		_situation([-1, -1, -1], 0, 2)
		m._strike("test"))
	await _expect("ball four", &"clap", func() -> void:
		_situation([-1, -1, -1], 0, 0)
		m.state.balls = 3
		m._ball())
	await _expect("ball four with the bases full", &"big_cheer", func() -> void:
		_situation([0, 1, 2], 0, 0)
		m.state.balls = 3
		m._ball())
	await _expect("ball one: nothing", &"", func() -> void:
		_situation([-1, -1, -1], 0, 0)
		m._ball())
	await _expect("an error", &"gasp", func() -> void:
		_situation([-1, -1, -1], 0, 0)
		m.crowd.react(&"gasp"))
	await _expect("over the fence", &"roar", func() -> void:
		_situation([-1, -1, 3], 0, 0)
		_hit(45.0, 35.0, 0.0)
		m._home_run())
	await _expect("an out and a run at once: the run", &"big_cheer", func() -> void:
		_situation([-1, -1, -1], 0, 0)
		m.crowd.react(&"cheer", 0)
		m.crowd.react(&"big_cheer", 1)
		m.crowd.react(&"clap", 1))

	# deep drives get a rise out of them, pop-ups don't
	_situation([-1, -1, -1], 0, 0)
	m.crowd._made_ago = INF   # not still cheering the last one
	_hit(27.0, 38.0, 0.0)
	m.crowd.last_noise = &""
	await _frames(50)
	_check("a deep drive gets an ooh", m.crowd.last_noise == &"ooh", "%s depth %.2f" % [m.crowd.last_noise, m.crowd._depth])
	_check("and they're on their feet", m.crowd.heat > 0.7, "%.2f" % m.crowd.heat)
	_situation([-1, -1, -1], 0, 0)
	_hit(15.0, 60.0, 0.0)
	m.crowd.last_noise = &""
	await _frames(40)
	_check("a pop-up doesn't", m.crowd.last_noise == &"")

	# a runner touching first under a high fly isn't a hit until it drops
	var br := m.runners[0]
	m.crowd.runner_safe(br, 1)
	await _frames(15)
	_check("no cheer for a hit that could still be caught", m.crowd.last_noise == &"")
	m.ball.has_bounced = true
	await _frames(15)
	_check("but there is when it drops", m.crowd.last_noise == &"cheer", "%s" % m.crowd.last_noise)

	var calm := GameState.new()
	var tight := GameState.new()
	tight.inning = 3
	tight.outs = 2
	tight.strikes = 2
	tight.balls = 3
	tight.bases = [0, 1, 2]
	_check("quiet to start with, restless in the last inning with the bases full",
			Crowd.tension(calm) == 0.0 and Crowd.tension(tight) > 0.8)

	var quiet := _new_match(false)
	quiet.crowd.react(&"roar", 1)
	Sfx.last_played = &""
	m.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(30)
	_check("nobody behind the menu", Sfx.last_played == &"" and quiet.crowd._murmur == null)
	print("crowd_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


func _situation(bases: Array, outs: int, strikes: int) -> void:
	m.state.bases = bases
	m.state.outs = outs
	m.state.strikes = strikes
	m.state.balls = 0
	m._begin_pitch()


func _hit(speed: float, launch: float, spray: float) -> void:
	m.play_was_bunt = false
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": speed, "launch": launch, "spray": spray, "quality": 0.5})


func _expect(what: String, noise: StringName, happen: Callable) -> void:
	m.crowd._made_ago = INF
	m.crowd.last_noise = &""
	happen.call()
	await _frames(15)
	_check(what, m.crowd.last_noise == noise, "%s" % m.crowd.last_noise)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", what, detail])
	if not ok:
		fails += 1
