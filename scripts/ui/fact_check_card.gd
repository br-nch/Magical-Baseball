class_name FactCheckCard
extends Control
## The thread beside Grok's close-up when she has a call overturned: the
## umpire's call, "grok is this true?", her thinking and her answer, then the
## new call stamped across it. CallReview sets `t` and redraws it every tick.

const W := 540.0
const POST_H := 92.0
const GAP := 12.0
const POP := 0.18          # seconds for a post to slide in
const QUESTION := "grok is this true?"
const STRIKE_COL := Color(1.0, 0.6, 0.4)
const BALL_COL := Color(0.7, 0.85, 1.0)
const STAMP_COLS := {"BALL": BALL_COL, "WALK": Color(0.6, 0.9, 1.0), "STRIKE": STRIKE_COL, "OUT": Color(1.0, 0.4, 0.4)}

var t := 0.0
var _grok: CharacterData
var _asker: CharacterData
var _was_strike := false
var _ruling := ""


func setup(grok: CharacterData, asker: CharacterData, was_strike: bool, ruling: String) -> void:
	_grok = grok
	_asker = asker
	_was_strike = was_strike
	_ruling = ruling
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func answer() -> String:
	return "No. That was a %s." % ("ball" if _was_strike else "strike")


func _draw() -> void:
	var out := smoothstep(CallReview.CUT_BACK_AT - 0.15, CallReview.CUT_BACK_AT, t)
	var left := 56.0 - out * (W + 80.0)
	var top := size.y * 0.5 - (POST_H * 3.0 + GAP * 2.0) * 0.5 + 24.0
	var ruled := t >= CallReview.VERDICT_AT
	# the umpire, crossed out once she has answered
	var call_text := "STRIKE!" if _was_strike else "BALL!"
	var at := _post(0, left, top, 0.0, "Umpire", null, MenuStyle.DIM)
	if at.z > 0.0:
		var col := STRIKE_COL if _was_strike else BALL_COL
		var f := MenuStyle.font(0.7, 1)
		var p := Vector2(at.x, at.y)
		MenuStyle.text(self, p, call_text, 30, Color(col, at.z * (0.45 if ruled else 1.0)), f)
		if ruled:
			var w := (MenuStyle.text_width(call_text, 30, f) + 12.0) * clampf((t - CallReview.VERDICT_AT) / 0.15, 0.0, 1.0)
			draw_line(p + Vector2(-6, -10), p + Vector2(-6 + w, -10), Color(1.0, 0.35, 0.3), 4.0)
	# somebody types the question
	at = _post(1, left, top, CallReview.ASK_AT, _asker.display_name, Portraits.icon(_asker), MenuStyle.DIM)
	if at.z > 0.0:
		var n := int(clampf((t - CallReview.ASK_AT - 0.1) / 0.55, 0.0, 1.0) * QUESTION.length())
		MenuStyle.text(self, Vector2(at.x, at.y), QUESTION.left(n), 27, Color(MenuStyle.CHALK, at.z), MenuStyle.font(0.2))
	# Grok
	at = _post(2, left, top, CallReview.THINK_AT, _grok.display_name, Portraits.icon(_grok), GrokScreen.LIT)
	if at.z > 0.0:
		if ruled:
			MenuStyle.text(self, Vector2(at.x, at.y), answer(), 27, MenuStyle.CHALK, MenuStyle.font(0.7))
		else:
			for i in 3:
				var hop := maxf(0.0, sin((t - CallReview.THINK_AT) * 9.0 - i * 0.9))
				draw_circle(Vector2(at.x + 8 + i * 20, at.y - 8 - hop * 7.0), 5.0, Color(GrokScreen.LIT, at.z * (0.5 + 0.5 * hop)))
	if ruled:
		_stamp(Vector2(left + W - 110.0, top + 34.0))


## One post, sliding up into its row from `from` on. Returns where its text
## starts (x, y) and how far in it is (z, 0 = not there yet).
func _post(row: int, left: float, top: float, from: float, who: String, icon: Texture2D, accent: Color) -> Vector3:
	var a := clampf((t - from) / POP, 0.0, 1.0)
	if a <= 0.0:
		return Vector3.ZERO
	var ease_in := 1.0 - pow(1.0 - a, 3.0)
	var pos := Vector2(left, top + row * (POST_H + GAP) + (1.0 - ease_in) * 26.0)
	draw_rect(Rect2(pos, Vector2(W, POST_H)), Color(MenuStyle.INK, 0.92 * a))
	draw_rect(Rect2(pos, Vector2(5, POST_H)), Color(accent, a))
	var pic := Rect2(pos + Vector2(18, 18), Vector2(56, 56))
	if icon:
		draw_texture_rect(icon, pic, false, Color(1, 1, 1, a))
	elif row == 0:
		_mask(pic.get_center(), a)
	MenuStyle.text(self, pos + Vector2(90, 32), who, 17, Color(accent.lerp(MenuStyle.CHALK, 0.4), a), MenuStyle.font(0.5))
	return Vector3(pos.x + 90, pos.y + 68, a)


## The umpire's face mask.
func _mask(c: Vector2, a: float) -> void:
	draw_circle(c, 25.0, Color(0.16, 0.18, 0.23, a))
	var bar := Color(0.75, 0.77, 0.8, a)
	draw_arc(c, 23.0, 0.0, TAU, 28, bar, 3.0)
	draw_line(c + Vector2(-21, -7), c + Vector2(21, -7), bar, 3.0)
	draw_line(c + Vector2(-21, 7), c + Vector2(21, 7), bar, 3.0)
	draw_line(c + Vector2(0, 7), c + Vector2(0, 22), bar, 3.0)
	draw_line(c + Vector2(0, -7), c + Vector2(0, -22), bar, 3.0)


## The new call slams down over the old one.
func _stamp(c: Vector2) -> void:
	var a := clampf((t - CallReview.VERDICT_AT - 0.12) / 0.14, 0.0, 1.0)
	if a <= 0.0:
		return
	var col: Color = STAMP_COLS[_ruling]
	var f := MenuStyle.font(0.9, 2)
	var w := MenuStyle.text_width(_ruling, 58, f)
	draw_set_transform(c, deg_to_rad(-8.0), Vector2.ONE * lerpf(2.4, 1.0, a * a))
	var box := Rect2(-w * 0.5 - 20, -40, w + 40, 80)
	draw_rect(box, Color(MenuStyle.INK, 0.95 * a))
	draw_rect(box.grow(-5), Color(col, a), false, 4.0)
	draw_string(f, Vector2(-w * 0.5, 21), _ruling, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color(col, a))
	draw_set_transform(Vector2.ZERO)
