class_name MenuArt
extends RefCounted
## The look of the menus: felt pennants and banners like the ones on a
## ballpark wall, varsity lettering, and a jersey-script title. Keep words few:
## if a picture or the row's own name says it, don't write it again.
##
## Give a menu's view felt() as its material for the woolly grain.

const INK := Color(0.10, 0.08, 0.10)
const CREAM := Color(0.95, 0.92, 0.82)
const GOLD := Color(0.93, 0.74, 0.31)
const MAROON := Color(0.52, 0.13, 0.16)
const NAVY := Color(0.13, 0.24, 0.39)
const GREEN := Color(0.17, 0.38, 0.25)
const RUST := Color(0.71, 0.39, 0.16)
const PLUM := Color(0.31, 0.22, 0.40)
const FELTS := [MAROON, NAVY, GREEN, RUST, PLUM]  # menu rows, top to bottom
const TILTS := [-1.5, 0.6, -0.5, 1.0, -0.8]       # degrees; nobody hangs them straight
const SHADOW := Color(0, 0, 0, 0.35)

const SCRIPT: Font = preload("res://assets/fonts/molle.woff2")            # the title, "Paused"
const SMALL: Font = preload("res://assets/fonts/zilla_slab_bold.woff2")   # everything else

static var VARSITY: Font = _heavier(preload("res://assets/fonts/graduate.woff2"), 0.7)  # pennants and headings
static var _felt: ShaderMaterial


static func _heavier(base: Font, weight: float) -> Font:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_embolden = weight
	f.spacing_glyph = 1
	return f


static func felt() -> ShaderMaterial:
	if _felt == null:
		_felt = ShaderMaterial.new()
		_felt.shader = load("res://shaders/felt.gdshader")
	return _felt


static func width(s: String, size: int, f: Font = SMALL) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Lettering with its left end on the baseline at `pos`; outline 0 = none.
static func word(ci: CanvasItem, pos: Vector2, s: String, size: int, color := CREAM, f: Font = SMALL, outline := 0, edge := INK) -> void:
	if outline > 0:
		ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, edge)
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Cream jersey script on a maroon backing, running uphill, with the tail
## swooping back underneath. `over` is a small word above its start.
static func jersey(ci: CanvasItem, pos: Vector2, s: String, size: int, over := "") -> void:
	var w := width(s, size, SCRIPT)
	var u := size / 128.0
	var tail := PackedVector2Array()
	for i in 13:  # top edge out to the tip, then the bottom edge back
		var t := i / 12.0
		tail.append(Vector2(0.12 * w, 42 * u).bezier_interpolate(Vector2(0.4 * w, 18 * u), Vector2(0.75 * w, 14 * u), Vector2(1.06 * w, 6 * u), t))
	tail.append(Vector2(1.0 * w, 26 * u))
	for i in 13:
		var t := i / 12.0
		tail.append(Vector2(1.02 * w, 42 * u).bezier_interpolate(Vector2(0.75 * w, 36 * u), Vector2(0.4 * w, 40 * u), Vector2(0.12 * w, 44 * u), t))
	for layer in 3:
		ci.draw_set_transform(pos + (Vector2(3, 6) if layer == 0 else Vector2.ZERO), deg_to_rad(-6.0))
		var back := SHADOW if layer == 0 else MAROON
		if layer < 2:
			ci.draw_colored_polygon(tail, back)
			ci.draw_string_outline(SCRIPT, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(20 * u), back)
			if over != "":
				_spaced(ci, Vector2(14 * u, -106 * u), over, int(40 * u), 14 * u, back, int(12 * u))
		else:
			ci.draw_string(SCRIPT, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, CREAM)
			if over != "":
				_spaced(ci, Vector2(14 * u, -106 * u), over, int(40 * u), 14 * u, CREAM, 0)
	ci.draw_set_transform(Vector2.ZERO)


