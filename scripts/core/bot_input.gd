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
var _honk_after := 0.0   # Goose: seconds past the first chance to honk (INF = not this pitch)
var _pitch_button := InputFrame.A
var _pitch_hold := 0.0   # seconds to hold A: a tap is a control pitch, a hold charges the fastball
var _aim_goal := Vector2.ZERO
var _curve := 0.0
var _decided := false
const DECIDE_AT := 0.4          # fraction of the flight before the batter commits

## CPU tuning (aimed at roughly MLB-like K% and BB%)
const PITCH_IN_ZONE := 0.44     # share of pitches aimed in the zone on a neutral count
const SWING_IN_ZONE := 0.62     # swing rate at pitches the batter reads as strikes
const SWING_OUT_ZONE := 0.22    # chase rate
## Fielding with someone who skids (Sonnet): slow to react, and starts braking
## too late, so he runs past the ball.
const SKID_REACTION := 0.35     # extra seconds before he goes
const SKID_BRAKE := 0.45        # fraction of the stopping distance the CPU allows for
const BAT_READ_ERR := 0.06      # metres of misjudgement on where the pitch is
const BOW_READ_ERR := 0.35      # share of a pitch's sideways swing the batter takes for where it's going
const BAT_CURSOR_ERR := 0.115   # metres of swing-reticle placement error
const BAT_TIMING_ERR := 0.1   # seconds of swing timing error (moves with MatchController.SWING_WINDOW)
var _cursor_err := Vector2.ZERO
var _throw_delay := 0.0
var _sent := false
var _use_star := false   # star swing / special pitch on this one
var _use_power := false  # power button before this pitch
var _reaction := 0.4
var _route_err := Vector3.ZERO
var _lays_out := false   # goes for a dive or jump on this play if one is needed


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
				if _use_power and m.phase_time > 0.3:
					_use_power = false
					held |= InputFrame.RB
				var honk := m.power_of(m.batter_char()) as HonkPower
				if honk and honk.ready(m) and m.phase_time > MatchController.PITCH_READY_AT + HonkPower.GRACE + _honk_after:
					held |= InputFrame.RB
				if _use_star and m.phase_time > 0.5:
					_use_star = false
					if not m.star_armed:
						held |= InputFrame.Y
			else:
				# walk and lean to the spot that sends it toward the target
				var spot := Vector2(clampf(_aim_goal.x / MatchController.AIM_FROM_X, -MatchController.MOUND_HALF_X, MatchController.MOUND_HALF_X),
						m.mound_off_for_height(_aim_goal.y))
				var d: Vector2 = spot - m.mound_off[team]
				f.stick = Vector2(d.x, -d.y) * 6.0 if d.length() > 0.03 else Vector2.ZERO
				if m.phase_time > _pitch_delay:
					# A and B both: tap for the plain pitch, hold to charge
					if _use_star:
						_use_star = false
						held |= InputFrame.Y
					elif m.phase_time < _pitch_delay + _pitch_hold:
						sustained |= _pitch_button
		MatchController.Phase.WINDUP:
			if batting and _power and m.phase_time >= _charge_start:
				sustained |= InputFrame.A
		MatchController.Phase.PITCH_FLIGHT:
			if batting and not _decided and m.pitch_t >= float(m.pitch.duration) * DECIDE_AT:
				_decide(m)
				var pw: Power = m.power_of(m.batter_char())
				if pw and pw.cpu_uses_at_bat(m, _take, m.in_zone(m.pitch_heading()), rng):
					_take = true
					held |= InputFrame.RB
			if batting:
				var goal: Vector2 = m.pitch_crossing() + _cursor_err
				f.stick = _steer(m.cursor, goal)
				if _power:
					# keep holding through a take; let go at the swing moment
					if m.swing_time < 0.0 and (_take or m.pitch_t < _swing_at):
						sustained |= InputFrame.A
				elif not _take and m.swing_time < 0.0 and m.pitch_t >= _swing_at:
					held |= InputFrame.A
			else:
				# steer toward the target, plus a bit of deliberate bend
				var now := Vector2(m.aim.x + m.break_off.x, m.aim.y + m.break_off.y)
				f.stick = ((_aim_goal - now) * 4.0 - Vector2(m.break_vel.x, m.break_vel.y) * 0.5 + Vector2(_curve, 0)).limit_length(1.0)
		MatchController.Phase.IN_PLAY:
			if not batting and m.controlled:
				var c: Fielder = m.controlled
				if m.holder == c:
					_throw_delay -= 1.0 / 60.0
					if _throw_delay <= 0.0 and m.pending_throw < 0:
						if c.power:
							held |= c.power.cpu_with_ball(c, m, f)
						var b: int = -1 if held != 0 or f.stick != Vector2.ZERO else m.best_throw_base()
						if b >= 0 and m.better_to_carry(b):
							var to: Vector3 = m.base_pos(b) - c.position
							if Vector2(to.x, to.z).length() > 0.3:
								f.stick = Vector2(to.x, -to.z).normalized()
						elif b >= 0 and b != m.run_to_base:
							held |= MatchController.THROW_BUTTONS[b]
				else:
					_throw_delay = rng.randf_range(0.15, 0.45)
					if c != m.throw_receiver and m.play_time > _reaction + (SKID_REACTION if _skid_time(c) > 0.0 else 0.0):
						var info: Array = m.intercept(c)
						var t: Vector3 = info[1] + _route_err * clampf(float(info[0]) / 1.2, 0.0, 1.0)
						var d := Vector2(t.x - c.position.x, -(t.z - c.position.z))
						if d.length() > 0.3:
							f.stick = d.normalized() * 0.95
							var brake := 0.5 * c.last_speed * c.last_speed / c.run_speed() * _skid_time(c) * SKID_BRAKE
							if d.length() < brake:
								f.stick *= d.length() / brake
						if _lays_out and not c.busy() and not m.ball_touched:
							held |= _dive_or_jump(m, c, f)
			elif batting:
				# send runners on a hit to the deep outfield
				var far: bool = Vector2(m.ball.position.x, m.ball.position.z).length() > m.stage.base_dist * 1.2
				if not _sent and m.ball.has_bounced and not m.ball_touched and far:
					_sent = true
					held |= InputFrame.X
				elif _sent and not m.ball_touched and Vector2(m.ball.position.x, m.ball.position.z).length() > m.stage.base_dist * 2.0 and _all_settled(m):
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
			_honk_after = rng.randf_range(0.2, 2.0) if rng.randf() < 0.6 else INF
			if m.power_of(m.batter_char()) is HonkPower and rng.randf() < 0.5:
				# he forgets himself against Goose, or there'd never be time to honk
				_pitch_delay = MatchController.PITCH_READY_AT + HonkPower.GRACE + rng.randf_range(0.5, 2.0)
			_pitch_button = [InputFrame.A, InputFrame.A, InputFrame.A, InputFrame.B][rng.randi_range(0, 3)]
			# two in three pitches are charged, released near the sweet spot
			_pitch_hold = 0.03 if rng.randf() < 0.33 else MatchController.PITCH_PERFECT_AT + rng.randf_range(-0.22, 0.22)
			_aim_goal = _pick_location(m)
			_curve = rng.randf_range(-0.3, 0.3)
			# one in three swings is a power swing, started during the windup
			_power = rng.randf() < 0.33
			_charge_start = rng.randf_range(0.0, 0.5)
			_use_star = m.state.stars[team] > 0 and rng.randf() < _star_chance(m)
			var pw: Power = m.power_of(m.batter_char()) if m.state.batting_team() == team else null
			_use_power = pw != null and rng.randf() < pw.cpu_chance(m)
		MatchController.Phase.IN_PLAY:
			_reaction = rng.randf_range(0.3, 0.6)
			_lays_out = rng.randf() < 0.6
			_route_err = Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
		MatchController.Phase.PITCH_FLIGHT:
			# hold off until the pitch has been read (see _decide)
			_decided = false
			_take = true


