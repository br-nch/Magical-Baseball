extends SceneTree
## Headless check that a homer through the sandlot donut hole pays the bonus.
## godot --headless -s tests/donut_bonus_test.gd

func _shoot(park: SandlotPark, target: Vector3, hang: float) -> String:
	var ball := Ball.new()
	var from := Vector3(0, 1.0, -0.5)
	var v := (target - from) / hang
	v.y += 0.5 * Ball.GRAVITY * hang
	ball.launch(from, v)
	for i in 600:
		var ev := ball.step(1.0 / 60.0, park)
		if "over_fence" in ev:
			var b := park.home_run_bonus(ball)
			ball.free()
			return "HR bonus=%d" % b
		if "wall" in ev:
			ball.free()
			return "wall"
	ball.free()
	return "in park"


func _init() -> void:
	var park := SandlotPark.new()
	park._load_data()
	var c := park.donut_center
	var right := park.donut_axis.cross(Vector3.UP).normalized()
	var fails := 0
	var cases := [
		["dead center", c, 1],
		["inside edge", c + right * 1.4, 1],
		["off the dough", c + right * 2.6, -1],
		["over the top", c + Vector3(0, 6.5, 0), 0],
	]
	for hang in [2.4, 3.0, 3.6]:
		for k in cases:
			var r := _shoot(park, k[1], hang)
			var want: int = k[2]
			var ok := (r == "HR bonus=1") if want == 1 else ((r == "wall") if want == -1 else (r == "HR bonus=0"))
			if not ok:
				fails += 1
			print("%s hang=%.1f -> %s %s" % [k[0], hang, r, "ok" if ok else "FAIL"])
	park.free()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
