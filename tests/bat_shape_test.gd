extends SceneTree
## Checks bat shapes: the drawn outline is exactly where the bat hits, the
## circle still behaves like a circle, and in real pitches Tratchuar's wand hits
## off the star, is weak off the handle and misses beside it, bunts included.
##   godot --headless --fixed-fps 60 --path . -s tests/bat_shape_test.gd

const R := 0.22
const STAR := BatShape.Kind.STAR

var m: MatchController
var fails := 0
var slants: Array[Vector2] = []   # this swing, frame by frame: seconds since contact, degrees


class Pad extends InputSource:
	var buttons := 0

	func poll(_match) -> InputFrame:
		return finish(InputFrame.new(), buttons)


func _initialize() -> void:
	process_frame.connect(_watch_wand)
	_run()


func _run() -> void:
	_shapes()
	for left in [false, true]:
		await _pitches(left)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _shapes() -> void:
	var round_ok := true
	for i in 200:
		var p := Vector2.from_angle(i * 0.7) * R * i / 100.0
		var r := BatShape.meet(BatShape.Kind.ROUND, p, R, -1.0)
		round_ok = round_ok and r.hit == (p.length() <= R) and r.at == p and not r.handle
	_check("ordinary bats still hit in a plain circle", round_ok)
	for side in [-1.0, 1.0]:
		var pts := BatShape.outline(R, side)
		var wrong := 0
		for ix in 200:
			for iy in 100:
				var p := Vector2(ix * 0.008 - 0.8, iy * 0.008 - 0.4 + 0.0003)
				if BatShape.meet(STAR, p, R, side, 0.0).hit != Geometry2D.is_point_in_polygon(p, pts):
					wrong += 1
		_check("side %d: the outline is where it hits" % side, wrong <= 2, "%d of 20000 differ" % wrong)
		var star := BatShape.star_points(R, side)
		var area := 0.0
		for i in star.size():
			area += star[i].cross(star[(i + 1) % star.size()]) * 0.5
		_check("side %d: the star is about the size of the circle" % side, absf(absf(area) / (PI * R * R) - 1.0) < 0.1, "x%.2f" % (absf(area) / (PI * R * R)))
		_check("side %d: thin handle toward the hands only" % side,
				BatShape.meet(STAR, Vector2(0.45 * side, 0.02), R, side, 0.0).handle
				and not BatShape.meet(STAR, Vector2(0.45 * side, 0.08), R, side, 0.0).hit
				and not BatShape.meet(STAR, Vector2(-0.45 * side, 0.0), R, side, 0.0).hit)


func _pitches(left: bool) -> void:
	var ids: Array[StringName] = []
	for f in DirAccess.get_files_at("res://data/characters"):
		ids.append(StringName(f.trim_suffix(".remap").get_basename()))
	ids.erase(&"tratchuar")
	var bat: Array[StringName] = [&"tratchuar"]
	bat.append_array(ids.slice(0, 8))
	var pads: Array[InputSource] = [Pad.new(), Pad.new()]
	m = MatchController.new()
	m.setup(RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, bat),
			RosterFactory.team_from_ids("Home", "HOM", Color.BLUE, Color.WHITE, ids.slice(8, 17)), SandlotPark.new(), 99, pads)
	root.add_child(m)
	m.rng.seed = 5
	m.log_events = OS.get_cmdline_user_args().has("log")
	var c := m.teams[0].lineup[0]
	c.bats = CharacterData.Bats.LEFT if left else CharacterData.Bats.RIGHT
	while m.phase != MatchController.Phase.PRE_PITCH:
		await physics_frame
	var who := "lefty" if left else "righty"
	var side := 1.0 if left else -1.0
	# where the ball is from the middle of the star, metres: x along the wand toward the hands, y above it
	var star := 0.0
	for i in 4:
		star += (await _pitch(Vector2(0.05, 0.02), false)).speed / 4.0
	var weak := 0.0
	var tilt := 0.0
	for i in 4:
		var r := await _pitch(Vector2(0.42, 0.01), false)
		_check("%s: the handle hits, ball %.0f cm from the wand" % [who, r.gap * 100.0], r.hit and r.gap < 0.08, "wand tilted %.0f deg" % r.tilt)
		weak += r.speed / 4.0
		tilt += r.tilt / 4.0
	# as the ball leaves it; each swing slants a little differently, the reticle always the same
	_check("%s: the reticle leans like the wand" % who, absf(tilt - rad_to_deg(BatShape.SWING_TILT)) < 8.0, "%.0f deg on average" % tilt)
	_check("%s: weak off the handle" % who, weak > 3.0 and weak < star * 0.65, "%.1f m/s, star %.1f" % [weak, star])
	_check("%s: under the handle misses" % who, not (await _pitch(Vector2(0.42, -0.12), false)).hit)
	_check("%s: past the tip misses" % who, not (await _pitch(Vector2(-0.42, 0.0), false)).hit)
	var b := await _pitch(Vector2(0.0, 0.0), true)
	_check("%s: a bunt off the star is fair" % who, b.hit and absf(b.spray) < 30.0, "%.0f deg" % b.spray)
	b = await _pitch(Vector2(0.5, 0.0), true)
	_check("%s: a bunt off the handle goes foul, his own side" % who, b.hit and b.spray * side > 45.0, "%.0f deg, ball %.0f cm from the wand" % [b.spray, b.gap * 100.0])
	_check("%s: a bunt under the handle misses" % who, not (await _pitch(Vector2(0.5, -0.15), true)).hit)
	m.queue_free()
	await process_frame