static func _skid_time(c: Fielder) -> float:
	return c.power.skid_time() if c.power else 0.0


## A ball about to pass just out of reach: the button to press (0 = neither),
## with the stick set the right way for a dive.
func _dive_or_jump(m, c: Fielder, f: InputFrame) -> int:
	var r := c.catch_radius(MatchController.CATCH_RADIUS, m.ball.vel.length())
	var top := c.catch_height(MatchController.CATCH_HEIGHT)
	var button := 0
	var mv := c.dive_move
	for i in mini(m.ball_path.size(), ceili(mv.lead_max / MatchController.PATH_DT)):
		var p: Vector3 = m.ball_path[i]
		var t: float = (i + 1) * MatchController.PATH_DT
		var to := Vector3(p.x - c.position.x, 0, p.z - c.position.z)
		var up := p.y - c.position.y
		var run := r + c.speed_toward(to) * t
		if to.length() < run and up < top and c.can_catch(up):
			return 0   # he gets there on his feet
		if button != 0:
			continue
		if up < mv.max_height and t >= mv.lead_min and t <= mv.lead_max and mv.covers(to.length(), t, r, run - r):
			button = InputFrame.LT
			f.stick = Vector2(to.x, -to.z).normalized()
		elif up >= top and up < top + Fielder.JUMP_HEIGHT * 0.8 and t >= 0.2 and t <= 0.4 and to.length() < r:
			button = InputFrame.RT
	return button


