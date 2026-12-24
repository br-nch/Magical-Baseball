class_name FielderAnim
extends RefCounted
## How a fielder looks while he fields: the glove goes out to meet the ball
## (getting down for grounders, stretching, hopping, diving), the ball sits in
## the glove on the catch, goes to the throwing hand on the transfer, rides in
## that hand while he runs, and leaves from it when he throws. Tags swipe the
## glove down at the runner. Purely visual: the rules never read any of this,
## except where the ball is drawn and where a throw starts.
##
## Special catchers:
##  - fields_with_bat (Tratchuar): no glove. He points the wand at the ball,
##    the ball is pulled to a spot just in front of him and floats there,
##    and his throws leave from that spot with a flick of the wand.
##  - gremlin: his dive button is his tongue (TongueMove). A ball on it is
##    reeled in to his mouth, where his bare hand takes it.
##  - barehanded (Grok): no glove either; the left hand catches, and the
##    ball rides and leaves from the mouth of his launcher (hold_world()).
##  - Sterling: out of the glove the ball goes onto his silver platter and
##    rides there, held high, while he runs. Tags and force outs are served.
##  - Anyone who can't get the glove all the way to the ball (Stilts on a
##    grounder) has it pop up into the glove off the stilt.

enum Hold { NONE, GLOVE, TRANSFER, HAND, THROWING, MAGIC, TONGUE, PLATTER }

const LOOKAHEAD := 0.5        # s of ball flight the glove reacts to
const STEP := 1.0 / 30.0
const GLOVE_TIME := 0.12      # s the ball stays in the glove before the transfer starts
const THROW_WIND := 0.1       # s from the start of the throw clip to the release
const THROW_CLIP_RELEASE := 0.33
const DIVE_FALL := 0.22
const DIVE_DOWN := 0.35
const DIVE_UP := 0.4
const DIVE_TIME := DIVE_FALL + DIVE_DOWN + DIVE_UP
const TAG_TIME := 0.38
const TONGUE_REEL := 0.2      # s for the tongue to bring a ball in

var f: Fielder
var fig: PlayerFigure
var hold := Hold.NONE
var hold_t := 0.0
var transfer_len := 0.3
var catch_from := Vector3.ZERO   # where the ball was when it was caught
var reach_w := 0.0
var reach_point := Vector3.ZERO
var dive_t := -1.0
var dive_dir := Vector3.ZERO
var dive_len := 0.0
## Off for the fielder a player steers: he dives when the button says so.
var auto_dive := true
var tag_t := -1.0
var tag_point := Vector3.ZERO
var throw_t := -1.0
var throw_dir := Vector3.ZERO
var tongue: TongueRig         # only for a character whose dive is a TongueMove
var bob := 0.0
## Set by the match: the pitcher before he comes set, ball shown in his bare
## hand down by his hip (the clip tucks it into the glove, out of sight).
var on_mound := false
var _show_w := 0.0


func _init(fielder: Fielder) -> void:
	f = fielder
	fig = fielder.figure
	if f.dive_move is TongueMove and fig.skeleton:
		tongue = TongueRig.new()
		tongue.name = "TongueRig"
		fig.skeleton.add_child(tongue)


func reset() -> void:
	hold = Hold.NONE
	hold_t = 0.0
	reach_w = 0.0
	dive_t = -1.0
	tag_t = -1.0
	throw_t = -1.0
	if tongue:
		tongue.out = false
	fig.show_platter(false)
	fig.body_shift = Vector3.ZERO
	fig.body_tilt = Vector2.ZERO
	if fig.ik:
		for k in ["glove_w", "hand_w", "crouch", "lean", "twist"]:
			fig.ik.set(k, 0.0)


func magic() -> bool:
	return f.character.fields_with_bat


## Where a held ball is drawn right now (and where a throw leaves from).
func ball_anchor() -> Vector3:
	match hold:
		Hold.GLOVE:
			var g := fig.glove_world()
			var k := clampf(hold_t / 0.08, 0.0, 1.0)
			if k >= 1.0:
				return g
			# the last bit into the glove, with a little pop if it came off the ground
			var p := catch_from.lerp(g, k)
			# a ball the glove didn't quite get to (Stilts on a grounder) pops up into it
			if catch_from.distance_to(g) > 0.35:
				p.y += sin(k * PI) * clampf(g.y - catch_from.y, 0.0, 1.5) * 0.35
			return p
		Hold.TRANSFER:
			var k := clampf((hold_t - GLOVE_TIME) / maxf(transfer_len - GLOVE_TIME, 0.05), 0.0, 1.0)
			return fig.glove_world() if k < 0.55 else _palm()
		Hold.HAND, Hold.THROWING:
			return _palm()
		Hold.PLATTER:
			return _palm().lerp(fig.platter_world(), clampf(hold_t / 0.1, 0.0, 1.0))
		Hold.MAGIC:
			return _float_spot()
		Hold.TONGUE:
			return tongue.tip
	# not holding: where a pull-catch draws the ball to
	if magic():
		return _float_spot()
	return fig.glove_world()


