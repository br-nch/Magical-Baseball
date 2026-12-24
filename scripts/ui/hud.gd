class_name Hud
extends CanvasLayer
## The in-game overlay, kept as quiet as possible: a broadcast-style score bug
## (team logos, runs, stars left, inning, count dots, bases), a small chip for
## the batter and the pitcher before each pitch, big call-outs (center_label),
## and a strip of button pictures for each human player.
##
## The match controller feeds it every frame through set_board(),
## set_players() and set_controls(). What each button does in each role lives
## in CONTROLS below: change a binding there and the strip follows.

## Button pictures for each role. Each entry is [button, caption]. Buttons:
## A B X Y (face buttons), RB LB (bumpers), LT RT (triggers),
## "S" (the stick), "hold:A" (held),
## "S+A" (stick and A together). Keep captions to one short word.
const CONTROLS := {
	"batting": [["A", "Swing"], ["hold:A", "Charge"], ["hold:B", "Bunt"], ["Y", "Star"], ["RB", "Power"]],
	"pitching": [["S", "Aim"], ["A", "Pitch"], ["hold:A", "Fastball"], ["B", "Change"], ["Y", "Special"], ["RB", "Power"]],
	"fielding": [["S", "Run"], ["LT", "Dive"], ["RT", "Jump"], ["B", "1st"], ["Y", "2nd"], ["X", "3rd"], ["A", "Home"]],
	"fielding_power": [["RB", "Power"], ["S", "Run"], ["B", "1st"], ["Y", "2nd"], ["X", "3rd"], ["A", "Home"]],   # he has the ball and a power to use with it
	"fielding_tongue": [["S", "Run"], ["LT", "Tongue"], ["RT", "Jump"], ["B", "1st"], ["Y", "2nd"], ["X", "3rd"], ["A", "Home"]],
	"running": [["X", "Go"], ["hold:X", "Keep going"], ["B", "Back"]],
}

