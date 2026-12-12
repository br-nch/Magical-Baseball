class_name BotInput
extends InputSource
## A simple CPU player. Good enough to test against and to soak-test the rules.

var team := 0
var rng := RandomNumberGenerator.new()
var _last_phase := -1
var _swing_at := -1.0
var _take := false
var _pitch_delay := 1.0
var _pitch_button := InputFrame.A
var _aim_goal := Vector2.ZERO
var _curve := 0.0
var _cursor_err := Vector2.ZERO
var _throw_delay := 0.0
var _sent := false
var _reaction := 0.4
var _route_err := Vector3.ZERO


func _init(team_index: int, seed_value := 0) -> void:
	team = team_index
	rng.seed = seed_value if seed_value != 0 else Time.get_ticks_usec() + team_index


func describe() -> String:
	return "CPU"


func poll(m) -> InputFrame:
	var f := InputFrame.new()
	var held := 0
	var batting: bool = m.state.batting_team() == team
	if m.phase != _last_phase:
		_last_phase = m.phase
		_on_phase(m)
	match m.phase:
		MatchController.Phase.PRE_PITCH:
			if batting:
				f.stick = _steer(m.cursor, Vector2(0, 0.8))
			else:
				f.stick = _steer(m.aim, _aim_goal)
				if m.phase_time > _pitch_delay:
					held |= _pitch_button
		MatchController.Phase.PITCH_FLIGHT:
			if batting:
				var goal := Vector2(m.aim.x + m.break_off.x, m.aim.y + m.break_off.y) + _cursor_err
				f.stick = _steer(m.cursor, goal)
				if not _take and m.swing_time < 0.0 and m.pitch_t >= _swing_at:
					held |= InputFrame.A
			else:
				f.stick = Vector2(_curve, 0)
		MatchController.Phase.IN_PLAY:
			if not batting and m.controlled:
				var c: Fielder = m.controlled
				if m.holder == c:
					_throw_delay -= 1.0 / 60.0
					var b: int = m.default_throw_base()
					if b >= 0 and _throw_delay <= 0.0:
						var bp: Vector3 = m.base_pos(b)
						if Vector2(bp.x - c.position.x, bp.z - c.position.z).length() > 2.5:
							f.stick = [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)][b]
							held |= InputFrame.A
						else:
							f.stick = Vector2(bp.x - c.position.x, -(bp.z - c.position.z)).normalized()
				else:
					_throw_delay = rng.randf_range(0.15, 0.45)
					if c != m.throw_receiver and m.play_time > _reaction:
						var info: Array = m.intercept(c)
						var t: Vector3 = info[1] + _route_err * clampf(float(info[0]) / 1.2, 0.0, 1.0)
						var d := Vector2(t.x - c.position.x, -(t.z - c.position.z))
						if d.length() > 0.3:
							f.stick = d.normalized() * 0.95
			elif batting:
				# send runners on a hit to the deep outfield
				var far := Vector2(m.ball.position.x, m.ball.position.z).length() > 24.0
				if not _sent and m.ball.has_bounced and not m.ball_touched and far:
					_sent = true
					held |= InputFrame.X
				elif _sent and not m.ball_touched and Vector2(m.ball.position.x, m.ball.position.z).length() > 40.0 and _all_settled(m):
					held |= InputFrame.X
	# pressed-this-frame only: release on alternate frames so presses register
	if (held & _prev) != 0:
		held &= ~_prev
	return finish(f, held)


func _on_phase(m) -> void:
	_sent = false
	match m.phase:
		MatchController.Phase.PRE_PITCH:
			_pitch_delay = rng.randf_range(0.8, 1.6)
			_pitch_button = [InputFrame.A, InputFrame.A, InputFrame.B, InputFrame.X][rng.randi_range(0, 3)]
			_aim_goal = Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(0.45, 1.15))
			_curve = rng.randf_range(-0.6, 0.6)
		MatchController.Phase.IN_PLAY:
			_reaction = rng.randf_range(0.3, 0.6)
			_route_err = Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
		MatchController.Phase.PITCH_FLIGHT:
			var dur: float = m.pitch.duration
			_swing_at = dur - MatchController.SWING_LAG + rng.randf_range(-0.09, 0.09)
			var in_zone: bool = absf(m.aim.x) < 0.3 and m.aim.y > 0.45 and m.aim.y < 1.15
			_take = rng.randf() > (0.8 if in_zone else 0.3)
			_cursor_err = Vector2(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.15, 0.12))


func _all_settled(m) -> bool:
	for r in m.runners:
		if r.live() and not m._settled(r):
			return false
	return true


func _steer(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	if d.length() < 0.03:
		return Vector2.ZERO
	return (d * 6.0).limit_length(1.0)
