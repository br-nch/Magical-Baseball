extends SceneTree
## One-handed batters (their bat hangs off one hand's bone) bat from that
## hand's side, and the bat stays in that hand through stance, swing and bunt
## without the arm jumping. Run:
##   godot --headless --fixed-fps 60 -s tests/one_hand_test.gd

var fails := 0
var cases: Array = []
var fig: PlayerFigure
var anim: BatterAnimator
var who := ""
var step := 0
var grip := -1.0
var last := Vector3.ZERO
var worst_grip := 0.0
var worst_jump := 0.0


func _init() -> void:
	process_frame.connect(_tick)


func _start(c: CharacterData, kind: String) -> void:
	who = "%s %s" % [c.id, kind]
	fig = PlayerFigure.new()
	root.add_child(fig)
	fig.build(Color.RED, Color.WHITE, c.skin_color, true, false, 1.0, c.model_id, c.bat_id)
	c.face_pitcher(null)
	var side := 1.0 if c.bats_left else -1.0
	fig.position = Vector3(side, 0, 0)
	fig.face(Vector3(-side, 0, 0))
	if c.bats_left:
		fig.mirror()
	anim = BatterAnimator.attach(fig)
	anim.aim_world = Vector3(0.1, 0.7, 0)
	step = 0
	grip = -1.0
	worst_grip = 0.0
	worst_jump = 0.0
	fig.posed.connect(_measure)


func _measure() -> void:
	if step < 10:
		return
	var sk := fig.skeleton
	var hand := sk.get_bone_global_pose(sk.find_bone("hand.L")).origin
	var elbow := sk.get_bone_global_pose(sk.find_bone("forearm.L")).origin
	var bat := sk.get_bone_global_pose(sk.find_bone("bat_socket")).origin
	var d := hand.distance_to(bat)
	if grip < 0.0:
		grip = sk.get_bone_global_rest(sk.find_bone("hand.L")).origin.distance_to(sk.get_bone_global_rest(sk.find_bone("bat_socket")).origin)
	else:
		worst_jump = maxf(worst_jump, elbow.distance_to(last))
	last = elbow
	worst_grip = maxf(worst_grip, absf(d - grip))


func _tick() -> void:
	if step == 0 and fig == null:
		if cases.is_empty() and who == "":
			for c in CharacterDB.all():
				var f := PlayerFigure.new()
				root.add_child(f)
				f.build(Color.RED, Color.WHITE, c.skin_color, false, false, 1.0, c.model_id)
				var sk := f.skeleton
				if sk.get_bone_parent(sk.find_bone("bat_socket")) == sk.find_bone("hand.L"):
					_check(c.bats == CharacterData.Bats.LEFT, "%s bats from the left, the only hand on the bat" % c.id)
					for kind in ["contact", "power", "bunt"]:
						cases.append([c, kind])
				f.queue_free()
			_check(cases.size() >= 6, "found the one-handed batters")
		if cases.is_empty():
			print("one_hand_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
			quit(1 if fails > 0 else 0)
			return
		var next: Array = cases.pop_front()
		_start(next[0], next[1])
		return
	step += 1
	var kind := who.get_slice(" ", 1)
	if kind == "bunt" and step == 20:
		anim.set_bunt(true)
	if kind == "power" and step == 20:
		anim.start_charge()
	if kind == "power" and step > 20 and step < 60:
		anim.charge = (step - 20) / 40.0
	if step == 60:
		anim.swing(0.12, kind, 1.0 if kind == "power" else 0.0)
	if step == 120:
		print("%s: bat strays %.3f m from the hand, elbow moves %.3f m in a frame at most" % [who, worst_grip, worst_jump])
		# ordinary two-handed swings move the elbow 0.12 to 0.15 m in their fastest frame
		_check(worst_grip < 0.03, who + " keeps hold of the bat")
		_check(worst_jump < 0.16, who + " arm moves smoothly")
		fig.queue_free()
		fig = null
		step = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)