var center_label: Label
var sub_label: Label
var board: ScoreBug
var batter_chip: PlayerChip
var pitcher_chip: PlayerChip
var strips: Array[ControlStrip] = []
var _msg_time := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	board = ScoreBug.new()
	root.add_child(board)
	_place(board, 0, 0, 0, 0, 16, 14, 16 + ScoreBug.W, 14 + ScoreBug.H)

	batter_chip = PlayerChip.new()
	root.add_child(batter_chip)
	_place(batter_chip, 0, 0, 0, 0, 16, 14 + ScoreBug.H + 8, 16 + PlayerChip.W, 14 + ScoreBug.H + 8 + PlayerChip.H)
	pitcher_chip = PlayerChip.new()
	root.add_child(pitcher_chip)
	_place(pitcher_chip, 1, 0, 1, 0, -16 - PlayerChip.W, 14, -16, 14 + PlayerChip.H)

	center_label = _label(root, 46)
	_place(center_label, 0, 0, 1, 0, 0, 130, 0, 200)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	sub_label = _label(root, 20)
	_place(sub_label, 0, 0, 1, 0, 0, 194, 0, 226)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	for i in 2:
		var s := ControlStrip.new()
		s.right_side = i == 1
		root.add_child(s)
		if i == 0:
			_place(s, 0, 1, 0.5, 1, 16, -44, -8, -12)
		else:
			_place(s, 0.5, 1, 1, 1, 8, -44, -16, -12)
		strips.append(s)


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = o_r
	c.offset_bottom = ob
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _label(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", MenuStyle.font(0.6, 1))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Called once with both TeamData (away, home).
func set_teams(teams: Array) -> void:
	board.teams = teams
	for i in strips.size():
		strips[i].accent = teams[i].primary.lightened(0.45)
	board.queue_redraw()


## Everything on the score bug. `bases` is three bools (1st, 2nd, 3rd).
func set_board(score: Array, stars: Array, inning: int, top: bool, balls: int, strikes: int, outs: int, bases: Array) -> void:
	board.set_values(score, stars, inning, top, balls, strikes, outs, bases)


## The batter and pitcher chips; hidden when `show` is false.
func set_players(show: bool, batter: CharacterData = null, bat_color := Color.WHITE, pitcher: CharacterData = null, pitch_color := Color.WHITE, pitches := 0) -> void:
	batter_chip.visible = show
	pitcher_chip.visible = show
	if not show:
		return
	batter_chip.show_batter(batter, bat_color)
	pitcher_chip.show_pitcher(pitcher, pitch_color, pitches)


## Player p's button strip: a CONTROLS key, or "" to hide it. Only shown for
## people (CPU sides get nothing).
func set_controls(p: int, role: String, human: bool) -> void:
	strips[p].set_role(role if human else "", p)


func flash(text: String, color := Color.WHITE, duration := 1.4) -> void:
	center_label.text = text
	center_label.add_theme_color_override("font_color", color)
	center_label.modulate.a = 1.0
	_msg_time = duration


func _process(dt: float) -> void:
	if _msg_time > 0.0:
		_msg_time -= dt
		center_label.modulate.a = clampf(_msg_time / 0.3, 0.0, 1.0)


## Loads a small pixel-art picture blown up with nearest neighbour, so it
## stays crisp at any size. null when the file is missing.
static func pixel_texture(path: String, scale := 4) -> Texture2D:
	var img: Image = null
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex:
			img = tex.get_image()
	elif FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ score bug

## Two team rows (color stripe, logo, short name, stars left, runs) beside an
## inning box (arrow + number), the bases and the count as dots.
class ScoreBug extends Control:
	const W := 336.0
	const H := 78.0
	const ROW_H := 34.0
	const LEFT_W := 186.0

	var teams: Array = []
	var logos := {}
	var score := [0, 0]
	var stars := [0, 0]
	var inning := 1
	var top := true
	var balls := 0
	var strikes := 0
	var outs := 0
	var bases := [false, false, false]
	var _key := ""

	func set_values(sc: Array, st: Array, inn: int, t: bool, b: int, s: int, o: int, occ: Array) -> void:
		var key := str([sc, st, inn, t, b, s, o, occ])
		if key == _key:
			return
		_key = key
		score = sc.duplicate()
		stars = st.duplicate()
		inning = inn
		top = t
		balls = b
		strikes = s
		outs = o
		bases = occ.duplicate()
		queue_redraw()

	func _logo(t: TeamData) -> Texture2D:
		if not logos.has(t.short_name):
			logos[t.short_name] = Hud.pixel_texture(t.logo_path())
		return logos[t.short_name]

	func _draw() -> void:
		if teams.size() < 2:
			return
		var f := MenuStyle.font(0.6, 1)
		draw_rect(Rect2(Vector2.ZERO, size), MenuStyle.PANEL)
		var batting := 0 if top else 1
		for i in 2:
			var t: TeamData = teams[i]
			var y := 5.0 + i * ROW_H
			if i == batting:
				draw_rect(Rect2(Vector2(0, y), Vector2(LEFT_W, ROW_H)), Color(1, 1, 1, 0.07))
			draw_rect(Rect2(Vector2(0, y), Vector2(5, ROW_H)), t.primary)
			draw_rect(Rect2(Vector2(5, y), Vector2(2, ROW_H)), t.secondary)
			var lg := _logo(t)
			if lg:
				draw_texture_rect(lg, Rect2(Vector2(13, y + 3), Vector2(28, 28)), false)
			draw_string(f, Vector2(48, y + 25), t.short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, MenuStyle.CHALK)
			# stars left: small gold stars, dim once spent
			for k in 3:
				MenuStyle.star(self, Vector2(106 + k * 13, y + 17), 5.5, 1.0 if k < stars[i] else 0.0, MenuStyle.GOLD)
			draw_string(f, Vector2(LEFT_W - 46, y + 26), str(score[i]), HORIZONTAL_ALIGNMENT_RIGHT, 38, 24, MenuStyle.CHALK)
		# divider
		draw_rect(Rect2(Vector2(LEFT_W, 6), Vector2(1, size.y - 12)), Color(1, 1, 1, 0.15))
		# inning: arrow up for the top half, down for the bottom
		var ix := LEFT_W + 22.0
		var ay := 22.0
		var tri := PackedVector2Array([Vector2(ix - 7, ay + 4), Vector2(ix + 7, ay + 4), Vector2(ix, ay - 6)]) if top \
			else PackedVector2Array([Vector2(ix - 7, ay - 5), Vector2(ix + 7, ay - 5), Vector2(ix, ay + 5)])
		draw_colored_polygon(tri, MenuStyle.GOLD)
		draw_string(f, Vector2(ix + 10, ay + 9), str(inning), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, MenuStyle.CHALK)
		# bases
		var bc := Vector2(W - 34, 24)
		var spots := [bc + Vector2(13, 0), bc + Vector2(0, -13), bc + Vector2(-13, 0)]
		for k in 3:
			MenuStyle.pip(self, spots[k], 7.5, bases[k], MenuStyle.GOLD)
		# count: balls (3 green), strikes (2 amber), outs (2 red)
		var cy := 58.0
		var cx := LEFT_W + 12.0
		cx = _dots(f, cx, cy, "B", balls, 3, Color(0.45, 0.85, 0.45))
		cx = _dots(f, cx + 6, cy, "S", strikes, 2, Color(0.98, 0.72, 0.25))
		_dots(f, cx + 6, cy, "O", outs, 2, Color(0.95, 0.38, 0.32))

	func _dots(f: Font, x: float, y: float, letter: String, n: int, of: int, col: Color) -> float:
		draw_string(f, Vector2(x, y + 5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MenuStyle.DIM)
		x += 13
		for k in of:
			var on := k < n
			draw_circle(Vector2(x + 4, y), 4.0, col if on else Color(1, 1, 1, 0.12))
			x += 11
		return x


# ------------------------------------------------------------------ player chip

## Icon, name and number, and three ratings as small pictures with stars.
## Batters show which side they hit from (L / R); pitchers show how much arm
## is left and their pitch count.
class PlayerChip extends Control:
	const W := 232.0
	const H := 98.0

	var c: CharacterData
	var accent := Color.WHITE
	var pitcher := false
	var pitches := 0
	var _key := ""

	func show_batter(ch: CharacterData, col: Color) -> void:
		_apply(ch, col, false, 0)

	func show_pitcher(ch: CharacterData, col: Color, n: int) -> void:
		_apply(ch, col, true, n)

	func _apply(ch: CharacterData, col: Color, is_p: bool, n: int) -> void:
		var key := "%s|%s|%s|%d|%s" % [ch.id if ch else "", col, is_p, n, Portraits.icon(ch) != null]
		if key == _key:
			return
		_key = key
		c = ch
		accent = col
		pitcher = is_p
		pitches = n
		queue_redraw()

	func _draw() -> void:
		if c == null:
			return
		var f := MenuStyle.font(0.6, 1)
		draw_rect(Rect2(Vector2.ZERO, size), MenuStyle.PANEL)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 3)), accent)
		var ic := Portraits.icon(c)
		if ic:
			draw_texture_rect(ic, Rect2(Vector2(8, 10), Vector2(32, 32)), false)
		var nm := c.display_name
		draw_string(f, Vector2(48, 32), nm, HORIZONTAL_ALIGNMENT_LEFT, W - 120, 19, MenuStyle.CHALK)
		var tag := "#%d" % c.number
		if not pitcher:
			tag = "%s  #%d" % ["L" if c.bats_left else "R", c.number]   # which side they bat from
		draw_string(f, Vector2(W - 74, 32), tag, HORIZONTAL_ALIGNMENT_RIGHT, 66, 15, MenuStyle.DIM)
		var keys: Array = CharacterData.PITCHING_DETAIL if pitcher else ["power", "contact", "speed"]
		for i in keys.size():
			var y := 56.0 + i * 15.0
			Hud.glyph(self, keys[i], Vector2(16, y), accent)
			MenuStyle.star_row(self, Vector2(34, y), c.stars(keys[i]), 5.5, accent)
		var rx := 132.0
		if pitcher:
			# arm left: full bar when fresh, empties as the pitch count reaches
			# this pitcher's stamina, red once past it
			var cap := maxf(1.0, c.stamina_pitches())
			var left := clampf(1.0 - pitches / cap, 0.0, 1.0)
			var bar := Rect2(Vector2(rx, 64), Vector2(W - rx - 12, 10))
			draw_rect(bar, Color(1, 1, 1, 0.12))
			var col := Color(0.45, 0.85, 0.45).lerp(Color(0.98, 0.72, 0.25), 1.0 - left)
			if left <= 0.0:
				col = Color(0.95, 0.38, 0.32)
				draw_rect(bar, col)
			else:
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), col)
			draw_string(f, Vector2(rx, 92), str(pitches), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MenuStyle.DIM)
			Hud.glyph(self, "ball", Vector2(rx + MenuStyle.text_width(str(pitches), 14, f) + 10, 87), MenuStyle.DIM)


