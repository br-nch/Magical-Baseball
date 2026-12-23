class_name TeamSelect
extends CanvasLayer
## Pick a club: opens after the mode is chosen, before character select. The
## clubs are tiles in the middle, each side's pick stands on a card at its edge
## in that club's uniform. The two wide tiles are made-up teams (Clubs), one
## per player: Y changes the place, name and colours, right on the card.
##
## Both sides pick at the same time and can't take the same tile. Stick moves,
## A picks, B takes it back (or goes back to the menu). Against the CPU either
## controller works, and the CPU picks a club once you have.

signal done(clubs: Array[Dictionary])
signal back

const COLS := 4
const CARD := Vector2(296, 580)
const TILE := 144.0
const GAP := 12.0
const WIDE_H := 104.0
const GRID_TOP := 122.0
const REPEAT_DELAY := 0.34
const REPEAT_RATE := 0.12
const HOLD := 0.9        # both picked, until the next screen
const CPU_HOPS := 9
const CPU_HOP_TIME := 0.11
const PARTS := ["place", "nickname", "main", "trim"]
## Who models the uniform on each card (ModelDB ids; blank = the standard player).
const MODELS := ["wilbur", ""]
const SKIN := Color(0.85, 0.64, 0.48)

var vs_cpu := false
var sides: Array[Seat] = []
var custom: Array[Dictionary] = []
var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _view: View
var _hold := 0.0
var _finished := false
var _t := 0.0


class Seat:
	var index := 0
	var cpu := false
	var cursor := 0
	var locked := false
	var editing := false
	var part := 0            # the row being changed while editing
	var bump := 0.0          # 1 just after something changed, for the pop
	var deny := 0.0
	var hops := 0            # CPU: moves left before it picks
	var hop_t := 0.0
	var stick_dir := Vector2i.ZERO
	var stick_time := 0.0
	var stage: SubViewport
	var figure: PlayerFigure


func _init(vs_cpu_ := false) -> void:
	vs_cpu = vs_cpu_


func _ready() -> void:
	layer = 10
	custom = Clubs.load_custom()
	for i in 2:
		var s := Seat.new()
		s.index = i
		s.cpu = vs_cpu and i == 1
		s.hops = CPU_HOPS
		s.cursor = i
		s.stage = _make_stage()
		sides.append(s)
		_dress(s)
	_view = View.new()
	_view.scr = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_view)
	# a button held from the menu must not count as a fresh press
	for p in _pads:
		p.poll(null)


func tile_count() -> int:
	return Clubs.ALL.size() + custom.size()


## Which made-up team a tile is, or -1 for a club.
func custom_index(tile: int) -> int:
	return tile - Clubs.ALL.size() if tile >= Clubs.ALL.size() else -1


func club(tile: int) -> Dictionary:
	var c := custom_index(tile)
	return Clubs.from_parts(custom[c]) if c >= 0 else Clubs.ALL[tile]


func _physics_process(dt: float) -> void:
	_t += dt
	if _finished:
		return
	var frames := [_pads[0].poll(null), _pads[1].poll(null)]
	for s in sides:
		s.bump = maxf(0.0, s.bump - dt * 5.0)
		s.deny = maxf(0.0, s.deny - dt)
		if s.cpu:
			_drive_cpu(s, dt)
			continue
		var f: InputFrame = frames[s.index]
		if vs_cpu:
			f = frames[0] if frames[0].stick.length() >= frames[1].stick.length() else frames[1]
			f.pressed = frames[0].pressed | frames[1].pressed
		_drive(s, f, dt)
		if _finished:
			return
	_hold = _hold + dt if sides[0].locked and sides[1].locked else 0.0
	if _hold >= HOLD:
		_finished = true
		done.emit(Clubs.matchup(club(sides[0].cursor), club(sides[1].cursor)))
		return
	_view.queue_redraw()


