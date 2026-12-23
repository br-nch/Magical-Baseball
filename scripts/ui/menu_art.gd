class_name MenuArt
extends RefCounted
## The look of the menus: fat outlined lettering straight over the park, bright
## flat colors, a baseball for a cursor. Keep words few: if a picture or the
## row's own name says it, don't write it again.

const INK := Color(0.09, 0.13, 0.27)
const WHITE := Color(1, 1, 1)
const YELLOW := Color(1.0, 0.83, 0.18)
const PINK := Color(1.0, 0.45, 0.62)
const RED := Color(0.89, 0.24, 0.22)
const BLUE := Color(0.16, 0.45, 0.82)
const BLUE_DARK := Color(0.11, 0.33, 0.66)

const BIG: Font = preload("res://assets/fonts/chango.woff2")        # titles and menu rows
const SMALL: Font = preload("res://assets/fonts/lilita_one.woff2")  # everything else


static func width(s: String, size: int, f: Font = SMALL) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Outlined lettering with a solid drop underneath. `pos` is the left end of
## the baseline. outline 0 = plain text, for use on panels.
static func word(ci: CanvasItem, pos: Vector2, s: String, size: int, color := WHITE, f: Font = SMALL, outline := 0) -> void:
	if outline > 0:
		var drop := Vector2(0, size * 0.09)
		ci.draw_string_outline(f, pos + drop, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
		ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Lettering along a shallow arch, like the name across a jersey. `pos` is the
## left end of the baseline, `rise` how far the middle lifts.
static func arch(ci: CanvasItem, pos: Vector2, s: String, size: int, color: Color, rise: float, outline: int) -> void:
	var total := width(s, size, BIG)
	# every outline first, so no letter's outline covers its neighbour
	for layer in 3:
		var x := 0.0
		for ch in s:
			var w := width(ch, size, BIG)
			var u := (x + w * 0.5) / total * 2.0 - 1.0
			var at := pos + Vector2(x + w * 0.5, -rise * (1.0 - u * u))
			var drop := Vector2(0, size * 0.1) if layer == 0 else Vector2.ZERO
			ci.draw_set_transform(at + drop, atan(4.0 * rise * u / total))
			if layer < 2:
				ci.draw_string_outline(BIG, Vector2(-w * 0.5, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
			else:
				ci.draw_string(BIG, Vector2(-w * 0.5, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
			x += w
	ci.draw_set_transform(Vector2.ZERO)


## A baseball, turned by `spin` radians.
static func ball(ci: CanvasItem, c: Vector2, r: float, spin := 0.0) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.18), r * 1.2, INK)
	ci.draw_circle(c, r * 1.2, INK)
	ci.draw_circle(c, r, WHITE)
	for side in 2:
		var a: float = spin + PI * side
		ci.draw_arc(c + Vector2(cos(a), sin(a)) * r * 1.35, r * 0.92, a + PI - 0.75, a + PI + 0.75, 12, RED, r * 0.13)


static func arrow(ci: CanvasItem, c: Vector2, dir: float, r: float, color: Color) -> void:
	for k in 2:
		var q := r * (1.7 if k == 0 else 1.0)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(dir * q, 0), c + Vector2(-dir * q * 0.8, -q), c + Vector2(-dir * q * 0.8, q)]), INK if k == 0 else color)


## A fat rounded card with a white edge.
static func card(ci: CanvasItem, r: Rect2, color := BLUE, radius := 22, edge := 5) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(edge)
	sb.border_color = WHITE
	sb.shadow_color = INK
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 5)
	ci.draw_style_box(sb, r)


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
			ci.draw_rect(Rect2(0, -9, w, 18), WHITE)
			ci.draw_string(SMALL, Vector2(0, 5), k, HORIZONTAL_ALIGNMENT_CENTER, w, 13, INK)
		_:
			_face(ci, k, mid, b.begins_with("hold:"))
	ci.draw_set_transform(Vector2.ZERO)
	return w * scale


static func _face(ci: CanvasItem, letter: String, c: Vector2, held: bool) -> void:
	ci.draw_circle(c, 13.5 if held else 12.0, WHITE)
	Hud.face_button(ci, letter, c, held)


## Button picture plus a caption. Returns the x where the next one can go.
static func hint(ci: CanvasItem, pos: Vector2, b: String, caption: String, size := 20, scale := 1.2) -> float:
	var x := pos.x + key(ci, b, pos, scale) + 8.0
	word(ci, Vector2(x, pos.y + size * 0.35), caption, size)
	return x + width(caption, size) + 24.0
