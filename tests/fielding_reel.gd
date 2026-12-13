extends SceneTree
## Dev helper: records close-ups of fielding plays from a CPU game.
##   xvfb-run godot --fixed-fps 60 --path . -s res://tests/fielding_reel.gd -- --bots --testchars --reel=/tmp/reel --reel-plays=6
## Writes frames (every other tick, 30 fps) of each ball in play to DIR/play_NN/.
var main: Node
var cam: Camera3D
var out := "/tmp/reel"
var max_plays := 6
var plays := 0
var tick := 0
var recording := false
var frame := 0
var focus := Vector3.ZERO
var after := 0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv[0] == "reel": out = kv[1]
		if kv[0] == "reel-plays": max_plays = int(kv[1])
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	cam = Camera3D.new()
	cam.fov = 45
	root.add_child(cam)


func _focus_fielder(m: MatchController) -> Fielder:
	if m.holder:
		return m.holder
	if m.throw_receiver:
		return m.throw_receiver
	var best: Fielder
	var bd := INF
	var land := m.ball.position
	for f in m.fielders:
		var d := Vector2(f.position.x - land.x, f.position.z - land.z).length()
		if d < bd:
			bd = d
			best = f
	return best


func _process(_d: float) -> bool:
	tick += 1
	var m: MatchController = main.match_node if main else null
	if m == null:
		return false
	var live := m.phase == MatchController.Phase.IN_PLAY
	if live and not recording:
		recording = true
		plays += 1
		frame = 0
		after = 0
		DirAccess.make_dir_recursive_absolute("%s/play_%02d" % [out, plays])
		print(">play ", plays)
	if recording:
		var f := _focus_fielder(m)
		var target := f.position + Vector3.UP * 0.8 if f else m.ball.position
		target = target.lerp(m.ball.position, 0.35)
		focus = target if frame == 0 else focus.lerp(target, 0.12)
		var from_home := Vector3(focus.x, 0, focus.z).normalized()
		if from_home.length() < 0.1:
			from_home = Vector3(0, 0, -1)
		var side := from_home.cross(Vector3.UP).normalized()
		cam.current = true
		cam.look_at_from_position(focus - from_home * 6.5 + side * 2.5 + Vector3.UP * 2.2, focus)
		if tick % 2 == 0:
			frame += 1
			root.get_viewport().get_texture().get_image().save_png("%s/play_%02d/f_%04d.png" % [out, plays, frame])
		if not live:
			after += 1
			if after > 30:
				recording = false
				cam.current = false
				if plays >= max_plays:
					quit()
	return false
