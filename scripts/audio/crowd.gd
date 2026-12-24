class_name Crowd
extends Node
## The people in the stands: a murmur that gets restless when the game is
## tight or a ball is in the air, and what they do when something happens.
##
## MatchController tells it what happened with react() (or out_made() and the
## like); it waits a beat, as people do, and makes the biggest noise anything
## in that beat called for, so one play doesn't set off five cheers at once.
## It's a home crowd: they enjoy good baseball from anyone, but they're louder
## for the home team and groan when the visitors score.

const REACT_DELAY := 0.14     # s before the crowd has taken it in
const TALK_OVER := 1.2        # s after a noise before another of the same size or smaller is made
const AWAY_DB := -3.0         # quieter when it went the visitors' way
const MURMUR_DB := -16.0
const EXCITED_DB := -11.0     # the restless murmur at full heat
const SILENT_DB := -60.0
const HEAT_UP := 1.8          # heat per second
const COOL_DOWN := 0.45
const HOME := 1               # GameState team index
const DEEP := 0.82            # share of the way to the fence that gets everyone on their feet

## what happened -> [sound, volume, how big a noise it is]
const NOISES := {
	&"clap": [&"crowd/applause", -8.0, 1],
	&"cheer": [&"crowd/cheer", -4.0, 2],
	&"big_cheer": [&"crowd/cheer_big", -1.0, 3],
	&"roar": [&"crowd/roar", 2.0, 4],
	&"ooh": [&"crowd/ooh", -4.0, 2],
	&"aww": [&"crowd/aww", -5.0, 2],
	&"gasp": [&"crowd/gasp", -3.0, 2],
}

var m: MatchController
var heat := 0.0               # 0 chatting .. 1 on their feet
var last_noise := &""         # for tests
var _murmur: AudioStreamPlayer
var _excited: AudioStreamPlayer
var _next := &""
var _next_team := -1
var _next_in := 0.0
var _groan_in := -1.0
var _made_size := 0
var _made_ago := INF
var _outs_this_play := 0
var _held := &""              # a cheer for a runner, held until the fly ball drops
var _ooh_in := -1.0           # s until they see how deep it's going
var _depth := 0.0             # where this fly ball comes down (1 = the fence)


func _init(match_: MatchController) -> void:
	m = match_


func _ready() -> void:
	_murmur = m.sound_loop(&"crowd/murmur", SILENT_DB, Sfx.CROWD)
	_excited = m.sound_loop(&"crowd/murmur_excited", SILENT_DB, Sfx.CROWD)


# ---------------------------------------------------------------- what happened

## `team` is who it was good for (-1: nobody in particular).
func react(what: StringName, team := -1) -> void:
	var size: int = NOISES[what][2]
	if _next != &"" and size <= int(NOISES[_next][2]):
		return
	if _next == &"":
		_next_in = REACT_DELAY
	_next = what
	_next_team = team


func ball_hit() -> void:
	_outs_this_play = 0
	_held = &""
	_ooh_in = -1.0
	var land := m.ball.predict_landing()
	_depth = Vector2(land.x, land.z).length() / maxf(m.stage.fence_distance_at(land), 1.0)
	if _depth >= DEEP and m.ball.time_to_landing() > 1.0 and m.stage.is_fair(land):
		_ooh_in = 0.45


## `great`: a diving or leaping catch.
func out_made(great: bool) -> void:
	_outs_this_play += 1
	var deep_catch := m.fly_out and _depth >= DEEP
	react(&"big_cheer" if great or deep_catch or _outs_this_play > 1 else &"cheer", m.fld_team())


## A runner made it to `base` (4 = home). Nobody cheers while the ball could
## still be caught.
func runner_safe(r: Runner, base: int) -> void:
	var what := &""
	if base == 4:
		what = &"big_cheer"
	elif r.is_batter:
		what = &"clap" if not m.clean_hit else (&"cheer" if base == 1 else &"big_cheer")
	if what == &"":
		return
	if not m.ball_touched and not m.ball.has_bounced:
		_held = what
	else:
		react(what, m.bat_team())


func foul() -> void:
	_ooh_in = -1.0
	_held = &""
	if _depth >= DEEP and m.phase == MatchController.Phase.IN_PLAY:
		react(&"aww")


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	_made_ago += dt
	var want := _mood()
	heat = move_toward(heat, want, (HEAT_UP if want > heat else COOL_DOWN) * dt)
	if _murmur:
		_murmur.volume_db = move_toward(_murmur.volume_db, MURMUR_DB, 40.0 * dt)
		_excited.volume_db = maxf(SILENT_DB, EXCITED_DB + linear_to_db(maxf(heat, 0.001)))
	if _ooh_in >= 0.0:
		_ooh_in -= dt
		if _ooh_in < 0.0 and m.phase == MatchController.Phase.IN_PLAY and not m.ball_touched:
			react(&"ooh")
	if _held != &"" and (m.ball_touched or m.ball.has_bounced):
		if not m.fly_out:
			react(_held, m.bat_team())
		_held = &""
	if _groan_in >= 0.0:
		_groan_in -= dt
		if _groan_in < 0.0:
			_make(&"aww", -4.0)
	if _next != &"":
		_next_in -= dt
		if _next_in <= 0.0:
			_make_next()


func _make_next() -> void:
	var what := _next
	var size: int = NOISES[what][2]
	_next = &""
	if size <= _made_size and _made_ago < TALK_OVER:
		return
	_made_size = size
	_made_ago = 0.0
	last_noise = what
	var visitors := _next_team == 1 - HOME
	_make(what, AWAY_DB if visitors else 0.0)
	if visitors and size >= 3 and _next_team == m.bat_team():
		_groan_in = 0.25   # not what most of them came to see


func _make(what: StringName, more_db: float) -> void:
	var n: Array = NOISES[what]
	m.sound(n[0], float(n[1]) + more_db, randf_range(0.96, 1.04), Vector3.INF, Sfx.CROWD)


## How excited the crowd should be right now, 0..1.
func _mood() -> float:
	if m.phase == MatchController.Phase.IN_PLAY:
		var h := 0.35
		if not m.ball_touched and not m.ball.has_bounced:
			h = lerpf(0.35, 1.0, smoothstep(0.5, 0.95, _depth))
		for r in m.runners:
			if r.live() and r.heading >= 3 and r.heading != r.base_from:
				h = maxf(h, 0.8 if r.heading == 4 else 0.6)
		return h
	if m.phase == MatchController.Phase.GAME_OVER:
		return 0.7 if m.phase_time < 8.0 else 0.2
	if m.phase == MatchController.Phase.INTRO:
		return 0.1
	return tension(m.state)


## How much is riding on the next pitch, 0..1.
static func tension(s: GameState) -> float:
	var h := 0.0
	if s.strikes == 2:
		h += 0.2
	if s.balls == 3:
		h += 0.15
	if s.outs == 2:
		h += 0.05
	var on := s.bases.filter(func(b: int) -> bool: return b >= 0).size()
	if s.bases[1] >= 0 or s.bases[2] >= 0:
		h += 0.15
	if on == 3:
		h += 0.2
	if s.inning >= s.innings_total and absi(int(s.score[0]) - int(s.score[1])) <= on + 1:
		h += 0.25
	return minf(h, 0.9)
