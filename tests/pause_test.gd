extends SceneTree
## Pausing, quitting and controllers dropping out. Run:
##   godot --headless --fixed-fps 60 -s tests/pause_test.gd

var main: Node
var fails := 0


func _initialize() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	await _frames(5)
	_check("the game behind the menu can't be paused", not _paused_after(func() -> void: main._pause()))

	# START pauses, everything stands still, B resumes without bunting
	main._launch("cpu")
	main._close_select()
	main._start_game("cpu")
	PlayerInput.seats = [0, 1]
	while main.match_node.phase != MatchController.Phase.PRE_PITCH:
		await physics_frame
	await _frames(5)
	await _tap(0, JOY_BUTTON_START)
	_check("START pauses", paused and main.pause_menu != null)
	var t: float = main.match_node.phase_time
	await _frames(20)
	_check("nothing moves while paused", main.match_node.phase_time == t)
	_press(0, JOY_BUTTON_B, true)
	await _frames(4)
	_check("B resumes", not paused and main.pause_menu == null)
	_check("the B that resumed doesn't bunt", not main.match_node.bunting)
	_press(0, JOY_BUTTON_B, false)
	await _frames(2)
	_press(0, JOY_BUTTON_B, true)
	await _frames(2)
	_check("the next B does", main.match_node.bunting)
	_press(0, JOY_BUTTON_B, false)

	# quit to the menu, and the game behind it runs
	await _tap(0, JOY_BUTTON_START)
	await _tap(0, JOY_BUTTON_DPAD_DOWN)
	await _tap(0, JOY_BUTTON_A)
	_check("quit goes to the main menu", not paused and main.menu != null and main.mode_now == "attract" and main.pause_menu == null)
	t = main.match_node.phase_time
	await _frames(5)
	_check("the game behind the menu is running", main.match_node.phase_time != t)
	_check("the A that quit didn't pick a menu entry", main.menu != null and main.select == null)

	# player 1's controller drops out of a two-player game
	main._close_menu()
	main._start_game("2p")
	PlayerInput.reseat([3, 7])
	main._on_pad_changed(3, false)
	_check("unplugging pauses the game", paused and main.pause_menu != null and main.pause_menu.note.contains("Player 1"))
	_check("player 2 keeps their own controller", PlayerInput.seats == [-1, 7])
	await _frames(3)
	_press(7, JOY_BUTTON_X, true)
	_check("player 2's buttons don't reach player 1", main.p_inputs[0].poll(null).held == 0)
	_check("and still work for player 2", main.p_inputs[1].poll(null).is_held(InputFrame.X))
	_press(7, JOY_BUTTON_X, false)
	PlayerInput.fill_seats([4, 7])
	_check("a plugged-in controller goes to player 1", PlayerInput.seats == [4, 7])
	main._resume()
	PlayerInput.reseat([3, 7, 9])
	main._on_pad_changed(9, false)
	_check("a spare controller dropping out doesn't pause", not paused)
	main._start_game("cpu")
	main._on_pad_changed(7, false)
	_check("nor does player 2's against the CPU", not paused)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _paused_after(f: Callable) -> bool:
	f.call()
	return paused


func _press(device: int, button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(device: int, button: JoyButton) -> void:
	_press(device, button, true)
	await _frames(3)
	_press(device, button, false)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1
