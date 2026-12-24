extends SceneTree
## Dev helper: how much is a character's power worth in the field? Plays CPU
## games with him at one position and counts the runs his team gives up. Run it
## twice with the same seed, once with --off, to compare.
##   godot --headless --fixed-fps 60 --path . -s tests/power_report.gd -- --id=stilts --pos=1B --games=20 --seed=1 [--off] [--log]
## The teams, lineups and dice are the same for the same seed; the games drift
## apart after the first ball that plays out differently. Only the half-innings
## he fields are played; the other side's are skipped, and everything is
## fast-forwarded.
const FAST := 24       # match ticks a frame between balls in play
const FAST_PLAY := 4   # and during one (the animations, which rules don't read, run coarser)
const INNINGS := 9

var id := &"stilts"
var pos := "1B"
var games := 20
var seed0 := 1
var off := false
var log_on := false
var m: MatchController
var n := 0
var allowed: Array[int] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		match kv[0]:
			"id": id = StringName(kv[1])
			"pos": pos = kv[1]
			"games": games = int(kv[1])
			"seed": seed0 = int(kv[1])
			"off": off = true
			"log": log_on = true
	_next()


func _next() -> void:
	if m:
		allowed.append(m.state.score[0])
		m.queue_free()
		m = null
	if n >= games:
		var sum := 0
		for r in allowed:
			sum += r
		print("RESULT %s %s %s: %d games, %.3f runs allowed per 9 innings %s" % [id, pos, "off" if off else "on", games, float(sum) / games, allowed])
		quit()
		return
	var s := seed0 * 1000 + n
	n += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var home_ids: Array[StringName] = [id]
	home_ids.append_array(RosterFactory.random_ids(rng, 8, home_ids))
	var away_ids := RosterFactory.random_ids(rng, 9, home_ids)
	var spots := {pos: 0}
	var k := 1
	for p in TeamData.POSITIONS:
		if p != pos:
			spots[p] = k
			k += 1
	var away := RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, away_ids)
	var home := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE, home_ids, spots)
	if off:
		home.lineup[0].powers.clear()
	m = MatchController.new()
	var sources: Array[InputSource] = [BotInput.new(0, s + 1), BotInput.new(1, s + 2)]
	m.setup(away, home, SandlotPark.new(), INNINGS, sources)
	m.rng.seed = s + 3
	m.log_events = log_on
	root.add_child(m)


func _physics_process(dt: float) -> bool:
	if m == null or not m.is_node_ready():
		return false
	for i in FAST - 1:
		if m.phase == MatchController.Phase.IN_PLAY and i >= FAST_PLAY - 1:
			break
		if m.state.outs >= 3 and m.phase in [MatchController.Phase.PITCH_RESULT, MatchController.Phase.PLAY_OVER]:
			if m.state.inning >= INNINGS:
				_next()
				return false
			m.state.top = false   # so the next half-inning is another one in the field
		m._physics_process(dt)
	return false
