extends SceneTree
## The coin flip and the snake draft. Run:
##   godot --headless --fixed-fps 60 -s tests/draft_test.gd

var fails := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var order := ""
	var d := DraftOrder.new(0, 18)
	for i in 18:
		order += "AB"[d.side_at(i)]
	_check("snake order from the away side", order == "ABBAABBAABBAABBAAB")
	_check("nine picks each", order.count("A") == 9)
	_check("the other side can go first", DraftOrder.new(1, 18).side_at(0) == 1 and DraftOrder.new(1, 18).side_at(1) == 0)
	_check("the draft ends", d.side_at(18) == -1)

	# nobody can pick until the coin is down, and the winner goes first
	var s := await _open(false, 1)
	_check("the draft waits for the coin", s._flip != null and s._order.is_empty())
	await _tap(JOY_BUTTON_A)
	_check("A in the air lands the coin", s._flip != null and s._flip._t >= CoinFlip.LANDS)
	await _tap(JOY_BUTTON_A)
	_check("A again opens the draft", s._flip == null and s._order.is_empty())
	_check("the coin's winner picks first", s.on_turn() == s.sides[1])
	s.queue_free()

	# left alone, the coin opens the draft by itself
	s = await _open(true, 1)
	await _frames(int((CoinFlip.LANDS + CoinFlip.HOLD) * 60) + 5)
	_check("the coin opens the draft by itself", s._flip == null)
	await _frames(40)
	_check("the CPU picked once, then it's player 1's turn", s._order == [1] and s.on_turn() == s.sides[0])
	s._random_pick(s.sides[0])
	s._random_pick(s.sides[0])
	_check("player 1 gets two in a row", s.sides[0].picks.size() == 2 and s.on_turn() == s.sides[1])
	await _frames(70)
	_check("then the CPU gets two", s._order == [1, 0, 0, 1, 1])
	s._undo(s.sides[0])
	_check("undo takes back the CPU's answer and one pick", s._order == [1, 0] and s.sides[1].picks.size() == 1 and s.on_turn() == s.sides[0])
	s._undo(s.sides[0])
	_check("undo stops at the CPU's first pick", s._order == [1] and s.on_turn() == s.sides[0])
	var left := [false]
	s.back.connect(func() -> void: left[0] = true)
	s._undo(s.sides[0])
	_check("undo with no picks of yours leaves", left[0])
	s.queue_free()

	# a whole draft on auto
	s = await _open(true, 0)
	s._flip.hurry()
	s._flip.hurry()
	s.sides[0].auto = true
	var teams: Array[TeamData] = []
	s.done.connect(func(a: TeamData, h: TeamData) -> void: teams.append_array([a, h]))
	for i in 1200:
		await physics_frame
		if not teams.is_empty():
			break
	_check("the draft finishes", teams.size() == 2)
	if teams.size() == 2 and s.roster.size() >= 18:
		_check("with nine a side", teams[0].lineup.size() == 9 and teams[1].lineup.size() == 9)
		_check("and everyone where they were placed", s.sides[0].spots.keys().all(func(p: String) -> bool:
			return teams[0].lineup[teams[0].positions[p]].id == s.sides[0].spots[p]))
	s.queue_free()

	# picking has two steps: the character, then where they play
	s = await _open(false, 0)
	s._flip.hurry()
	s._flip.hurry()
	await _frames(3)
	var me := s.sides[0]
	await _tap(JOY_BUTTON_A)
	_check("A picks somebody up without ending the turn", me.placing == s.roster[0] and s._order.is_empty())
	await _tap(JOY_BUTTON_B)
	_check("B puts them back", me.placing == null and not s._finished)
	await _tap(JOY_BUTTON_A)
	s._move_spot(me, Vector2i(0, 1))
	_check("the stick walks the diamond", me.spot == "C")
	await _tap(JOY_BUTTON_A)
	_check("A places them and passes the turn", me.spots == {"C": s.roster[0].id} and s.on_turn() == s.sides[1])
	for spot in me.open_spots():
		me.spot = spot
		for dir in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			s._move_spot(me, dir)
			if me.spot == "C":
				_check("a filled spot is skipped", false)
	s._undo(me)
	_check("undo empties the spot", me.spots.is_empty() and me.picks.is_empty())
	# every head can be reached, and the last spots too
	var reached := {0: true}
	var todo := [0]
	while not todo.is_empty():
		var from: int = todo.pop_back()
		for dir in [Vector2i(0, 1), Vector2i(1, 0)]:
			me.cursor = from
			s._move_cursor(me, dir)
			if not reached.has(me.cursor):
				reached[me.cursor] = true
				todo.append(me.cursor)
	_check("the cursor reaches all %d" % s.roster.size(), reached.size() == CharacterDB.all().size())
	s.queue_free()

	# B while the coin is up goes back to the menu
	s = await _open(false, 0)
	left[0] = false
	s.back.connect(func() -> void: left[0] = true)
	await _tap(JOY_BUTTON_B)
	_check("B during the flip goes back", left[0])
	s.queue_free()

	print("draft_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


func _open(cpu: bool, first: int) -> CharacterSelect:
	PlayerInput.seats = [0, 1]
	var s := CharacterSelect.new(cpu, first)
	root.add_child(s)
	await _frames(3)
	return s


func _tap(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(what: String, ok: bool) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1
