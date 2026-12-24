extends SceneTree
## Stilts's power: high and wide balls are his, low ones go between his stilts
## unless he falls over onto them. Run:
##   godot --headless --fixed-fps 60 --path . -s tests/long_legs_test.gd

const DT := 1.0 / 60.0
var m: MatchController
var f: Fielder   # Stilts, playing first
var fails := 0


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var home_ids: Array[StringName] = [&"stilts"]
	home_ids.append_array(RosterFactory.random_ids(rng, 8, home_ids))
	var away_ids := RosterFactory.random_ids(rng, 9, home_ids)
	var spots := {"1B": 0}
	for p in TeamData.POSITIONS:
		if p != "1B":
			spots[p] = spots.size()
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, away_ids)
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, home_ids, spots)
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	_run()
	print("long_legs_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


## A ball in play, already touched once: no error roll, no fly out.
func _live_ball() -> void:
	m._begin_pitch()
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 20.0, "launch": 15.0, "spray": 20.0, "quality": 0.5})
	m.ball_touched = true
	f = m.fielder_by_pos["1B"]
	for o in m.fielders:
		if o != f:
			o.no_catch_time = 100.0


## A ball kept at `offset` from his feet: does he get it? It counts as moving,
## because he isn't given a dead ball to field.
func _takes(offset: Vector3, button := 0) -> bool:
	_live_ball()
	var at := f.position + offset
	var frame := InputFrame.new()
	for i in 60:
		m.ball.position = at
		m.ball.vel = Vector3(0, 0, 5.0)
		m.controlled = f
		frame.pressed = button if i == 0 else 0
		frame.stick = Vector2(offset.x, -offset.z).normalized() if button == MatchController.DIVE_BUTTON else Vector2.ZERO
		m._tick_in_play(DT, InputFrame.new(), frame)
		if m.holder == f:
			return true
	return false


## A grounder straight at him. With `dive_at` >= 0 he falls that many ticks in.
func _grounder(dive_at := -1) -> bool:
	_live_ball()
	var start := f.position + Vector3(-9.0, 0.12, 0)
	m.ball.launch(start, Vector3(13.0, 0, 0))
	var frame := InputFrame.new()
	for i in 90:
		m.controlled = f
		frame.pressed = MatchController.DIVE_BUTTON if i == dive_at else 0
		frame.stick = Vector2(-1, 0) if i == dive_at else Vector2.ZERO
		m._tick_in_play(DT, InputFrame.new(), frame)
		if m.holder == f:
			return true
	return false


func _run() -> void:
	m.rng.seed = 3
	_live_ball()
	_check(f.power is LongLegs and f.dive_move is TimberMove, "Stilts has his power and his own dive")
	_check(_takes(Vector3(0, 3.2, 0)), "takes a ball over everyone else's head")
	_check(not _takes(Vector3(0, 3.9, 0)), "but not one over his own")
	_check(_takes(Vector3(0, 3.9, 0), MatchController.JUMP_BUTTON), "unless he jumps")
	_check(_takes(Vector3(1.4, 1.5, 0)), "long arms")
	_check(not _takes(Vector3(0.2, 0.12, 0)), "can't pick up a ball at his feet")
	_check(_takes(Vector3(2.0, 0.12, 0), MatchController.DIVE_BUTTON), "falls over onto a ball on the ground")
	_check(f.diving() and m.transfer_time > 0.9, "and is a long time getting up")
	_check(not _takes(Vector3(2.0, 2.0, 0), MatchController.DIVE_BUTTON), "falling over is no use for a high ball")
	_check(not _grounder(), "a grounder goes between his stilts")
	var stopped := false
	for i in range(0, 40, 4):
		stopped = stopped or _grounder(i)
	_check(stopped, "falling over at the right time stops it")
	_check(not _grounder(60), "falling over late doesn't")

	# a dead ball next to him belongs to a teammate, a hot one is his to fall on
	_live_ball()
	for o in m.fielders:
		o.no_catch_time = 0.0
	m.ball.position = f.position + Vector3(1.0, 0.12, 0)
	m.ball.vel = Vector3.ZERO
	m.ball.on_ground = true
	m.controlled = null
	m._refresh_path()
	m._update_controlled()
	_check(m.controlled != f, "a teammate fetches a ball lying at his feet")
	# every play ends with somebody holding the ball
	for i in 900:
		var to := m.ball_target_point() - (m.controlled.position if m.controlled else Vector3.ZERO)
		var fr := InputFrame.new()
		fr.stick = Vector2(to.x, -to.z).limit_length(1.0)
		m._tick_in_play(DT, InputFrame.new(), fr)
		if m.holder:
			break
	_check(m.holder != null and m.holder != f, "and gets it")