func _palm() -> Vector3:
	return fig.hold_world()


## Tratchuar's floating ball: a hand's width in front of his chest, bobbing.
func _float_spot() -> Vector3:
	var p := fig.proportions()
	var fwd := fig.global_transform.basis.z.normalized()
	var side := fig.global_transform.basis.x.normalized()
	return f.position + Vector3.UP * (p.shoulder * 0.92 + sin(bob * 3.0) * 0.04) + fwd * 0.42 * p.hip / 0.58 + side * 0.18


## Out while he's shooting it, then in again with the ball if it got one.
func _tick_tongue(dt: float, ball: Ball) -> void:
	var mouth := TongueRig.mouth_world(fig)
	if hold == Hold.TONGUE:
		tongue.out = true
		tongue.tip = catch_from.lerp(mouth, clampf(hold_t / TONGUE_REEL, 0.0, 1.0))
	elif f.diving() and not f.has_ball:
		tongue.out = true
		tongue.tip = (f.dive_move as TongueMove).tip(f, f.dive_t, mouth, ball, dt)
	else:
		tongue.out = false


# ------------------------------------------------------------------ events

## The ball is in. `bounced` grounders get a quicker transfer (0.3 s) than
## balls caught in the air (0.4 s), matching the rules' transfer time.
func on_catch(ball_pos: Vector3, transfer: float, moving_fast: bool) -> void:
	catch_from = ball_pos
	transfer_len = transfer
	hold_t = 0.0
	if magic():
		hold = Hold.MAGIC
		if fig.current != f.character.catch_anim:
			fig.play(f.character.catch_anim, 0.15)
		return
	if tongue and f.diving():
		hold = Hold.TONGUE
		tongue.tip = ball_pos
		return
	hold = Hold.GLOVE
	# a catch on the run keeps the legs running; standing still, play the clip
	if not moving_fast and dive_t < 0.0:
		fig.play(f.character.catch_anim, 0.22)


## The fielder lets go of the ball for a throw toward `to` (world). Returns
## the seconds until the ball leaves the hand.
func start_throw(to: Vector3) -> float:
	throw_dir = Vector3(to.x - f.position.x, 0, to.z - f.position.z)
	throw_t = 0.0
	if hold != Hold.MAGIC:
		hold = Hold.THROWING
	fig.show_platter(false)
	if dive_t >= 0.0:
		dive_t = maxf(dive_t, _dive_len() - _dive_up())   # scramble up
	fig.face(throw_dir)
	fig.play("throw", THROW_CLIP_RELEASE - THROW_WIND)
	return THROW_WIND


func released() -> void:
	hold = Hold.NONE
	hold_t = 0.0


func start_tag(at: Vector3) -> void:
	if hold == Hold.PLATTER:
		fig.face(at - f.position)
		serve()
		return
	tag_t = 0.0
	tag_point = at


## Out made with the ball on the platter: he presents it with a slight bow.
func serve() -> void:
	if hold == Hold.PLATTER:
		fig.play("serve", 0.15)


## The fielder has the ball and nothing to show: put it in the throwing hand.
func give_ball() -> void:
	hold = Hold.MAGIC if magic() else Hold.HAND
	hold_t = 0.0


func drop_ball() -> void:
	hold = Hold.NONE
	fig.show_platter(false)


## A dive from the button. Fielder moves him along the ground; this lays the
## body out.
func start_dive(dir: Vector3) -> void:
	if f.dive_move.lays_out:
		dive_t = 0.0
		dive_dir = dir
		dive_len = 0.0
	else:
		fig.face(dir)
	f.dive_move.start_pose(self)


## Upright at once, whatever his body was in the middle of, a ball he was just
## closing the glove on already in it.
func stand_up() -> void:
	hold_t = maxf(hold_t, 0.08)
	dive_t = -1.0
	reach_w = 0.0
	fig.body_shift = Vector3.ZERO
	fig.body_tilt = Vector2.ZERO


# ------------------------------------------------------------------ per tick

