extends SceneTree
## Walking the main menu with a controller, and settings saved by older
## versions. Run:
##   godot --headless --fixed-fps 60 -s tests/menu_test.gd

var main: Node
var fails := 0


func _initialize() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	var saved := GameModes.load_settings()
	GameModes.save_settings({"innings": 5, "park": "classic"})
	var s := GameModes.load_settings()
	_check("a park that's gone from the menu falls back to the one there is", s.park == GameModes.PARKS[0] and s.innings == 5)
	GameModes.save_settings(saved)

	await _frames(3)
	var innings: int = main.settings.innings
	for i in 3:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	_check("Options opens", main.menu.page == "options")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check("right adds an inning", main.settings.innings == innings % 9 + 1)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check("the only park stays put", main.menu.value_text("park") == "Classic" and main.settings.innings == innings)
	await _tap(JOY_BUTTON_B)
	_check("B goes back to the same row", main.menu.page == "main" and main.menu.rows()[main.menu.sel].id == "options")
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_A)
	_check("How to Play opens", main.tutorial != null and main.menu == null)
	await _tap(JOY_BUTTON_B)
	_check("and B leaves it", main.menu != null)
	await _tap(JOY_BUTTON_A)
	_check("1 Player opens character select", main.select != null)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _tap(button: JoyButton) -> void:
	PlayerInput.seats = [0, 1]  # opening a screen deals the controllers out afresh
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1
