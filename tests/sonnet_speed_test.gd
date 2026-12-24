extends SceneTree
## Sonnet: ridiculously fast, precise on the bases, on ice in the field. Run:
##   godot --headless --fixed-fps 60 -s tests/sonnet_speed_test.gd

const DT := 1.0 / 60.0

var m: MatchController
var fails := 0


func _initialize() -> void:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11, [&"sonnet"])
	var ids := RosterFactory.random_ids(RandomNumberGenerator.new(), 9, away.ids())
	if &"sonnet" not in ids:
		ids[0] = &"sonnet"
	var spots := {}
	for i in 9:
		spots[TeamData.POSITIONS[i]] = i
	# him at short
	var ss: int = spots["SS"]
	var him := ids.find(&"sonnet")
	spots[TeamData.POSITIONS[him]] = ss
	spots["SS"] = him
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, ids, spots)
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	_run()
	print("sonnet_speed_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func _hold(f: Fielder, dir: Vector3, seconds: float) -> void:
	for i in roundi(seconds / DT):
		f.move_dir(dir, DT)


func _run() -> void:
	var f: Fielder = m.fielder_by_pos["SS"]
	var other: Fielder = m.fielder_by_pos["2B"]
	var side := Vector3.RIGHT
	_check(f.power is RidiculousSpeed, "he has the power")
	_check(f.run_speed() > 2.4 * Fielder.BASE_SPEED * 1.22, "faster than any stat allows (%.1f m/s)" % f.run_speed())

	f.position = Vector3(0, 0, -20)
	_hold(f, side, 0.1)
	_check(f.last_speed < f.run_speed() * 0.3, "takes a moment to get going (%.1f m/s after 0.1 s)" % f.last_speed)
	_hold(f, side, 1.0)
	_check(f.last_speed > f.speed_toward(side) * 0.95, "gets to full speed (%.1f m/s)" % f.last_speed)
	var from := f.position
	_hold(f, Vector3.ZERO, 1.0)
	var slid := f.position.distance_to(from)
	_check(slid > 2.5 and slid < 6.0 and f.last_speed < 0.01, "slides on when the stick is let go (%.1f m), then stops" % slid)

	f.reset_position()
	f.position = Vector3(0, 0, -20)
	_hold(f, side, 1.0)
	f.dive(-side)
	_check(f.dive_dir.dot(side) > 0.0, "a dive can't turn him around at full speed")
	while f.busy():
		f.tick_move(DT)
	from = f.position
	f.move_dir(Vector3.ZERO, DT)
	_check(f.position.distance_to(from) < 0.02, "no speed left over from before the dive")

	_hold(f, side, 1.0)
	f.reset_position()
	from = f.position
	f.move_dir(Vector3.ZERO, DT)
	_check(f.position.distance_to(from) < 0.001, "standing still for the next pitch")

	# a wall takes the speed he had into it
	f.position = Vector3(0, 0, -20)
	for i in 60:
		f.move_dir(side, DT)
		f.position.x = minf(f.position.x, 3.0)
	f.move_dir(-side, DT)
	f.move_dir(-side, DT)
	_check(f.position.x < 3.0, "comes straight off a wall")

	other.position = Vector3(0, 0, -20)
	_hold(other, side, 0.5)
	from = other.position
	_hold(other, Vector3.ZERO, 0.5)
	_check(other.position.distance_to(from) < 0.001, "everyone else stops dead")

	# the bases: same speed, no skidding
	m.state.top = false
	m._start_half_inning()
	var r := m._spawn_runner(m.teams[1].lineup.find(f.character), 1)
	r.heading = 2
	var t := 0.0
	while r.base_from != 2 and t < 5.0:
		m._move_runner(r, DT)
		t += DT
	_check(t < 1.2, "first to second in %.2f s" % t)
	_check(r.position.distance_to(m.base_pos(2)) < 0.01, "and stops right on the bag")
