extends SceneTree
## Dev helper: close-up frames of the pitcher from the set through the release.
##   xvfb-run godot --fixed-fps 60 --resolution 640x360 --path . -s res://tests/pitcher_shots.gd -- --bots --nohud --out=/tmp/pshots
var main: Node
var cam: Camera3D
var out := "/tmp/pshots"
var tick := 0
var n := 0
var pitches := 0
var last_phase := -1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv[0] == "out": out = kv[1]
	DirAccess.make_dir_recursive_absolute(out)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	cam = Camera3D.new()
	cam.fov = 40
	root.add_child(cam)


func _process(_d: float) -> bool:
	tick += 1
	var m: MatchController = main.match_node if main else null
	if m == null:
		return false
	var on := m.phase in [MatchController.Phase.PRE_PITCH, MatchController.Phase.WINDUP, MatchController.Phase.PITCH_FLIGHT]
	RenderingServer.render_loop_enabled = on
	if m.phase == MatchController.Phase.WINDUP and last_phase != MatchController.Phase.WINDUP:
		pitches += 1
	last_phase = m.phase
	if not on:
		if pitches >= 1:
			quit()
		return false
	var p := m.pitcher()
	var c := p.position + Vector3.UP * 0.9
	cam.current = true
	cam.look_at_from_position(c + Vector3(2.8, 0.5, 2.4), c)
	if tick % 3 == 0:
		n += 1
		root.get_viewport().get_texture().get_image().save_png("%s/p_%04d.png" % [out, n])
	return false
