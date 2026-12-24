class_name CharacterSelect
extends CanvasLayer
## Character select: a draft, over the attract game. A coin flip (CoinFlip)
## says who picks first, then the two sides pick from every character file
## (CharacterDB) in snake order (DraftOrder: 1, then 2 each) until both have
## nine. A picked character is gone for the other side. Pick order is the
## starting batting order; once both sides have nine, LineupScreen opens to
## set the order and trade positions.
##
## Characters sit in rows by category (CharacterDB.CATEGORIES). Picking one
## moves that side's cursor to its diamond to choose where they play; the turn
## passes once they are placed.
##
## Each side: stick moves its cursor (both can browse at any time), A picks on
## your turn and A again places, B while placing puts them back, otherwise B
## takes back your last pick if nobody has picked since (before your first
## pick it goes back to the menu). Y shows pitching stats, X shows more info,
## START auto-picks at random for you from then on. Against the CPU the home
## side takes a random free character on its turn.

signal done(away: TeamData, home: TeamData)
signal back

const PER_LINE := 6  # a category with more characters than this wraps
const REPEAT_DELAY := 0.34
const REPEAT_RATE := 0.1
const VIEWS := ["stars", "pitching", "info"]
const CPU_PICK_DELAY := 0.45  # so each CPU / auto pick shows up on its own
const TEAM_SIZE := 9

var vs_cpu := false
var roster: Array[CharacterData] = []  # in the order the rows list them
var lines: Array[Line] = []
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


## One line of heads on the wall. A big category has several in a row.
class Line:
	var category := ""
	var first := 0  # roster index of its first head
	var count := 0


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
	var spots := {}    # position code -> character id
	var placing: CharacterData = null  # picked, not on the field yet
	var spot := "P"    # diamond cursor while placing

	func open_spots() -> Array[String]:
		var out: Array[String] = []
		for p in TeamData.POSITIONS:
			if not spots.has(p):
				out.append(p)
		return out

	func ready() -> bool:
		return picks.size() >= CharacterSelect.TEAM_SIZE


## `first` fixes the coin flip (0 = away, 1 = home); -1 is a fair coin.
func _init(vs_cpu_ := false, first := -1) -> void:
	vs_cpu = vs_cpu_
	_draft = DraftOrder.new(first if first >= 0 else randi() % 2, TEAM_SIZE * 2)


func _ready() -> void:
	layer = 10
	_lay_out()
	_draft.total = mini(TEAM_SIZE * 2, roster.size())
	for i in 2:
		var s := Picker.new()
		s.index = i
		s.team = GameModes.TEAMS[i]
		s.cursor = 0 if i == 0 else lines[0].count - 1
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


func _lay_out() -> void:
	for cat in CharacterDB.CATEGORIES:
		var members := CharacterDB.in_category(cat)
		for k in range(0, members.size(), PER_LINE):
			var l := Line.new()
			l.category = cat
			l.first = roster.size() + k
			l.count = mini(PER_LINE, members.size() - k)
			lines.append(l)
		roster.append_array(members)


## The coin is in the air: A hurries it along, B goes back to the menu.
func _drive_flip(pressed: int) -> void:
	if pressed & InputFrame.B:
		_finished = true
		set_physics_process(false)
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
	var open := s.open_spots()
	var spot: String = RosterFactory.cpu_spot(CharacterDB.get_character(id), open) if s.cpu else open.pick_random()
	_take(s, id, spot)


func _take(s: Picker, id: StringName, spot: String) -> void:
	s.placing = null
	s.picks.append(id)
	s.spots[spot] = id
	_order.append(s.index)