## One real pitch, the bat kept `off` from where it crosses and swung on time.
func _pitch(off: Vector2, bunt: bool) -> Dictionary:
	var side := m._hands_side()
	off = off.rotated(0.0 if bunt else BatShape.SWING_TILT)
	var bat: Pad = m.inputs[0]
	var pit: Pad = m.inputs[1]
	bat.buttons = 0
	pit.buttons = 0
	slants.clear()
	m.state.batter_idx[0] = 0
	m.state.strikes = 0
	m.state.balls = 0
	m._begin_pitch()
	await physics_frame
	bat.buttons = InputFrame.B if bunt else 0
	while m.phase_time < 0.45:   # the pitcher can't throw sooner
		await physics_frame
	pit.buttons = InputFrame.A
	await physics_frame
	pit.buttons = 0
	var res := {"hit": false, "speed": 0.0, "tilt": 0.0, "spray": 0.0, "gap": 99.0}
	var flying := false
	for i in 60 * 6:
		if m.phase == MatchController.Phase.PITCH_FLIGHT:
			flying = true
			m.cursor = m._predicted_crossing() - off * Vector2(side, 1.0)
			if not bunt and m.pitch_t >= float(m.pitch.duration) - MatchController.SWING_LAG:
				bat.buttons = InputFrame.A
		await physics_frame
		if m.phase == MatchController.Phase.PITCH_FLIGHT and m.ball_on_bat:
			await process_frame
			var a := m.batter_anim._tip_now
			var on := Geometry3D.get_closest_point_to_segment(m.ball.global_position, a, m.batter_anim._hands_now)
			res.gap = on.distance_to(m.ball.global_position)
		elif flying and m.phase != MatchController.Phase.PITCH_FLIGHT:
			res.hit = m.phase == MatchController.Phase.IN_PLAY
			var v := m.ball.vel
			res.speed = v.length()
			res.spray = rad_to_deg(atan2(v.x, -v.z))
			if res.hit and not bunt:
				res.tilt = await _slant_at(MatchController.CALL_DELAY)
			break
	return res


func _watch_wand() -> void:
	var a: BatterAnimator = m.batter_anim if m and is_instance_valid(m.batter_anim) else null
	if a and a.swinging():
		var along := a._hands_now - a._sweet_now
		# + = hands above the star
		slants.append(Vector2(a._t - a._tt, rad_to_deg(atan2(along.y, along.x * m._hands_side()))))


## The wand's slant this long after contact. It turns some 20 degrees a frame
## through the ball, and frames don't fall at the same moments in every run, so
## this reads between the frames either side.
func _slant_at(t: float) -> float:
	for i in 10:
		if not slants.is_empty() and slants[-1].x >= t:
			break
		await process_frame
	for i in range(1, slants.size()):
		if slants[i - 1].x < t and slants[i].x >= t:
			return lerpf(slants[i - 1].y, slants[i].y, inverse_lerp(slants[i - 1].x, slants[i].x, t))
	return INF


func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s  %s" % ["ok  " if ok else "FAIL", what, detail])
	if not ok:
		fails += 1
