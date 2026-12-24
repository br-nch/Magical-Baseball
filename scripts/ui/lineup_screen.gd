class_name LineupScreen
extends CanvasLayer
## Lineups: opens once both teams have drafted their nine. Each side gets a
## drawn diamond with its players standing at their positions, and the
## batting order beside it. A human side's positions start dealt at random
## (RosterFactory.random_positions); START straight away plays that.
##
## Stick jumps between spots (field positions and batting order rows alike),
## A picks a player up and A on another spot swaps them: drop on the field to
## trade positions, drop on the order to trade batting slots. Y re-deals the
## positions at random, START is ready, B puts a player down (or un-readies).
## Nothing here says who suits where (players work the meta out themselves);
## anyone can play anywhere, and
## pitchers bat. Against the CPU the home side is set by
## RosterFactory.cpu_positions (a bit better than random).

signal done(away: TeamData, home: TeamData)

const REPEAT_DELAY := 0.34
const REPEAT_RATE := 0.12
const FIELD_W := 384.0
const FIELD_S := 400.0     # diamond scale: base path = 0.33 * FIELD_S
const ORDER_ROW := 36.0
## Where each position stands, relative to home plate, in FIELD_S units (screen y down).
const SPOTS := {
	"P": Vector2(0, -0.235), "C": Vector2(0, 0.035),
	"1B": Vector2(0.275, -0.25), "2B": Vector2(0.135, -0.43),
	"SS": Vector2(-0.135, -0.43), "3B": Vector2(-0.275, -0.25),
	"LF": Vector2(-0.36, -0.66), "CF": Vector2(0, -0.78), "RF": Vector2(0.36, -0.66),
}
const GRASS := Color(0.27, 0.48, 0.27)
const GRASS_DARK := Color(0.23, 0.42, 0.24)
const DIRT := Color(0.66, 0.42, 0.26)

var vs_cpu := false
var sides: Array[Board] = []
var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _view: View
var _finished := false


class Board:
	var index := 0
	var team: TeamData
	var cpu := false
	var locked := false
	var cursor := "P"        # a position code, or "#0".."#8" for an order row
	var held := ""           # spot the picked-up player came from ("" = none)
	var stick_dir := Vector2i.ZERO
	var stick_time := 0.0
	var origin := Vector2.ZERO  # top-left of this side's area, set when drawn

	## Batting index of the player at a spot.
	func player_idx(spot: String) -> int:
		if spot.begins_with("#"):
			return int(spot.substr(1))
		return int(team.positions[spot])

	func pos_of(idx: int) -> String:
		for p in team.positions:
			if int(team.positions[p]) == idx:
				return p
		return ""


func _init(away: TeamData, home: TeamData, vs_cpu_ := false) -> void:
	vs_cpu = vs_cpu_
	for i in 2:
		var s := Board.new()
		s.index = i
		s.team = away if i == 0 else home
		sides.append(s)
	if vs_cpu:
		sides[1].cpu = true
		sides[1].locked = true
	for s in sides:
		if not s.cpu:
			s.team.positions = RosterFactory.random_positions(s.team.lineup.size())


func _ready() -> void:
	layer = 10
	_view = View.new()
	_view.scr = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	# the press that finished the draft must not count here
	for p in _pads:
		p.poll(null)


func _physics_process(dt: float) -> void:
	var frames := [_pads[0].poll(null), _pads[1].poll(null)]
	for s in sides:
		if s.cpu:
			continue
		var f: InputFrame = frames[s.index]
		if vs_cpu:
			f = frames[0] if frames[0].stick.length() >= frames[1].stick.length() else frames[1]
			f.pressed = frames[0].pressed | frames[1].pressed
		_drive(s, f, dt)
	if not _finished and sides[0].locked and sides[1].locked:
		_finished = true
		done.emit(sides[0].team, sides[1].team)
		return
	_view.queue_redraw()


