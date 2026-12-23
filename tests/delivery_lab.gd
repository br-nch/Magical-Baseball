extends SceneTree
## Dev helper: a pitching delivery frame by frame, as a contact sheet, plus how
## far the throwing hand, elbow and head move each frame (to spot pops).
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path . -s res://tests/delivery_lab.gd -- model=pierrot kind=control out=/tmp/d.png
## views: side (from third base), front (from the plate), cam (from behind the
## plate, high), step = clip frames between pictures, stats=1 prints numbers only.
var model := "pierrot"
var kind := "control"
var out := "/tmp/delivery.png"
var view := "side"
var from := 0.0
var to := 46.0
var step := 2.0
var stats := false
const CELL := Vector2i(300, 330)
const COLS := 8
var fig: PlayerFigure
var cam: Camera3D
var f := 0.0
var wait := 0
var shots: Array[Image] = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"model": model = kv[1]
			"kind": kind = kv[1]
			"out": out = kv[1]
			"view": view = kv[1]
			"from": from = float(kv[1])
			"to": to = float(kv[1])
			"step": step = float(kv[1])
			"stats": stats = true
	_build.call_deferred()


func _build() -> void:
	root.size = CELL
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.5, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.light_energy = 1.1
	root.add_child(sun)
	fig = PlayerFigure.new()
	root.add_child(fig)
	fig.build(Color(0.75, 0.15, 0.15), Color(0.15, 0.15, 0.3), Color(0.96, 0.95, 0.93), false, true, 1.0, model)
	cam = Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	var tall: float = fig.proportions().shoulder
	var c := Vector3(0, tall * 0.75, 0.2)
	var d := tall * 4.0
	var eyes := {"side": Vector3(-1, 0.1, 0.12), "front": Vector3(0, 0.15, 1), "cam": Vector3(-0.35, 0.3, 1), "glove": Vector3(1, 0.1, 0.1)}
	var eye: Vector3 = eyes[view]
	cam.look_at_from_position(c + eye.normalized() * d, c)
	cam.current = true
	f = from
	fig.set_physics_process(false)
	_seek()


func _seek() -> void:
	fig.anim.play("pitch_" + kind)
	fig.anim.seek(f / PoseRig.FPS, true)
	fig.anim.pause()


var last := {}

func _process(_d: float) -> bool:
	if cam == null:
		return false
	wait += 1
	if wait < (2 if stats else 4):
		return false
	wait = 0
	var line := "%5.1f" % f
	for b in ["hand.R", "forearm.R", "hand.L", "head", "foot.L", "foot.R"]:
		var p := fig.skeleton.get_bone_global_pose(fig.skeleton.find_bone(b)).origin
		line += "  %s (%5.2f %5.2f %5.2f) %5.1fcm" % [b, p.x, p.y, p.z, 100 * p.distance_to(last.get(b, p))]
		last[b] = p
	if stats:
		print(line)
	else:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		shots.append(im)
	f += step
	if f <= to:
		_seek()
		return false
	if not stats:
		var rows := ceili(shots.size() / float(COLS))
		var sheet := Image.create(CELL.x * COLS, CELL.y * rows, false, Image.FORMAT_RGB8)
		for i in shots.size():
			sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(i % COLS * CELL.x, i / COLS * CELL.y))
		sheet.save_png(out)
	quit()
	return true
