class_name Stage
extends Node3D
## Base class for a ballpark. Gameplay only asks a stage for geometry
## (bases, fence, fair/foul), so crazy stages can override any of it.
## World space: home at origin, outfield toward -Z, first base on +X, 1 unit = 1 m.

var stage_name := "Stage"
var base_dist := 20.0    # home to first, metres (MLB 27.43)
var mound_dist := 13.5   # front of the rubber to home, metres (MLB 18.44)
## The size the game was tuned at. Distances that scale with the field are
## written against these, so a bigger diamond needs no code changes.
const REF_BASE_DIST := 20.0
const REF_MOUND_DIST := 13.5
var fence_line := 48.0
var fence_center := 58.0
var fence_height := 3.0
var backstop_z := 9.0
var scoreboard: Label3D
## Outfield fence as a polyline in (x, z), left-field pole to right-field pole.
## Empty = the smooth default curve from fence_line / fence_center.
var fence_poly := PackedVector2Array()
var fence_heights: Array[float] = []   # one per segment; empty = fence_height
## In-play cylinders: [{"xz": Vector2, "radius": float, "height": float}]
var poles: Array = []


func build() -> void:
	pass


## 0 = home, 1 = first, 2 = second, 3 = third, 4 = home again (scoring)
func base_position(i: int) -> Vector3:
	var d := base_dist * 0.70710678
	match i % 4:
		1: return Vector3(d, 0, -d)
		2: return Vector3(0, 0, -2.0 * d)
		3: return Vector3(-d, 0, -d)
	return Vector3.ZERO


func mound_position() -> Vector3:
	return Vector3(0, 0, -mound_dist)


func is_fair(p: Vector3) -> bool:
	return -p.z >= absf(p.x) - 0.05


## Fence distance for a horizontal direction (angle 0 = straight to center).
func fence_distance(angle: float) -> float:
	var a := clampf(angle, -PI / 4.0, PI / 4.0)
	if fence_poly.is_empty():
		return fence_line + (fence_center - fence_line) * cos(2.0 * a)
	var hit := _fence_ray(a)
	return hit[0]


func fence_distance_at(p: Vector3) -> float:
	return fence_distance(atan2(p.x, -p.z))


func fence_height_at(p: Vector3) -> float:
	if fence_poly.is_empty() or fence_heights.is_empty():
		return fence_height
	var seg: int = _fence_ray(clampf(atan2(p.x, -p.z), -PI / 4.0, PI / 4.0))[1]
	return fence_heights[seg] if seg >= 0 else fence_height


## Unit normal of the fence at this direction, pointing out of the park (x, z).
func fence_normal_at(p: Vector3) -> Vector2:
	var flat := Vector2(p.x, p.z)
	if fence_poly.is_empty():
		return flat.normalized()
	var seg: int = _fence_ray(clampf(atan2(p.x, -p.z), -PI / 4.0, PI / 4.0))[1]
	if seg < 0:
		return flat.normalized()
	var d := fence_poly[seg + 1] - fence_poly[seg]
	var n := Vector2(d.y, -d.x).normalized()
	return n if n.dot(flat) > 0.0 else -n


## [distance, segment index] where a ray from home at this angle meets the fence.
func _fence_ray(angle: float) -> Array:
	var dir := Vector2(sin(angle), -cos(angle))
	for i in fence_poly.size() - 1:
		var a := fence_poly[i]
		var b := fence_poly[i + 1]
		var e := b - a
		var den := dir.x * e.y - dir.y * e.x
		if absf(den) < 1e-6:
			continue
		var t := (a.x * e.y - a.y * e.x) / den
		var s := (a.x * dir.y - a.y * dir.x) / den
		if t > 0.0 and s >= -0.001 and s <= 1.001:
			return [t, i]
	return [fence_line, -1]


## What the ball last bounced off in collide_obstacles() or collide_scenery():
## metal, wood, leaves or donut. Only for the sound of it.
var touched := &"metal"


## What the outfield wall is made of at p: wood or tin.
func fence_is_at(_p: Vector3) -> StringName:
	return &"wood"


## Bounce a ball off in-play obstacles. Returns true on a hit.
func collide_obstacles(ball: Ball) -> bool:
	var hit := false
	for pole in poles:
		var c: Vector2 = pole.xz
		var d := Vector2(ball.position.x, ball.position.z) - c
		var r: float = pole.radius + Ball.RADIUS
		if d.length() < r and ball.position.y < float(pole.height):
			var n := d.normalized()
			var vh := Vector2(ball.vel.x, ball.vel.z)
			if vh.dot(n) < 0.0:
				vh = (vh - 2.0 * vh.dot(n) * n) * 0.5
				ball.vel.x = vh.x
				ball.vel.z = vh.y
			var out := c + n * (r + 0.01)
			ball.position.x = out.x
			ball.position.z = out.y
			touched = &"metal"
			hit = true
	return hit


## True when the park's scenery has real collision (see collide_scenery).
var has_scenery := false
const SCENERY_LAYER := 1 << 9
var _scenery_query: PhysicsShapeQueryParameters3D


## Outfield grass is thick: a rolling ball dies faster out there, so fewer
## balls skip through the gaps for extra bases.
const INFIELD_ROLL_FRICTION := 3.4
var outfield_roll_friction := 5.5
## Outfielder speed for this park, so a bigger outfield can still be covered.
var outfield_range := 1.0
## Ratio of this diamond to the one the game was tuned on.
func field_scale() -> float:
	return base_dist / REF_BASE_DIST


## Edge of the infield (metres from home): past here a batted ball is in the outfield.
func infield_depth() -> float:
	return base_dist * 1.05


## Where the outfield grass gets thick (metres from home).
func outfield_grass_from() -> float:
	return base_dist * 1.4


