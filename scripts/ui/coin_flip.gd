class_name CoinFlip
extends Control
## The coin toss that opens a draft: a coin with one club's logo on each face
## goes up, comes down, and the club that lands face up picks first. Drawn over
## whatever is behind it; knows nothing about the screen it opens.
##
## Add it as a child, wait for `finished(winner)` (0 = away, 1 = home). It
## fades itself out and frees itself after that.

signal finished(winner: int)

const RISE := 0.35      # the coin sits still for a beat first
const TOSS := 1.7
const BOUNCE := 0.35
const HOLD := 1.9       # from landing until the draft opens
const FADE := 0.3
const LANDS := RISE + TOSS
const HALF_TURNS := 14  # even, so the coin starts on the away face
const RADIUS := 104.0
const THICKNESS := 18.0
const PEAK := 250.0
const SIDES := 24

var winner := 0
var names: Array[String] = ["PLAYER 1", "PLAYER 2"]
var _t := 0.0
var _done := false
var _tossed := false     # heard going up
var _landed := false     # and coming down
var _logos: Array[Texture2D] = []


func _init(winner_: int, names_: Array[String]) -> void:
	winner = winner_
	names = names_
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	for t in GameModes.TEAMS:
		_logos.append(load("res://assets/teams/%s.png" % t.short.to_lower()))


## A press: land the coin now, or, once it has landed, get on with the draft.
func hurry() -> void:
	_t = maxf(_t, LANDS) if _t < LANDS else maxf(_t, LANDS + HOLD)


func _physics_process(dt: float) -> void:
	_t += dt
	if not _tossed and _t >= RISE:
		_tossed = true
		Sfx.ui(&"ui/coin_toss")
	if not _landed and _t >= LANDS:
		_landed = true
		Sfx.ui(&"ui/coin_land")
	if not _done and _t >= LANDS + HOLD:
		_done = true
		finished.emit(winner)
	if _t >= LANDS + HOLD + FADE:
		queue_free()
	modulate.a = clampf((LANDS + HOLD + FADE - _t) / FADE, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var S := size
	draw_rect(Rect2(Vector2.ZERO, S), Color(MenuStyle.INK, 0.86))
	var rest := Vector2(S.x / 2.0, S.y * 0.56)
	var landed := _t >= LANDS
	for i in 2:
		_draw_side(i, Vector2(S.x / 2.0 + (i * 2 - 1) * 400.0, rest.y), landed)
	# height (0 to 1) and how far round the coin has turned
	var u := clampf((_t - RISE) / TOSS, 0.0, 1.0)
	var h := 4.0 * u * (1.0 - u)
	if landed:
		var v := clampf((_t - LANDS) / BOUNCE, 0.0, 1.0)
		h = 0.1 * 4.0 * v * (1.0 - v)
	var angle := u * PI * (HALF_TURNS + winner)
	# shadow, tighter and darker as the coin comes down
	draw_set_transform(rest + Vector2(0, RADIUS + 34), 0.0, Vector2(1.0 - 0.45 * h, 0.14))
	draw_colored_polygon(_disc(RADIUS), Color(0, 0, 0, 0.5 - 0.35 * h))
	draw_set_transform(Vector2.ZERO)
	if landed:
		_draw_burst(rest, (_t - LANDS) / 0.55)
	_draw_coin(rest - Vector2(0, PEAK * h), angle, 1.0 + 0.25 * h)
	if landed:
		_draw_result(S, rest)


func _draw_coin(c: Vector2, angle: float, zoom: float) -> void:
	var face := 0 if cos(angle) >= 0.0 else 1
	var open := maxf(absf(cos(angle)), 0.02)
	var edge := THICKNESS * absf(sin(angle)) * zoom
	var flat := Vector2(zoom, zoom * open)
	var dark := MenuStyle.GOLD.darkened(0.5)
	for k in 7:
		draw_set_transform(c + Vector2(0, edge * (0.5 - k / 6.0)), 0.0, flat)
		draw_colored_polygon(_disc(RADIUS), dark)
	var shade := 0.4 * (1.0 - open)
	var team: Dictionary = GameModes.TEAMS[face]
	draw_colored_polygon(_disc(RADIUS), MenuStyle.GOLD.darkened(shade))
	draw_colored_polygon(_disc(RADIUS * 0.86), MenuStyle.GOLD.darkened(shade + 0.25))
	draw_colored_polygon(_disc(RADIUS * 0.82), (team.primary as Color).lightened(0.12).darkened(shade))
	var w := RADIUS * 1.12
	draw_texture_rect(_logos[face], Rect2(-Vector2(w, w) / 2.0, Vector2(w, w)), false, Color.WHITE.darkened(shade))
	draw_set_transform(Vector2.ZERO)


## Whose face is whose, either side of the coin; the loser dims.
func _draw_side(i: int, c: Vector2, landed: bool) -> void:
	var team: Dictionary = GameModes.TEAMS[i]
	var a := 0.3 if landed and i != winner else 1.0
	draw_texture_rect(_logos[i], Rect2(c - Vector2(48, 72), Vector2(96, 96)), false, Color(1, 1, 1, a))
	var f := MenuStyle.font(0.6, 3)
	MenuStyle.text(self, c + Vector2(-150, 62), names[i], 24, Color((team.primary as Color).lightened(0.45), a), f, HORIZONTAL_ALIGNMENT_CENTER, 300)


func _draw_burst(c: Vector2, k: float) -> void:
	if k >= 1.0:
		return
	var out := 1.0 - pow(1.0 - k, 3.0)
	for i in 14:
		var dir := Vector2.from_angle(TAU * (i + 0.5) / 14.0)
		MenuStyle.pip(self, c + dir * (RADIUS + 10.0 + 120.0 * out), 9.0 * (1.0 - k), true)


func _draw_result(S: Vector2, rest: Vector2) -> void:
	var k := clampf((_t - LANDS - 0.15) / 0.25, 0.0, 1.0)
	if k <= 0.0:
		return
	var msg := "%s PICKS FIRST" % names[winner]
	var f := MenuStyle.font(0.7, 4)
	var w := MenuStyle.text_width(msg, 34, f)
	var slide := (1.0 - k) * (1.0 - k) * 60.0 * (winner * 2 - 1)
	var p := Vector2((S.x - w) / 2.0 + slide, S.y * 0.2)
	MenuStyle.slab(self, p + Vector2(-36, -40), Vector2(w + 58, 58), Color(MenuStyle.GOLD, k), 14)
	MenuStyle.text(self, p, msg, 34, Color(MenuStyle.INK, k), f)


static func _disc(r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in SIDES:
		pts.append(Vector2.from_angle(TAU * (i + 0.5) / SIDES) * r)
	return pts
