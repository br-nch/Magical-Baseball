class_name CharacterSelect
extends CanvasLayer
## Character select: a draft, over the attract game. A coin flip (CoinFlip)
## says who picks first, then the two sides pick from every character file
## (CharacterDB) in snake order (DraftOrder: 1, then 2 each) until both have
## nine. A picked character is gone for
## the other side, so nobody plays for both teams or twice for one. Pick order
## is the starting batting order; once both sides have nine, LineupScreen
## opens to set positions and the order.
##
## Each side: stick moves its cursor (both can browse at any time), A picks
## on your turn, B takes back your last pick if nobody has picked since
## (B before your first pick goes back to the menu), Y shows pitching stats,
## X shows more info, START auto-picks at random for you from then on.
## Against the CPU the home side takes a random free character on its turn.

signal done(away: TeamData, home: TeamData)
signal back

## The grid is always two rows: nine columns, more (with smaller tiles) once
## the roster passes eighteen.
const MIN_COLS := 9
const TILE := Vector2(118, 118)
const GRID_MARGIN := 40.0
const GAP := Vector2(8, 8)
const GRID_TOP := 74.0
const PANEL_TOP := 334.0
const REPEAT_DELAY := 0.34
const REPEAT_RATE := 0.1
const VIEWS := ["stars", "pitching", "info"]
const CPU_PICK_DELAY := 0.45  # so each CPU / auto pick shows up on its own
const TEAM_SIZE := 9

var vs_cpu := false
var cols := MIN_COLS
var roster: Array[CharacterData] = []
var sides: Array[Picker] = []
var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _view: View
var _t := 0.0
var _finished := false
## Every pick so far, in draft order, as side indices (0 = away, 1 = home).
var _order: Array[int] = []
var _auto_t := 0.0
var _draft: DraftOrder
var _flip: CoinFlip  # null once the draft is open


class Picker:
	var index := 0
	var team: Dictionary
	var cursor := 0
	var picks: Array[StringName] = []
	var view := "stars"
	var cpu := false
	var stick_dir := Vector2i.ZERO
	var stick_time := 0.0
	var deny_t := 0.0
	var auto := false  # START: random picks on this side's turns

	func ready() -> bool:
		return picks.size() >= CharacterSelect.TEAM_SIZE


## `first` fixes the coin flip (0 = away, 1 = home); -1 is a fair coin.
func _init(vs_cpu_ := false, first := -1) -> void:
	vs_cpu = vs_cpu_
	_draft = DraftOrder.new(first if first >= 0 else randi() % 2, TEAM_SIZE * 2)


func _ready() -> void:
	layer = 10
	roster = CharacterDB.all()
	_draft.total = mini(TEAM_SIZE * 2, roster.size())
	cols = maxi(MIN_COLS, ceili(roster.size() / 2.0))
	for i in 2:
		var s := Picker.new()
		s.index = i
		s.team = GameModes.TEAMS[i]
		s.cursor = 0 if i == 0 else mini(cols - 1, roster.size() - 1)
		sides.append(s)
	if vs_cpu:
		sides[1].cpu = true
	_view = View.new()
	_view.sel = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_flip = CoinFlip.new(_draft.first, [_who(sides[0]), _who(sides[1])] as Array[String])
	_flip.finished.connect(func(_winner: int) -> void:
		_flip = null
		_view.visible = true)
	_view.visible = false
	add_child(_flip)
	# a button held from the menu must not count as a fresh press
	for p in _pads:
		p.poll(null)


func _physics_process(dt: float) -> void:
	_t += dt
	var frames := [_pads[0].poll(null), _pads[1].poll(null)]
	if _flip:
		_drive_flip(frames[0].pressed | frames[1].pressed)
		return
	for s in sides:
		s.deny_t = maxf(0.0, s.deny_t - dt)
		if s.cpu:
			continue
		# against the CPU either controller (or keyboard) drives player 1
		var f: InputFrame = frames[s.index]
		if vs_cpu:
			f = frames[0] if frames[0].stick.length() >= frames[1].stick.length() else frames[1]
			f.pressed = frames[0].pressed | frames[1].pressed
		_drive(s, f, dt)
		if _finished:
			return
	# the CPU, or a side on auto, picks after a beat
	var t := on_turn()
	if t and (t.cpu or t.auto):
		_auto_t += dt
		if _auto_t >= CPU_PICK_DELAY:
			_random_pick(t)
	else:
		_auto_t = 0.0
	if not _finished and on_turn() == null:
		_finish()
	_view.queue_redraw()


