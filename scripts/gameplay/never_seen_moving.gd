class_name NeverSeenMoving
extends Node
## The Entity's gimmick: it is never seen moving. Added as a child of a Runner
## or Fielder whose character has never_seen_moving set.
##
## Off camera it covers ground at OFF_SCREEN times its speed. On camera it
## drifts at ON_SCREEN times its speed frozen in one pose (no run cycle, no
## lean), like a statue sliding along, so a player controlling it can still
## field and run. The result: look away, look back, and it's somewhere else.

const ON_SCREEN := 0.75
const OFF_SCREEN := 2.4

var body: Node3D     # the Runner or Fielder
var figure: PlayerFigure
var seen := true


func _init(body_: Node3D, figure_: PlayerFigure) -> void:
	body = body_
	figure = figure_
	process_priority = 100   # after the figure picks its animation this frame


## Speed multiplier for this frame (read by the movement code).
func speed_scale() -> float:
	return ON_SCREEN if seen else OFF_SCREEN


func _process(_dt: float) -> void:
	seen = _on_any_camera()
	if figure and figure.anim:
		figure.anim.speed_scale = 0.0 if seen else 1.0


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
