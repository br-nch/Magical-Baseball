class_name MenuStyle
extends RefCounted
## Shared look for the menus and tutorial cards: flat, angular panels in the
## manner of a TV sports graphics package. Everything is drawn from polygons so
## it sits with the faceted look of the 3D world.

const INK := Color(0.05, 0.07, 0.11)
const PANEL := Color(0.05, 0.07, 0.11, 0.88)
const GOLD := Color(0.96, 0.78, 0.26)
const CHALK := Color(0.94, 0.93, 0.88)
const DIM := Color(0.62, 0.64, 0.68)
const MUTED := Color(0.38, 0.40, 0.44)
const ROW := Color(1, 1, 1, 0.06)

static var _fonts := {}


## The default font, heavier and tracked out for headings.
static func font(weight := 0.0, tracking := 0) -> Font:
	var key := "%.2f/%d" % [weight, tracking]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = weight
		f.spacing_glyph = tracking
		_fonts[key] = f
	return _fonts[key]


## A parallelogram leaning right by `slant` pixels over its height.
static func slab(ci: CanvasItem, pos: Vector2, size: Vector2, color: Color, slant := 14.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		pos + Vector2(slant, 0), pos + Vector2(size.x + slant, 0),
		pos + Vector2(size.x, size.y), pos + Vector2(0, size.y)]), color)


static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, color: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if f == null:
		f = font()
	ci.draw_string(f, pos, s, align, width, size, color)


static func text_width(s: String, size: int, f: Font = null) -> float:
	if f == null:
		f = font()
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Wrapped paragraph; returns the height used.
static func para(ci: CanvasItem, pos: Vector2, s: String, size: int, color: Color, width: float, line_gap := 6.0) -> float:
	var f := font()
	ci.draw_multiline_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, color,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	var h := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, width, size).y
	return h + line_gap


## A controller button as a small octagon with its letter, then a caption.
## Returns the x where the next item can go.
static func button(ci: CanvasItem, pos: Vector2, letter: String, caption: String, color := CHALK) -> float:
	var r := 11.0
	var f := font(0.5)
	var lw := text_width(letter, 13, f)
	var right := pos.x + r
	if letter.length() == 1:
		var pts := PackedVector2Array()
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			pts.append(pos + Vector2(cos(a), sin(a)) * r)
		ci.draw_colored_polygon(pts, color)
		ci.draw_string(f, pos + Vector2(-lw * 0.5, 5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	else:
		# wide keys (START) as a small slab
		slab(ci, pos + Vector2(-r, -r), Vector2(lw + 12, r * 2), color, 5)
		ci.draw_string(f, pos + Vector2(-r + 8, 5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		right = pos.x - r + lw + 17
	var cf := font(0.2, 1)
	text(ci, Vector2(right + 7, pos.y + 6), caption, 15, color, cf)
	return right + 7 + text_width(caption, 15, cf) + 26


## A diamond, filled when `on` (same shape as the base diamond on the HUD).
static func pip(ci: CanvasItem, c: Vector2, r: float, on: bool, color := GOLD) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, color if on else Color(1, 1, 1, 0.12))
	pts.append(pts[0])
	ci.draw_polyline(pts, color if on else DIM, 1.5)


static func arrow(ci: CanvasItem, c: Vector2, dir: float, color: Color) -> void:
	var s := 6.0
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(dir * s, 0), c + Vector2(-dir * s, -s), c + Vector2(-dir * s, s)]), color)


## A five-point star; fill is 0 (outline), 0.5 (left half) or 1.
static func star(ci: CanvasItem, c: Vector2, r: float, fill: float, color := GOLD) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.1))
	if fill >= 1.0:
		ci.draw_colored_polygon(pts, color)
	elif fill > 0.0:
		var half := PackedVector2Array([c + Vector2(-r - 1, -r - 1), c + Vector2(0, -r - 1), c + Vector2(0, r + 1), c + Vector2(-r - 1, r + 1)])
		for poly in Geometry2D.intersect_polygons(pts, half):
			ci.draw_colored_polygon(poly, color)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_polyline(outline, Color(color, 0.55), 1.2)


## Five stars for a 0.5-5.0 rating. Returns the width drawn.
static func star_row(ci: CanvasItem, left_center: Vector2, value: float, r := 8.0, color := GOLD) -> float:
	var step := r * 2.3
	for i in 5:
		star(ci, left_center + Vector2(i * step, 0), r, clampf(value - i, 0.0, 1.0), color)
	return step * 5.0