## The coin is in the air: A hurries it along, B goes back to the menu.
func _drive_flip(pressed: int) -> void:
	if pressed & InputFrame.B:
		_finished = true
		set_physics_process(false)
		Sfx.ui(&"ui/back")
		back.emit()
	elif pressed & (InputFrame.A | InputFrame.START):
		_flip.hurry()


## The side whose pick it is, or null once the draft is over.
func on_turn() -> Picker:
	var i := _draft.side_at(_order.size())
	return null if i < 0 else sides[i]


func _who(s: Picker) -> String:
	return "CPU" if s.cpu else "PLAYER %d" % (s.index + 1)


func taken_count() -> int:
	return sides[0].picks.size() + sides[1].picks.size()


func is_taken(id: StringName) -> bool:
	return id in sides[0].picks or id in sides[1].picks


func _random_pick(s: Picker) -> void:
	_auto_t = 0.0
	var pool: Array[StringName] = []
	for c in roster:
		if not is_taken(c.id):
			pool.append(c.id)
	if pool.is_empty():
		return
	var id: StringName = pool.pick_random()
	_take(s, id)


func _take(s: Picker, id: StringName) -> void:
	s.picks.append(id)
	Sfx.ui(&"ui/pick")
	_order.append(s.index)


func _drive(s: Picker, f: InputFrame, dt: float) -> void:
	var dir := Vector2i.ZERO
	if absf(f.stick.x) > 0.55 and absf(f.stick.x) >= absf(f.stick.y):
		dir.x = signi(int(signf(f.stick.x)))
	elif absf(f.stick.y) > 0.55:
		dir.y = -signi(int(signf(f.stick.y)))  # stick up = row up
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
		_move_cursor(s, dir)
		Sfx.ui(&"ui/move")
	if f.just(InputFrame.A):
		_pick(s)
	elif f.just(InputFrame.B):
		_undo(s)
		if _finished:
			return
	if f.just(InputFrame.Y):
		s.view = "stars" if s.view == "pitching" else "pitching"
		Sfx.ui(&"ui/page")
	if f.just(InputFrame.X):
		s.view = "stars" if s.view == "info" else "info"
		Sfx.ui(&"ui/page")
	if f.just(InputFrame.START) and not s.ready():
		s.auto = not s.auto
		Sfx.ui(&"ui/change")


func _move_cursor(s: Picker, dir: Vector2i) -> void:
	var n := roster.size()
	var rows := ceili(n / float(cols))
	var col := s.cursor % cols
	var row := s.cursor / cols
	col = wrapi(col + dir.x, 0, cols)
	row = wrapi(row + dir.y, 0, rows)
	s.cursor = mini(row * cols + col, n - 1)


func _pick(s: Picker) -> void:
	var c := roster[s.cursor]
	if on_turn() != s or is_taken(c.id):
		s.deny_t = 0.4
		Sfx.ui(&"ui/deny")
		return
	_take(s, c.id)


## B: before any pick of yours, back to the menu. Otherwise take back this
## side's last pick, as long as nobody has picked since. Against the CPU
## everything the CPU picked since is taken back too, so it is your turn again.
## Also switches auto off.
func _undo(s: Picker) -> void:
	if s.auto:
		s.auto = false
		Sfx.ui(&"ui/change")
		return
	if _order.is_empty() or (vs_cpu and s.picks.is_empty()):
		_finished = true
		Sfx.ui(&"ui/back")
		back.emit()
		return
	while vs_cpu and _order[-1] != s.index:
		sides[_order.pop_back()].picks.pop_back()
	if _order[-1] != s.index:
		s.deny_t = 0.4
		Sfx.ui(&"ui/deny")
		return
	s.picks.pop_back()
	_order.pop_back()
	Sfx.ui(&"ui/unpick")
	_auto_t = 0.0


func _finish() -> void:
	_finished = true
	var teams: Array[TeamData] = []
	for s in sides:
		teams.append(RosterFactory.team_from_ids(s.team.name, s.team.short, s.team.primary, s.team.secondary, s.picks))
	done.emit(teams[0], teams[1])


func hovered(s: Picker) -> CharacterData:
	return roster[s.cursor]


