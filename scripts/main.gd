extends Node3D
## Boot: title screen over a CPU-vs-CPU attract game, then a real game.
##
## Command-line options (after `--`):
##   --bots           CPU vs CPU, skip the title
##   --p2cpu          you vs CPU, skip the title
##   --2p             two players, skip the title
##   --log            print play-by-play to stdout
##   --innings=N      game length (default 3)
##   --shots=DIR      save a screenshot every --shot-every seconds (default 2)
##   --quit-after=S   exit after S seconds

var match_node: MatchController
var title: CanvasLayer
var p_inputs: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var opts := {}
var in_title := true
var stat_lab: StatLab
var test_chars := false
var test_label: Label
var _shot_timer := 0.0
var _shot_n := 0
var _elapsed := 0.0


func _ready() -> void:
	stat_lab = StatLab.new()
	add_child(stat_lab)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if opts.has("bots"):
		_start_game("bots")
	elif opts.has("p2cpu"):
		_start_game("cpu")
	elif opts.has("2p"):
		_start_game("2p")
	else:
		_start_game("attract")
		_show_title()


func _start_game(mode: String) -> void:
	if match_node:
		match_node.queue_free()
	var away := RosterFactory.generic_team("Thunder Socks", "SOX", Color(0.86, 0.22, 0.2), Color(0.98, 0.95, 0.88), 11)
	var home := RosterFactory.generic_team("Moon Pickles", "PKL", Color(0.22, 0.5, 0.28), Color(0.95, 0.9, 0.4), 22)
	if test_chars or opts.has("testchars"):
		RosterFactory.add_test_characters(away)
		RosterFactory.add_test_characters(home)
	var sources: Array[InputSource] = []
	match mode:
		"bots", "attract":
			sources = [BotInput.new(0), BotInput.new(1)]
		"cpu":
			sources = [p_inputs[0], BotInput.new(1)]
		_:
			sources = [p_inputs[0], p_inputs[1]]
	match_node = MatchController.new()
	match_node.log_events = opts.has("log")
	match_node.pitch_cams_enabled = opts.has("pitchcam")  # shelved prototype of per-player views
	var stage: Stage = SandlotPark.new() if opts.get("stage", "") == "sandlot" else ClassicPark.new()  # sandlot is a draft until Isaac signs off
	match_node.setup(away, home, stage, int(opts.get("innings", "3")), sources)
	if opts.has("leadoff"):
		match_node.state.batter_idx = [int(opts["leadoff"]), int(opts["leadoff"])]
	match_node.restart_requested.connect(_on_restart.bind(mode))
	if mode == "bots" and opts.has("quit-after"):
		match_node.game_finished.connect(func() -> void: get_tree().quit())
	add_child(match_node)
	stat_lab.close()
	stat_lab.match_node = match_node
	if mode == "attract":
		match_node.hud.visible = false


func _on_restart(mode: String) -> void:
	if mode == "attract":
		_start_game("attract")
		return
	_start_game("attract")
	_show_title()


func _show_title() -> void:
	in_title = true
	if title:
		title.queue_free()
	title = CanvasLayer.new()
	title.layer = 10
	add_child(title)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-400, -150)
	box.size = Vector2(800, 300)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(box)
	for line in [["MAGICAL BASEBALL", 72, Color(1, 0.86, 0.25)],
			["prototype", 22, Color(0.85, 0.85, 0.85)],
			["", 20, Color.WHITE],
			["A  /  Enter:  2 players (same screen)", 30, Color.WHITE],
			["X  /  U:  play against the CPU", 30, Color.WHITE],
			["Y  /  I:  test characters (Sonnet, Stilts, Gremlin): OFF", 22, Color(0.75, 0.9, 1.0)],
			["", 20, Color.WHITE],
			["Controllers: P1 = first pad (or WASD + J K U I O),  P2 = second pad (or arrows + numpad)", 16, Color(0.8, 0.8, 0.8)]]:
		var l := Label.new()
		l.text = line[0]
		l.add_theme_font_size_override("font_size", line[1])
		l.add_theme_color_override("font_color", line[2])
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.15))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		if String(line[0]).begins_with("Y  /"):
			test_label = l
	_refresh_test_label()


func _physics_process(dt: float) -> void:
	_elapsed += dt
	if opts.has("statlab") and _elapsed > float(opts["statlab"]) and not stat_lab.is_open:
		opts.erase("statlab")
		stat_lab.open()
	if opts.has("quit-after") and _elapsed > float(opts["quit-after"]):
		get_tree().quit()
	if in_title and title:
		var f0 := p_inputs[0].poll(null)
		var f1 := p_inputs[1].poll(null)
		var pressed := f0.pressed | f1.pressed
		if (pressed & (InputFrame.A | InputFrame.START)) != 0:
			_leave_title("2p")
		elif (pressed & InputFrame.X) != 0:
			_leave_title("cpu")
		elif (pressed & InputFrame.Y) != 0:
			test_chars = not test_chars
			_refresh_test_label()


func _refresh_test_label() -> void:
	if test_label:
		test_label.text = "Y  /  I:  test characters (Sonnet, Stilts, Gremlin): %s" % ("ON" if test_chars else "OFF")


func _leave_title(mode: String) -> void:
	in_title = false
	title.queue_free()
	title = null
	# fresh edge detection for the real game
	p_inputs = [PlayerInput.new(0), PlayerInput.new(1)]
	_start_game(mode)


func _process(dt: float) -> void:
	if opts.has("shots"):
		_shot_timer += dt
		if _shot_timer >= float(opts.get("shot-every", "2")):
			_shot_timer = 0.0
			_shot_n += 1
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(opts["shots"])
			img.save_png("%s/shot_%03d.png" % [opts["shots"], _shot_n])