## How quickly a rolling ball slows (m/s^2) at (x, z).
func roll_friction(x: float, z: float) -> float:
	if Vector2(x, z).length() < outfield_grass_from():
		return INFIELD_ROLL_FRICTION
	return outfield_roll_friction


## Terrain height at (x, z). Flat unless a park overrides it.
func ground_height(_x: float, _z: float) -> float:
	return 0.0


## The pitcher's mound, for players and the ball alike: a flat top
## out to mound_flat metres from the rubber, sloping to the field at mound_edge.
var mound_top := 0.26
var mound_flat := 1.2
var mound_edge := 2.75


func mound_height(x: float, z: float) -> float:
	var d := Vector2(x, z).distance_to(Vector2(mound_position().x, mound_position().z))
	if d >= mound_edge:
		return 0.0
	if d <= mound_flat:
		return mound_top
	return mound_top * (mound_edge - d) / (mound_edge - mound_flat)


## The surface players stand on and the ball bounces and rolls on: the
## terrain plus the mound.
func stand_height(x: float, z: float) -> float:
	return ground_height(x, z) + mound_height(x, z)


## Slope of that surface: (dh/dx, dh/dz).
func ground_gradient(x: float, z: float) -> Vector2:
	var e := 0.05
	return Vector2(stand_height(x + e, z) - stand_height(x - e, z),
		stand_height(x, z + e) - stand_height(x, z - e)) / (2.0 * e)


func ground_normal(x: float, z: float) -> Vector3:
	var g := ground_gradient(x, z)
	return Vector3(-g.x, 1.0, -g.y).normalized()


## Turns the given triangles (world space, 3 vertices each) into one static
## collision body that collide_scenery() sweeps the ball against. `what` they
## are made of ends up in `touched`.
func add_scenery_collision(faces: PackedVector3Array, what := &"wood") -> void:
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "SceneryCollision_" + what
	body.set_meta("what", what)
	body.collision_layer = SCENERY_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	if has_scenery:
		return
	has_scenery = true
	var sphere := SphereShape3D.new()
	sphere.radius = Ball.RADIUS
	_scenery_query = PhysicsShapeQueryParameters3D.new()
	_scenery_query.shape = sphere
	_scenery_query.collision_mask = SCENERY_LAYER


## Sweeps the ball from `from` to where it is now against the scenery and
## bounces it off the first thing it hits. True on a hit.
func collide_scenery(ball: Ball, from: Vector3) -> bool:
	if not has_scenery or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var motion := ball.position - from
	_scenery_query.transform = Transform3D(Basis(), from)
	_scenery_query.motion = motion
	var r := space.cast_motion(_scenery_query)
	if r.is_empty() or r[1] >= 1.0:
		return false
	_scenery_query.motion = Vector3.ZERO
	_scenery_query.transform = Transform3D(Basis(), from + motion * r[1])
	var info := space.get_rest_info(_scenery_query)
	if info.is_empty():
		return false
	var n: Vector3 = info.normal
	ball.position = from + motion * r[0] + n * 0.01
	ball.bounce(n)
	touched = instance_from_id(info.collider_id).get_meta("what")
	return true


## Where players are allowed to stand (x, z), or empty for anywhere.
var play_area := PackedVector2Array()


## Keeps a fielder inside the park's play area (a little in from its edge).
## Pushes him straight off the edge, so he can still run along it.
func clamp_in_play(p: Vector3) -> Vector3:
	if play_area.size() < 3:
		return p
	var inset := 0.6
	var q := Vector2(p.x, p.z)
	var moved := false
	for pass_n in 8:   # in a corner, clearing one edge can bring him too near the next
		var best := q
		var best_d := INF
		var edge := Vector2.ZERO
		for i in play_area.size():
			var a := play_area[i]
			var b := play_area[(i + 1) % play_area.size()]
			var c := Geometry2D.get_closest_point_to_segment(q, a, b)
			var d := q.distance_to(c)
			if d < best_d:
				best_d = d
				best = c
				edge = b - a
		var inside := Geometry2D.is_point_in_polygon(q, play_area)
		if inside and best_d >= inset - 0.001:
			break
		var inward := (q - best) if inside else (best - q)
		if best_d < 0.001:   # right on the edge: square to it, on home plate's side
			inward = edge.orthogonal()
			if inward.dot(Vector2(0, -20) - best) < 0.0:
				inward = -inward
		q = best + inward.normalized() * inset
		moved = true
	return Vector3(q.x, p.y, q.y) if moved else p


## Extra runs a home run earns on its way out (e.g. through the sandlot donut).
func home_run_bonus(_ball: Ball) -> int:
	return 0


func fielder_spots() -> Dictionary:
	var b1 := base_position(1)
	var b2 := base_position(2)
	var b3 := base_position(3)
	return {
		"P": mound_position(),
		"C": Vector3(0, 0, 1.3),
		"1B": b1 + Vector3(-1.0, 0, -3.0),
		"2B": (b1 + b2) * 0.5 + Vector3(-1.5, 0, -3.5),
		"SS": (b3 + b2) * 0.5 + Vector3(1.5, 0, -3.5),
		"3B": b3 + Vector3(1.0, 0, -3.0),
		"LF": _outfield_spot(-26.0),
		"CF": _outfield_spot(0.0),
		"RF": _outfield_spot(26.0),
	}


func _outfield_spot(angle_deg: float) -> Vector3:
	var a := deg_to_rad(angle_deg)
	var r := fence_distance(a) * 0.86
	return Vector3(sin(a) * r, 0, -cos(a) * r)


func set_scoreboard(text: String) -> void:
	if scoreboard:
		scoreboard.text = text
