class_name SandlotPark
extends Stage
## The approved sandlot field from the field pipeline: model, sky and
## collision data (asymmetric fence, tall left wall, flagpole, donut).

const MODEL := "res://assets/models/fields/sandlot.glb"
const DATA := "res://assets/models/fields/sandlot.json"
const SKY := "res://assets/models/fields/sandlot_sky.png"

## The giant donut: ball through the hole flies on, ball off the dough bounces back.
var donut_center := Vector3.ZERO
var donut_radius := 0.0
var donut_tube := 0.0
var donut_axis := Vector3.FORWARD
var donut_hole := 0.0
var donut_bonus := 0
var _spots := {}


func _init() -> void:
	stage_name = "Sandlot"


func build() -> void:
	_load_data()
	_environment()
	var scene: PackedScene = load(MODEL)
	add_child(scene.instantiate())


func _load_data() -> void:
	var f := FileAccess.open(DATA, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	fence_poly = PackedVector2Array()
	for p in d.fence_corners_xz:
		fence_poly.append(Vector2(p[0], p[1]))
	fence_height = float(d.wall_height)
	fence_heights.clear()
	for i in fence_poly.size() - 1:
		fence_heights.append(fence_height)
	var tall: Dictionary = d.get("tall_wall", {})
	if not tall.is_empty():
		for i in range(int(tall.from_corner), int(tall.to_corner)):
			fence_heights[i] = float(tall.height)
	fence_line = fence_poly[0].length()
	fence_center = 0.0
	for p in fence_poly:
		fence_center = maxf(fence_center, p.length())
	var fp: Dictionary = d.get("flagpole", {})
	if not fp.is_empty():
		poles.append({"xz": Vector2(fp.xz[0], fp.xz[1]), "radius": float(fp.radius), "height": float(fp.height)})
	var fb: Dictionary = d.get("foul_boundary", {})
	if not fb.is_empty():
		# fence (left pole to right pole), down the right side, back up the left
		play_area = fence_poly.duplicate()
		for q in fb.right_xz:
			play_area.append(Vector2(q[0], q[1]))
		var left: Array = fb.left_xz.duplicate()
		left.reverse()
		for q in left:
			play_area.append(Vector2(q[0], q[1]))
	var sp: Dictionary = d.get("fielder_spots_xz", {})
	for k in sp.keys():
		_spots[k] = Vector3(sp[k][0], 0, sp[k][1])
	var dn: Dictionary = d.get("donut", {})
	if not dn.is_empty():
		var c: Array = dn.hole_center_xyz
		donut_center = Vector3(c[0], c[1], c[2])
		donut_radius = float(dn.hole_radius) + float(dn.tube_radius)
		donut_tube = float(dn.tube_radius)
		donut_hole = float(dn.hole_radius)
		donut_bonus = int(dn.get("bonus_runs_through_hole", 0))
		donut_axis = Vector3(donut_center.x, 0, donut_center.z).normalized()  # faces home plate


func fielder_spots() -> Dictionary:
	var s := super.fielder_spots()
	for k in _spots.keys():
		s[k] = _spots[k]
	return s


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var tex: Texture2D = load(SKY)
	if tex:
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = tex
		sky.sky_material = pm
	else:
		sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func collide_obstacles(ball: Ball) -> bool:
	var hit := super.collide_obstacles(ball)
	if donut_tube <= 0.0:
		return hit
	# torus test: distance from the ball to the tube's centre circle
	var d := ball.position - donut_center
	var along := d.dot(donut_axis)
	var radial := d - donut_axis * along
	var rl := radial.length()
	if rl < 0.001:
		return hit
	var ring_r := donut_radius  # centre line of the tube
	var q := rl - ring_r
	var dist := sqrt(q * q + along * along)
	var lim := donut_tube + Ball.RADIUS
	if dist < lim:
		var n := (radial / rl * q + donut_axis * along).normalized()
		if ball.vel.dot(n) < 0.0:
			ball.vel = (ball.vel - 2.0 * ball.vel.dot(n) * n) * 0.55
		ball.position += n * (lim - dist + 0.01)
		hit = true
	return hit


## The donut hangs on the fence line, so a homer is decided before the ball
## reaches it: follow the rest of the flight and pay out if it threads the hole.
func home_run_bonus(ball: Ball) -> int:
	if donut_bonus <= 0 or donut_tube <= 0.0:
		return 0
	var dt := 1.0 / 240.0
	# rewind a quarter second: the ball may already be through the plane
	var back := 0.25
	var v := ball.vel + Vector3(0, Ball.GRAVITY * back, 0)
	var p := ball.position - ball.vel * back - Vector3(0, 0.5 * Ball.GRAVITY * back * back, 0)
	var prev_along := (p - donut_center).dot(donut_axis)
	for i in 960:
		v.y -= Ball.GRAVITY * dt
		p += v * dt
		if p.y <= Ball.RADIUS:
			return 0
		var d := p - donut_center
		var along := d.dot(donut_axis)
		var radial := (d - donut_axis * along).length()
		if signf(along) != signf(prev_along):
			return donut_bonus if radial < donut_hole - Ball.RADIUS else 0
		prev_along = along
	return 0
