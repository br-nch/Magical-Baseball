extends Node3D
## Boot: main menu over a CPU-vs-CPU attract game, then the chosen mode.
##
## Command-line options (after `--`):
##   --bots           CPU vs CPU, skip the menu
##   --p2cpu          you vs CPU, skip the menu and character select
##   --2p             two players, skip the menu and character select
##   --teams=cpu|2p   straight to the team pick screen
##   --select=cpu|2p  straight to character select
##   --first=1|2      which player wins the coin flip (default: a fair coin)
##   --lineups=cpu|2p straight to the lineup screen with random teams
##   --tutorial       straight to the tutorial (the controls card)
##   --menu=options   open the menu on the options page
##   --log            print play-by-play to stdout
##   --innings=N      game length (default: the menu setting, 3)
##   --stage=starter  play in the plain first park (ClassicPark; not in the menu)
##   --shots=DIR      save a screenshot every --shot-every seconds (default 2)
##   --quit-after=S   exit after S seconds

var match_node: MatchController
var menu: MainMenu
var tutorial: Tutorial
var team_select: TeamSelect
var select: CharacterSelect
var lineups: LineupScreen
var p_inputs: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var opts := {}
var settings := {}
var stat_lab: StatLab
var pause_menu: PauseMenu
var mode_now := ""   # what match_node was started as
var _shot_timer := 0.0
var _shot_n := 0
var _elapsed := 0.0


func _ready() -> void:
	add_child(Portraits.new())
	Portraits.warm_up()
	stat_lab = StatLab.new()
	add_child(stat_lab)
	PlayerInput.reseat()
	Input.joy_connection_changed.connect(_on_pad_changed)
	settings = GameModes.load_settings()
	Sfx.apply_volumes(settings)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if opts.has("bots"):
		_start_game("bots")
	elif opts.has("p2cpu"):
		_start_game("cpu")
	elif opts.has("2p"):
		_start_game("2p")
	elif opts.has("teams"):
		_show_teams(opts["teams"])
	elif opts.has("select"):
		_show_select(opts["select"])
	elif opts.has("lineups"):
		_start_game("attract")
		var teams: Array[TeamData] = []
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var taken: Array[StringName] = []  # nobody on both teams, as in the draft
		for t in GameModes.TEAMS:
			var ids := RosterFactory.random_ids(rng, 9, taken)
			taken.append_array(ids)
			teams.append(RosterFactory.team_from_ids(t.name, t.short, t.primary, t.secondary, ids))
		_show_lineups(opts["lineups"], teams[0], teams[1])
	elif opts.has("tutorial"):
		_launch("tutorial")
	else:
		_show_menu()


## Everything the main menu can start. Ids match GameModes.MENU.
func _launch(id: String) -> void:
	_close_menu()
	PlayerInput.reseat()
	_fresh_inputs()
	match id:
		"cpu", "2p":
			_show_teams(id)
		"tutorial":
			_start_tutorial()
		"quit":
			get_tree().quit()


## Each side picks a club, then character select.
func _show_teams(mode: String) -> void:
	_close_menu()
	if match_node == null:
		_start_game("attract")
	team_select = TeamSelect.new(mode == "cpu")
	add_child(team_select)
	team_select.done.connect(func(clubs: Array[Dictionary]) -> void:
		_close_teams()
		GameModes.TEAMS = clubs
		_show_select(mode))
	team_select.back.connect(func() -> void:
		_close_teams()
		_show_menu())


func _close_teams() -> void:
	if team_select:
		team_select.queue_free()
		team_select = null


## New inputs for a new game. A button still down from the screen before (the A
## or START that got here) doesn't count until it's let go.
func _fresh_inputs() -> void:
	p_inputs = [PlayerInput.new(0), PlayerInput.new(1)]
	for p in p_inputs:
		p.ignore_new_presses()


## Character select over the attract game, then the game with those lineups.
func _show_select(mode: String) -> void:
	_close_menu()
	_start_game("attract")
	select = CharacterSelect.new(mode == "cpu", int(opts.get("first", "0")) - 1)
	add_child(select)
	select.done.connect(func(away: TeamData, home: TeamData) -> void:
		_close_select()
		_show_lineups(mode, away, home))
	select.back.connect(func() -> void:
		_close_select()
		_show_teams(mode))