## Call every physics tick after the fielder has moved. `ball` may be null
## (nothing live). `catch_r` is the catch radius this tick (rules), `catch_h`
## the height he can catch up to above his feet; `may_catch` is false while
## he can't field it (just threw it, or someone else has it).
func tick(dt: float, ball: Ball, has_ball: bool, may_catch: bool, catch_r: float, catch_h: float) -> void:
	bob += dt
	if has_ball:
		hold_t += dt
		if hold == Hold.NONE:
			give_ball()
		elif hold == Hold.TONGUE and hold_t >= TONGUE_REEL:
			hold = Hold.HAND
		elif hold == Hold.GLOVE and hold_t >= GLOVE_TIME:
			hold = Hold.TRANSFER
		elif hold == Hold.TRANSFER and hold_t >= transfer_len:
			hold = Hold.HAND
			if fig.platter_node:
				hold = Hold.PLATTER
				hold_t = 0.0
				fig.show_platter(true)
	elif hold != Hold.NONE and throw_t < 0.0:
		hold = Hold.NONE
	if tongue:
		_tick_tongue(dt, ball)
	_tick_arms(dt, ball, has_ball, may_catch, catch_r, catch_h)
	_tick_body(dt)


func _tick_arms(dt: float, ball: Ball, has_ball: bool, may_catch: bool, catch_r: float, catch_h: float) -> void:
	# what the arms are doing, most important first
	if throw_t >= 0.0:
		throw_t += dt
		_relax(dt, 10.0)
		if throw_t > 0.6:
			throw_t = -1.0
		return
	if tag_t >= 0.0:
		_tick_tag(dt)
		return
	_show_w = lerpf(_show_w, 1.0 if on_mound and has_ball and hold == Hold.HAND else 0.0, clampf(dt * 10.0, 0.0, 1.0))
	if _show_w > 0.01 and fig.ik:
		var p := fig.proportions()
		var fwd := fig.global_transform.basis.z.normalized()
		var side := fig.global_transform.basis.x.normalized()   # +X is his left
		var hip: float = p.hip
		fig.ik.hand_target = f.position + Vector3.UP * hip * 1.15 - side * hip * 0.55 + fwd * hip * 0.25
		fig.ik.hand_w = _show_w
		return
	if hold == Hold.TONGUE or (tongue and f.diving() and not has_ball):
		_tick_tongue_pose(dt)
		return
	if hold in [Hold.GLOVE, Hold.TRANSFER]:
		_tick_transfer(dt)
		return
	if not has_ball and f.busy() and not magic() and fig.ik:
		_tick_stretch(ball if may_catch else null)
		return
	if hold == Hold.PLATTER:
		_relax(dt, 16.0)   # arms free for the platter
		return
	if not has_ball and may_catch and ball and ball.state == Ball.State.LIVE:
		_track(dt, ball, catch_r, catch_h)
		return
	_relax(dt, 6.0)


func _relax(dt: float, rate: float) -> void:
	reach_w = lerpf(reach_w, 0.0, clampf(dt * rate, 0.0, 1.0))
	FieldingPose.relax(fig, dt, rate)
	if dive_t < 0.0 and hold != Hold.GLOVE:
		fig.body_shift = fig.body_shift.lerp(Vector3.ZERO, clampf(dt * rate, 0.0, 1.0))


## Mid-dive or mid-jump: glove stretched out ahead or overhead, and onto the
## ball itself once it is close.
func _tick_stretch(ball: Ball) -> void:
	var p := fig.proportions()
	var fwd := fig.global_transform.basis.z.normalized()
	var target := Vector3.ZERO
	var w := 1.0
	if f.diving():
		target = f.dive_move.glove_target(f)
		w = 1.0 - smoothstep(f.dive_move.total_time - f.dive_move.get_up, f.dive_move.total_time, f.dive_t)
	else:
		target = f.position + Vector3.UP * (p.shoulder + p.arm * 0.95) + fwd * p.arm * 0.2 \
				+ fig.global_transform.basis.x.normalized() * p.arm * 0.45   # beside the head, on the glove side
		w = smoothstep(0.0, 0.12, f.jump_t) * (1.0 - smoothstep(Fielder.JUMP_TIME * 0.7, Fielder.JUMP_TIME, f.jump_t))
	if ball and ball.state == Ball.State.LIVE and ball.position.distance_to(target) < p.arm * 1.5:
		target = ball.position
	reach_point = target
	reach_w = w
	FieldingPose.aim(fig, target, w)
	# the body is already laid out or in the air: no lunge, no bending over
	fig.body_shift = Vector3.ZERO
	fig.ik.lean = 0.0
	fig.ik.twist = 0.0
	# knees give on takeoff and landing
	fig.ik.crouch = 0.0
	if f.jump_t >= 0.0:
		var land := clampf((f.jump_t - Fielder.JUMP_TIME) / Fielder.JUMP_LAND, 0.0, 1.0)
		fig.ik.crouch = p.hip * 0.25 * (sin(land * PI) if land > 0.0 else maxf(0.0, 1.0 - f.jump_t / 0.12))


