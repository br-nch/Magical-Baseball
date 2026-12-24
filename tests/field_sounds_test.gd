extends SceneTree
## Pitching, fielding and umpire sounds: what plays when. Run:
##   godot --headless --fixed-fps 60 -s tests/field_sounds_test.gd

const DT := 1.0 / 60.0

## Holds whatever buttons the test says.
class Scripted extends InputSource:
	var down := 0
	func poll(_m) -> InputFrame:
		return finish(InputFrame.new(), down)


var m: MatchController
var bat := Scripted.new()
var fld := Scripted.new()
var fails := 0


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ids: Array[StringName] = [&"sonnet"]
	ids.append_array(RosterFactory.random_ids(rng, 8, ids))
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, ids)
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, RosterFactory.random_ids(rng, 9, ids))
	m = MatchController.new()
	var sources: Array[InputSource] = [bat, fld]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)
	m.set_physics_process(false)
	m.audible = true


func _process(_dt: float) -> bool:
	m.sounds.set_physics_process(false)
	_files()
	_run()
	print("field_sounds_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


## Every name FieldSounds can ask for has a file.
func _files() -> void:
	for n in ["pitch", "swing", "swing_big", "mitt", "glove", "bobble", "throw", "tag", "base", "step", "land",
			"dive", "slide", "bounce_dirt", "bounce_grass", "fence_tin", "hit_wood", "hit_metal", "hit_leaves", "hit_donut"]:
		_check("field/" + n, Sfx.stream("field/" + n) != null)
	for n in ["play_ball", "strike", "strikeout", "ball_one", "ball_two", "ball_three", "walk", "out", "safe", "foul"]:
		_check("umpire/" + n, Sfx.stream("umpire/" + n) != null)


## Runs the match for a while and lists every sound it played, in order.
func _run_for(s: float) -> Array[String]:
	var heard: Array[String] = []
	for i in roundi(s / DT):
		Sfx.last_played = &""
		m._physics_process(DT)
		if Sfx.last_played != &"":
			heard.append(String(Sfx.last_played))
		Sfx.last_played = &""
		m.sounds._physics_process(DT)
		if Sfx.last_played != &"":
			heard.append(String(Sfx.last_played))
	return heard


func _pitch(button: int, off_plate := false) -> Array[String]:
	m._begin_pitch()
	m.mound_off[m.fld_team()] = Vector2(MatchController.MOUND_HALF_X if off_plate else 0.0, 0.0)
	_run_for(0.5)
	fld.down = button
	_run_for(DT * 2)
	fld.down = 0
	return _run_for(2.0)


func _run() -> void:
	_check("play ball", "umpire/play_ball" in _run_for(1.5))

	var fast := _pitch(InputFrame.A)
	_check("a taken strike: pitch, mitt, call %s" % [fast], ",".join(fast) == "field/pitch,field/mitt,umpire/strike")
	m.state.reset_count()
	var slow := _pitch(InputFrame.B)
	_check("a changeup sounds the same leaving the hand", slow.size() > 0 and slow[0] == fast[0])

	m.state.reset_count()
	m.state.strikes = 2
	m._strike("test")
	_check("strike three", _run_for(0.5).has("umpire/strikeout"))
	m.state.reset_count()
	m.state.balls = 1
	m._ball()
	_check("the umpire counts the balls", _run_for(0.5).has("umpire/ball_two"))

	# what the ball hits
	m._begin_pitch()
	m.phase = MatchController.Phase.PLAY_OVER
	m.result_wait = INF
	m.ball.launch(Vector3(0, 3, -10), Vector3(0, 0, -2))
	_check("a hop on the infield", _run_for(1.5).has("field/bounce_dirt"))
	m.ball.launch(Vector3(0, 3, -38), Vector3(0, 0, -2))
	_check("a hop in the outfield", _run_for(1.5).has("field/bounce_grass"))
	m.ball.allow_exit = false
	for w in [["left: tin", -0.6, "field/fence_tin"], ["center: planks", 0.05, "field/hit_wood"]]:
		var out := Vector3(sin(w[1]), 0, -cos(w[1]))
		m.ball.launch(out * (m.stage.fence_distance(w[1]) - 3.0) + Vector3.UP, out * 15.0 + Vector3.UP * 2.0)
		_check("off the wall in " + w[0], _run_for(0.5).has(w[2]))
	_run_for(3.0)
	var still := _run_for(3.0)
	_check("a ball lying still is quiet %s" % [still], still.is_empty())