func _drive(s: Board, f: InputFrame, dt: float) -> void:
	if s.locked:
		if f.just(InputFrame.B):
			s.locked = false
			Sfx.ui(&"ui/back")
		return
	var dir := Vector2i.ZERO
	if f.stick.length() > 0.55:
		# eight-way, screen y down
		var a := snappedf(f.stick.angle(), PI / 4.0)
		dir = Vector2i(roundi(cos(a)), -roundi(sin(a)))
	var fire := false
	if dir != s.stick_dir:
		s.stick_dir = dir
		s.stick_time = 0.0
		fire = dir != Vector2i.ZERO
	elif dir != Vector2i.ZERO:
		s.stick_time += dt
		if s.stick_time > REPEAT_DELAY:
			s.stick_time -= REPEAT_RATE
			fire = true
	if fire:
		var next := _neighbour(s, Vector2(dir).normalized())
		if next != "":
			s.cursor = next
			Sfx.ui(&"ui/move")
	if f.just(InputFrame.A):
		if s.held == "":
			s.held = s.cursor
			Sfx.ui(&"ui/lift")
		else:
			_drop(s)
			Sfx.ui(&"ui/drop")
	elif f.just(InputFrame.B):
		if s.held != "":
			Sfx.ui(&"ui/back")
		s.held = ""
	elif f.just(InputFrame.Y):
		s.team.positions = RosterFactory.random_positions(s.team.lineup.size())
		s.held = ""
		Sfx.ui(&"ui/shuffle")
	elif f.just(InputFrame.START):
		s.held = ""
		s.locked = true
		if not sides[1 - s.index].locked:   # otherwise the game starts, with its own sound
			Sfx.ui(&"ui/ready")


## Swap the held player with the one at the cursor: positions on the field,
## batting slots on the order.
func _drop(s: Board) -> void:
	var a := s.player_idx(s.held)
	var b := s.player_idx(s.cursor)
	s.held = ""
	if a == b:
		return
	var t := s.team
	if s.cursor.begins_with("#"):
		var c := t.lineup[a]
		t.lineup[a] = t.lineup[b]
		t.lineup[b] = c
		for p in t.positions:
			if int(t.positions[p]) == a:
				t.positions[p] = b
			elif int(t.positions[p]) == b:
				t.positions[p] = a
	else:
		var pa := s.pos_of(a)
		var pb := s.pos_of(b)
		t.positions[pa] = b
		t.positions[pb] = a


func spot_point(s: Board, spot: String) -> Vector2:
	if spot.begins_with("#"):
		var i := int(spot.substr(1))
		return s.origin + Vector2(FIELD_W + 28, 96 + i * ORDER_ROW)
	return home_point(s) + SPOTS[spot] * FIELD_S


func home_point(s: Board) -> Vector2:
	return s.origin + Vector2(FIELD_W * 0.5, FIELD_S * 0.86 + 70)


func all_spots() -> Array[String]:
	var out: Array[String] = []
	for p in TeamData.POSITIONS:
		out.append(p)
	for i in 9:
		out.append("#%d" % i)
	return out


## The closest spot roughly in the stick's direction.
func _neighbour(s: Board, d: Vector2) -> String:
	var from := spot_point(s, s.cursor)
	var best := ""
	var best_score := INF
	for sp in all_spots():
		if sp == s.cursor:
			continue
		var v := spot_point(s, sp) - from
		var cosv := v.normalized().dot(d)
		if cosv < 0.5:
			continue
		var score := v.length() / (cosv * cosv)
		if score < best_score:
			best_score = score
			best = sp
	return best