## Positions and batting order on the diamond, then the game.
func _show_lineups(mode: String, away: TeamData, home: TeamData) -> void:
	lineups = LineupScreen.new(away, home, mode == "cpu")
	add_child(lineups)
	lineups.done.connect(func(a: TeamData, h: TeamData) -> void:
		lineups.queue_free()
		lineups = null
		_use_spare_pads(mode)
		_fresh_inputs()
		_start_game(mode, a, h))


func _close_select() -> void:
	if select:
		select.queue_free()
		select = null


func _start_game(mode: String, away: TeamData = null, home: TeamData = null) -> void:
	_end_tutorial()
	if match_node:
		match_node.queue_free()
	if away == null:
		var t: Dictionary = GameModes.TEAMS[0]
		away = RosterFactory.generic_team(t.name, t.short, t.primary, t.secondary, 11)
	if home == null:
		var t: Dictionary = GameModes.TEAMS[1]
		home = RosterFactory.generic_team(t.name, t.short, t.primary, t.secondary, 22, away.ids())
	var sources: Array[InputSource] = []
	match mode:
		"bots", "attract":
			sources = [BotInput.new(0), BotInput.new(1)]
		"cpu":
			sources = [p_inputs[0], BotInput.new(1)]
		_:
			sources = [p_inputs[0], p_inputs[1]]
	mode_now = mode
	match_node = MatchController.new()
	match_node.audible = mode != "attract"
	match_node.log_events = opts.has("log")
	match_node.pitch_cams_enabled = opts.has("pitchcam")  # shelved prototype of per-player views
	var park: String = opts.get("stage", settings.park)
	var stage: Stage = ClassicPark.new() if park == "starter" else SandlotPark.new()
	var innings := int(opts.get("innings", str(settings.innings)))
	match_node.setup(away, home, stage, innings, sources)
	if opts.has("leadoff"):
		match_node.state.batter_idx = [int(opts["leadoff"]), int(opts["leadoff"])]
	match_node.restart_requested.connect(_on_restart.bind(mode))
	match_node.pause_requested.connect(_pause)
	if mode == "bots" and opts.has("quit-after"):
		match_node.game_finished.connect(func() -> void: get_tree().quit())
	add_child(match_node)
	stat_lab.close()
	stat_lab.match_node = match_node
	if mode == "attract" or opts.has("nohud"):
		match_node.hud.visible = false


func _start_tutorial() -> void:
	_start_game("attract")
	tutorial = Tutorial.new()
	add_child(tutorial)
	# the practice game skips character select
	tutorial.play.connect(func() -> void:
		_fresh_inputs()
		_start_game("cpu"))
	tutorial.back.connect(_show_menu)


func _end_tutorial() -> void:
	if tutorial:
		tutorial.queue_free()
		tutorial = null


func _on_restart(mode: String) -> void:
	if mode == "attract":
		_start_game("attract")
		return
	_show_menu()


## Stop a game somebody is playing (not the one behind the menu).
func _pause(note := "") -> void:
	if not mode_now in ["cpu", "2p"] or stat_lab.is_open or match_node.phase == MatchController.Phase.GAME_OVER:
		return
	if pause_menu:
		pause_menu.note = note
		return
	pause_menu = PauseMenu.new(note)
	add_child(pause_menu)
	pause_menu.resumed.connect(_resume)
	pause_menu.quit_to_menu.connect(func() -> void:
		_close_pause()
		_show_menu())
	get_tree().paused = true


func _resume() -> void:
	_close_pause()
	_use_spare_pads(mode_now)
	for p in p_inputs:
		p.ignore_new_presses()


## Anyone missing a controller carries on with a spare one if there is one
## (alone against the CPU, any controller will do).
func _use_spare_pads(mode: String) -> void:
	if mode == "cpu" and PlayerInput.seats[0] == -1:
		PlayerInput.reseat()
	else:
		PlayerInput.fill_seats()


func _close_pause() -> void:
	if pause_menu:
		pause_menu.queue_free()
		pause_menu = null
	get_tree().paused = false


func _on_pad_changed(device: int, connected: bool) -> void:
	if connected:
		PlayerInput.fill_seats()
		if pause_menu and pause_menu.note != "" and PlayerInput.seats[0] != -1 and (mode_now == "cpu" or PlayerInput.seats[1] != -1):
			pause_menu.note = "Controller connected"
		return
	var who := PlayerInput.pad_lost(device)
	if who == 0 or (who == 1 and mode_now == "2p"):
		_pause("Player %d's controller is unplugged" % (who + 1))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and not pause_menu:
		_pause()


func _show_menu() -> void:
	PlayerInput.reseat()
	_close_menu()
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