func _drive(s: Seat, f: InputFrame, dt: float) -> void:
	if s.locked:
		if f.just(InputFrame.B):
			s.locked = false
			var other := sides[1 - s.index]
			if other.cpu:
				other.locked = false
				other.hops = CPU_HOPS
		return
	var dir := _stick(s, f.stick, dt)
	if s.editing:
		if dir.y != 0:
			s.part = wrapi(s.part + dir.y, 0, PARTS.size())
		elif dir.x != 0:
			var team := custom[custom_index(s.cursor)]
			var key: String = PARTS[s.part]
			team[key] = wrapi(team[key] + dir.x, 0, Clubs.choices(key))
			for each in sides:   # the other side may be looking at it too
				if each.cursor == s.cursor:
					_dress(each)
		if f.just(InputFrame.A) or f.just(InputFrame.B) or f.just(InputFrame.Y) or f.just(InputFrame.START):
			s.editing = false
			Clubs.save_custom(custom)
		return
	if dir != Vector2i.ZERO:
		_move(s, dir)
	if f.just(InputFrame.A) or f.just(InputFrame.START):
		if _busy(s):
			s.deny = 0.35
		else:
			s.locked = true
			s.bump = 1.0
	elif f.just(InputFrame.Y) and custom_index(s.cursor) >= 0:
		if _busy(s):
			s.deny = 0.35
		else:
			s.editing = true
			s.part = 0
	elif f.just(InputFrame.B):
		_finished = true
		back.emit()


## The other side has picked this tile, or is changing it.
func _busy(s: Seat) -> bool:
	var other := sides[1 - s.index]
	return other.cursor == s.cursor and (other.locked or other.editing)


## The CPU waits for you, then flicks through the clubs and stops on one.
func _drive_cpu(s: Seat, dt: float) -> void:
	if s.locked or not sides[0].locked:
		return
	s.hop_t += dt
	if s.hop_t < CPU_HOP_TIME:
		return
	s.hop_t = 0.0
	if s.hops <= 0:
		s.locked = true
		s.bump = 1.0
		return
	s.hops -= 1
	var open: Array[int] = []
	for i in Clubs.ALL.size():
		if i != s.cursor and i != sides[0].cursor:
			open.append(i)
	s.cursor = open.pick_random()
	_dress(s)


## Stick to one step at a time, repeating while held. Screen y is down.
func _stick(s: Seat, stick: Vector2, dt: float) -> Vector2i:
	var dir := Vector2i.ZERO
	if absf(stick.x) > 0.55 and absf(stick.x) >= absf(stick.y):
		dir.x = int(signf(stick.x))
	elif absf(stick.y) > 0.55:
		dir.y = -int(signf(stick.y))
	if dir != s.stick_dir:
		s.stick_dir = dir
		s.stick_time = 0.0
		return dir
	s.stick_time += dt
	if dir != Vector2i.ZERO and s.stick_time > REPEAT_DELAY:
		s.stick_time -= REPEAT_RATE
		return dir
	return Vector2i.ZERO


## Clubs are rows of four, the made-up teams a last row of two wide tiles.
func _move(s: Seat, dir: Vector2i) -> void:
	var clubs := Clubs.ALL.size()
	var rows := ceili(clubs / float(COLS))
	var c := custom_index(s.cursor)
	if dir.x != 0:
		if c >= 0:
			s.cursor = clubs + wrapi(c + dir.x, 0, custom.size())
		else:
			var row := s.cursor / COLS
			s.cursor = row * COLS + wrapi(s.cursor % COLS + dir.x, 0, mini(COLS, clubs - row * COLS))
	else:
		var col := c * 2 if c >= 0 else s.cursor % COLS
		var row := wrapi((rows if c >= 0 else s.cursor / COLS) + dir.y, 0, rows + 1)
		s.cursor = clubs + col / 2 if row == rows else mini(row * COLS + col, clubs - 1)
	_dress(s)