# ------------------------------------------------------------------ controls

## One row of button pictures with one-word captions, from Hud.CONTROLS.
class ControlStrip extends Control:
	var right_side := false
	var accent := Color.WHITE
	var role := ""
	var player := 0

	func set_role(r: String, p: int) -> void:
		if r == role and p == player:
			return
		role = r
		player = p
		queue_redraw()

	func _draw() -> void:
		if role == "" or not Hud.CONTROLS.has(role):
			return
		var items: Array = Hud.CONTROLS[role]
		var f := MenuStyle.font(0.2, 1)
		var cy := size.y * 0.5
		# measure first so the right-hand strip can sit flush right
		var widths := []
		var total := 40.0
		for it in items:
			var w: float = _button_w(it[0]) + 6 + MenuStyle.text_width(it[1], 14, f) + 18
			widths.append(w)
			total += w
		var x := size.x - total if right_side else 0.0
		draw_rect(Rect2(Vector2(x - 6, 0), Vector2(total + 2, size.y)), Color(MenuStyle.INK, 0.55))
		draw_string(MenuStyle.font(0.6, 1), Vector2(x + 2, cy + 6), "P%d" % (player + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, accent)
		x += 40
		for i in items.size():
			var it: Array = items[i]
			var bw := _button(it[0], Vector2(x, cy))
			draw_string(f, Vector2(x + bw + 6, cy + 5), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MenuStyle.CHALK)
			x += widths[i]

	func _button_w(b: String) -> float:
		match b:
			"S+A": return 46.0
			"RB", "LB", "LT", "RT": return 30.0
		return 22.0

	## Draws button `b` with its left edge at pos.x, centered on pos.y.
	func _button(b: String, pos: Vector2) -> float:
		var held := b.begins_with("hold:")
		var key := b.trim_prefix("hold:")
		match key:
			"S":
				Hud.stick(self, pos + Vector2(11, 0))
			"S+A":
				Hud.stick(self, pos + Vector2(11, 0))
				draw_string(MenuStyle.font(0.6), pos + Vector2(20, 5), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MenuStyle.DIM)
				Hud.face_button(self, "A", pos + Vector2(35, 0), held)
			"RB", "LB", "LT", "RT":
				Hud.bumper(self, key, pos + Vector2(15, 0))
			_:
				Hud.face_button(self, key, pos + Vector2(11, 0), held)
		return _button_w(key)


const FACE_COLORS := {"A": Color(0.38, 0.75, 0.3), "B": Color(0.86, 0.3, 0.26), "X": Color(0.27, 0.52, 0.9), "Y": Color(0.95, 0.78, 0.22)}


## A face button in its usual color. `held` draws a second ring around it.
static func face_button(ci: CanvasItem, letter: String, c: Vector2, held := false) -> void:
	var col: Color = FACE_COLORS.get(letter, MenuStyle.CHALK)
	if held:
		ci.draw_arc(c, 11.5, 0, TAU, 24, col, 2.0)
		ci.draw_circle(c, 8.0, col)
	else:
		ci.draw_circle(c, 10.0, col)
	var f := MenuStyle.font(0.7)
	var w := MenuStyle.text_width(letter, 12, f)
	ci.draw_string(f, c + Vector2(-w * 0.5, 4.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.INK)


static func bumper(ci: CanvasItem, label: String, c: Vector2) -> void:
	var r := Rect2(c + Vector2(-15, -8), Vector2(30, 16))
	ci.draw_rect(r, MenuStyle.CHALK)
	var f := MenuStyle.font(0.7)
	var w := MenuStyle.text_width(label, 11, f)
	ci.draw_string(f, c + Vector2(-w * 0.5, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MenuStyle.INK)


static func stick(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_arc(c, 10.0, 0, TAU, 24, MenuStyle.CHALK, 2.0)
	ci.draw_circle(c, 5.0, MenuStyle.CHALK)


## Small pictures for ratings: power (bolt), contact (target), speed
## (chevrons), velocity (ball with speed lines), control (bending arrow),
## stamina (arm bar), and "ball" for the pitch count.
static func glyph(ci: CanvasItem, key: String, c: Vector2, col: Color) -> void:
	match key:
		"power":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(1, -7), c + Vector2(-5, 1), c + Vector2(0, 1), c + Vector2(-1, 7), c + Vector2(5, -1), c + Vector2(0, -1)]), col)
		"contact":
			ci.draw_arc(c, 6.0, 0, TAU, 16, col, 1.5)
			ci.draw_circle(c, 2.5, col)
		"speed":
			for dx in [-4.0, 1.0]:
				ci.draw_polyline(PackedVector2Array([c + Vector2(dx, -5), c + Vector2(dx + 4, 0), c + Vector2(dx, 5)]), col, 2.0)
		"velocity":
			ci.draw_circle(c + Vector2(3, 0), 4.0, col)
			for k in 3:
				ci.draw_line(c + Vector2(-7, -3 + k * 3), c + Vector2(-2, -3 + k * 3), col, 1.5)
		"control":
			var pts := PackedVector2Array()
			for k in 7:
				var t := k / 6.0
				pts.append(c + Vector2(-6 + 11 * t, 5 - 9 * t + 6 * t * t - 3 * t))
			ci.draw_polyline(pts, col, 2.0)
			ci.draw_circle(pts[pts.size() - 1], 2.5, col)
		"stamina":
			ci.draw_rect(Rect2(c + Vector2(-6, -4), Vector2(11, 8)), col, false, 1.5)
			ci.draw_rect(Rect2(c + Vector2(5, -2), Vector2(2, 4)), col)
			ci.draw_rect(Rect2(c + Vector2(-4, -2), Vector2(6, 4)), col)
		"ball":
			ci.draw_circle(c, 5.0, col)
			ci.draw_arc(c + Vector2(-6, 0), 4.0, -0.9, 0.9, 6, MenuStyle.INK, 1.0)
			ci.draw_arc(c + Vector2(6, 0), 4.0, PI - 0.9, PI + 0.9, 6, MenuStyle.INK, 1.0)
