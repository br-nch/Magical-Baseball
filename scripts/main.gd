extends Node3D
## Boot: main menu over a CPU-vs-CPU attract game, then the chosen mode.
##
## Command-line options (after `--`):
##   --bots           CPU vs CPU, skip the menu
##   --p2cpu          you vs CPU, skip the menu
##   --2p             two players, skip the menu
##   --tutorial       straight into the tutorial (--lesson=N starts at lesson N, from 1)
##   --autoplay[=S]   tutorial soak test: the CPU plays P1, cards close after S seconds
##   --menu=options   open the menu on the options page
##   --log            print play-by-play to stdout
##   --innings=N      game length (default: the menu setting, 3)
##   --stage=classic  play in the old park
##   --shots=DIR      save a screenshot every --shot-every seconds (default 2)
##   --quit-after=S   exit after S seconds

var match_node: MatchController
var menu: MainMenu
var tutorial: Tutorial
var p_inputs: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var opts := {}
var settings := {}
var stat_lab: StatLab
var _shot_timer := 0.0
var _shot_n := 0
var _elapsed := 0.0


func _ready() -> void:
	stat_lab = StatLab.new()
	add_child(stat_lab)
	settings = GameModes.load_settings()
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if opts.has("bots"):
		_start_game("bots")
	elif opts.has("p2cpu"):
		_launch("cpu")
	elif opts.has("2p"):
		_launch("2p")
	elif opts.has("tutorial"):
		_launch("tutorial")
	else:
		_show_menu()


## Everything the main menu can start. Ids match GameModes.MENU.
func _launch(id: String) -> void:
	_close_menu()
	# fresh edge detection so the button that picked the mode isn't read as a swing
	p_inputs = [PlayerInput.new(0), PlayerInput.new(1)]
	match id:
		"cpu", "2p":
			_start_game(id)
		"tutorial":
			_start_tutorial()
		"draft":
			# Not built yet. The draft screen should build two TeamData and call
			# _start_game("2p" or "cpu", away, home).
			_show_menu()
		"quit":
			get_tree().quit()


func _start_game(mode: String, away: TeamData = null, home: TeamData = null) -> void:
	_end_tutorial()
	if match_node:
		match_node.queue_free()
	if away == null:
		away = RosterFactory.generic_team("Thunder Socks", "SOX", Color(0.86, 0.22, 0.2), Color(0.98, 0.95, 0.88), 11)
	if home == null:
		home = RosterFactory.generic_team("Moon Pickles", "PKL", Color(0.22, 0.5, 0.28), Color(0.95, 0.9, 0.4), 22)
	if settings.test_chars or opts.has("testchars"):
		RosterFactory.add_test_characters(away)
		RosterFactory.add_test_characters(home)
	var sources: Array[InputSource] = []
	match mode:
		"bots", "attract":
			sources = [BotInput.new(0), BotInput.new(1)]
		"cpu", "tutorial":
			sources = [p_inputs[0], BotInput.new(1)]
			if opts.has("autoplay"):
				sources[0] = BotInput.new(0)
		_:
			sources = [p_inputs[0], p_inputs[1]]
	match_node = MatchController.new()
	match_node.log_events = opts.has("log")
	match_node.pitch_cams_enabled = opts.has("pitchcam")  # shelved prototype of per-player views
	var park: String = opts.get("stage", settings.park)
	var stage: Stage = ClassicPark.new() if park == "classic" else SandlotPark.new()
	var innings := int(opts.get("innings", str(settings.innings)))
	match_node.setup(away, home, stage, innings, sources)
	if opts.has("leadoff"):
		match_node.state.batter_idx = [int(opts["leadoff"]), int(opts["leadoff"])]
	match_node.restart_requested.connect(_on_restart.bind(mode))
	if mode == "bots" and opts.has("quit-after"):
		match_node.game_finished.connect(func() -> void: get_tree().quit())
	add_child(match_node)
	stat_lab.close()
	stat_lab.match_node = match_node
	if mode == "attract" or opts.has("nohud"):
		match_node.hud.visible = false


func _start_tutorial() -> void:
	_start_game("tutorial")
	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.begin(match_node, match_node.inputs[1] as BotInput, int(opts.get("lesson", "1")) - 1)
	opts.erase("lesson")
	if opts.has("autoplay"):
		tutorial.auto_begin = float(opts["autoplay"]) if opts["autoplay"] != "1" else 2.0
	tutorial.finished.connect(_show_menu)


func _end_tutorial() -> void:
	if tutorial:
		tutorial.queue_free()
		tutorial = null


func _on_restart(mode: String) -> void:
	if mode == "attract":
		_start_game("attract")
		return
	_show_menu()


func _show_menu() -> void:
	_start_game("attract")
	if menu:
		menu.queue_free()
	menu = MainMenu.new(settings)
	add_child(menu)
	if opts.has("menu"):
		menu.open_page(opts["menu"])
		opts.erase("menu")
	menu.chosen.connect(_launch)


func _close_menu() -> void:
	if menu:
		GameModes.save_settings(settings)
		menu.queue_free()
		menu = null


func _physics_process(dt: float) -> void:
	_elapsed += dt
	if opts.has("statlab") and _elapsed > float(opts["statlab"]) and not stat_lab.is_open:
		opts.erase("statlab")
		stat_lab.open()
	if opts.has("quit-after") and _elapsed > float(opts["quit-after"]):
		get_tree().quit()


func _process(dt: float) -> void:
	if opts.has("shots"):
		_shot_timer += dt
		if _shot_timer >= float(opts.get("shot-every", "2")):
			_shot_timer = 0.0
			_shot_n += 1
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(opts["shots"])
			img.save_png("%s/shot_%03d.png" % [opts["shots"], _shot_n])
