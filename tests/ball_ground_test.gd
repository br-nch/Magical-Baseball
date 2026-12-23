extends SceneTree
## Headless checks that the ball stays above the ground you can see (pitches
## steered into the dirt, hits over the mound and the hill) and that it spins.
## godot --headless --fixed-fps 60 -s tests/ball_ground_test.gd

const DT := 1.0 / 60.0

var m: MatchController
var fails := 0
var frames := 0


func _initialize() -> void:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22)
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	if not ok:
		fails += 1


func _physics_process(_dt: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	m.set_physics_process(false)
	_pitches()
	_batted()
	_spin()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
	return true


## How far the ball's centre is above resting on the visible ground (< 0 = clipping).
func _clearance(p: Vector3) -> float:
	return p.y - Ball.RADIUS - m.stage.stand_height(p.x, p.z)


## Throws a pitch with the stick held at `stick`; returns [lowest clearance, frames below, called strike].
func _throw(kind: String, from: Vector3, aim: Vector2, stick: Vector2) -> Array:
	m._begin_pitch()
	m.state.strikes = 0
	m.state.balls = 0
	m.pitch = PitchTypes.make(kind, m.pitcher().character)
	m._release_pitch()
	m.pitch_start = from
	m.aim = aim
	var fld := InputFrame.new()
	fld.stick = stick
	var worst := INF
	var under := 0
	while m.phase == MatchController.Phase.PITCH_FLIGHT:
		m._tick_flight(DT, InputFrame.new(), fld)
		var c := _clearance(m.ball.position)
		worst = minf(worst, c)
		if c < -0.005:
			under += 1
	return [worst, under, m.state.strikes > 0]


func _pitches() -> void:
	var from := Vector3(0, 1.4, -m.stage.mound_dist + 1.0)
	for kind in ["fastball", "changeup", "control", "special"]:
		for y in [0.8, 0.35, 0.15]:
			var r := _throw(kind, from, Vector2(0, y), Vector2(0, -1))
			_check("%s aimed %.2f, steered down, stays above the dirt" % [kind, y], r[1] == 0, "lowest %.2f, frames under %d" % [r[0], r[1]])
	var low := _throw("control", from, Vector2(0, 0.2), Vector2(0, -1))
	_check("a pitch that bounces up through the zone is a ball", not low[2])
	var mid := _throw("control", from, Vector2(0, m.zone_center().y), Vector2.ZERO)
	_check("a pitch down the middle is a strike", mid[2])


func _batted() -> void:
	var b := m.ball
	for c in [["grounder up the middle", Vector3(0.3, 0.5, -0.3), Vector3(0, -1.5, -14)],
			["slow roller to the mound", Vector3(0.2, 0.12, -7.0), Vector3(0, 0, -8)],
			["roller across the mound", Vector3(-4, 0.12, -13.0), Vector3(8, 0, 0)],
			["liner off the front of the mound", Vector3(0, 0.8, -0.3), Vector3(0, -0.5, -24)],
			["drive onto the hill", Vector3(0, 1, 0), Vector3(12, 13, -38)]]:
		b.launch(c[1], c[2])
		var worst := INF
		for i in 300:
			b.step(DT, m.stage)
			worst = minf(worst, _clearance(b.position))
		_check("%s stays on top of the ground" % c[0], worst > -0.005, "lowest %.3f, ends %s" % [worst, b.position])
	# the predicted path (what fielders run to) follows the same ground
	b.launch(Vector3(0.2, 0.12, -7.0), Vector3(0, 0, -8))
	var low := INF
	for p in b.predict_path():
		low = minf(low, _clearance(p))
	_check("predicted path follows the mound", low > -0.005, "lowest %.3f" % low)


func _spin() -> void:
	var b := m.ball
	b.hold()
	b.body.basis = Basis()
	b._process(DT)
	_check("a held ball doesn't spin", b.body.basis.is_equal_approx(Basis()))
	b.launch(Vector3(0, 1, 0), Vector3(0, 8, -20))
	_check("a fly ball has backspin", b.spin.x > 1.0, str(b.spin))
	b._process(DT)
	_check("the model turns, the ball node doesn't", not b.body.basis.is_equal_approx(Basis()) and b.basis.is_equal_approx(Basis()))
	b.launch(Vector3(0, 0.12, -1), Vector3(0, 0, -3))
	for i in 5:
		b.step(DT, m.stage)
	_check("a rolling ball turns at rolling speed", absf(b.spin.x * Ball.RADIUS - b.vel.z) < 0.01 and b.vel.z < -1.0, "%s %s" % [b.spin, b.vel])
	for i in 200:
		b.step(DT, m.stage)
	_check("it stops turning when it stops", b.vel.length() < 0.01 and b.spin.length() < 0.01)
	b.spin_pitch("fastball", Vector2.ZERO, false)
	var fast := b.spin
	b.spin_pitch("changeup", Vector2.ZERO, false)
	_check("fastball: backspin, faster than a changeup", fast.x < -1.0 and fast.length() > b.spin.length() * 1.5, "%s %s" % [fast, b.spin])
