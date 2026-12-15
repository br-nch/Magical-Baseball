extends SceneTree
## Dev helper: side or front shots of the pitcher before and during the pitch.
## xvfb-run godot --path . -s res://tests/pitch_height_shots.gd -- --bots --out=DIR [--view=side|front|game]
## Cycles the pitch height (middle, low = crouch, high = tiptoe) every pitch.

var out := "user://pitcher_shots"
var cam: Camera3D
var t := 0.0
var n := 0
var heights := [0.0, 1.0, -1.0]
var side := 1.0
var view := "side"
var max_shots := 36


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--side="):
			side = float(a.trim_prefix("--side="))
		if a.begins_with("--view="):
			view = a.trim_prefix("--view=")
		if a.begins_with("--max="):
			max_shots = int(a.trim_prefix("--max="))
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://main.tscn")
	cam = Camera3D.new()
	cam.fov = 35


func _process(dt: float) -> bool:
	t += dt
	var main := current_scene
	if main == null or not ("match_node" in main) or main.match_node == null:
		return false
	var m: MatchController = main.match_node
	if not m.is_inside_tree() or m.fielders.is_empty():
		return false
	if cam.get_parent() == null:
		m.add_child(cam)
	var p := m.pitcher()
	if p == null:
		return false
	var pitch_no := n / 12
	if m.phase == MatchController.Phase.PRE_PITCH:
		m.mound_off[m.fld_team()] = Vector2(0, heights[pitch_no % heights.size()] * MatchController.MOUND_FWD)
		m._place_pitcher()
	var fwd := p.global_transform.basis.z.normalized()
	var sd := p.global_transform.basis.x.normalized() * side
	if view == "front":
		cam.global_position = p.global_position + fwd * 3.2 + sd * 1.2 + Vector3.UP * 1.1
		cam.look_at(p.global_position + Vector3.UP * 0.8)
	else:
		cam.global_position = p.global_position + sd * 4.0 + fwd * 0.6 + Vector3.UP * 1.0
		cam.look_at(p.global_position + Vector3.UP * 0.9 + fwd * 0.6)
	cam.current = view != "game"
	if m.phase in [MatchController.Phase.PRE_PITCH, MatchController.Phase.WINDUP] and t > 0.12:
		t = 0.0
		var img := root.get_texture().get_image()
		img.save_png("%s/p%02d_%s_%.2f.png" % [out, n, MatchController.Phase.keys()[m.phase], heights[pitch_no % heights.size()]])
		n += 1
		if n >= max_shots:
			quit()
	return false
