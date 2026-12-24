class_name TeamSelect
extends CanvasLayer
## Pick a club: opens after the mode is chosen, before character select. Every
## club is a pennant in the middle, and each side's banner shows a player in
## the uniform of the one it's on. The last two pennants, marked with a Y, are
## made-up teams (Clubs), one per player: Y changes the place, name and
## colours, right on the banner.
##
## Both sides pick at the same time and can't take the same pennant. Stick moves,
## A picks, B takes it back (or goes back to the menu). Against the CPU either
## controller works, and the CPU picks a club once you have.

signal done(clubs: Array[Dictionary])
signal back

const COLS := 2
const BANNER := Vector2(252, 560)
const PENNANT := 300.0   # length
const COL_W := 336.0
const ROW_H := 92.0
const TOP := 206.0       # middle of the first row
const REPEAT_DELAY := 0.34
const REPEAT_RATE := 0.12
const HOLD := 0.9        # both picked, until the next screen
const CPU_HOPS := 9
const CPU_HOP_TIME := 0.11
const PARTS := ["place", "nickname", "main", "trim"]
## Who models the uniform on each banner (ModelDB ids; blank = the standard player).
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


func club_count() -> int:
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


func _move(s: Seat, dir: Vector2i) -> void:
	var rows := ceili(club_count() / float(COLS))
	var col := wrapi(s.cursor % COLS + dir.x, 0, COLS)
	var row := wrapi(s.cursor / COLS + dir.y, 0, rows)
	s.cursor = mini(row * COLS + col, club_count() - 1)
	_dress(s)


