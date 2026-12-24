extends SceneTree
## Tratchuar's pull catch at catcher and in the field: hits get away from the
## plate, but a ball that comes to him is still drawn in. Run:
##   godot --headless --fixed-fps 60 --path . -s tests/pull_catch_test.gd

const HITS := 60

var m: MatchController
var fails := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, away.ids())
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 99, sources)
	root.add_child(m)
	m.rng.seed = 3
	while m.phase != MatchController.Phase.PRE_PITCH:
		await physics_frame
	var wizard := CharacterDB.get_character(&"tratchuar")
	var catcher: Fielder = m.fielder_by_pos["C"]
	var short: Fielder = m.fielder_by_pos["SS"]
	# only the one being tested pulls: the real Tratchuar may be on this team too
	for f: Fielder in m.fielders:
		f.character = f.character.duplicate_for_team()
		f.character.pull_catch_range = 0.0
	catcher.character.pull_catch_range = wizard.pull_catch_range
	if OS.get_cmdline_user_args().has("field"):   # just the shortstop
		await _field(catcher, short, wizard)
		return
	var pulled := 0
	for i in HITS:
		if await _pulls(catcher, {"speed": 12.0 + i % 5 * 4.0, "launch": -20.0 + i % 12 * 6.0, "spray": -40.0 + i % 9 * 10.0}, 30):
			pulled += 1
	_check("catcher leaves hits alone", pulled == 0, "%d of %d pulled" % [pulled, HITS])
	# drawn in, or straight into his glove if he's already under it
	var got := await _pulls(catcher, {"speed": 13.0, "launch": 88.0, "spray": 180.0}, 240)
	_check("catcher still gets a pop-up coming down by him", got or m.holder == catcher)
	await _field(catcher, short, wizard)


func _field(catcher: Fielder, short: Fielder, wizard: CharacterData) -> void:
	catcher.character.pull_catch_range = 0.0
	short.character.pull_catch_range = wizard.pull_catch_range
	# a grounder that passes two metres to his side
	var at := short.home_spot
	var spray := rad_to_deg(atan2(at.x, -at.z)) + rad_to_deg(2.0 / Vector2(at.x, at.z).length())
	_check("shortstop still pulls a grounder passing by", await _pulls(short, {"speed": 24.0, "launch": 0.0, "spray": spray}, 120))
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _pulls(f: Fielder, hit: Dictionary, ticks: int) -> bool:
	m.state.outs = 0
	m.state.bases = [-1, -1, -1]
	m._begin_pitch()
	m.plate_pos = Vector3(0, 0.7, 0)
	hit.quality = 0.5
	m._launch_hit(hit)
	for i in ticks:
		if m.phase != MatchController.Phase.IN_PLAY:
			break
		if m.pulled_by == f:
			return true
		await physics_frame
	return m.pulled_by == f


func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s  %s" % ["ok  " if ok else "FAIL", what, detail])
	if not ok:
		fails += 1