static func _spaced(ci: CanvasItem, pos: Vector2, s: String, size: int, gap: float, color: Color, outline: int) -> void:
	for ch in s:
		if outline > 0:
			ci.draw_string_outline(VARSITY, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, color)
		else:
			ci.draw_string(VARSITY, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		pos.x += width(ch, size, VARSITY) + gap


## A felt pennant hung by its left edge, `pos` the middle of that edge. A
## chosen one is bigger, trimmed in gold and flutters with `time`. `value` is
## a setting written after the label at `value_x`, with arrows if `choices`.
## `height` is the hoist's; a chosen one stands a fifth taller.
static func pennant(ci: CanvasItem, pos: Vector2, length: float, label: String, color: Color, tilt: float, on: bool, time := 0.0, value := "", value_x := 0.0, choices := false, height := 60.0) -> void:
	var h := height * 1.2 if on else height
	var wave := func(t: float) -> float: return sin(time * 5.0 - t * 5.0) * 7.0 * t * t if on else 0.0
	var shape := func(inset: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var half := h * 0.5 - inset
		var x0 := 14.0 + inset if inset > 0.0 else 0.0
		var x1 := length - inset * 6.0
		for i in 17:
			var t := i / 16.0
			pts.append(Vector2(lerpf(x0, x1, t), -half * (1.0 - t) + wave.call(t)))
		for i in range(15, -1, -1):
			var t := i / 16.0
			pts.append(Vector2(lerpf(x0, x1, t), half * (1.0 - t) + wave.call(t)))
		return pts
	var body: PackedVector2Array = shape.call(0.0)
	var turn := deg_to_rad(tilt)
	ci.draw_set_transform(pos + Vector2(3, 6), turn)
	ci.draw_colored_polygon(body, SHADOW)
	ci.draw_set_transform(pos, turn)
	ci.draw_colored_polygon(body, color)
	if on:
		var trim: PackedVector2Array = shape.call(5.0)
		trim.append(trim[0])
		ci.draw_polyline(trim, GOLD, 2.5, true)
	ci.draw_rect(Rect2(-5, -h * 0.5 - 3, 19, h + 6), CREAM)
	var ink := GOLD if on else CREAM
	var fs := 30 if on else 25
	word(ci, Vector2(30, fs * 0.36), label, fs, ink, VARSITY)
	if value != "":
		word(ci, Vector2(value_x, fs * 0.36), value, fs, ink, VARSITY)
		if on and choices:
			for d in [-1.0, 1.0]:
				var c := Vector2(value_x - 20 if d < 0.0 else value_x + width(value, fs, VARSITY) + 20, 0)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(d * 7, 0), c + Vector2(-d * 5, -8), c + Vector2(-d * 5, 8)]), ink)
	ci.draw_set_transform(Vector2.ZERO)


## Lettering that reads on a felt of any colour: cream, or ink on pale ones.
static func ink_on(felt_color: Color) -> Color:
	return INK if felt_color.get_luminance() > 0.45 else CREAM


## A team's colour as felt dark enough for cream and gold lettering.
static func deep(color: Color) -> Color:
	while color.get_luminance() > 0.38:
		color = color.darkened(0.08)
	return color


## A square felt banner with a cream binding down the left and a stitched edge.
static func banner(ci: CanvasItem, r: Rect2, color: Color) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(4, 7), r.size), SHADOW)
	ci.draw_rect(r, color)
	var s := r.grow_individual(-24, -9, -9, -9)
	var c := [s.position, Vector2(s.end.x, s.position.y), s.end, Vector2(s.position.x, s.end.y)]
	for i in 4:
		ci.draw_dashed_line(c[i], c[(i + 1) % 4], Color(GOLD, 0.75), 2.0, 9.0)
	ci.draw_rect(Rect2(r.position + Vector2(-4, -3), Vector2(18, r.size.y + 6)), CREAM)


## A button picture in the HUD's notation ("A", "hold:A", "S", "RB", "START")
## with its left edge at pos.x, centered on pos.y. Returns the width used.
static func key(ci: CanvasItem, b: String, pos: Vector2, scale := 1.4) -> float:
	var k := b.trim_prefix("hold:")
	var w := 24.0
	match k:
		"RB", "LB", "RT", "LT": w = 30.0
		"START": w = 50.0
		"S+A": w = 48.0
	ci.draw_set_transform(pos, 0.0, Vector2(scale, scale))
	var mid := Vector2(w * 0.5, 0)
	match k:
		"S":
			Hud.stick(ci, mid)
		"S+A":
			Hud.stick(ci, Vector2(12, 0))
			_face(ci, "A", Vector2(36, 0), false)
		"RB", "LB", "RT", "LT":
			Hud.bumper(ci, k, mid)
		"START":
			ci.draw_rect(Rect2(0, -9, w, 18), CREAM)
			ci.draw_string(SMALL, Vector2(0, 5), k, HORIZONTAL_ALIGNMENT_CENTER, w, 13, INK)
		_:
			_face(ci, k, mid, b.begins_with("hold:"))
	ci.draw_set_transform(Vector2.ZERO)
	return w * scale


static func _face(ci: CanvasItem, letter: String, c: Vector2, held: bool) -> void:
	ci.draw_circle(c, 13.5 if held else 12.0, CREAM)
	Hud.face_button(ci, letter, c, held)


## Button picture plus a caption. Returns the x where the next one can go.
static func hint(ci: CanvasItem, pos: Vector2, b: String, caption: String, size := 20, scale := 1.2) -> float:
	var x := pos.x + key(ci, b, pos, scale) + 8.0
	word(ci, Vector2(x, pos.y + size * 0.35), caption, size)
	return x + width(caption, size) + 24.0