## How likely the CPU is to spend a star on this pitch: mostly saved for
## runners in scoring position, two-strike pitches and the last inning.
func _star_chance(m) -> float:
	var scoring: bool = m.state.bases[1] != -1 or m.state.bases[2] != -1
	var p := 0.02
	if m.state.batting_team() == team:
		p += 0.17 if scoring else 0.0
	else:
		p += (0.04 if scoring else 0.0) + (0.04 if m.state.strikes == 2 else 0.0)
	return p * (2.0 if m.state.inning >= m.state.innings_total else 1.0)


## Partway through the flight the batter reads where the pitch is heading
## (imperfectly) and decides whether to swing.
func _decide(m) -> void:
	_decided = true
	var dur: float = m.pitch.duration
	var t_rem: float = maxf(0.0, dur - m.pitch_t)
	var heading := Vector2(m.aim.x + m.break_off.x + m.break_vel.x * t_rem, m.aim.y + m.break_off.y + m.break_vel.y * t_rem)
	var seen: Vector2 = heading + Vector2(rng.randfn(0.0, BAT_READ_ERR), rng.randfn(0.0, BAT_READ_ERR))
	seen.x += float(m.pitch.get("bow", 0.0)) * BOW_READ_ERR
	var looks_strike: bool = m.in_zone(seen)
	var pw: Power = m.power_of(m.batter_char())
	if pw and pw.flips_call():
		looks_strike = not looks_strike   # go by what it will be called
	var strikes: int = m.state.strikes
	var balls: int = m.state.balls
	var p_swing := SWING_IN_ZONE if looks_strike else SWING_OUT_ZONE
	if strikes == 2:
		p_swing = minf(1.0, p_swing + 0.15)   # protect the plate
	elif balls == 3 and strikes < 2:
		p_swing *= 0.6                         # make him throw a strike
	_take = rng.randf() > p_swing
	# chasing a pitch off the plate is harder to square up
	var off := _distance_off_zone(m, heading)
	var miss := BAT_CURSOR_ERR + off * 0.6
	_cursor_err = Vector2(rng.randfn(0.0, miss), rng.randfn(0.0, miss))
	_swing_at = dur - MatchController.SWING_LAG + rng.randfn(0.0, BAT_TIMING_ERR)


## Count-aware target: mostly the edges and just off the zone, rarely the middle.
func _pick_location(m) -> Vector2:
	var lo: Vector2 = m.zone_min - MatchController.ZONE_CALL_MARGIN
	var hi: Vector2 = m.zone_max + MatchController.ZONE_CALL_MARGIN
	var strikes: int = m.state.strikes
	var balls: int = m.state.balls
	var p_zone := PITCH_IN_ZONE
	if balls == 3:
		p_zone = 0.65
	elif strikes == 2 and balls < 2:
		p_zone = 0.25
	elif balls > strikes:
		p_zone += 0.12
	var pt := Vector2.ZERO
	if rng.randf() < p_zone:
		if rng.randf() < 0.3:
			# over the plate
			pt = (lo + hi) * 0.5 + Vector2(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.15, 0.15))
		else:
			# on an edge: pick a side, stay just inside it
			pt = Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
			var inset := rng.randf_range(0.02, 0.12)
			match rng.randi_range(0, 3):
				0: pt.x = lo.x + inset
				1: pt.x = hi.x - inset
				2: pt.y = lo.y + inset
				3: pt.y = hi.y - inset
	else:
		# just off the zone, the kind of pitch a batter chases
		pt = Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		var out := rng.randf_range(0.05, 0.3)
		match rng.randi_range(0, 3):
			0: pt.x = lo.x - out
			1: pt.x = hi.x + out
			2: pt.y = lo.y - out
			3: pt.y = hi.y + out
	return pt


func _distance_off_zone(m, p: Vector2) -> float:
	var lo: Vector2 = m.zone_min - MatchController.ZONE_CALL_MARGIN
	var hi: Vector2 = m.zone_max + MatchController.ZONE_CALL_MARGIN
	var dx := maxf(0.0, maxf(lo.x - p.x, p.x - hi.x))
	var dy := maxf(0.0, maxf(lo.y - p.y, p.y - hi.y))
	return Vector2(dx, dy).length()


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
