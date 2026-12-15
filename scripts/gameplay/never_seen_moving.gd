class_name NeverSeenMoving
extends Node
## The Entity's gimmick: it is never seen moving. Added as a child of a Runner
## or Fielder whose character has never_seen_moving set.
##
## The broadcast camera follows the ball, and the Entity is usually chasing the
## ball, so it is on camera nearly every time it moves. So on camera it moves
## like a stop-motion horror: the figure stands frozen in a pose while the body
## carries on at its normal speed underneath; every HOP_TIME it blinks out for a
## moment and is suddenly further along, in a different frozen pose. Nobody
## ever sees the step in between. Gameplay (where it really is, catch range,
## base running) is not affected on camera, only what you see.
##
## When it is close to making a play (reaching for the ball, catching,
## throwing, tagging, sliding) it snaps to where it really is and acts
## normally, so the glove and the ball line up.
##
## Off camera it moves OFF_SCREEN times as fast: look away, look back, and
## it's somewhere else.

const OFF_SCREEN := 1.6
const HOP_TIME := 0.32      # s frozen between hops
const HOP_JITTER := 0.12    # +/- s, so the rhythm isn't mechanical
const MAX_GAP := 3.2        # m: hop early if the body gets this far from the figure
const BLINK := 0.05         # s the figure is gone during a hop
const UNSEEN_DELAY := 0.15  # s off camera before it counts (no flicker at the frame edge)

var body: Node3D     # the Runner or Fielder
var figure: PlayerFigure
var seen := true
var hops := 0        # for tests

var _held := false           # the figure is pinned at _shown_pos
var _shown_pos := Vector3.ZERO
var _shown_yaw := 0.0
var _hop_in := HOP_TIME
var _blink_left := 0.0
var _unseen_t := 0.0
var _last_body := Vector3.INF
var _rng := RandomNumberGenerator.new()


func _init(body_: Node3D, figure_: PlayerFigure) -> void:
	body = body_
	figure = figure_
	process_priority = 100   # after the figure picks its animation this frame


## Speed multiplier for this frame (read by the movement code).
func speed_scale() -> float:
	return 1.0 if seen else OFF_SCREEN


func _process(dt: float) -> void:
	if _on_any_camera():
		_unseen_t = 0.0
		seen = true
	else:
		_unseen_t += dt
		seen = _unseen_t < UNSEEN_DELAY
	var pos := body.global_position
	var moving := _last_body != Vector3.INF and dt > 0.0 and pos.distance_to(_last_body) > 0.3 * dt
	_last_body = pos

	if not seen or _busy():
		_release()
		return
	if not _held:
		if not moving:
			# standing still on camera: frozen, not even breathing
			_set_anim_paused(true)
			return
		_hold_here()
	_hop_in -= dt
	if _blink_left > 0.0:
		_blink_left -= dt
		if _blink_left <= 0.0:
			figure.visible = true
	if _hop_in <= 0.0 or pos.distance_to(_shown_pos) > MAX_GAP:
		if moving:
			_hop()
		elif pos.distance_to(_shown_pos) > 0.05:
			_hop()   # it stopped: one last hop to where it stands
	_pin()


## Doing something with the ball (or sliding): show it where it really is.
func _busy() -> bool:
	if figure == null or figure.is_one_shot_playing():
		return true
	var a = body.get("anim")
	if a is FielderAnim:
		var fa := a as FielderAnim
		if fa.hold != FielderAnim.Hold.NONE or fa.reach_w > 0.05 or fa.dive_t >= 0.0 \
				or fa.tag_t >= 0.0 or fa.throw_t >= 0.0 or fa.tongue_t >= 0.0:
			return true
	if body.get("has_ball"):
		return true
	return false


func _hold_here() -> void:
	_held = true
	_shown_pos = body.global_position
	_shown_yaw = figure.rotation.y
	_hop_in = _next_hop()
	_freeze_new_pose()


## Blink out and reappear where the body really is, in a new frozen pose.
func _hop() -> void:
	hops += 1
	_shown_pos = body.global_position
	_shown_yaw = figure.rotation.y   # the movement code faces the figure where it's going
	_hop_in = _next_hop()
	_blink_left = BLINK
	figure.visible = false
	_freeze_new_pose()


func _pin() -> void:
	figure.global_position = _shown_pos
	figure.rotation.y = _shown_yaw
	_set_anim_paused(true)


func _release() -> void:
	_set_anim_paused(false)
	if not _held:
		return
	_held = false
	_blink_left = 0.0
	figure.visible = true
	figure.position = Vector3.ZERO


func _freeze_new_pose() -> void:
	var anim := figure.anim if figure else null
	if anim == null or anim.current_animation == "":
		return
	var len := anim.current_animation_length
	if len > 0.0:
		anim.seek(_rng.randf() * len, true)


func _set_anim_paused(paused: bool) -> void:
	if figure and figure.anim:
		if paused:
			figure.anim.speed_scale = 0.0
		elif figure.anim.speed_scale == 0.0:
			figure.anim.speed_scale = 1.0


func _next_hop() -> float:
	return HOP_TIME + _rng.randf_range(-HOP_JITTER, HOP_JITTER)


func _on_any_camera() -> bool:
	var p := body.global_position + Vector3.UP
	var vp := body.get_viewport()
	var cams: Array[Camera3D] = []
	if vp and vp.get_camera_3d():
		cams.append(vp.get_camera_3d())
	# split screen: every viewport's camera counts as being watched
	for svp in body.get_tree().root.find_children("*", "SubViewport", true, false):
		var c := (svp as SubViewport).get_camera_3d()
		if c and not cams.has(c) and (svp as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED:
			cams.append(c)
	for c in cams:
		if c.is_position_in_frustum(p):
			return true
	return false
