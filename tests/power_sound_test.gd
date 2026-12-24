extends SceneTree
## Every sound the scripts ask for has a file, the coin flip is heard, and the powers sound when they
## should (and Grok's doesn't when it shouldn't). Run:
##   godot --headless --fixed-fps 60 -s tests/power_sound_test.gd

const DT := 1.0 / 60.0


## A match that writes down what it would have played.
class Listener extends MatchController:
	var heard: Array[StringName] = []

	func sound(name: StringName, _volume_db := 0.0, _pitch := 1.0, _at := Vector3.INF, _bus := Sfx.SFX) -> void:
		heard.append(name)


var m: Listener
var fails := 0


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	var bat_ids: Array[StringName] = [&"grok", &"blobber", &"home_run", &"sonnet", &"goose"]
	var fld_ids: Array[StringName] = [&"pierrot", &"sterling", &"tratchuar", &"stilts", &"gremlin"]
	bat_ids.append_array(RosterFactory.random_ids(rng, 4, bat_ids + fld_ids))
	fld_ids.append_array(RosterFactory.random_ids(rng, 4, bat_ids + fld_ids))
	var spots := {}
	var order := ["P", "SS", "2B", "1B", "3B", "C", "LF", "CF", "RF"]
	for i in 9:
		spots[order[i]] = i
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, bat_ids)
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, fld_ids, spots)
	m = Listener.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)
	_run()


