extends SceneTree
## The Entity is never seen moving: on camera it hops between frozen poses
## (its body keeps its normal speed underneath), off camera it's fast.
##   godot --headless -s tests/entity_gimmick_test.gd

var cam: Camera3D
var r: Runner
var frame := 0
var fails := 0
var pinned_frames := 0
var figure_moves := 0
var last_fig := Vector3.INF


func _initialize() -> void:
	cam = Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 1, 12)
	cam.make_current()
	var team := TeamData.new()
	r = Runner.new()
	root.add_child(r)
	r.setup(CharacterDB.instance(&"entity"), 0, 0, team, Vector3(-3, 0, 0))


func _process(dt: float) -> bool:
	frame += 1
	if frame == 3:
		_check(r.gimmick != null, "the Entity gets the gimmick")
		_check(r.gimmick.seen and is_equal_approx(r.current_speed(), r.speed), "on camera: its normal speed")
	if frame >= 3 and frame < 63:
		# (checked before this frame's locomotion call, which the gimmick overrides after)
		if r.figure.anim and r.figure.anim.speed_scale == 0.0:
			pinned_frames += 1
		# run across the screen at its speed for a second
		r.position.x += r.current_speed() * dt * 0.5
		r.figure.face(Vector3.RIGHT)
		r.figure.locomotion(r.current_speed())
		var fp := r.figure.global_position
		if last_fig != Vector3.INF and fp.distance_to(last_fig) > 0.001:
			figure_moves += 1
		last_fig = fp
	if frame == 63:
		_check(r.gimmick.hops >= 2, "on camera: it hops (%d hops)" % r.gimmick.hops)
		_check(figure_moves <= r.gimmick.hops + 1, "on camera: never seen moving between hops (%d moves)" % figure_moves)
		_check(pinned_frames > 50, "on camera: frozen pose")
		cam.rotation_degrees.y = 180.0   # look away
	if frame == 80:
		_check(not r.gimmick.seen and r.current_speed() > r.speed * 1.3, "off camera: fast")
		_check(r.figure.position == Vector3.ZERO and r.figure.visible, "off camera: figure back on its body")
		var plain := Runner.new()
		root.add_child(plain)
		plain.setup(CharacterDB.instance(&"gary"), 0, 0, TeamData.new(), Vector3.ZERO)
		_check(plain.gimmick == null and plain.current_speed() == plain.speed, "others unaffected")
		print("entity_gimmick_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
		quit(1 if fails > 0 else 0)
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)