func _drop_last(s: Picker) -> void:
	s.spots.erase(s.spots.find_key(s.picks.pop_back()))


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
		if s.placing:
			_move_spot(s, dir)
		else:
			_move_cursor(s, dir)
	if f.just(InputFrame.A):
		if s.placing:
			_take(s, s.placing.id, s.spot)
		else:
			_pick(s)
	elif f.just(InputFrame.B):
		_undo(s)
		if _finished:
			return
	if f.just(InputFrame.Y):
		s.view = "stars" if s.view == "pitching" else "pitching"
	if f.just(InputFrame.X):
		s.view = "stars" if s.view == "info" else "info"
	if f.just(InputFrame.START) and not s.ready():
		s.placing = null
		s.auto = not s.auto


func _move_cursor(s: Picker, dir: Vector2i) -> void:
	var at := 0
	while s.cursor >= lines[at].first + lines[at].count:
		at += 1
	var col := s.cursor - lines[at].first
	if dir.x != 0:
		col = wrapi(col + dir.x, 0, lines[at].count)
	else:
		at = wrapi(at + dir.y, 0, lines.size())
		col = mini(col, lines[at].count - 1)
	s.cursor = lines[at].first + col


## The nearest open spot roughly that way, or the nearest one at all on that
## side if nothing lines up.
func _move_spot(s: Picker, dir: Vector2i) -> void:
	var from: Vector2 = LineupScreen.SPOTS[s.spot]
	var best := INF
	var to := s.spot
	for p in s.open_spots():
		var v: Vector2 = LineupScreen.SPOTS[p] - from
		var ahead := v.dot(Vector2(dir))
		if ahead < 0.01:
			continue
		var score := ahead + 2.0 * absf(v.dot(Vector2(dir.y, dir.x)))
		if score < best:
			best = score
			to = p
	s.spot = to


func _pick(s: Picker) -> void:
	var c := roster[s.cursor]
	if on_turn() != s or is_taken(c.id):
		s.deny_t = 0.4
		return
	s.placing = c
	if s.spots.has(s.spot):
		s.spot = s.open_spots()[0]


## B: with a character in hand, put them back. Before any pick of yours, back to the menu. Otherwise take back this
## side's last pick, as long as nobody has picked since. Against the CPU
## everything the CPU picked since is taken back too, so it is your turn again.
## Also switches auto off.
func _undo(s: Picker) -> void:
	if s.placing:
		s.placing = null
		return
	if s.auto:
		s.auto = false
		return
	if _order.is_empty() or (vs_cpu and s.picks.is_empty()):
		_finished = true
		back.emit()
		return
	while vs_cpu and _order[-1] != s.index:
		_drop_last(sides[_order.pop_back()])
	if _order[-1] != s.index:
		s.deny_t = 0.4
		return
	_drop_last(s)
	_order.pop_back()
	_auto_t = 0.0


func _finish() -> void:
	_finished = true
	var teams: Array[TeamData] = []
	for s in sides:
		var positions := {}
		for p in s.spots:
			positions[p] = s.picks.find(s.spots[p])
		teams.append(RosterFactory.team_from_ids(s.team.name, s.team.short, s.team.primary, s.team.secondary, s.picks, positions))
	done.emit(teams[0], teams[1])


func hovered(s: Picker) -> CharacterData:
	if s.placing:
		return s.placing
	if s.cpu and not s.picks.is_empty():
		return CharacterDB.get_character(s.picks[-1])
	return roster[s.cursor]


