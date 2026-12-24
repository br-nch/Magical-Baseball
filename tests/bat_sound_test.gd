extends SceneTree
## Which sound a ball makes off the bat. Run:
##   godot --headless --fixed-fps 60 -s tests/bat_sound_test.gd

var m: MatchController
var fails := 0


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ids: Array[StringName] = [&"butterfingers", &"blobber", &"tratchuar"]
	ids.append_array(RosterFactory.random_ids(rng, 6, ids))
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, ids)
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, RosterFactory.random_ids(rng, 9, ids))
	m = MatchController.new()
	var sources: Array[InputSource] = [BotInput.new(0), BotInput.new(1)]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)
	m.set_physics_process(false)


func _process(_dt: float) -> bool:
	_run()
	print("bat_sound_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
	return true


func _run() -> void:
	for n in ["sweet_soft", "sweet_firm", "sweet_hard", "sweet_crush", "end_soft", "end_hard", "handle_soft", "handle_hard",
			"skim_soft", "skim_hard", "tip", "bunt", "jelly_soft", "jelly_hard", "chime"]:
		_check("bat/%s has a file" % n, Sfx.stream("bat/" + n) != null)

	var steps := [14.0, 20.0, 25.0, 32.0].map(func(v: float) -> StringName: return BatSounds.swing_sound(Vector2.ZERO, 0.9, v))
	_check("sweet spot, four strengths", steps == [&"sweet_soft", &"sweet_firm", &"sweet_hard", &"sweet_crush"])

	# the real thing: where the ball meets the bat, for both kinds of hitter
	for lefty: bool in [false, true]:
		m.batter_char().bats_left = lefty
		var toward_end := -1.0 if lefty else 1.0
		var who := "lefty" if lefty else "righty"
		_check(who + " off the end", _sound(Vector2(0.9 * toward_end, 0.0), 0.0).begins_with("bat/end"))
		_check(who + " off the hands", _sound(Vector2(-0.9 * toward_end, 0.0), 0.0).begins_with("bat/handle"))
		_check(who + " off the top", _sound(Vector2(0.0, 0.9), 0.0).begins_with("bat/skim"))
		_check(who + " early is off the end", _sound(Vector2.ZERO, -0.95).begins_with("bat/end"))
		_check(who + " late is jammed", _sound(Vector2.ZERO, 0.95).begins_with("bat/handle"))
		_check(who + " on the nose", _sound(Vector2.ZERO, 0.0).begins_with("bat/sweet"))

	BatSounds.bunt(m, "bunt")
	_check("a bunt", Sfx.last_played == &"bat/bunt")
	BatSounds.tip(m)
	_check("a foul tip", Sfx.last_played == &"bat/tip")
	m.state.batter_idx[m.bat_team()] = 1
	BatSounds.swing(m, Vector2.ZERO, 1.0, 30.0)
	_check("Blobber splats", Sfx.last_played == &"bat/jelly_hard")
	m.state.batter_idx[m.bat_team()] = 2
	BatSounds.swing(m, Vector2.ZERO, 1.0, 30.0)
	_check("Tratchuar's wand chimes", Sfx.last_played == &"bat/chime")


## off = ball from the swing ring, in reaches; err = timing, in windows.
func _sound(off: Vector2, err: float) -> String:
	var lefty := m.batter_char().bats_left
	m._setup_batter()   # the last hit sent him running
	m.batter_char().bats_left = lefty
	Sfx.last_played = &""
	m._contact_swing(m.bat_meet(m.cursor + off, 1.0), err, 1.0, 1.0, false)
	return Sfx.last_played


func _check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)
