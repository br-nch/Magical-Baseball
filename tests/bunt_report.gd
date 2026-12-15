extends SceneTree
## Headless soak test for bunting: both sides bunt every pitch (hold B from
## before the pitch, ring on the ball plus an aim offset), the CPU fields.
## Prints the play-by-play; tests/bunt_report.py sums it up.
##   godot --headless --fixed-fps 60 --path . -s tests/bunt_report.gd -- [minutes=20] [aimx=0] [aimy=0] [seed=1] > bunt.log
## aim = where the ring sits relative to the ball, in metres (x: + = ball
## right of the ring's centre, y: + = ball above it).

var m: MatchController
var aim := Vector2.ZERO
var seed_value := 1
var frames := 0
var max_frames := 60 * 60 * 20


class BuntBot extends BotInput:
	var offset := Vector2.ZERO

	func poll(mc) -> InputFrame:
		var f := super.poll(mc)
		if mc.state.batting_team() != team:
			return f
		var held := f.held & ~InputFrame.A & ~InputFrame.Y
		if mc.phase in [MatchController.Phase.PRE_PITCH, MatchController.Phase.WINDUP, MatchController.Phase.PITCH_FLIGHT]:
			held |= InputFrame.B
		if mc.phase == MatchController.Phase.PITCH_FLIGHT:
			var goal := Vector2(mc.aim.x + mc.break_off.x, mc.aim.y + mc.break_off.y) - offset
			var d: Vector2 = goal - mc.cursor
			f.stick = (d * 12.0).limit_length(1.0) if d.length() > 0.01 else Vector2.ZERO
		_prev = held
		f.held = held
		return f


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"minutes": max_frames = int(kv[1]) * 3600
			"frames": max_frames = int(kv[1])
			"aimx": aim.x = float(kv[1])
			"aimy": aim.y = float(kv[1])
			"seed": seed_value = int(kv[1])
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11 + seed_value)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22 + seed_value)
	var b0 := BuntBot.new(0, seed_value * 7 + 1)
	var b1 := BuntBot.new(1, seed_value * 7 + 2)
	b0.offset = aim
	b1.offset = aim
	var sources: Array[InputSource] = [b0, b1]
	m = MatchController.new()
	m.setup(away, home, SandlotPark.new(), 99, sources)
	m.log_events = true
	root.add_child(m)
	m.rng.seed = seed_value


func _process(_dt: float) -> bool:
	frames += 1
	if frames >= max_frames:
		quit()
	return false
