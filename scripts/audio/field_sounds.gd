class_name FieldSounds
extends Node
## What the field sounds like apart from bat on ball: pitches, swings, gloves,
## throws, bounces, fences, feet, dives and slides, and the umpire. The match
## calls the functions here when something happens; steps, slides and landings
## it notices by itself. Sound only: nothing here changes the game.

const CALL_DELAY := 0.3       # s the umpire waits, so the glove is heard first
const STRIDE := 1.45          # m between footfalls for an average body
const STEP_GAP := 0.085       # s at least between one player's footfalls
const TOUCH_GAP := 0.07       # s at least between two knocks of the ball
const SAFE_DIST := 7.0        # the umpire only calls "safe" with the ball this close to the base

var m: MatchController
var _soon: Array[Dictionary] = []   # sounds waiting their turn
var _call := {}                     # the umpire's next call
var _feet := {}                     # player node -> where he was, how far since the last step, ...
var _since_touch := 1.0
var _pitch_y := 0.0
var _pitch_fell := false


func _init(match_: MatchController) -> void:
	m = match_


func _ready() -> void:
	m.ball.hit.connect(_on_ball_hit)
	_umpire(&"play_ball", 1.0)


# ---------------------------------------------------------------- pitch and swing

## The ball leaves the pitcher's hand. Deliberately the same for every kind of
## pitch: the batter mustn't hear what's coming.
func pitch() -> void:
	_play(&"pitch", -5.0, m.ball.position)
	_pitch_y = m.ball.position.y
	_pitch_fell = false


func swing(big: bool) -> void:
	_play(&"swing_big" if big else &"swing", -4.0 if big else -6.0, m.batter_fig.position + Vector3.UP)


## The pitch lands in the catcher's mitt, louder the faster it was.
func mitt(delay := 0.0) -> void:
	var speed := m._pitch_speed() if m.pitch.has("duration") else 20.0
	var hard := clampf(inverse_lerp(10.0, 23.0, speed), 0.0, 1.0)
	_play(&"mitt", lerpf(-7.0, 0.0, hard), _catcher(), delay, lerpf(0.94, 1.05, hard))


# ---------------------------------------------------------------- fielding

## Call it while the ball still has the speed it came in with.
func caught(f: Fielder) -> void:
	var hard := clampf(inverse_lerp(5.0, 28.0, m.ball.vel.length()), 0.0, 1.0)
	var bare := f.character.barehanded or f.character.fields_with_bat
	_play(&"tag" if bare else &"glove", lerpf(-9.0, 1.0, hard), m.ball.position, 0.0, lerpf(0.95, 1.06, hard))


func bobble() -> void:
	_play(&"bobble", -1.0, m.ball.position)


func throw_ball(from: Vector3, speed: float) -> void:
	var hard := clampf(inverse_lerp(14.0, 28.0, speed), 0.0, 1.0)
	_play(&"throw", lerpf(-10.0, -5.0, hard), from, 0.0, lerpf(0.92, 1.1, hard))


func tag(at: Vector3) -> void:
	_play(&"tag", -2.0, at + Vector3.UP)


## A runner touches a base. With the ball right there, the umpire calls it.
func reached(r: Runner) -> void:
	_play(&"base", -8.0, r.position)
	var b := m.base_pos(r.base_from)
	var ball_near := m._flat_dist(m.ball.position, b) < SAFE_DIST
	if m.holder and ball_near or m.throw_target == r.base_from and m.holder == null and ball_near:
		if _call.is_empty():
			_umpire(&"safe", 0.35)


# ---------------------------------------------------------------- the umpire

func call_strike(strikes: int) -> void:
	_umpire(&"strikeout" if strikes >= 3 else &"strike")


func call_ball(balls: int) -> void:
	_umpire([&"ball_one", &"ball_two", &"ball_three", &"walk"][clampi(balls, 1, 4) - 1])


func call_out() -> void:
	_umpire(&"out")


func call_foul() -> void:
	_umpire(&"foul", 0.45)


## One call at a time: a new one replaces one he hasn't made yet.
func _umpire(what: StringName, delay := CALL_DELAY) -> void:
	_call = {"what": what, "in": delay}


# ---------------------------------------------------------------- what the ball hits