func _run() -> void:
	await physics_frame
	m.set_physics_process(false)
	_files()

	# the coin flip, watched and hurried along
	for hurried in [false, true]:
		var coin := CoinFlip.new(0, ["A", "B"] as Array[String])
		root.add_child(coin)
		coin.set_physics_process(false)
		var cues: Array[StringName] = []
		Sfx.last_played = &""
		for i in 130:
			if hurried and i == 40:
				coin.hurry()
			coin._physics_process(DT)
			if Sfx.last_played != &"":
				cues.append(Sfx.last_played)
				Sfx.last_played = &""
		_check("the coin goes up and lands%s" % (" when hurried" if hurried else ""), cues == [&"ui/coin_toss", &"ui/coin_land"], str(cues))
		coin.free()

	# Grok: nothing when she arms it, all of it in the review
	_up(0)
	m._use_power(m.batter_char())
	_heard("Grok arming her power is silent", [])
	var review := CallReview.start(m, true, Vector2(0, 0.8))
	review.set_physics_process(false)
	while review.t < CallReview.VERDICT_AT + 0.1:
		review._physics_process(DT)
	_heard("the review: asked, thinking, no", [&"powers/ask", &"powers/think", &"powers/verdict"])
	review.free()

	# Blobber
	_up(1)
	m._use_power(m.batter_char())
	m._use_power(m.batter_char())
	_heard("Blobber licks his lips, then changes his mind", [&"powers/lick", &"powers/not_hungry"])
	m._use_power(m.batter_char())
	m.power_of(m.batter_char()).on_pitch_taken(m)
	_heard("and gulps", [&"powers/lick", &"powers/gulp"])

	# Home Run
	_up(2)
	m._use_power(m.batter_char())
	for i in 200:
		await process_frame
	_heard("Home Run eats", [&"powers/bite", &"powers/bite", &"powers/last_bite", &"powers/swallow"])
	_hit()
	_heard("and strolls off whistling", [&"powers/stroll"])
	m._home_run()
	for i in 90:
		await process_frame
	_heard("the extra run rings up, and Pierrot is sad", [&"powers/sob", &"powers/bonus"])

	# Pierrot
	m.power_of(m.pitcher().character).on_strikeout(m.pitcher(), m)
	m.power_of(m.pitcher().character).on_strikeout(m.pitcher(), m)
	_heard("a strikeout cheers him up once", [&"powers/cheer_up"])

	# Sonnet to first, and Sterling with the ball
	_up(3)
	_hit()
	var s: Fielder = m.fielder_by_pos["SS"]
	m.ball_touched = true
	m.ball.has_bounced = true
	m._on_catch(s)
	for i in 40:
		m._tick_in_play(DT, InputFrame.new(), InputFrame.new())
		m._animate_fielders(DT)
	_check("Sonnet takes off once", m.heard.count(&"powers/zoom") == 1, str(m.heard))
	_check("the platter rings once", m.heard.count(&"powers/platter") == 1, str(m.heard))
	m.heard.clear()

	# Tratchuar pulling one in
	_up(4)
	_hit()
	var t: Fielder = m.fielder_by_pos["2B"]
	m.pull_wait.clear()
	m.ball.position = t.position + Vector3(2.5, 0.5, 0)
	m._pull_toward(t, 1.0)
	m._pull_toward(t, 1.0)
	_heard("Tratchuar's wand hums once as it draws the ball in", [&"powers/wand_pull"])

	# Stilts
	_up(4)
	_hit()
	var tall: Fielder = m.fielder_by_pos["1B"]
	m.ball.position = tall.position + Vector3(0, 0.1, 0)
	m.ball.vel = Vector3(0, 0, 8)
	tall.power.on_cant_catch(tall, m)
	tall.power.on_cant_catch(tall, m)
	_heard("one rattles between his stilts", [&"powers/between"])
	tall.dive(Vector3.RIGHT)
	for i in 60:
		tall.tick_move(DT)
		tall.power.on_play_tick(tall, m, DT)
	_heard("timber, once a fall", [&"powers/timber"])

	# Gremlin: once for nothing, once with the ball on it
	_up(4)
	_hit()
	var g: Fielder = m.fielder_by_pos["3B"]
	for miss in [true, false]:
		g.dive(Vector3.RIGHT)
		for i in 60:
			g.tick_move(DT)
			g.power.on_play_tick(g, m, DT)
			if i == 10 and not miss:
				m.ball.has_bounced = true
				m.ball_touched = true
				m._on_catch(g)
	_heard("his tongue out, back empty, then out and a catch", [&"powers/tongue", &"powers/tongue_miss", &"powers/tongue", &"powers/tongue_catch"])

	# Sonnet turning round in the field
	var p := RidiculousSpeed.new()
	s.power = p
	s.has_ball = false
	s.position = Vector3(0, 0, -20)
	for i in 80:
		s.move_dir(Vector3.RIGHT if i < 60 else Vector3.LEFT, DT)
		p.on_play_tick(s, m, DT)
	_heard("a zoom, then his shoes squeal when he turns", [&"powers/zoom", &"powers/skid"])

	print("power_sound_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


## Next pitch, with this one of the away team at bat.
func _up(idx: int) -> void:
	m.state.batter_idx[0] = idx
	m.state.bases = [-1, -1, -1]
	m.state.outs = 0
	m._begin_pitch()
	m.heard.clear()


func _hit() -> void:
	m.play_was_bunt = false
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 15.0, "launch": -5.0, "spray": -20.0, "quality": 0.5})
	m.heard = m.heard.filter(func(n: StringName) -> bool: return n.begins_with("powers/"))


## Looks through the scripts for sound names and tries each.
func _files() -> void:
	var re := RegEx.create_from_string("&\"((?:ui|powers)/[a-z_0-9]+)\"")
	var names := {}
	_scan("res://scripts", re, names)
	_check("found the names", names.size() > 30, str(names.size()))
	for n: String in names:
		if Sfx.stream(n) == null:
			_check("there is a sound called %s" % n, false)


func _scan(dir: String, re: RegEx, names: Dictionary) -> void:
	for d in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d), re, names)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for hit in re.search_all(FileAccess.get_file_as_string(dir.path_join(f))):
				names[hit.get_string(1)] = true


func _heard(what: String, want: Array) -> void:
	var got := m.heard.filter(func(n: StringName) -> bool: return n.begins_with("powers/"))
	_check(what, got == want, str(got))
	m.heard.clear()


func _check(what: String, ok: bool, note := "") -> void:
	print("%s %s%s" % ["ok  " if ok else "FAIL", what, "" if ok else "  got " + note])
	if not ok:
		fails += 1
