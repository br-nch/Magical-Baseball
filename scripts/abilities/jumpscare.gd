class_name Jumpscare
extends Power
## The Entity: with the ball in hand during a play, the screen cuts to static,
## he lunges out of it, and when the picture comes back he stands right behind
## the lead runner who is caught between bases. Costs a star. The tag is still
## the player's to make: the runner is scared stiff for a moment, then bolts.
##
## The move itself happens at once, inside the tick the button was pressed, so
## the rules never see a half-finished jump; JumpscareCut only freezes the
## match and covers the cut.

## This close to any base (m) counts as "on or nearly on" it. More than GAP
## plus a base's touching distance, so he never lands on a bag and gets a
## force out for free.
const NEAR_BASE := 2.7
const GAP := 1.4               # m behind the runner: just out of tagging reach
const STARTLE := 0.9           # s the runner is frozen once play resumes
const PILE_UP := 1.5           # m: runners who would get this close to him while he's frozen freeze too, or they'd run past him and be out
const CPU_SURE_OUT := 0.3     # s: the CPU saves the star if a throw beats some runner by this much

var prey: Runner               # who he last appeared behind (the CPU chases him)


func display_name() -> String:
	return AbilityDB.power_name(&"jumpscare")


func is_active_power() -> bool:
	return true


func used_with_ball() -> bool:
	return true


func activate(m) -> bool:
	# only in a live play with the ball in his hand, and not halfway through a throw
	if m.phase != MatchController.Phase.IN_PLAY or m.holder == null or m.holder.power != self or m.pending_throw >= 0:
		return false
	if m.state.stars[m.fld_team()] <= 0:
		m.hud.flash("NO STARS LEFT", Color(1, 0.6, 0.6), 0.8)
		return false
	var r := find_prey(m)
	if r == null:
		m.hud.flash("NO ONE TO SCARE", Color(0.8, 0.8, 0.8), 0.8)
		return false
	m.state.stars[m.fld_team()] -= 1
	_appear_behind(r, m)
	# the attract game behind the menus has no HUD: no full-screen scares there
	if m.hud.visible:
		m.add_child(JumpscareCut.new(m, owner_character))
	m.crowd.react(&"gasp")   # heard once play resumes
	return true


## The runner furthest around the bases who isn't on or nearly on one.
static func find_prey(m) -> Runner:
	var best: Runner = null
	for r: Runner in m.runners:
		if not r.live() or _near_base(r, m):
			continue
		if best == null or m._path_progress(r) > m._path_progress(best):
			best = r
	return best


static func _near_base(r: Runner, m) -> bool:
	for b in 4:
		if m._flat_dist(r.position, m.base_pos(b)) < NEAR_BASE:
			return true
	return false


func _appear_behind(r: Runner, m) -> void:
	var f: Fielder = m.holder
	# behind = away from the base he is running to, whichever way that is
	var ahead: Vector3 = m.base_pos(r.heading) - r.position
	ahead.y = 0.0
	ahead = ahead.normalized()
	f.stand_up()
	f.position = m.stage.clamp_in_play(r.position - ahead * GAP)
	f.position.y = m.stage.stand_height(f.position.x, f.position.z)
	f.figure.face(ahead)
	m.run_to_base = -1
	m.queued_throw = -1
	m.ball.position = f.hand_pos()
	m.camera.follow_point = m.ball.position
	m.camera.snap()
	prey = r
	r.startle(STARTLE)
	for o: Runner in m.runners:
		if o != r and o.live() and m._path_progress(o) < m._path_progress(r) and m._flat_dist(o.position, r.position) < o.current_speed() * STARTLE + PILE_UP:
			o.startle(STARTLE)
	m._log("jumpscare: %s appears behind the runner from %d" % [f.pos_name, r.start_base])


func on_fielder_reset(_f: Fielder) -> void:
	prey = null


## The CPU spends the star when no throw or run is sure to get anybody, then goes
## after the runner he scared for as long as he can still be caught.
func cpu_with_ball(f: Fielder, m, input: InputFrame) -> int:
	if prey and prey.live() and not _near_base(prey, m) and m._flat_dist(prey.position, f.position) < GAP * 2.0:
		var to := prey.position - f.position
		input.stick = Vector2(to.x, -to.z).normalized()
		return 0
	if prey or m.state.stars[m.fld_team()] <= 0:
		return 0   # once a play is enough
	if find_prey(m) == null:
		return 0
	for o: Runner in m.runners:
		if m.out_margin(o) >= CPU_SURE_OUT:
			return 0
	return InputFrame.RB
