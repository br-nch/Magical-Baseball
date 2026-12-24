class_name FieldArt
extends RefCounted
## The little drawn ballpark the draft and the lineup screen stand players on.

const GRASS := Color(0.27, 0.48, 0.27)
const GRASS_DARK := Color(0.23, 0.42, 0.24)
const DIRT := Color(0.66, 0.42, 0.26)


## `home` is home plate, `k` the scale (base path = 0.33 * k). The foul poles
## stand `half_w` either side of home, and the fence curves out to 0.9 * k in
## dead center.
static func draw(ci: CanvasItem, home: Vector2, k: float, half_w: float) -> void:
	var pole := half_w * sqrt(2.0)
	# the outfield edge, foul pole to foul pole, from home
	var fence := PackedVector2Array()
	for i in 33:
		var a := lerpf(-PI / 4.0, PI / 4.0, i / 32.0)  # 0 = dead center
		fence.append(Vector2.UP.rotated(a) * lerpf(pole, k * 0.9, cos(a * 2.0)))
	# mowing stripes, from the fence in
	for n in range(9, 0, -1):
		var grass := PackedVector2Array([home])
		for v in fence:
			grass.append(home + v * n / 9.0)
		ci.draw_colored_polygon(grass, GRASS if n % 2 else GRASS_DARK)
	# infield dirt arc and the grass square inside it
	var arc := PackedVector2Array([home])
	for i in 25:
		var a := -PI * 0.75 + (PI * 0.5) * i / 24.0
		arc.append(home + Vector2(cos(a), sin(a)) * k * 0.5)
	ci.draw_colored_polygon(arc, DIRT)
	var b := k * 0.33 * 0.7071
	var mid := home + Vector2(0, -b)
	var sq := PackedVector2Array()
	for v in [Vector2(0, b), Vector2(b, 0), Vector2(0, -b), Vector2(-b, 0)]:
		sq.append(mid + v * 0.8)
	ci.draw_colored_polygon(sq, GRASS)
	ci.draw_circle(home + Vector2(0, -b), k * 0.04, DIRT)
	ci.draw_circle(home, k * 0.05, DIRT)
	# foul lines and bases
	for sx in [-1.0, 1.0]:
		ci.draw_line(home, home + Vector2(sx, -1) * half_w, MenuArt.CREAM, 2.0)
	for p in [home + Vector2(b, -b), home + Vector2(0, -2 * b), home + Vector2(-b, -b)]:
		var r := 5.0
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), MenuArt.CREAM)
	ci.draw_colored_polygon(PackedVector2Array([home + Vector2(-5, -5), home + Vector2(5, -5), home + Vector2(5, 1), home + Vector2(0, 5), home + Vector2(-5, 1)]), MenuArt.CREAM)
