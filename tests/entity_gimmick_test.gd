extends SceneTree
## The Entity is never seen moving: slow and frozen on camera, fast off it.
##   godot --headless -s tests/entity_gimmick_test.gd

var cam: Camera3D
var r: Runner
var frame := 0
var fails := 0


func _initialize() -> void:
	cam = Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 1, 6)
	cam.make_current()
	var team := TeamData.new()
	r = Runner.new()
	root.add_child(r)
	# the Entity has the gimmick shelved for now: test it on a copy with it on
	var c: CharacterData = CharacterDB.instance(&"entity").duplicate()
	c.never_seen_moving = true
	r.setup(c, 0, 0, team, Vector3.ZERO)


func _process(_dt: float) -> bool:
	frame += 1
	if frame == 3:
		_check(r.gimmick != null, "the Entity gets the gimmick")
		_check(r.gimmick.seen and r.current_speed() < r.speed, "on camera: slower than its stat")
		_check(r.figure.anim == null or r.figure.anim.speed_scale == 0.0, "on camera: frozen pose")
		cam.rotation_degrees.y = 180.0   # look away
	if frame == 6:
		_check(not r.gimmick.seen and r.current_speed() > r.speed * 2.0, "off camera: very fast")
		var plain := Runner.new()
		root.add_child(plain)
		plain.setup(CharacterDB.instance(&"seamus"), 0, 0, TeamData.new(), Vector3.ZERO)
		_check(plain.gimmick == null and plain.current_speed() == plain.speed, "others unaffected")
		print("entity_gimmick_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
		quit(1 if fails > 0 else 0)
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)
