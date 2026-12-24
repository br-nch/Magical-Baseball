class_name CallReview
extends Node3D
## "Grok is this true?": plays instead of the umpire's call when Grok has it
## overturned (OverturnedCall). Cuts to a close-up of her at the plate while
## the thread fills in beside her: the umpire's call, somebody asking, her
## thinking, and the answer, which is always no. The opposite call goes on the
## board the moment she says so, then it cuts back to the plate to show where
## the pitch really crossed.

const ASK_AT := 0.55
const THINK_AT := 1.45
const VERDICT_AT := 2.45
const CUT_BACK_AT := 4.0
const PLATE_TIME := 1.0     # looking at the zone again before the game goes on
const CUES := [[ASK_AT, &"powers/ask"], [THINK_AT, &"powers/think"], [VERDICT_AT, &"powers/verdict"]]

var m: MatchController
var was_strike := false     # what the umpire saw
var spot := Vector2.ZERO    # where the pitch crossed, for the dot
var t := 0.0
var card: FactCheckCard
var screen: GrokScreen
var _ruled := false
var _side := 1.0


static func start(match_: MatchController, strike: bool, at: Vector2) -> CallReview:
	var r := CallReview.new()
	r.m = match_
	r.was_strike = strike
	r.spot = at
	match_.add_child(r)
	return r


## What the overturned call does to this count.
static func ruling(was_strike_: bool, balls: int, strikes: int) -> String:
	if was_strike_:
		return "WALK" if balls >= 3 else "BALL"
	return "OUT" if strikes >= 2 else "STRIKE"


func _ready() -> void:
	# what the umpire saw; the ruling is called when she gives it
	if was_strike:
		m.sounds.call_strike(m.state.strikes + 1)
	else:
		m.sounds.call_ball(m.state.balls + 1)
	m._pause_result(INF)   # the game waits here until the thread is done
	m.hud.flash("", Color.WHITE, 0.0)
	# whoever the call hurts does the asking
	var asker := m.pitcher().character
	if was_strike:
		var lineup := m.teams[m.bat_team()].lineup
		asker = lineup[(m.state.batter_idx[m.bat_team()] + 1) % lineup.size()]
	card = FactCheckCard.new()
	card.setup(m.batter_char(), asker, was_strike, ruling(was_strike, m.state.balls, m.state.strikes))
	m.hud.add_child(card)
	_pose()
	_aim_camera()
	m.camera.set_mode(BroadcastCamera.Mode.CLOSEUP)


func _exit_tree() -> void:
	if is_instance_valid(card):
		card.queue_free()


## Out of the batting stance, turned to the umpire.
func _pose() -> void:
	var fig := m.batter_fig
	_side = signf(fig.position.x)
	if m.batter_anim:
		m.batter_anim.active = false
	if fig.pose_mirror:
		fig.pose_mirror.active = false
	fig.face(Vector3(-_side * 0.35, 0, 1))
	fig.play("fact_think")
	screen = GrokScreen.on(fig)


func _aim_camera() -> void:
	var cam := m.camera
	var fig := m.batter_fig
	var head := fig.position + Vector3(0, 1.22, 0) * fig.model.scale.y
	var push := smoothstep(0.0, CUT_BACK_AT, t) * 0.3
	# she stands right of the middle, the thread fills the left
	cam.shot_from = head + Vector3(-0.75, 0.05, 2.75 - push)
	cam.shot_look = head + Vector3(-0.72, -0.12, 0)
	cam.shot_fov = 40.0


func _physics_process(dt: float) -> void:
	for cue: Array in CUES:
		if t < cue[0] and t + dt >= cue[0]:
			m.sound(cue[1])
	t += dt
	card.t = t
	card.queue_redraw()
	if t < CUT_BACK_AT:
		_aim_camera()
		if screen:
			if t >= VERDICT_AT:
				screen.show_no()
			elif t >= THINK_AT:
				screen.show_thinking(int((t - THINK_AT) / 0.16))
	if t >= VERDICT_AT and not _ruled:
		_ruled = true
		m.batter_fig.play("fact_verdict")
		_rule()
	if t >= CUT_BACK_AT:
		m.camera.set_mode(BroadcastCamera.Mode.PITCH)
		m._show_call(spot, not was_strike)
		m.result_wait = m.phase_time + PLATE_TIME
		_stand_down()
		queue_free()


func _rule() -> void:
	m._log("call overturned: %s" % ("strike -> ball" if was_strike else "ball -> strike"))
	if was_strike:
		m._ball()
	else:
		m._strike("STRIKE (OVERTURNED)")
	m.hud.flash("", Color.WHITE, 0.0)   # the thread says it instead
	m.result_wait = INF


func _stand_down() -> void:
	var fig := m.batter_fig
	if screen:
		screen.restore()
	fig.face(Vector3(-_side, 0, 0))
	if fig.pose_mirror:
		fig.pose_mirror.active = true
	if m.batter_anim:
		m.batter_anim.active = true
		m.batter_anim.stance()
