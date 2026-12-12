class_name CharacterSelect
extends CanvasLayer
## Character select: both sides build a lineup of nine from every character
## file (CharacterDB), over the attract game. Unlike the draft, both teams can
## take the same character. Pick order is the batting order; positions are
## handed out by RosterFactory.auto_positions().
##
## Each side: stick moves its cursor, A picks, B takes back the last pick
## (B with nobody picked goes back to the menu), Y shows pitching stats,
## X shows more info, START fills the rest at random.
## Against the CPU the home side picks at random straight away.

signal done(away: TeamData, home: TeamData)
signal back

const COLS := 6
const TILE := Vector2(150, 50)
const GAP := Vector2(10, 10)
const REPEAT_DELAY := 0.34
const REPEAT_RATE := 0.1
const VIEWS := ["stars", "pitching", "info"]

var vs_cpu := false
var roster: Array[CharacterData] = []
var sides: Array[Picker] = []
var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _view: View
var _t := 0.0
var _finished := false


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

	func ready() -> bool:
		return picks.size() >= 9


func _init(vs_cpu_ := false) -> void:
	vs_cpu = vs_cpu_


func _ready() -> void:
	layer = 10
	roster = CharacterDB.all()
	for i in 2:
		var s := Picker.new()
		s.index = i
		s.team = GameModes.TEAMS[i]
		s.cursor = 0 if i == 0 else mini(COLS - 1, roster.size() - 1)
		sides.append(s)
	if vs_cpu:
		sides[1].cpu = true
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		sides[1].picks = RosterFactory.random_ids(rng)
	_view = View.new()
	_view.sel = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	# a button held from the menu must not count as a fresh press
	for p in _pads:
		p.poll(null)


func _physics_process(dt: float) -> void:
	_t += dt
	var frames := [_pads[0].poll(null), _pads[1].poll(null)]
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
	if not _finished and sides[0].ready() and sides[1].ready():
		_finish()
	_view.queue_redraw()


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
	if f.just(InputFrame.A):
		_pick(s)
	elif f.just(InputFrame.B):
		if s.picks.is_empty():
			if not _finished:
				_finished = true
				back.emit()
			return
		s.picks.pop_back()
	if f.just(InputFrame.Y):
		s.view = "stars" if s.view == "pitching" else "pitching"
	if f.just(InputFrame.X):
		s.view = "stars" if s.view == "info" else "info"
	if f.just(InputFrame.START) and not s.ready():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var pool: Array[StringName] = []
		for c in roster:
			if not c.id in s.picks:
				pool.append(c.id)
		while not s.ready() and not pool.is_empty():
			s.picks.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))


func _move_cursor(s: Picker, dir: Vector2i) -> void:
	var n := roster.size()
	var rows := ceili(n / float(COLS))
	var col := s.cursor % COLS
	var row := s.cursor / COLS
	col = wrapi(col + dir.x, 0, COLS)
	row = wrapi(row + dir.y, 0, rows)
	s.cursor = mini(row * COLS + col, n - 1)


