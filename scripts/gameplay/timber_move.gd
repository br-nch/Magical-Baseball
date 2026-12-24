class_name TimberMove
extends DiveMove
## Stilts can't bend, so he can't dive. The dive button tips him over like a
## felled tree: his feet stay put, he comes down full length along the ground
## and covers all of it. It is the only way he gets to a ball on the ground.
## It starts slowly, and getting back up onto the stilts takes a long time.


func _init() -> void:
	burst = 0.0
	fall = 0.4
	get_up = 0.9
	catch_time = 0.85
	total_time = 1.9
	ahead = 1.9
	glove = 0.1
	hop = 0.0
	tilt = 1.48
	lead_min = 0.3
	lead_max = 0.7
	auto = false


func speed(_f: Fielder, _t: float) -> float:
	return 0.0


## He goes over slowly, then all at once.
func fall_curve(k: float) -> float:
	return k * k


## The middle of him, not the glove at the end: with his long reach the circle
## covers him from the shins to past his head.
func catch_center(f: Fielder, t: float, _ball_pos: Vector3) -> Vector3:
	return f.position + f.dive_dir * ahead * fall_curve(clampf(t / fall, 0.0, 1.0))


func catch_floor(floor: float, t: float) -> float:
	return lerpf(floor, DOWN_TO, fall_curve(clampf(t / fall, 0.0, 1.0)))


## His feet don't move, so running range doesn't count.
func covers(dist: float, _t: float, r: float, _run: float) -> bool:
	return absf(dist - ahead) < r


func glove_target(f: Fielder) -> Vector3:
	var p := f.figure.proportions()
	return f.position + f.dive_dir * (p.shoulder + p.arm * 0.95) + Vector3.UP * 0.3