func _on_ball_hit(what: StringName, speed: float) -> void:
	if speed < 0.9 or _since_touch < TOUCH_GAP:
		return
	_since_touch = 0.0
	var hard := clampf(speed / 16.0, 0.0, 1.0)
	var at := m.ball.position
	match what:
		&"ground":
			_play(_bounce_at(at), lerpf(-15.0, -1.0, sqrt(clampf(speed / 14.0, 0.0, 1.0))), at)
		&"fence":
			_play(&"fence_tin" if m.stage.fence_is_at(at) == &"tin" else &"hit_wood", lerpf(-10.0, 2.0, hard), at)
		_:
			_play("hit_" + what, lerpf(-12.0, 0.0, hard), at)


func _bounce_at(p: Vector3) -> StringName:
	return &"bounce_dirt" if Vector2(p.x, p.z).length() < m.stage.outfield_grass_from() else &"bounce_grass"


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	_since_touch += dt
	for i in range(_soon.size() - 1, -1, -1):
		var s := _soon[i]
		s.in -= dt
		if s.in <= 0.0:
			_soon.remove_at(i)
			_play(s.what, s.db, s.at, 0.0, s.tone)
	if not _call.is_empty():
		_call.in -= dt
		if _call.in <= 0.0:
			var what: StringName = _call.what
			_call = {}
			m.sound("umpire/" + what, -2.0, 1.0, Vector3.INF, Sfx.VOICE)
	if m.phase == MatchController.Phase.PITCH_FLIGHT:
		_listen_for_dirt()
	var live := m.phase == MatchController.Phase.IN_PLAY
	for f in m.fielders:
		_follow(f, f.figure, f.character, live and (f == m.controlled or f == m.holder))
	for r in m.runners:
		_follow(r, r.figure, r.character, live and r.live())
	for n in _feet.keys():
		if not is_instance_valid(n):
			_feet.erase(n)


## A pitch that skips off the dirt on its way in.
func _listen_for_dirt() -> void:
	var y := m.ball.position.y
	if y < _pitch_y - 0.0001:
		_pitch_fell = true
	elif _pitch_fell and y > _pitch_y + 0.0001:
		_pitch_fell = false
		if _pitch_y < m.stage.stand_height(m.ball.position.x, m.ball.position.z) + Ball.RADIUS + 0.15:
			_play(&"bounce_dirt", -4.0, m.ball.position)
	_pitch_y = y


## Footsteps, slides, dives and landings of one player. Only the players the
## eye is on make footsteps, or nine men running would be a stampede.
func _follow(who: Node3D, fig: PlayerFigure, c: CharacterData, steps: bool) -> void:
	var s: Dictionary = _feet.get_or_add(who, {"at": who.position, "gone": 0.0, "wait": 0.0, "slid": false, "dove": false, "flew": false})
	var moved := Vector2(who.position.x - s.at.x, who.position.z - s.at.z).length()
	s.at = who.position
	s.wait -= get_physics_process_delta_time()
	var size := maxf(c.model_scale, 0.4)
	var slides := fig.current == "slide"
	if slides and not s.slid:
		_play(&"slide", -3.0, who.position)
	s.slid = slides
	var f := who as Fielder
	var down := slides
	if f:
		if f.diving() and not s.dove and f.dive_move.lays_out:
			_play(&"dive", -4.0, who.position, FielderAnim.DIVE_FALL * 0.7)
		s.dove = f.diving()
		if s.flew and not f.airborne():
			_play(&"land", -6.0, who.position, 0.0, 1.0 / sqrt(size))
		s.flew = f.airborne()
		down = f.busy()
	# a ghost has no feet, nobody sees the Entity move, and a jump of
	# more than a metre is a reset, not a stride
	if not steps or down or moved > 1.0 or c.never_seen_moving or ModelDB.is_spectral(c.model_id):
		s.gone = 0.0
		return
	s.gone += moved
	if s.gone >= STRIDE * size and s.wait <= 0.0:
		s.gone = 0.0
		s.wait = STEP_GAP
		_play(&"step", -13.0 if f else -11.0, who.position, 0.0, randf_range(0.93, 1.07) / sqrt(size))


func _catcher() -> Vector3:
	return (m.fielder_by_pos["C"] as Fielder).position + Vector3.UP * 0.8


func _play(what: StringName, db: float, at: Vector3, delay := 0.0, tone := 1.0) -> void:
	if delay > 0.0:
		_soon.append({"what": what, "db": db, "at": at, "in": delay, "tone": tone})
	else:
		m.sound("field/" + what, db, tone * randf_range(0.97, 1.03), at)