class View extends Control:
	const MARGIN := 24.0
	const TOP := 84.0
	const PANEL_W := 340.0
	const FIELD_S := 290.0
	const FELTS := {"power": MenuArt.MAROON, "speed": MenuArt.NAVY, "technique": MenuArt.GREEN,
		"balance": MenuArt.RUST, "defense": Color(0.24, 0.30, 0.34), "special": MenuArt.PLUM}

	var sel: CharacterSelect
	var _logos: Array[Texture2D] = []

	func _init() -> void:
		material = MenuArt.felt()

	func _ready() -> void:
		for s in sel.sides:
			_logos.append(load("res://assets/teams/%s.png" % s.team.short.to_lower()))

	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(MenuArt.INK, 0.45))
		MenuArt.word(self, Vector2(MARGIN + 4, 58), "Draft", 40, MenuArt.CREAM, MenuArt.VARSITY, 14, MenuArt.MAROON)
		_draw_order(Vector2(S.x * 0.5, 46))
		for s in sel.sides:
			var x := MARGIN if s.index == 0 else S.x - MARGIN - PANEL_W
			_draw_side(s, Rect2(x, TOP, PANEL_W, S.y - TOP - 18))
		var left := MARGIN + PANEL_W + 20
		_draw_wall(Rect2(left, TOP, S.x - left * 2, S.y - TOP - 62))
		_draw_hints(Vector2(S.x * 0.5, S.y - 34))

	func _color(s: CharacterSelect.Picker) -> Color:
		return s.team.secondary if s.index == 1 else (s.team.primary as Color).lightened(0.45)

	## The whole draft as a row of diamonds in team colours: picks made are
	## faint, the current one is big.
	func _draw_order(c: Vector2) -> void:
		var n := sel._draft.total
		var now := sel._order.size()
		for i in n:
			var col := _color(sel.sides[sel._draft.side_at(i)])
			var at := c + Vector2((i - (n - 1) / 2.0) * 22.0, 0)
			var r := 11.0 if i == now else 7.0
			MenuStyle.pip(self, at, r + 2.5, true, MenuArt.INK)
			MenuStyle.pip(self, at, r, true, col.darkened(0.55) if i < now else col)

	## The heads, one felt strip per category.
	func _draw_wall(r: Rect2) -> void:
		var gap := 10.0
		var line_h := (r.size.y + gap) / sel.lines.size()
		var most := 0
		for l in sel.lines:
			most = maxi(most, l.count)
		var tile := minf(line_h - gap - 50.0, (r.size.x - 50.0) / most - 8.0)
		var y := r.position.y
		var seen := ""
		for i in sel.lines.size():
			var l := sel.lines[i]
			if l.category != seen:
				seen = l.category
				var n := sel.lines.filter(func(o: CharacterSelect.Line) -> bool: return o.category == seen).size()
				MenuArt.banner(self, Rect2(r.position.x, y, r.size.x, line_h * n - gap), FELTS[seen])
				MenuArt.word(self, Vector2(r.position.x + 34, y + 29), CharacterDB.CATEGORIES[seen], 19, MenuArt.CREAM, MenuArt.VARSITY)
			for k in l.count:
				_draw_head(l.first + k, Rect2(r.position.x + 34 + k * (tile + 8), y + line_h - gap - tile - 15, tile, tile))
			y += line_h

	func _draw_head(i: int, r: Rect2) -> void:
		var c := sel.roster[i]
		var owner_: CharacterSelect.Picker = null
		for s in sel.sides:
			if c.id in s.picks:
				owner_ = s
		draw_rect(r, Color(MenuArt.INK, 0.35))
		var shot := Portraits.headshot(c)
		if shot:
			draw_texture_rect(shot, r, false, Color(0.3, 0.3, 0.3) if owner_ else Color.WHITE)
		if owner_:
			var w := r.size.x * 0.6
			draw_texture_rect(_logos[owner_.index], Rect2(r.get_center() - Vector2(w, w) * 0.5, Vector2(w, w)), false)
		for s in sel.sides:
			if s.cpu or s.ready() or (sel.hovered(s) != c):
				continue
			var col := _color(s)
			if sel.on_turn() != s:
				col = Color(col, 0.55)  # browsing while waiting
			if s.deny_t > 0.0:
				col = MenuArt.CREAM
			var shake := sin(s.deny_t * 60.0) * 4.0 * s.deny_t
			draw_rect(Rect2(r.position + Vector2(shake, 0), r.size).grow(1.0 - s.index * 5.0), col, false, 4.0)
			var tag := "P%d" % (s.index + 1)
			var chip := Rect2(r.position + Vector2(-5.0 if s.index == 0 else r.size.x - 23.0, -9), Vector2(28, 19))
			draw_rect(chip, col)
			draw_string(MenuArt.SMALL, chip.position + Vector2(0, 15), tag, HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 15, MenuArt.INK)

	func _draw_side(s: CharacterSelect.Picker, r: Rect2) -> void:
		var pos := r.position
		var mine := sel.on_turn() == s
		MenuArt.banner(self, r, s.team.primary)
		if mine:
			draw_rect(r.grow(2), MenuArt.GOLD, false, 4.0)
		var who := "CPU" if s.cpu else "P%d" % (s.index + 1)
		MenuArt.word(self, pos + Vector2(34, 34), who, 17, MenuArt.GOLD, MenuArt.VARSITY)
		var at := 44.0 + MenuArt.width(who, 17, MenuArt.VARSITY)
		_fit(pos + Vector2(at, 34), s.team.name, 17, PANEL_W - at - 18, MenuArt.CREAM, MenuArt.VARSITY)
		# who the cursor is on
		var c := sel.hovered(s)
		var box := Rect2(pos + Vector2(34, 46), Vector2(108, 108))
		draw_rect(box, Color(MenuArt.INK, 0.35))
		var shot := Portraits.headshot(c)
		if shot:
			draw_texture_rect(shot, box, false)
		var x := box.end.x + 12
		var room := r.end.x - x - 16
		_fit(Vector2(x, pos.y + 70), c.display_name, 24, room, MenuArt.CREAM, MenuArt.VARSITY)
		var y := pos.y + 92
		if c.full_name != "":
			_fit(Vector2(x, y), c.full_name, 15, room, Color(MenuArt.CREAM, 0.8))
			y += 20
		MenuArt.word(self, Vector2(x, y), "Bats %s" % c.bats_text().to_lower(), 15, Color(MenuArt.CREAM, 0.8))
		var status := ""
		if s.auto and not s.ready():
			status = "Auto"
		elif mine and not s.cpu:
			status = "Pick a spot" if s.placing else "Your pick"
		MenuArt.word(self, Vector2(x, pos.y + 150), status, 18, MenuArt.GOLD, MenuArt.VARSITY)
		if s.view == "info" and not s.placing:
			_draw_info(c, pos + Vector2(34, 166), PANEL_W - 56)
			return
		y = pos.y + 174
		var keys: Array = CharacterData.PITCHING_DETAIL if s.view == "pitching" else CharacterData.MAIN_RATINGS
		var names: Dictionary = CharacterData.STAT_NAMES if s.view == "pitching" else CharacterData.RATING_NAMES
		for k in keys:
			MenuArt.word(self, Vector2(pos.x + 34, y + 5), names[k], 16)
			MenuStyle.star_row(self, Vector2(pos.x + 142, y), c.stars(k), 9.0, MenuArt.GOLD)
			y += 21
		_draw_diamond(s, Vector2(pos.x + PANEL_W * 0.5 + 6, r.end.y - 54))

	func _draw_diamond(s: CharacterSelect.Picker, home: Vector2) -> void:
		FieldArt.draw(self, home, FIELD_S, 130.0)
		for p in TeamData.POSITIONS:
			var at: Vector2 = home + LineupScreen.SPOTS[p] * FIELD_S
			var here: bool = s.placing != null and s.spot == p
			var filled: bool = s.spots.has(p)
			var c: CharacterData = CharacterDB.get_character(s.spots[p]) if filled else (s.placing if here else null)
			if here:
				draw_circle(at, 24.0 + sin(sel._t * 6.0) * 2.0, MenuArt.GOLD)
			draw_circle(at, 19.0, Color(MenuArt.INK, 1.0 if c else 0.45))
			draw_arc(at, 19.0, 0, TAU, 32, _color(s) if filled else Color(MenuArt.CREAM, 0.7), 2.0, true)
			if c:
				draw_texture_rect(Portraits.icon(c), Rect2(at - Vector2(16, 16), Vector2(32, 32)), false)
				MenuArt.word(self, at + Vector2(-MenuArt.width(p, 14) * 0.5, 32), p, 14, MenuArt.CREAM, MenuArt.SMALL, 4)
			else:
				MenuArt.word(self, at + Vector2(-MenuArt.width(p, 16) * 0.5, 6), p, 16)

	func _draw_info(c: CharacterData, p: Vector2, w: float) -> void:
		for l in [["Hits", CharacterData.TRAJECTORY_NAMES[c.trajectory]],
				["Direction", CharacterData.DIRECTION_NAMES[c.hit_direction]],
				["Spread", CharacterData.SPREAD_NAMES[c.spread]],
				["Throws", "Left" if c.throws_left else "Right"]]:
			p.y += 25
			MenuArt.word(self, p, l[0], 16, Color(MenuArt.CREAM, 0.75))
			MenuArt.word(self, p + Vector2(108, 0), l[1], 16)
		p.y += 10
		for l in [["Friends", Relationships.friends_of(c.id)], ["Enemies", Relationships.enemies_of(c.id)]]:
			if l[1].is_empty():
				continue
			p.y += 36
			MenuArt.word(self, p, l[0], 16, Color(MenuArt.CREAM, 0.75))
			var step := minf(34.0, (w - 108.0 - 32.0) / maxf(l[1].size() - 1, 1.0))
			for i in l[1].size():
				draw_texture_rect(Portraits.icon(CharacterDB.get_character(l[1][i])), Rect2(p + Vector2(108 + i * step, -22), Vector2(32, 32)), false)
		p.y += 12
		for id in c.powers:
			p.y += 34
			MenuArt.word(self, p, AbilityDB.power_name(id).capitalize(), 19, MenuArt.GOLD, MenuArt.VARSITY)
			var blurb := AbilityDB.power_blurb(id)
			draw_multiline_string(MenuArt.SMALL, p + Vector2(0, 24), blurb, HORIZONTAL_ALIGNMENT_LEFT, w, 16, -1, MenuArt.CREAM)
			p.y += MenuArt.SMALL.get_multiline_string_size(blurb, HORIZONTAL_ALIGNMENT_LEFT, w, 16).y
		# everyone has the plain star swing and pitch: only name special ones
		var plain := CharacterData.new()
		var stars: Array[String] = []
		if c.star_swing_id != plain.star_swing_id:
			stars.append(AbilityDB.star_swing_name(c.star_swing_id))
		if c.special_pitch_id != plain.special_pitch_id:
			stars.append(AbilityDB.special_pitch_name(c.special_pitch_id))
		for n in stars:
			p.y += 32
			_fit(p, n.capitalize(), 19, w, MenuArt.GOLD, MenuArt.VARSITY)

	func _draw_hints(c: Vector2) -> void:
		var placing := sel.sides.any(func(s: CharacterSelect.Picker) -> bool: return s.placing != null)
		var keys := [["A", "Place" if placing else "Pick"], ["B", "Back"], ["Y", "Pitching"], ["X", "Info"], ["START", "Auto"]]
		var w := -20.0
		for k in keys:
			w += (55.0 if k[0] == "START" else 26.4) + 32.0 + MenuArt.width(k[1], 17)
		var at := c - Vector2(w * 0.5, 0)
		for k in keys:
			at.x = MenuArt.hint(self, at, k[0], k[1], 17, 1.1)

	## A word shrunk until it fits in `w`.
	func _fit(p: Vector2, s: String, fs: int, w: float, color := MenuArt.CREAM, f: Font = MenuArt.SMALL) -> void:
		while fs > 11 and MenuArt.width(s, fs, f) > w:
			fs -= 1
		MenuArt.word(self, p, s, fs, color, f)