## Tongue out: feet planted, face thrust forward, arms flung back. With a ball
## on it, the throwing hand comes up to his mouth to take it.
func _tick_tongue_pose(dt: float) -> void:
	var p := fig.proportions()
	var fwd := fig.global_transform.basis.z.normalized()
	var side := fig.global_transform.basis.x.normalized()   # +X is his left
	var back: Vector3 = f.position + Vector3.UP * p.shoulder * 0.8 - fwd * p.arm * 0.7
	var w := clampf(TongueMove.length(f.dive_t) / TongueMove.LENGTH, 0.0, 1.0)
	var k := clampf(dt * 25.0, 0.0, 1.0)
	fig.body_shift = Vector3.ZERO
	fig.ik.twist = 0.0
	fig.ik.lean_dir = fwd
	fig.ik.hand_target = back - side * p.arm * 0.6
	if hold == Hold.TONGUE:
		w = 1.0 - clampf(hold_t / TONGUE_REEL, 0.0, 1.0)
		fig.ik.hand_target = TongueRig.mouth_world(fig) + fwd * 0.08
		fig.ik.hand_w = lerpf(fig.ik.hand_w, 1.0, k)
	else:
		fig.ik.hand_w = lerpf(fig.ik.hand_w, w, k)
	fig.ik.glove_target = back + side * p.arm * 0.6
	fig.ik.glove_face = fwd
	fig.ik.glove_fingers = Vector3.UP
	fig.ik.glove_w = lerpf(fig.ik.glove_w, w, k)
	fig.ik.crouch = lerpf(fig.ik.crouch, w * p.hip * 0.3, k)
	fig.ik.lean = lerpf(fig.ik.lean, w * 0.3, k)


## Watch the ball in: find where the rules will let him catch it (the first
## point of its path inside his catch radius) and get the glove there in time.
func _track(dt: float, ball: Ball, catch_r: float, catch_h: float) -> void:
	var path := ball.predict_path(STEP, int(LOOKAHEAD / STEP))
	var best := -1
	var best_d := INF
	var first_in := -1
	var here := Vector2(f.position.x, f.position.z)
	var pts: Array[Vector3] = [ball.position]
	pts.append_array(Array(path))
	for i in pts.size():
		var p: Vector3 = pts[i]
		if p.y - f.position.y > catch_h + 0.3 or not f.can_catch(p.y - f.position.y):
			continue
		var d := Vector2(p.x, p.z).distance_to(here)
		if d < best_d:
			best_d = d
			best = i
		if d < catch_r and first_in < 0:
			first_in = i
	var want := 0.0
	var t := 0.0
	if best >= 0 and best_d < catch_r + 0.6:
		var idx := first_in if first_in >= 0 else best
		t = idx * STEP
		reach_point = pts[idx]
		want = clampf(1.0 - (t - 0.1) / (LOOKAHEAD - 0.15), 0.0, 1.0)
	reach_w = lerpf(reach_w, want, clampf(dt * 14.0, 0.0, 1.0))
	if reach_w < 0.02:
		_relax(dt, 6.0)
		return
	var to := Vector3(reach_point.x - f.position.x, 0, reach_point.z - f.position.z)
	if reach_w > 0.25 and to.length() > 0.15:
		# square up to the ball (keeps the glove side toward it a touch)
		fig.face(to.rotated(Vector3.UP, -0.25))
	var prop := fig.proportions()
	if magic():
		_point_wand(reach_point, reach_w)
		return
	# out of reach and low with no time left: lay out for it
	# (judged on how close the ball will pass him, not where the glove first touches it)
	if auto_dive and f.dive_move.auto and dive_t < 0.0 and want > 0.7 and t < 0.24 and best_d > prop.arm * 0.9 + prop.hip * 0.3 \
			and best_d < catch_r + 0.5 and reach_point.y - f.position.y < prop.shoulder:
		dive_t = 0.0
		dive_dir = to.normalized()
		dive_len = to.length()
		fig.play("catch", 0.2)
	FieldingPose.aim(fig, reach_point, reach_w)


## Tratchuar points the wand at the ball (right arm), no glove.
func _point_wand(at: Vector3, w: float) -> void:
	var ik := fig.ik
	if ik == null:
		return
	var p := fig.proportions()
	var sh: Vector3 = f.position + Vector3.UP * p.shoulder
	var dir: Vector3 = (at - sh).normalized()
	ik.hand_target = sh + dir * p.arm * 0.95
	ik.hand_w = w
	ik.glove_w = lerpf(ik.glove_w, 0.0, 0.2)
	ik.lean = w * 0.15
	ik.lean_dir = dir
	ik.crouch = 0.0