func _pick(s: Picker) -> void:
	var c := roster[s.cursor]
	if s.ready() or c.id in s.picks:
		s.deny_t = 0.4
		return
	s.picks.append(c.id)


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
		MenuStyle.text(self, Vector2(x0, 50), "CHARACTER SELECT", 30, MenuStyle.CHALK, MenuStyle.font(0.6, 3))
		MenuStyle.slab(self, Vector2(x0, 62), Vector2(230, 5), MenuStyle.GOLD, 5)
		var mode := "VERSUS CPU" if sel.vs_cpu else "TWO PLAYERS"
		var mf := MenuStyle.font(0.3, 4)
		MenuStyle.text(self, Vector2(S.x - 48 - MenuStyle.text_width(mode, 14, mf), 48), mode, 14, MenuStyle.DIM, mf)
		_draw_grid(S)
		var pw := (S.x - 48 * 2 - 24) / 2.0
		for s in sel.sides:
			_draw_side(s, Vector2(48 + s.index * (pw + 24), 300), Vector2(pw, S.y - 300 - 24))

	func _draw_grid(S: Vector2) -> void:
		var n := sel.roster.size()
		var w := CharacterSelect.COLS * (CharacterSelect.TILE.x + CharacterSelect.GAP.x) - CharacterSelect.GAP.x
		var origin := Vector2((S.x - w) / 2.0, 92)
		var nf := MenuStyle.font(0.5, 1)
		for i in n:
			var c := sel.roster[i]
			var p := origin + Vector2(i % CharacterSelect.COLS, i / CharacterSelect.COLS) * (CharacterSelect.TILE + CharacterSelect.GAP)
			MenuStyle.slab(self, p, CharacterSelect.TILE, MenuStyle.PANEL, 8)
			var name_col := MenuStyle.DIM if c.placeholder else MenuStyle.CHALK
			MenuStyle.text(self, p + Vector2(16, 30), c.display_name.to_upper(), 16, name_col, nf)
			MenuStyle.text(self, p + Vector2(16, 44), "#%d" % c.number, 11, MenuStyle.MUTED)
			# picked markers: a team-coloured pip per side that has them
			for s in sel.sides:
				if c.id in s.picks:
					var at := p + Vector2(CharacterSelect.TILE.x - 14 - s.index * 14, 12)
					MenuStyle.pip(self, at, 5, true, s.team.primary.lightened(0.25))
			for s in sel.sides:
				if s.cursor == i and not s.ready():
					var inset := 2.0 + s.index * 4.0
					var col: Color = s.team.primary.lightened(0.35)
					if s.deny_t > 0.0:
						col = MenuStyle.CHALK
					var a := p + Vector2(inset, inset)
					var b := p + CharacterSelect.TILE - Vector2(inset, inset)
					draw_polyline(PackedVector2Array([a + Vector2(8, 0), Vector2(b.x + 8, a.y), b, Vector2(a.x, b.y), a + Vector2(8, 0)]), col, 3.0)
					var tag := "CPU" if s.cpu else "P%d" % (s.index + 1)
					MenuStyle.text(self, Vector2(a.x + 8 + (TILE_TAG_X if s.index == 1 else 0.0), a.y - 4), tag, 11, col, MenuStyle.font(0.5))

	const TILE_TAG_X := 26.0

	func _draw_side(s: CharacterSelect.Picker, pos: Vector2, sz: Vector2) -> void:
		var accent: Color = s.team.primary.lightened(0.35)
		MenuStyle.slab(self, pos, sz, MenuStyle.PANEL, 0)
		draw_rect(Rect2(pos, Vector2(sz.x, 5)), accent)
		var who := "CPU" if s.cpu else "PLAYER %d" % (s.index + 1)
		var hf := MenuStyle.font(0.55, 2)
		MenuStyle.text(self, pos + Vector2(18, 34), "%s  -  %s" % [who, s.team.name.to_upper()], 18, accent, hf)
		# the lineup, right column
		var lx := pos.x + sz.x - 200
		var ly := pos.y + 34
		MenuStyle.text(self, Vector2(lx, ly), "LINEUP  %d / 9" % s.picks.size(), 13, MenuStyle.DIM, MenuStyle.font(0.3, 2))
		for i in 9:
			var y := ly + 22 + i * 21
			var label := "-"
			var col := MenuStyle.MUTED
			if i < s.picks.size():
				var c := CharacterDB.get_character(s.picks[i])
				label = c.display_name if c else str(s.picks[i])
				col = MenuStyle.CHALK
			MenuStyle.text(self, Vector2(lx, y), "%d" % (i + 1), 14, MenuStyle.DIM)
			MenuStyle.text(self, Vector2(lx + 22, y), label, 15, col, MenuStyle.font(0.3))
		if s.ready():
			MenuStyle.slab(self, Vector2(lx, ly + 22 + 9 * 21 - 6), Vector2(150, 28), MenuStyle.GOLD, 8)
			MenuStyle.text(self, Vector2(lx + 22, ly + 22 + 9 * 21 + 14), "READY", 17, MenuStyle.INK, MenuStyle.font(0.6, 3))
		# the hovered character, left column
		var c := sel.hovered(s)
		if s.cpu:
			c = CharacterDB.get_character(s.picks[0]) if s.picks.size() > 0 else c
		var cx := pos.x + 18
		var cy := pos.y + 74
		MenuStyle.text(self, Vector2(cx, cy), c.display_name.to_upper(), 26, MenuStyle.CHALK, MenuStyle.font(0.6, 2))
		MenuStyle.text(self, Vector2(cx, cy + 22), "#%d   BATS %s   THROWS %s" % [c.number, c.bats_text().to_upper(), "LEFT" if c.throws_left else "RIGHT"], 12, MenuStyle.DIM, MenuStyle.font(0.3, 1))
		cy += 52
		match s.view:
			"stars":
				for k in CharacterData.MAIN_RATINGS:
					_star_line(Vector2(cx, cy), CharacterData.RATING_NAMES[k], c.stars(k), accent)
					cy += 26
			"pitching":
				MenuStyle.text(self, Vector2(cx, cy), "PITCHING", 13, MenuStyle.GOLD, MenuStyle.font(0.4, 3))
				cy += 22
				for k in CharacterData.PITCHING_DETAIL:
					_star_line(Vector2(cx, cy), CharacterData.STAT_NAMES[k], c.stars(k), accent)
					cy += 26
			"info":
				var lines := [
					["Hit height", CharacterData.TRAJECTORY_NAMES[c.trajectory]],
					["Hit direction", CharacterData.DIRECTION_NAMES[c.hit_direction]],
					["Spread", CharacterData.SPREAD_NAMES[c.spread]],
					["Best friend", _name_of(c.best_friend)],
					["Rival", _name_of(c.rival)],
				]
				for l in lines:
					MenuStyle.text(self, Vector2(cx, cy + 6), l[0], 14, MenuStyle.DIM, MenuStyle.font(0.2))
					MenuStyle.text(self, Vector2(cx + 120, cy + 6), l[1], 15, MenuStyle.CHALK, MenuStyle.font(0.4))
					cy += 26
		# controls
		var bx := pos.x + 28
		var by := pos.y + sz.y - 22
		if s.cpu:
			MenuStyle.text(self, Vector2(bx - 10, by + 6), "Picked at random", 14, MenuStyle.DIM)
			return
		bx = MenuStyle.button(self, Vector2(bx, by), "A", "PICK")
		bx = MenuStyle.button(self, Vector2(bx, by), "B", "UNDO" if s.picks.size() > 0 else "BACK")
		bx = MenuStyle.button(self, Vector2(bx, by), "Y", "PITCHING")
		bx = MenuStyle.button(self, Vector2(bx, by), "X", "INFO")
		MenuStyle.button(self, Vector2(bx, by), "START", "FILL")

	func _star_line(p: Vector2, label: String, value: float, color: Color) -> void:
		MenuStyle.text(self, p + Vector2(0, 6), label, 15, MenuStyle.CHALK, MenuStyle.font(0.3))
		MenuStyle.star_row(self, p + Vector2(120, 0), value, 9.0, color)

	func _name_of(id: StringName) -> String:
		if id == &"":
			return "-"
		var c := CharacterDB.get_character(id)
		return c.display_name if c else str(id)
