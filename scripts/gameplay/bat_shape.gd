class_name BatShape
extends RefCounted
## The part of the plate a bat covers, seen from behind the batter and centred
## on its sweet spot. ROUND is the plain circle every ordinary bat uses. STAR is
## Tratchuar's wand: a big star, then a thin handle back to his hands. The star
## covers about as much as the circle would, so his Contact stat still means
## the same; the handle is extra, and only good for weak hits.
##
## `reach` is the radius the circle would have (metres). The star and the
## handle's thickness scale with it; the handle's length is the wand's own.
## `side` is where the hands are: -1 = left of the plate (a righty), 1 = right.

## The wand is swung on a slant, hands above the star, and the shape leans with
## it (`tilt`, radians). A bunt holds it level: tilt 0.

enum Kind { ROUND, STAR }

const STAR_TIP := 1.4        # star points, in reaches (one points straight away from the hands)
const STAR_NOTCH := 0.8      # between the points
const HANDLE_HALF := 0.2     # half the handle's thickness, in reaches
const HANDLE_END := 0.55     # metres from the star's middle to the hands
const SWING_TILT := deg_to_rad(26.0)   # how far BatterAnimator's swing slants him at contact
const POINT := TAU / 5.0


## Where a ball meets the bat. off = ball relative to the sweet spot (metres).
##   hit     touches the bat at all
##   dist    0 at the sweet spot, `reach` at the edge
##   at      `off` stretched so the bat's edge is `reach` away in every direction
##   handle  off the handle rather than the star
##   back    metres from the sweet spot toward the hands (handle only)
static func meet(kind: Kind, off: Vector2, reach: float, side: float, tilt := SWING_TILT) -> Dictionary:
	if kind == Kind.ROUND:
		return {"hit": off.length() <= reach, "dist": off.length(), "at": off, "handle": false, "back": 0.0}
	var on := off.rotated(-side * tilt)   # along and across the wand
	var dist := off.length() / _star_edge(on, side)
	if dist <= reach:
		return {"hit": true, "dist": dist, "at": off.normalized() * dist, "handle": false, "back": 0.0}
	var back := on.x * side
	if back > 0.0 and back <= HANDLE_END and absf(on.y) <= HANDLE_HALF * reach:
		return {"hit": true, "dist": absf(on.y) / HANDLE_HALF, "at": Vector2(side * reach, on.y), "handle": true, "back": back}
	return {"hit": false, "dist": dist, "at": off, "handle": false, "back": 0.0}


## How far the star's edge is in this direction, in reaches.
static func _star_edge(dir: Vector2, side: float) -> float:
	var a := absf(wrapf(Vector2(-dir.x * side, dir.y).angle(), -POINT * 0.5, POINT * 0.5))
	var notch := Vector2.from_angle(POINT * 0.5) * STAR_NOTCH
	return STAR_TIP * notch.y / (cos(a) * notch.y + sin(a) * (STAR_TIP - notch.x))


static func star_points(reach: float, side: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var p := Vector2.from_angle(i * POINT * 0.5) * reach * (STAR_NOTCH if i % 2 else STAR_TIP)
		pts.append(Vector2(-p.x * side, p.y))
	return pts


## The whole wand's edge: the star, with the handle coming out of the notch
## that faces the hands.
static func outline(reach: float, side: float) -> PackedVector2Array:
	var pts := star_points(reach, side)
	var h := HANDLE_HALF * reach
	# where the handle's edge runs into the star, on the notch's upper side
	var n := Vector2(absf(pts[5].x), 0.0)
	var up := Vector2(absf(pts[4].x), absf(pts[4].y))
	var x := lerpf(n.x, up.x, h / up.y)
	var out := pts.slice(0, 5)
	out.append_array([Vector2(x * side, h), Vector2(HANDLE_END * side, h),
			Vector2(HANDLE_END * side, -h), Vector2(x * side, -h)])
	out.append_array(pts.slice(6))
	return out


## Line just inside a closed outline: solid, or with a dash every `dash` metres
## and the corners always filled in.
static func line_mesh(pts: PackedVector2Array, thickness: float, dash := 0.0) -> ArrayMesh:
	var n := pts.size()
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(pts) else -1.0
	var inner := PackedVector2Array()
	for i in n:
		var a := (pts[i] - pts[i - 1]).normalized().orthogonal() * turn
		var b := (pts[(i + 1) % n] - pts[i]).normalized().orthogonal() * turn
		inner.append(pts[i] - (a + b) / (1.0 + a.dot(b)) * thickness)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var j := (i + 1) % n
		var count := maxi(1, roundi(pts[i].distance_to(pts[j]) / dash)) if dash > 0.0 else 1
		var parts: Array[Vector2] = [Vector2(0.0, 0.28), Vector2(0.72, 1.0)]
		if dash <= 0.0:
			parts = [Vector2(0.0, 1.0)]
		var inward := (pts[j] - pts[i]).normalized().orthogonal() * -turn * thickness
		for d in count:
			for part in parts:
				var t0 := (d + part.x) / count
				var t1 := (d + part.y) / count
				var o0 := pts[i].lerp(pts[j], t0)
				var o1 := pts[i].lerp(pts[j], t1)
				# square ends, mitred at the corners
				var i0 := inner[i] if t0 <= 0.0 else o0 + inward
				var i1 := inner[j] if t1 >= 1.0 else o1 + inward
				for v: Vector2 in [o0, i0, o1, o1, i0, i1]:
					st.add_vertex(Vector3(v.x, v.y, 0.0))
	return st.commit()


## A filled star.
static func star_mesh(reach: float, side: float) -> ArrayMesh:
	var pts := star_points(reach, side)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		st.add_vertex(Vector3.ZERO)
		for v: Vector2 in [pts[i], pts[(i + 1) % pts.size()]]:
			st.add_vertex(Vector3(v.x, v.y, 0.0))
	return st.commit()