## A little photo studio for one banner: camera, lights, transparent backdrop.
func _make_stage() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(480, 560)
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
	const TAGS := [MenuArt.MAROON, MenuArt.NAVY]
	const WAITING := Color(0.33, 0.33, 0.36)   # the CPU's banner before it picks

	var scr: TeamSelect
	var _logos := {}

	func _init() -> void:
		material = MenuArt.felt()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(MenuArt.INK, 0.45))
		var tw := MenuArt.width("Pick a Team", 72, MenuArt.SCRIPT)
		MenuArt.jersey(self, Vector2((size.x - tw) / 2.0, 124), "Pick a Team", 72)
		for i in scr.club_count():
			_pennant(i)
		for s in scr.sides:
			_banner(s)
		if scr._hold > 0.0:
			var fs := int(190.0 * (1.0 + 0.5 * maxf(0.0, 1.0 - scr._hold * 6.0)))
			var w := MenuArt.width("VS", fs, MenuArt.VARSITY)
			MenuArt.word(self, Vector2((size.x - w) / 2.0, size.y * 0.52 + fs * 0.36), "VS", fs, MenuArt.CREAM, MenuArt.VARSITY, int(fs * 0.2), MenuArt.MAROON)

	func _logo(short: String) -> Texture2D:
		if not _logos.has(short):
			_logos[short] = load("res://assets/teams/%s.png" % short.to_lower())
		return _logos[short]

	## The part of a club's name that goes on its pennant, and where it's from.
	func _split(club: Dictionary) -> Array[String]:
		for place in Clubs.PLACES + Clubs.CLUB_PLACES:
			if club.name.begins_with(place + " "):
				return [place, club.name.substr(place.length() + 1)]
		return ["", club.name]

	## The largest size up to `fs` that fits `width`.
	func _fit(s: String, fs: int, width: float, f: Font) -> int:
		while fs > 12 and MenuArt.width(s, fs, f) > width:
			fs -= 1
		return fs

	func _centered(s: String, mid: float, y: float, fs: int, width: float, color: Color, f: Font) -> void:
		fs = _fit(s, fs, width, f)
		MenuArt.word(self, Vector2(mid - MenuArt.width(s, fs, f) / 2.0, y), s, fs, color, f)

	func _pennant(i: int) -> void:
		var t := scr.club(i)
		var here: Array[TeamSelect.Seat] = []
		for s in scr.sides:
			if s.cursor == i and (not s.cpu or scr.sides[0].locked):
				here.append(s)
		var on := not here.is_empty()
		var span := (COLS - 1) * COL_W + PENNANT
		var pos := Vector2((size.x - span) / 2.0 + (i % COLS) * COL_W + 14.0, TOP + (i / COLS) * ROW_H)
		for s in here:
			pos.x += sin(s.deny * 60.0) * 6.0
		var tilt: float = MenuArt.TILTS[(i * 3 + 1) % MenuArt.TILTS.size()]
		MenuArt.pennant(self, pos, PENNANT + (14.0 if on else 0.0), "", t.primary, tilt, on, scr._t, "", 0.0, false, 74.0)
		var ink := MenuArt.ink_on(t.primary)
		var label := _split(t)[1]
		draw_set_transform(pos, deg_to_rad(tilt))
		draw_texture_rect(_logo(t.short), Rect2(22, -24, 48, 48), false)
		var fs := _fit(label, 24, 158.0, MenuArt.VARSITY)
		MenuArt.word(self, Vector2(78, fs * 0.36), label, fs, ink, MenuArt.VARSITY)
		if scr.custom_index(i) >= 0:
			var at := pos + Vector2(88 + MenuArt.width(label, fs, MenuArt.VARSITY), 0).rotated(deg_to_rad(tilt))
			MenuArt.key(self, "Y", at, 0.9)
		draw_set_transform(Vector2.ZERO)
		for k in here.size():
			_tag(here[k], pos + Vector2(-9, (k - (here.size() - 1) / 2.0) * 34.0))

	## Who is on a pennant: a scrap of felt pinned over its hoist.
	func _tag(s: TeamSelect.Seat, c: Vector2) -> void:
		var label := "CPU" if s.cpu else "P%d" % (s.index + 1)
		var w := MenuArt.width(label, 18, MenuArt.VARSITY) + 14.0
		var r := Rect2(c - Vector2(w / 2.0, 15), Vector2(w, 30))
		draw_rect(Rect2(r.position + Vector2(2, 4), r.size), MenuArt.SHADOW)
		draw_rect(r.grow(3), MenuArt.CREAM)
		draw_rect(r, TAGS[s.index])
		MenuArt.word(self, c + Vector2(7 - w / 2.0, 6), label, 18, MenuArt.GOLD if s.locked else MenuArt.CREAM, MenuArt.VARSITY)

	func _banner(s: TeamSelect.Seat) -> void:
		var t := scr.club(s.cursor)
		var waiting := s.cpu and not scr.sides[0].locked
		var felt: Color = WAITING if waiting else t.primary
		var ink := MenuArt.ink_on(felt)
		var x := 24.0 if s.index == 0 else size.x - 24.0 - BANNER.x
		var r := Rect2(Vector2(x, (size.y - BANNER.y) / 2.0 + 16.0), BANNER)
		MenuArt.banner(self, r, felt)
		var mid := r.position.x + 7.0 + BANNER.x / 2.0
		_centered("CPU" if s.cpu else "P%d" % (s.index + 1), mid, r.position.y + 42, 26, 200, ink, MenuArt.VARSITY)
		# the player, like a picture on a baseball card
		var pic := Rect2(mid - 96, r.position.y + 60, 192, 224)
		draw_rect(pic.grow(6), ink if waiting else t.secondary)
		draw_rect(pic, MenuArt.CREAM.darkened(0.12))
		if waiting:
			_centered("?", mid, pic.get_center().y + 46, 130, 200, WAITING, MenuArt.VARSITY)
			return
		draw_texture_rect(s.stage.get_texture(), pic, false)
		if s.editing:
			_parts(s, mid, pic.end.y + 36, ink)
			_key_line(mid, r.end.y - 36, "A", "Done", ink)
			return
		var lw := 80.0 + 12.0 * s.bump
		draw_texture_rect(_logo(t.short), Rect2(mid - lw / 2.0, pic.end.y + 62 - lw / 2.0, lw, lw), false)
		var words := _split(t)
		_centered(words[0], mid, pic.end.y + 134, 20, 196, ink, MenuArt.SMALL)
		_centered(words[1], mid, pic.end.y + 168, 30, 200, ink, MenuArt.VARSITY)
		if s.locked:
			_centered("Ready!", mid, r.end.y - 28, 24, 200, ink, MenuArt.VARSITY)
		elif scr.custom_index(s.cursor) >= 0:
			_key_line(mid, r.end.y - 36, "Y", "Change", ink)

	func _key_line(mid: float, y: float, b: String, caption: String, ink: Color) -> void:
		var w := 24.0 * 1.2 + 8.0 + MenuArt.width(caption, 20)
		var x := mid - w / 2.0
		x += MenuArt.key(self, b, Vector2(x, y), 1.2) + 8.0
		MenuArt.word(self, Vector2(x, y + 7), caption, 20, ink)

	## The made-up team's four rows; the one being changed is on a cream strip.
	func _parts(s: TeamSelect.Seat, mid: float, y: float, ink: Color) -> void:
		var team := scr.custom[scr.custom_index(s.cursor)]
		for i in TeamSelect.PARTS.size():
			var key: String = TeamSelect.PARTS[i]
			var on := i == s.part
			var cy := y + i * 40.0
			if on:
				draw_rect(Rect2(mid - 106, cy - 18, 212, 36), MenuArt.CREAM)
				for d in [-1.0, 1.0]:
					var c := Vector2(mid + d * 97.0, cy)
					draw_colored_polygon(PackedVector2Array([c + Vector2(d * 6, 0), c + Vector2(-d * 5, -7), c + Vector2(-d * 5, 7)]), MenuArt.INK)
			var color := MenuArt.INK if on else ink
			match key:
				"place":
					_centered(Clubs.PLACES[team.place], mid, cy + 7, 21, 180, color, MenuArt.SMALL)
				"nickname":
					_centered(Clubs.NICKNAMES[team.nickname].name, mid, cy + 8, 23, 180, color, MenuArt.VARSITY)
				_:
					var n := Clubs.COLORS.size()
					for k in n:
						var c := Vector2(mid + (k - (n - 1) / 2.0) * 14.5, cy)
						var half := 10.0 if k == team[key] else 5.0
						draw_rect(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0).grow(2), color)
						draw_rect(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), Clubs.COLORS[k])
