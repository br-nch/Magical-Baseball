extends SceneTree
## Dev helper: renders a row of fielders holding IK poses.
## xvfb-run godot --path . -s res://tests/pose_lab.gd -- out=/tmp/x.png model=stilts
var frames := 0
var figs: Array = []
var markers: Array = []
var out := "/tmp/pose.png"
var cases := [
	# target relative to feet (x right, y up, z forward), crouch, lean
	[Vector3(0.0, 0.12, 0.6), 0.0, 0.0],
	[Vector3(0.3, 0.6, 0.5), 0.0, 0.0],
	[Vector3(0.2, 1.1, 0.5), 0.0, 0.0],
	[Vector3(0.2, 1.9, 0.3), 0.0, 0.0],
	[Vector3(-0.4, 0.9, 0.4), 0.0, 0.0],
	[Vector3(0.8, 0.7, 0.3), 0.0, 0.0],
	[Vector3(1.0, 0.15, 0.6), 0.0, 0.0],
	[Vector3(-0.9, 0.3, 0.6), 0.0, 0.0],
]
var model := ""
var anim := "idle"
var anim_t := 0.3

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"out": out = kv[1]
			"model": model = kv[1]
			"anim": anim = kv[1]
			"t": anim_t = float(kv[1])
	var park := ClassicPark.new()
	root.add_child(park)
	park.build()
	var cam := Camera3D.new()
	root.add_child(cam)
	var sc := 2.0 if model == "stilts" else 1.0
	cam.look_at_from_position(Vector3(1.0 * sc, 1.4 * sc, -10 + 6.5 * sc), Vector3(5 * sc - 4, 0.6 * sc, -10))
	cam.fov = 50
	for i in cases.size():
		var f := PlayerFigure.new()
		root.add_child(f)
		f.position = Vector3(-4 + i * 1.6 * sc, 0, -10)
		f.build(Color(0.8, 0.2, 0.2), Color.WHITE, Color(0.9, 0.7, 0.55), model == "tratchuar", model != "tratchuar", 1.0, model)
		f.rotation.y = 0.5
		figs.append(f)
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24
		m.mesh = sm
		root.add_child(m)
		markers.append(m)

func _process(_d: float) -> bool:
	frames += 1
	for i in figs.size():
		var f: PlayerFigure = figs[i]
		if frames == 1:
			f.play(anim, anim_t)
			f.anim.pause()
		var c: Array = cases[i]
		var sc := 2.0 if model == "stilts" else 1.0
		var t: Vector3 = f.global_transform * (c[0] * Vector3(1, sc if model == "stilts" and c[0].y > 1.0 else 1.0, 1))
		markers[i].global_position = t
		FieldingPose.aim(f, t, 1.0)
	if frames == 8:
		root.get_viewport().get_texture().get_image().save_png(out)
		quit()
	return false