class View extends Control:
	var scr: LineupScreen

	func _init() -> void:
		material = MenuArt.felt()

	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(MenuArt.INK, 0.45))
		MenuArt.word(self, Vector2(52, 56), "Lineups", 40, MenuArt.CREAM, MenuArt.VARSITY, 14, MenuArt.MAROON)
		var pw := (S.x - 48 * 2 - 24) / 2.0
		for s in scr.sides:
			var pos := Vector2(48 + s.index * (pw + 24), 78)
			var sz := Vector2(pw, S.y - 78 - 16)
			s.origin = pos + Vector2((pw - (LineupScreen.FIELD_W + 150)) * 0.5 + 6, 14)
			_draw_side(s, pos, sz)

	func _draw_side(s: LineupScreen.Board, pos: Vector2, sz: Vector2) -> void:
		var accent: Color = s.team.primary.lightened(0.35)
		MenuArt.banner(self, Rect2(pos, sz), s.team.primary)
		var who := "CPU" if s.cpu else "P%d" % (s.index + 1)
		MenuArt.word(self, pos + Vector2(36, 40), who, 22, MenuArt.GOLD, MenuArt.VARSITY)
		MenuArt.word(self, pos + Vector2(48 + MenuArt.width(who, 22, MenuArt.VARSITY), 40), s.team.team_name, 22, MenuArt.CREAM, MenuArt.VARSITY)
		_draw_field(s)
		var held_idx := s.player_idx(s.held) if s.held != "" else -1
		var active := not s.cpu and not s.locked
		# players on the field
		for p in TeamData.POSITIONS:
			var idx := int(s.team.positions[p])
			var c := s.team.lineup[idx]
			var at := scr.spot_point(s, p)
			_token(at, c, 22.0, accent, active and s.cursor == p, idx == held_idx)
			_spot_label(at + Vector2(0, 41), p, c.hands_text())
			_name(at + Vector2(-42, 56), c.display_name, 84.0, 13)
		# batting order
		var ox := s.origin.x + LineupScreen.FIELD_W + 8
		MenuStyle.text(self, Vector2(ox + 90, s.origin.y + 66), "B/T", 11, Color(MenuArt.CREAM, 0.7), MenuArt.SMALL, HORIZONTAL_ALIGNMENT_RIGHT, 40.0)
		for i in 9:
			var c := s.team.lineup[i]
			var at := scr.spot_point(s, "#%d" % i)
			var spot := "#%d" % i
			if active and s.cursor == spot:
				draw_rect(Rect2(Vector2(ox - 6, at.y - 17), Vector2(146, 34)), accent, false, 2.0)
			if i == held_idx:
				draw_rect(Rect2(Vector2(ox - 6, at.y - 17), Vector2(146, 34)), Color(MenuArt.GOLD, 0.25))
			MenuStyle.text(self, Vector2(ox, at.y + 5), "%d" % (i + 1), 14, Color(MenuArt.CREAM, 0.7), MenuArt.SMALL)
			var ic := Portraits.icon(c)
			if ic:
				draw_texture_rect(ic, Rect2(at + Vector2(-7, -13), Vector2(26, 26)), false)
			MenuStyle.text(self, Vector2(at.x + 24, at.y - 2), s.pos_of(i), 11, Color(MenuArt.CREAM, 0.7), MenuArt.SMALL)
			MenuStyle.text(self, Vector2(ox + 90, at.y - 2), c.hands_text(), 11, MenuArt.GOLD, MenuArt.SMALL, HORIZONTAL_ALIGNMENT_RIGHT, 40.0)
			_name(Vector2(at.x + 24, at.y + 12), c.display_name, 90.0, 15, HORIZONTAL_ALIGNMENT_LEFT)
		if s.locked and not s.cpu:
			MenuArt.word(self, Vector2(ox, s.origin.y + 96 + 9 * LineupScreen.ORDER_ROW + 22), "Ready!", 24, MenuArt.GOLD, MenuArt.VARSITY)
		# controls
		var at := Vector2(pos.x + 36, pos.y + sz.y - 34)
		if s.cpu:
			return
		if s.locked:
			MenuArt.hint(self, at, "B", "Change")
			return
		at.x = MenuArt.hint(self, at, "A", "Swap" if s.held != "" else "Pick up")
		if s.held != "":
			at.x = MenuArt.hint(self, at, "B", "Put down")
		at.x = MenuArt.hint(self, at, "Y", "Shuffle")
		MenuArt.hint(self, at, "START", "Play")

	func _draw_field(s: LineupScreen.Board) -> void:
		var home := scr.home_point(s)
		var k := LineupScreen.FIELD_S
		var half_w := LineupScreen.FIELD_W * 0.5
		# outfield fan, clipped to the field area
		var fan := PackedVector2Array([home])
		for i in 33:
			var a := -PI * 0.75 + (PI * 0.5) * i / 32.0
			var p := home + Vector2(cos(a), sin(a)) * k * 0.9
			p.x = clampf(p.x, home.x - half_w, home.x + half_w)
			fan.append(p)
		draw_colored_polygon(fan, LineupScreen.GRASS)
		# mowing stripes
		for i in range(1, 9, 2):
			var band := PackedVector2Array()
			var r0 := k * 0.9 * i / 9.0
			var r1 := k * 0.9 * (i + 1) / 9.0
			for j in 17:
				var a := -PI * 0.75 + (PI * 0.5) * j / 16.0
				var q := home + Vector2(cos(a), sin(a)) * r0
				band.append(Vector2(clampf(q.x, home.x - half_w, home.x + half_w), q.y))
			for j in range(16, -1, -1):
				var a := -PI * 0.75 + (PI * 0.5) * j / 16.0
				var q := home + Vector2(cos(a), sin(a)) * r1
				band.append(Vector2(clampf(q.x, home.x - half_w, home.x + half_w), q.y))
			draw_colored_polygon(band, LineupScreen.GRASS_DARK)
		# infield dirt arc and the grass square inside it
		var arc := PackedVector2Array([home])
		for i in 25:
			var a := -PI * 0.75 + (PI * 0.5) * i / 24.0
			arc.append(home + Vector2(cos(a), sin(a)) * k * 0.5)
		draw_colored_polygon(arc, LineupScreen.DIRT)
		var b := k * 0.33 * 0.7071
		var mid := home + Vector2(0, -b)
		var sq := PackedVector2Array()
		for v in [Vector2(0, b), Vector2(b, 0), Vector2(0, -b), Vector2(-b, 0)]:
			sq.append(mid + v * 0.8)
		draw_colored_polygon(sq, LineupScreen.GRASS)
		draw_circle(home + Vector2(0, -b), k * 0.04, LineupScreen.DIRT)
		draw_circle(home, k * 0.05, LineupScreen.DIRT)
		# foul lines and bases
		for sx in [-1.0, 1.0]:
			var reach := minf(k * 0.9 * 0.7071, half_w)
			draw_line(home, home + Vector2(sx, -1) * reach, MenuArt.CREAM, 2.0)
		for p in [home + Vector2(b, -b), home + Vector2(0, -2 * b), home + Vector2(-b, -b)]:
			var r := 5.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), MenuArt.CREAM)
		draw_colored_polygon(PackedVector2Array([home + Vector2(-5, -5), home + Vector2(5, -5), home + Vector2(5, 1), home + Vector2(0, 5), home + Vector2(-5, 1)]), MenuArt.CREAM)

	## A player's icon in a round plate.
	func _token(at: Vector2, c: CharacterData, r: float, accent: Color, cursor: bool, held: bool) -> void:
		draw_circle(at + Vector2(0, 3), r + 2, Color(0, 0, 0, 0.35))
		draw_circle(at, r + 2, MenuArt.GOLD if held else accent)
		draw_circle(at, r, MenuArt.INK)
		var ic := Portraits.icon(c)
		if ic:
			draw_texture_rect(ic, Rect2(at - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8), false)
		if cursor:
			draw_arc(at, r + 7, 0, TAU, 32, MenuArt.CREAM, 3.0)

	## Position code with the player's bats/throws beside it, centred on p.
	func _spot_label(p: Vector2, code: String, hands: String) -> void:
		var f := MenuArt.SMALL
		var hf := MenuArt.SMALL
		var cw := MenuStyle.text_width(code, 13, f) + 5.0
		var x := p.x - (cw + MenuStyle.text_width(hands, 13, hf)) * 0.5
		MenuArt.word(self, Vector2(x, p.y), code, 13, MenuArt.CREAM, f, 4)
		MenuArt.word(self, Vector2(x + cw, p.y), hands, 13, MenuArt.GOLD, hf, 4)

	func _name(p: Vector2, s: String, w: float, size: int, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		var f := MenuArt.SMALL
		var fs := size
		while fs > 9 and MenuStyle.text_width(s, fs, f) > w:
			fs -= 1
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			p.x += (w - MenuStyle.text_width(s, fs, f)) * 0.5
		MenuArt.word(self, p, s, fs, MenuArt.CREAM, f, 4)