class View extends Control:
	var sel: CharacterSelect

	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.45))
		var x0 := 48.0
		MenuStyle.text(self, Vector2(x0, 46), "CHARACTER SELECT", 28, MenuStyle.CHALK, MenuStyle.font(0.6, 3))
		MenuStyle.slab(self, Vector2(x0, 56), Vector2(220, 5), MenuStyle.GOLD, 5)
		var mode := "VERSUS CPU" if sel.vs_cpu else "TWO PLAYERS"
		var mf := MenuStyle.font(0.3, 4)
		MenuStyle.text(self, Vector2(S.x - 48 - MenuStyle.text_width(mode, 14, mf), 44), mode, 14, MenuStyle.DIM, mf)
		# whose pick it is, centred over the grid
		var t := sel.on_turn()
		if t:
			var msg := "%s TO PICK" % sel._who(t)
			var tf := MenuStyle.font(0.55, 3)
			var tw := MenuStyle.text_width(msg, 16, tf)
			MenuStyle.text(self, Vector2((S.x - tw) / 2.0, 46), msg, 16, t.team.primary.lightened(0.45), tf)
			_draw_order(Vector2(S.x / 2.0, 59))
		_draw_grid(S)
		var pw := (S.x - 48 * 2 - 24) / 2.0
		for s in sel.sides:
			_draw_side(s, Vector2(48 + s.index * (pw + 24), CharacterSelect.PANEL_TOP), Vector2(pw, S.y - CharacterSelect.PANEL_TOP - 16))

	## The whole draft as a row of diamonds in team colours: picks made are
	## faint, the current one is big.
	func _draw_order(c: Vector2) -> void:
		var n := sel._draft.total
		var now := sel._order.size()
		for i in n:
			var col: Color = sel.sides[sel._draft.side_at(i)].team.secondary if sel._draft.side_at(i) == 1 else sel.sides[0].team.primary.lightened(0.45)
			var at := c + Vector2((i - (n - 1) / 2.0) * 16.0, 0)
			MenuStyle.pip(self, at, 7.0 if i == now else 4.5, true, Color(col, 0.25) if i < now else col)

	func _draw_grid(S: Vector2) -> void:
		var n := sel.roster.size()
		var cols := sel.cols
		var gap := CharacterSelect.GAP
		var fit := floorf((S.x - CharacterSelect.GRID_MARGIN * 2.0 - gap.x * (cols - 1)) / cols)
		var tile := Vector2.ONE * minf(CharacterSelect.TILE.x, fit)
		var w := cols * (tile.x + gap.x) - gap.x
		var origin := Vector2((S.x - w) / 2.0, CharacterSelect.GRID_TOP)
		var nf := MenuStyle.font(0.5, 1)
		for i in n:
			var c := sel.roster[i]
			var p := origin + Vector2(i % cols, i / cols) * (tile + gap)
			draw_rect(Rect2(p, tile), MenuStyle.PANEL)
			var shot := Portraits.headshot(c)
			if shot:
				draw_texture_rect(shot, Rect2(p + Vector2(2, 0), Vector2(tile.x - 4, tile.x - 4)), false)
			# name band along the bottom
			draw_rect(Rect2(p + Vector2(0, tile.y - 22), Vector2(tile.x, 22)), Color(MenuStyle.INK, 0.85))
			var name_col := MenuStyle.CHALK
			var label := c.display_name.to_upper()
			var fs := 13
			while fs > 9 and MenuStyle.text_width(label, fs, nf) > tile.x - 8:
				fs -= 1
			MenuStyle.text(self, p + Vector2(0, tile.y - 6), label, fs, name_col, nf, HORIZONTAL_ALIGNMENT_CENTER, tile.x)
			MenuStyle.text(self, p + Vector2(6, 15), "#%d" % c.number, 11, MenuStyle.DIM)
			# taken: greyed out under the team colour that has them
			for s in sel.sides:
				if c.id in s.picks:
					draw_rect(Rect2(p, tile), Color(MenuStyle.INK, 0.62))
					draw_rect(Rect2(p, Vector2(tile.x, 5)), s.team.primary.lightened(0.25))
					var tag: String = s.team.short
					var tf := MenuStyle.font(0.6, 2)
					MenuStyle.text(self, p + Vector2(0, tile.y * 0.5), tag, 18, s.team.primary.lightened(0.45), tf, HORIZONTAL_ALIGNMENT_CENTER, tile.x)
			var turn := sel.on_turn()
			for s in sel.sides:
				if s.cursor == i and not s.ready() and not s.cpu:
					var inset := 1.5 + s.index * 4.0
					var col: Color = s.team.primary.lightened(0.35)
					if turn != s:
						col = Color(col, 0.45)  # browsing while waiting
					if s.deny_t > 0.0:
						col = MenuStyle.CHALK
					draw_rect(Rect2(p + Vector2(inset, inset), tile - Vector2(inset, inset) * 2.0), col, false, 3.0)
					var tag := "CPU" if s.cpu else "P%d" % (s.index + 1)
					var tw := MenuStyle.text_width(tag, 12, MenuStyle.font(0.6))
					var tx := p.x + (4.0 if s.index == 0 else tile.x - tw - 4.0)
					MenuStyle.text(self, Vector2(tx, p.y - 4), tag, 12, col, MenuStyle.font(0.6))

	func _draw_side(s: CharacterSelect.Picker, pos: Vector2, sz: Vector2) -> void:
		var accent: Color = s.team.primary.lightened(0.35)
		var my_turn := sel.on_turn() == s
		draw_rect(Rect2(pos, sz), MenuStyle.PANEL)
		draw_rect(Rect2(pos, Vector2(sz.x, 8 if my_turn else 4)), accent)
		if my_turn:
			draw_rect(Rect2(pos, sz), accent, false, 2.0)
		var head := "%s  -  %s" % [sel._who(s), s.team.name.to_upper()]
		var hf := MenuStyle.font(0.55, 2)
		MenuStyle.text(self, pos + Vector2(14, 28), head, 16, accent, hf)
		var status := ""
		if my_turn:
			status = "AUTO" if s.auto else ("PICKING..." if s.cpu else "YOUR PICK")
		elif s.auto and not s.ready():
			status = "AUTO"

		# the lineup, right column
		var lx := pos.x + sz.x - 168
		var ly := pos.y + 28
		MenuStyle.text(self, Vector2(lx, ly), "LINEUP  %d / 9" % s.picks.size(), 12, MenuStyle.DIM, MenuStyle.font(0.3, 2))
		for i in 9:
			var y := ly + 20 + i * 23
			MenuStyle.text(self, Vector2(lx, y), "%d" % (i + 1), 13, MenuStyle.DIM)
			if i < s.picks.size():
				var pc := CharacterDB.get_character(s.picks[i])
				var ic := Portraits.icon(pc)
				if ic:
					draw_texture_rect(ic, Rect2(Vector2(lx + 15, y - 18), Vector2(24, 24)), false)
				MenuStyle.text(self, Vector2(lx + 42, y), pc.display_name if pc else str(s.picks[i]), 14, MenuStyle.CHALK, MenuStyle.font(0.3))
			else:
				MenuStyle.text(self, Vector2(lx + 42, y), "-", 14, MenuStyle.MUTED)
		if s.ready():
			MenuStyle.slab(self, Vector2(lx, ly + 20 + 9 * 23 - 10), Vector2(140, 26), MenuStyle.GOLD, 8)
			MenuStyle.text(self, Vector2(lx + 20, ly + 20 + 9 * 23 + 9), "READY", 16, MenuStyle.INK, MenuStyle.font(0.6, 3))
		# the hovered character: big headshot and name, left column
		var c := sel.hovered(s)
		if s.cpu and s.picks.size() > 0:
			c = CharacterDB.get_character(s.picks[-1])
		var hx := pos.x + 14
		var hy := pos.y + 40
		var hs := 150.0
		draw_rect(Rect2(Vector2(hx, hy), Vector2(hs, hs)), Color(accent, 0.18))
		var shot := Portraits.headshot(c)
		if shot:
			draw_texture_rect(shot, Rect2(Vector2(hx, hy), Vector2(hs, hs)), false)
		MenuStyle.text(self, Vector2(hx, hy + hs + 26), c.display_name.to_upper(), 22, MenuStyle.CHALK, MenuStyle.font(0.6, 2))
		var sub := MenuStyle.font(0.3, 1)
		var ny := hy + hs + 46
		if c.full_name != "":
			MenuStyle.text(self, Vector2(hx, ny - 2), c.full_name, 13, MenuStyle.CHALK, MenuStyle.font(0.3))
			ny += 16
		MenuStyle.text(self, Vector2(hx, ny), "#%d   BATS %s" % [c.number, c.bats_text().to_upper()], 12, MenuStyle.DIM, sub)
		MenuStyle.text(self, Vector2(hx, ny + 16), "THROWS %s" % ("LEFT" if c.throws_left else "RIGHT"), 12, MenuStyle.DIM, sub)
		if status != "":
			MenuStyle.text(self, Vector2(hx, maxf(hy + hs + 96, ny + 36)), status, 18, MenuStyle.GOLD, MenuStyle.font(0.6, 3))
		# the page, middle column
		var cx := hx + hs + 18
		var cy := pos.y + 54
		match s.view:
			"stars":
				for k in CharacterData.MAIN_RATINGS:
					_star_line(Vector2(cx, cy), CharacterData.RATING_NAMES[k], c.stars(k), accent)
					cy += 27
			"pitching":
				_heading(Vector2(cx, cy), "PITCHING")
				cy += 22
				for k in CharacterData.PITCHING_DETAIL:
					_star_line(Vector2(cx, cy), CharacterData.STAT_NAMES[k], c.stars(k), accent)
					cy += 27
			"info":
				var lines := [
					["Hit height", CharacterData.TRAJECTORY_NAMES[c.trajectory]],
					["Direction", CharacterData.DIRECTION_NAMES[c.hit_direction]],
					["Spread", CharacterData.SPREAD_NAMES[c.spread]],
				]
				cy = _info_lines(Vector2(cx, cy - 6), lines)
				cy = _heads_line(Vector2(cx, cy), "Friends", Relationships.friends_of(c.id))
				cy = _heads_line(Vector2(cx, cy), "Enemies", Relationships.enemies_of(c.id))
				cy += 30
				_heading(Vector2(cx, cy), "ABILITIES")
				cy -= 4
				var abil := [
					["Star swing", AbilityDB.star_swing_name(c.star_swing_id)],
					["Special pitch", AbilityDB.special_pitch_name(c.special_pitch_id)],
				]
				if c.powers.is_empty():
					abil.append(["Power", "-"])
				for pid in c.powers:
					abil.append(["Power", AbilityDB.power_name(pid)])
				cy = _info_lines(Vector2(cx, cy), abil)
				for pid in c.powers:
					var blurb := AbilityDB.power_blurb(pid)
					if blurb != "":
						MenuStyle.para(self, Vector2(cx, cy + 16), blurb, 12, MenuStyle.DIM, lx - cx - 12, 2.0)
		# controls
		var bx := pos.x + 26
		var by := pos.y + sz.y - 20
		if s.cpu:
			MenuStyle.text(self, Vector2(bx - 10, by + 6), "Picks at random on its turn", 14, MenuStyle.DIM)
			return
		bx = MenuStyle.button(self, Vector2(bx, by), "A", "PICK")
		var b_label := "UNDO"
		if s.auto:
			b_label = "STOP AUTO"
		elif sel._order.is_empty() or (sel.vs_cpu and s.picks.is_empty()):
			b_label = "BACK"
		bx = MenuStyle.button(self, Vector2(bx, by), "B", b_label)
		bx = MenuStyle.button(self, Vector2(bx, by), "Y", "PITCHING")
		bx = MenuStyle.button(self, Vector2(bx, by), "X", "INFO")
		MenuStyle.button(self, Vector2(bx, by), "START", "AUTO")

	func _heading(p: Vector2, t: String) -> void:
		MenuStyle.text(self, p, t, 12, MenuStyle.GOLD, MenuStyle.font(0.4, 3))

	func _info_lines(p: Vector2, lines: Array) -> float:
		var y := p.y
		for l in lines:
			y += 22
			MenuStyle.text(self, Vector2(p.x, y), l[0], 13, MenuStyle.DIM, MenuStyle.font(0.2))
			MenuStyle.text(self, Vector2(p.x + 104, y), l[1], 14, MenuStyle.CHALK, MenuStyle.font(0.4))
		return y

	func _star_line(p: Vector2, label: String, value: float, color: Color) -> void:
		MenuStyle.text(self, p + Vector2(0, 6), label, 15, MenuStyle.CHALK, MenuStyle.font(0.3))
		MenuStyle.star_row(self, p + Vector2(104, 0), value, 9.0, color)

	## An info line with little heads for its value, squeezed together if there
	## are too many to fit beside the lineup.
	func _heads_line(p: Vector2, label: String, ids: Array[StringName]) -> float:
		var y := _info_lines(p, [[label, "" if ids else "-"]])
		var step := minf(22.0, 98.0 / maxf(ids.size() - 1, 1.0))
		for i in ids.size():
			var icon := Portraits.icon(CharacterDB.get_character(ids[i]))
			draw_texture_rect(icon, Rect2(p.x + 104 + i * step, y - 16, 20, 20), false)
		return y
