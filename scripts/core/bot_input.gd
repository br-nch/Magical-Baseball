class_name BotInput
extends InputSource
## A simple CPU player. Good enough to test against and to soak-test the rules.

var team := 0
var rng := RandomNumberGenerator.new()
var _last_phase := -1
var _swing_at := -1.0
var _take := false
var _power := false       # power swing: hold A from the windup, let go at the swing moment
var _charge_start := 0.0  # seconds into the windup to start holding
var _pitch_delay := 1.0
var _pitch_button := InputFrame.A
var _pitch_hold := 0.0   # seconds to hold A: a tap is a control pitch, a hold charges the fastball
var _aim_goal := Vector2.ZERO
var _curve := 0.0
var _rubber_goal := 0.0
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
	var sustained := 0   # held across frames (not pulsed)
	var batting: bool = m.state.batting_team() == team
	if m.phase != _last_phase:
		_last_phase = m.phase
		_on_phase(m)
	match m.phase:
		MatchController.Phase.PRE_PITCH:
			if batting:
				f.stick = _steer(m.cursor, m.zone_center())
			else:
				var rx: float = m.rubber_x[team]
				if m.phase_time < 0.7 and absf(rx - _rubber_goal) > 0.05:
					# slide along the rubber first
					sustained |= InputFrame.LB
					f.stick = Vector2(signf(_rubber_goal - rx), 0)
					return finish(f, held | sustained)
				f.stick = _steer(m.aim, _aim_goal)
				if m.phase_time > _pitch_delay:
					if _pitch_button == InputFrame.A:
						if m.phase_time < _pitch_delay + _pitch_hold:
							sustained |= InputFrame.A
					else:
						held |= _pitch_button
		MatchController.Phase.WINDUP:
			if batting and _power and m.phase_time >= _charge_start:
				sustained |= InputFrame.A
		MatchController.Phase.PITCH_FLIGHT:
			if batting:
				var goal := Vector2(m.aim.x + m.break_off.x, m.aim.y + m.break_off.y) + _cursor_err
				f.stick = _steer(m.cursor, goal)
				if _power:
					# keep holding through a take; let go at the swing moment
					if m.swing_time < 0.0 and (_take or m.pitch_t < _swing_at):
						sustained |= InputFrame.A
				elif not _take and m.swing_time < 0.0 and m.pitch_t >= _swing_at:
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
	return finish(f, held | sustained)


func _on_phase(m) -> void:
	_sent = false
	match m.phase:
		MatchController.Phase.PRE_PITCH:
			_pitch_delay = rng.randf_range(0.8, 1.6)
			_pitch_button = [InputFrame.A, InputFrame.A, InputFrame.A, InputFrame.B][rng.randi_range(0, 3)]
			# two in three A pitches are charged, released near the sweet spot
			_pitch_hold = 0.03 if rng.randf() < 0.33 else MatchController.PITCH_PERFECT_AT + rng.randf_range(-0.22, 0.22)
			_aim_goal = Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(m.zone_min.y - 0.12, m.zone_max.y + 0.12))
			_curve = rng.randf_range(-0.6, 0.6)
			# now and then, move to another spot on the rubber
			if rng.randf() < 0.25:
				_rubber_goal = rng.randf_range(-MatchController.RUBBER_HALF, MatchController.RUBBER_HALF)
			# one in three swings is a power swing, started during the windup
			_power = rng.randf() < 0.33
			_charge_start = rng.randf_range(0.0, 0.5)
		MatchController.Phase.IN_PLAY:
			_reaction = rng.randf_range(0.3, 0.6)
			_route_err = Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
		MatchController.Phase.PITCH_FLIGHT:
			var dur: float = m.pitch.duration
			_swing_at = dur - MatchController.SWING_LAG + rng.randf_range(-0.09, 0.09)
			var in_zone: bool = m.in_zone(m.aim)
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
