class_name LongLegs
extends Power
## Stilts. He reaches balls nobody else can, high and wide, but he can't bend:
## anything lower than KNEE goes between his stilts, grounders and throws in
## the dirt alike. His only way down is to fall over (TimberMove, on the dive
## button).

const KNEE := 0.9          # m off the ground: about an ordinary player's waist
const EXTRA_HEIGHT := 0.95   # m on top of his Reach stat, up to where his glove really gets
const EXTRA_REACH := 1.35    # times his catch radius

var _called := false   # already called it on this play
var _falling := false


func display_name() -> String:
	return "Long Legs"


func dive_move() -> DiveMove:
	return TimberMove.new()


func on_fielder_reset(_f: Fielder) -> void:
	_called = false


func modify_catch_radius(radius: float, f: Fielder) -> float:
	return radius if f.diving() else radius * EXTRA_REACH


func modify_catch_height(height: float, f: Fielder) -> float:
	return height if f.diving() else height + EXTRA_HEIGHT


func can_catch(up: float, f: Fielder) -> bool:
	return up >= (f.dive_move.catch_floor(KNEE, f.dive_t) if f.diving() else KNEE)


func on_cant_catch(f: Fielder, m) -> void:
	if _called or f.diving() or m.ball.vel.length() < 4.0 or m._flat_dist(m.ball.position, f.position) > 0.8:
		return
	_called = true
	m.hud.flash("BETWEEN THE STILTS!", Color(1, 0.75, 0.35), 0.9)
	m.sound(&"powers/between", 0.0, 1.0, f.position)
	m._log("ball goes between %s's stilts" % f.character.display_name)


## Timber! The crash in the sound comes when he lands (TimberMove.fall).
func on_play_tick(body: Node3D, m, _dt: float) -> void:
	var f := body as Fielder
	if f == null:
		return
	if f.diving() and not _falling:
		m.sound(&"powers/timber", 0.0, 1.0, f.position)
	_falling = f.diving()
