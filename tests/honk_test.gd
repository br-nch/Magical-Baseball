extends SceneTree
## Goose's honk: only after the grace period, and it throws what the pitcher
## has. Run:
##   godot --headless --fixed-fps 60 -s tests/honk_test.gd

const DT := 1.0 / 60.0

## Holds whatever buttons the test says.
class Scripted extends InputSource:
	var down := 0
	func poll(_m) -> InputFrame:
		return finish(InputFrame.new(), down)


var m: MatchController
var bat := Scripted.new()
var fld := Scripted.new()
var fails := 0


func _initialize() -> void:
	var ids: Array[StringName] = [&"goose"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	ids.append_array(RosterFactory.random_ids(rng, 8, ids))
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, ids)
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, RosterFactory.random_ids(rng, 9, ids))
	m = MatchController.new()
	var sources: Array[InputSource] = [bat, fld]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)
	m.set_physics_process(false)


func _process(_dt: float) -> bool:
	_run()
	print("honk_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
	return true


func _check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _run_for(s: float) -> void:
	for i in roundi(s / DT):
		m._physics_process(DT)


func _honk() -> void:
	bat.down = InputFrame.RB
	m._physics_process(DT)
	bat.down = 0


func _new_pitch() -> void:
	bat.down = 0
	fld.down = 0
	m._begin_pitch()
	for s in m.inputs:
		if s is BotInput:
			s._last_phase = -1   # a fresh plan for each pitch


func _run() -> void:
	_check("goose leads off", m.batter_char().id == &"goose")
	var ready_at := MatchController.PITCH_READY_AT + HonkPower.GRACE
	_new_pitch()
	_run_for(ready_at - 0.2)
	_check("no cue yet", m.hud.sub_label.text == "")
	_honk()
	_check("too early does nothing", m.phase == MatchController.Phase.PRE_PITCH)
	_run_for(0.3)
	_check("the cue is up", m.hud.sub_label.text != "")
	_honk()
	_check("an idle pitcher throws at once", m.phase == MatchController.Phase.WINDUP)
	_check("a plain control pitch", m.pitch.name == PitchTypes.make("control", m.pitcher().character, 0, 0.0).name)
	_check("the cue is gone", m.hud.sub_label.text == "")
	_check("one pitch counted", m.state.pitch_count[1] == 1)
	_honk()
	_check("honking again mid-windup does nothing", m.state.pitch_count[1] == 1)
	_run_for(MatchController.WINDUP_TIME)
	_check("the ball is on its way", m.phase == MatchController.Phase.PITCH_FLIGHT)

	# the grace period starts over with every pitch, and a charge goes as it is
	for b in [[InputFrame.A, "fastball"], [InputFrame.B, "changeup"]]:
		_new_pitch()
		_run_for(ready_at)
		fld.down = b[0]
		_run_for(0.4)
		var hold := m.pitch_hold
		_check("%s is charging" % b[1], m.pitch_charging and hold > 0.3)
		_honk()
		_check("%s goes at its charge" % b[1], m.phase == MatchController.Phase.WINDUP and not m.pitch_charging)
		var want := PitchTypes.make(b[1], m.pitcher().character, 0, MatchController.pitch_quality(hold))
		var stage_k := m.stage.mound_dist / Stage.REF_MOUND_DIST
		_check("%s speed" % b[1], m.pitch.name == want.name and is_equal_approx(m.pitch.duration, want.duration * stage_k))

	# pressing A on the very tick of the honk mustn't leave a charge hanging
	_new_pitch()
	_run_for(ready_at + 0.1)
	fld.down = InputFrame.A
	_honk()
	_check("no charge left behind", m.phase == MatchController.Phase.WINDUP and not m.pitch_charging)

	# somebody else up, and Goose on the mound, can't
	_new_pitch()
	_run_for(ready_at + 0.1)
	var pw := m.power_of(m.batter_char()) as HonkPower
	m.state.batter_idx[0] = 1
	_check("only while he's batting", not pw.activate(m) and m.phase == MatchController.Phase.PRE_PITCH)

	_cpu()


## A CPU Goose honks at a pitcher who never throws, and a CPU pitcher
## sometimes waits long enough to be honked at.
func _cpu() -> void:
	m.state.batter_idx[0] = 0
	m.inputs[0] = BotInput.new(0, 3)
	var honks := 0
	for i in 20:
		_new_pitch()
		_run_for(6.0)
		honks += int(m.phase != MatchController.Phase.PRE_PITCH)
		m.state.reset_count()
		m.state.outs = 0
		m.state.batter_idx[0] = 0
	_check("CPU Goose honks on some pitches (%d of 20)" % honks, honks > 4 and honks < 20)
	m.inputs[0] = bat
	m.inputs[1] = BotInput.new(1, 3)
	var chances := 0
	for i in 20:
		_new_pitch()
		_run_for(MatchController.PITCH_READY_AT + HonkPower.GRACE + 0.1)
		chances += int(m.phase == MatchController.Phase.PRE_PITCH)
		m.state.reset_count()
		m.state.outs = 0
		m.state.batter_idx[0] = 0
	_check("CPU pitcher gives him a chance on some pitches (%d of 20)" % chances, chances > 4 and chances < 20)
