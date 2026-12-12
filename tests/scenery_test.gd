extends SceneTree
## Headless checks that the sandlot's scenery and terrain are solid.
## godot --headless --fixed-fps 60 -s tests/scenery_test.gd

var park: SandlotPark
var frames := 0
var fails := 0


func _initialize() -> void:
	park = SandlotPark.new()
	root.add_child(park)
	park.build()


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	if not ok:
		fails += 1


## Flies a ball for up to `secs`; returns [ball, wall hits]. Caller frees the ball.
func _fly(from: Vector3, v: Vector3, secs := 4.0) -> Array:
	var b := Ball.new()
	b.launch(from, v)
	var walls := 0
	for i in int(secs * 60):
		var ev := b.step(1.0 / 60.0, park)
		walls += ev.count("wall")
	return [b, walls]


func _physics_process(_dt: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	_run()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
	return true


func _run() -> void:
	_check("scenery collision built", park.has_scenery)
	# a line drive back toward the houses behind home bounces back off them
	var r := _fly(Vector3(0, 2.0, 25.0), Vector3(0, 1.5, 30.0), 3.0)
	var b: Ball = r[0]
	_check("ball bounces off the houses behind home", r[1] > 0 and b.position.z < 47.0, str(b.position))
	b.free()
	# a hard grounder down the third-base line into the hedges doesn't go through
	r = _fly(Vector3(-2, 0.12, -2), Vector3(-30.0, 0.0, -8.0), 4.0)
	b = r[0]
	var inside := Geometry2D.is_point_in_polygon(Vector2(b.position.x, b.position.z), park.play_area)
	_check("grounder stopped by the foul-line boundary", r[1] > 0 and inside, str(b.position))
	b.free()
	# rolling across the infield and outfield touches nothing
	r = _fly(Vector3(0, 0.12, -1), Vector3(0.0, 0.0, -14.0), 4.0)
	b = r[0]
	_check("grounder up the middle hits no scenery", r[1] == 0, str(b.position))
	b.free()
	# a ball dropped on the hilltop rests on the hill
	var top := Vector3(park.hill_center.x, 6.0, park.hill_center.y)
	r = _fly(top, Vector3.ZERO, 4.0)
	b = r[0]
	_check("ball rests on the hill", absf(b.position.y - (park.hill_height + Ball.RADIUS)) < 0.05, str(b.position))
	b.free()
	# a ball rolling up the hill slows more than on the flat
	var start := Vector3(park.hill_center.x, 0, park.hill_center.y) - Vector3(park.hill_out.x, 0, park.hill_out.y) * 14.0
	var dir := Vector3(park.hill_out.x, 0, park.hill_out.y)
	r = _fly(start + Vector3(0, Ball.RADIUS, 0), dir * 7.0, 1.2)
	var uphill: Ball = r[0]
	r = _fly(Vector3(0, Ball.RADIUS, -20), Vector3(0, 0, -7.0), 1.2)
	var flat: Ball = r[0]
	_check("uphill roll is slower", uphill.vel.length() < flat.vel.length() - 0.3, "%.2f vs %.2f" % [uphill.vel.length(), flat.vel.length()])
	uphill.free()
	flat.free()
	# a pop-up landing on a roof bounces off it rather than falling through
	var t0 := Time.get_ticks_usec()
	r = _fly(Vector3(16, 12.0, 48.0), Vector3(0, -2.0, 0.0), 1.3)
	b = r[0]
	_check("ball lands on a roof", r[1] > 0 and b.position.y > 2.0, str(b.position))
	b.free()
	print("180 sweeps: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