## Ball in the glove: bring it to the chest, the bare hand comes over to meet it.
func _tick_transfer(dt: float) -> void:
	var ik := fig.ik
	if ik == null:
		return
	var p := fig.proportions()
	var fwd := fig.global_transform.basis.z.normalized()
	var side := fig.global_transform.basis.x.normalized()
	var chest: Vector3 = f.position + Vector3.UP * (p.shoulder * 0.86) + fwd * p.arm * 0.6 + side * 0.04
	if dive_t >= 0.0:
		chest = fig.glove_world()   # lying down: glove stays where it is
	var k := clampf(hold_t / 0.24, 0.0, 1.0)
	if hold == Hold.GLOVE:
		# glove sticks where it caught, easing in toward the body
		var start := reach_point if reach_w > 0.1 else chest
		FieldingPose.aim(fig, start.lerp(chest, k * k), 1.0)
		ik.glove_face = (fwd * 0.3 - side * 0.7 + Vector3.UP * 0.2).normalized()
		ik.glove_fingers = Vector3.UP
		ik.hand_w = lerpf(ik.hand_w, 0.0, 0.3)
	else:
		var kt := clampf((hold_t - GLOVE_TIME) / maxf(transfer_len - GLOVE_TIME, 0.05), 0.0, 1.0)
		FieldingPose.aim(fig, chest, 1.0 - kt * 0.6)
		ik.crouch *= 0.9
		ik.lean *= 0.9
		ik.glove_face = (fwd * 0.3 - side * 0.7 + Vector3.UP * 0.2).normalized()
		ik.glove_fingers = Vector3.UP
		# throwing hand into the glove, then back up and out to the throwing slot
		ik.hand_target = chest - side * 0.06
		ik.hand_w = sin(kt * PI) * 1.0
	reach_w = lerpf(reach_w, 0.0, clampf(dt * 4.0, 0.0, 1.0))


func _tick_tag(dt: float) -> void:
	tag_t += dt
	var k := tag_t / TAG_TIME
	if k >= 1.0:
		tag_t = -1.0
		return
	var p := fig.proportions()
	var w := sin(k * PI)
	var low := tag_point
	low.y = f.position.y + p.hip * 0.45
	var to := low - f.position
	to.y = 0
	if to.length() > p.arm * 1.2:
		low = f.position + to.normalized() * p.arm * 1.2 + Vector3.UP * (low.y - f.position.y)
	if magic():
		_point_wand(low, w)
		return
	fig.face(to)
	FieldingPose.aim(fig, low, w)
	fig.ik.glove_face = Vector3.DOWN
	fig.ik.glove_fingers = to.normalized() if to.length() > 0.01 else fig.global_transform.basis.z


func _dive_len() -> float:
	return f.dive_move.total_time


func _dive_up() -> float:
	return f.dive_move.get_up


## Dives move the whole body: launch, lie there a beat, get up.
func _tick_body(dt: float) -> void:
	if dive_t < 0.0:
		if fig.body_tilt != Vector2.ZERO:
			fig.body_tilt = fig.body_tilt.lerp(Vector2.ZERO, clampf(dt * 10.0, 0.0, 1.0))
			if fig.body_tilt.length() < 0.01:
				fig.body_tilt = Vector2.ZERO
		return
	dive_t += dt
	var p := fig.proportions()
	# a button dive has moved his feet already
	var reach: float = 0.0 if f.diving() else minf(dive_len - p.arm * 0.6, p.hip * 1.4)
	var lie := 0.0
	var fall := f.dive_move.fall
	var up_at := _dive_len() - _dive_up()
	if dive_t < fall:
		lie = f.dive_move.fall_curve(dive_t / fall)
	elif dive_t < up_at:
		lie = 1.0
	elif dive_t < _dive_len():
		lie = 1.0 - smoothstep(0.0, 1.0, (dive_t - up_at) / _dive_up())
	else:
		dive_t = -1.0
		lie = 0.0
	fig.face(dive_dir)
	fig.body_tilt = Vector2(0.0, lie * f.dive_move.tilt)
	var arc: float = sin(clampf(dive_t / fall, 0.0, 1.0) * PI) * p.hip * f.dive_move.hop if dive_t < fall else 0.0
	fig.body_shift = dive_dir * reach * lie + Vector3.UP * (arc + minf(p.hip * 0.18, 0.12) * lie)
