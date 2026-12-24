extends SceneTree
## The shared sound setup: takes, buses, volumes, and quiet behind the menu. Run:
##   godot --headless --fixed-fps 60 -s tests/sound_test.gd

var main: Node
var fails := 0


func _initialize() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	await physics_frame
	for b in [Sfx.SFX, Sfx.VOICE, Sfx.CROWD, Sfx.UI]:
		_check("there is a %s bus" % b, AudioServer.get_bus_index(b) > 0)

	# the game behind the menu
	Sfx.last_played = &""
	main.match_node.sound(&"powers/honk")
	_check("the game behind the menu is silent", Sfx.last_played == &"" and main.match_node.sound_loop(&"powers/honk") == null)

	main._close_menu()
	main._start_game("cpu")
	var m: MatchController = main.match_node
	m.sound(&"powers/honk")
	m.sound(&"powers/honk", -3.0, 1.1, Vector3(5, 1, -20))
	_check("a real one isn't", Sfx.last_played == &"powers/honk")
	var flat := m.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer and n.bus == Sfx.SFX)   # not the crowd
	var placed := m.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D)
	_check("one flat, one in the park", flat.size() == 1 and placed.size() == 1)
	_check("placed where asked", placed.size() == 1 and placed[0].global_position.is_equal_approx(m.to_global(Vector3(5, 1, -20))))
	var l := m.sound_loop(&"powers/honk", -6.0, Sfx.CROWD)
	_check("a loop repeats to the end of the file", l.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(l.stream.loop_end - 0.62 * 44100) < 5)

	Sfx.apply_volumes({"sound": 10, "crowd": 0})
	_check("full volume is 0 dB", is_zero_approx(AudioServer.get_bus_volume_db(0)))
	_check("0 turns the crowd off", AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.CROWD)))
	print("sound_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1