## A little photo studio for one card: camera, lights, transparent backdrop.
func _make_stage() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(560, 640)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.environment.ambient_light_energy = 0.8
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.position = Vector3(0, 1.2, 4.5)
	cam.look_at_from_position(cam.position, Vector3(0, 0.86, 0))
	return vp


## Put the side's model in the club under its cursor.
func _dress(s: Seat) -> void:
	s.bump = 1.0
	if s.figure:
		s.figure.queue_free()
	var t := club(s.cursor)
	s.figure = PlayerFigure.new()
	s.stage.add_child(s.figure)
	s.figure.build(t.primary, t.secondary, SKIN, false, false, 1.0, MODELS[s.index])
	s.figure.rotation.y = 0.35 if s.index == 0 else -0.35


class View extends Control:
	const SKY := Color(0.36, 0.75, 0.96)
	const SKY_RAY := Color(0.47, 0.82, 0.98)
	const GRASS := Color(0.36, 0.75, 0.30)
	const GRASS_DARK := Color(0.29, 0.66, 0.26)
	const INK := Color(0.10, 0.08, 0.16)
	const PAPER := Color(1.0, 0.98, 0.92)
	const PLAYER := [Color(0.93, 0.25, 0.22), Color(0.16, 0.42, 0.90)]

	var scr: TeamSelect
	var _logos := {}

	func _draw() -> void:
		_backdrop()
		_title("PICK A TEAM", Vector2(size.x / 2.0, 82), 58)
		for i in scr.tile_count():
			_tile(i)
		# cursors go over every tile, so they are never tucked under a neighbour
		for s in scr.sides:
			if not s.cpu or scr.sides[0].locked:
				_cursor(s)
		for s in scr.sides:
			_card(s)
		if scr._hold > 0.0:
			_title("VS", Vector2(size.x / 2.0, 400), int(150.0 * (1.0 + 0.5 * maxf(0.0, 1.0 - scr._hold * 6.0))))

	func _backdrop() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), SKY)
		var c := Vector2(size.x / 2.0, size.y * 0.9)
		var far := size.length()
		for i in 16:
			var a := TAU * i / 16.0 + scr._t * 0.04
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * far, c + Vector2.from_angle(a + TAU / 32.0) * far]), SKY_RAY)
		var top := size.y - 74.0
		draw_rect(Rect2(0, top, size.x, 74), GRASS)
		var w := 80.0
		for i in ceili(size.x / w / 2.0) + 1:
			draw_colored_polygon(PackedVector2Array([Vector2(i * w * 2, top), Vector2(i * w * 2 + w, top), Vector2(i * w * 2 + w - 30, size.y), Vector2(i * w * 2 - 30, size.y)]), GRASS_DARK)
		draw_rect(Rect2(0, top - 4, size.x, 4), INK)

	func _box(r: Rect2, fill: Color, edge := INK, width := 5, radius := 18) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = fill
		b.border_color = edge
		b.set_border_width_all(width)
		b.set_corner_radius_all(radius)
		draw_style_box(b, r)

	## Fat lettering with a dark outline, centred on x.
	func _title(s: String, at: Vector2, fs: int, color := Color(1.0, 0.86, 0.2)) -> void:
		var f := MenuStyle.font(1.1, 2)
		var p := at - Vector2(MenuStyle.text_width(s, fs, f) / 2.0, 0)
		draw_string_outline(f, p + Vector2(0, fs * 0.08), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.34), INK)
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	## The same, shrunk to fit a width.
	func _fit(s: String, at: Vector2, fs: int, width: float, color := Color.WHITE) -> void:
		while fs > 12 and MenuStyle.text_width(s, fs, MenuStyle.font(1.1, 2)) > width:
			fs -= 1
		_title(s, at, fs, color)

	func _logo(short: String) -> Texture2D:
		if not _logos.has(short):
			_logos[short] = load("res://assets/teams/%s.png" % short.to_lower())
		return _logos[short]

	func _rect(i: int) -> Rect2:
		var w := COLS * TILE + (COLS - 1) * GAP
		var o := Vector2((size.x - w) / 2.0, GRID_TOP)
		var c := scr.custom_index(i)
		if c < 0:
			return Rect2(o + Vector2(i % COLS, i / COLS) * (TILE + GAP), Vector2(TILE, TILE))
		var rows := ceili(Clubs.ALL.size() / float(COLS))
		var wide := (w - GAP) / 2.0
		return Rect2(o + Vector2(c * (wide + GAP), rows * (TILE + GAP)), Vector2(wide, WIDE_H))

	func _tile(i: int) -> void:
		var r := _rect(i)
		var t := scr.club(i)
		_box(Rect2(r.position + Vector2(0, 5), r.size), INK)
		_box(r, t.primary)
		# a band of the second colour along the bottom
		var band := StyleBoxFlat.new()
		band.bg_color = t.secondary
		band.corner_radius_bottom_left = 13
		band.corner_radius_bottom_right = 13
		draw_style_box(band, Rect2(r.position + Vector2(5, r.size.y - 21), Vector2(r.size.x - 10, 16)))
		if scr.custom_index(i) < 0:
			draw_texture_rect(_logo(t.short), Rect2(r.position + Vector2(20, 11), Vector2(104, 104)), false)
		else:
			draw_texture_rect(_logo(t.short), Rect2(r.position + Vector2(16, 8), Vector2(72, 72)), false)
			var x := r.position.x + 98 + (r.size.x - 112) / 2.0
			_fit("YOUR TEAM", Vector2(x, r.position.y + 55), 26, r.size.x - 120)

	func _cursor(s: TeamSelect.Seat) -> void:
		var r := _rect(s.cursor)
		var other := scr.sides[1 - s.index]
		var grow := 5.0 if s.locked else 5.0 + 2.5 * sin(scr._t * 7.0)
		if other.cursor == s.cursor and s.index == 1:
			grow += 8.0
		var edge: Color = PLAYER[s.index]
		var b := StyleBoxFlat.new()
		b.draw_center = false
		b.border_color = edge
		b.set_border_width_all(8)
		b.set_corner_radius_all(22)
		var off := Vector2(sin(s.deny * 60.0) * 6.0 * signf(s.deny), 0)
		draw_style_box(b, Rect2(r.position + off, r.size).grow(grow))
		var tag := "CPU" if s.cpu else "P%d" % (s.index + 1)
		var at := r.position + off + Vector2(24 if s.index == 0 else r.size.x - 24, 2)
		var w := 62.0 if s.cpu else 48.0
		_box(Rect2(at - Vector2(w / 2.0, 18), Vector2(w, 34)), edge, INK, 4, 12)
		_title(tag, at + Vector2(0, 7), 18, Color.WHITE)

	func _card(s: TeamSelect.Seat) -> void:
		var t := scr.club(s.cursor)
		var x := 22.0 if s.index == 0 else size.x - 22.0 - CARD.x
		var r := Rect2(Vector2(x, (size.y - CARD.y) / 2.0 + 14), CARD)
		var mid := r.get_center().x
		_box(Rect2(r.position + Vector2(0, 7), r.size), INK, INK, 6, 26)
		_box(r, PAPER, INK, 6, 26)
		var waiting := s.cpu and not scr.sides[0].locked
		# window onto the model, in the club's colours
		var win := Rect2(r.position + Vector2(16, 34), Vector2(CARD.x - 32, 306))
		_box(win, (t.primary as Color).lerp(Color.WHITE, 0.55) if not waiting else Color(0.8, 0.78, 0.74), INK, 5, 18)
		if waiting:
			_title("?", Vector2(mid, win.get_center().y + 45), 130, Color.WHITE)
		else:
			var h := win.size.y - 12.0
			var w := h * 560.0 / 640.0
			draw_texture_rect(s.stage.get_texture(), Rect2(Vector2(mid - w / 2.0, win.position.y + 6), Vector2(w, h)), false)
		var tag := "CPU" if s.cpu else "PLAYER %d" % (s.index + 1)
		_box(Rect2(mid - 84, r.position.y - 16, 168, 42), PLAYER[s.index], INK, 5, 16)
		_title(tag, Vector2(mid, r.position.y + 13), 22, Color.WHITE)
		if waiting:
			return
		var y := win.end.y
		if s.editing:
			_parts(s, r, y + 14)
			return
		var pop := 1.0 + 0.18 * s.bump
		var lw := 96.0 * pop
		draw_texture_rect(_logo(t.short), Rect2(Vector2(mid - lw / 2.0, y + 62 - lw / 2.0), Vector2(lw, lw)), false)
		var name: String = t.name
		var cut := name.rfind(" ")
		# "Eastvale / Night Shift": the place on one line, the rest below
		for place in ["St. Agnes", "Route 9", "Larch County", "Eastvale", "Dunmoor"] + Clubs.PLACES:
			if name.begins_with(place + " "):
				cut = place.length()
		_fit(name.left(cut).to_upper(), Vector2(mid, y + 140), 20, CARD.x - 40, Color.WHITE)
		_fit(name.substr(cut + 1).to_upper(), Vector2(mid, y + 172), 30, CARD.x - 40)
		if s.locked:
			_box(Rect2(mid - 70, r.end.y - 48, 140, 36), Color(0.30, 0.78, 0.32), INK, 4, 14)
			_title("READY", Vector2(mid, r.end.y - 22), 22, Color.WHITE)
		elif scr.custom_index(s.cursor) >= 0:
			_button(Vector2(mid - 42, r.end.y - 30), "Y", "CHANGE", Color(1.0, 0.80, 0.16))

	## The made-up team's four rows.
	func _parts(s: TeamSelect.Seat, r: Rect2, y: float) -> void:
		var team := scr.custom[scr.custom_index(s.cursor)]
		var mid := r.get_center().x
		for i in TeamSelect.PARTS.size():
			var key: String = TeamSelect.PARTS[i]
			var row := Rect2(r.position.x + 16, y + i * 46.0, CARD.x - 32, 40)
			var on := i == s.part
			_box(row, Color(1.0, 0.86, 0.2) if on else Color(0.90, 0.87, 0.78), INK, 4 if on else 2, 12)
			var cy := row.get_center().y
			if on:
				MenuStyle.arrow(self, Vector2(row.position.x + 16, cy), -1, INK)
				MenuStyle.arrow(self, Vector2(row.end.x - 16, cy), 1, INK)
			match key:
				"place":
					_fit(Clubs.PLACES[team.place].to_upper(), Vector2(mid, cy + 7), 19, 200, Color.WHITE)
				"nickname":
					_fit(Clubs.NICKNAMES[team.nickname].name.to_upper(), Vector2(mid, cy + 7), 19, 200, Color.WHITE)
				_:
					var n := Clubs.COLORS.size()
					for k in n:
						var c := Vector2(mid + (k - (n - 1) / 2.0) * 17.0, cy)
						var big: bool = k == team[key]
						draw_circle(c, 13.0 if big else 7.5, INK)
						draw_circle(c, 10.0 if big else 5.5, Clubs.COLORS[k])
		_button(Vector2(mid - 28, r.end.y - 24), "A", "DONE", Color(0.36, 0.80, 0.34))

	func _button(at: Vector2, letter: String, caption: String, color: Color) -> void:
		draw_circle(at, 16, INK)
		draw_circle(at, 12.5, color)
		var f := MenuStyle.font(0.9)
		MenuStyle.text(self, at + Vector2(-MenuStyle.text_width(letter, 17, f) / 2.0, 6), letter, 17, INK, f)
		MenuStyle.text(self, at + Vector2(24, 7), caption, 19, INK, f)
