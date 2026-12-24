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
## Game-side share of the art spots where outfielders stand. The art file places
## them for looks. In the small park (40/58/50 m) they play back at about 80% of
## the fence (CF ~47 m) and run a touch faster than the infielders
## (outfield_range). 40 three-inning bot games: BABIP .35, 2.3 HR, 3.8 runs a game.
## The json may override either.
var outfield_depth := 1.05
## The rise in right-center (h = height * (1 - d*d)^2 inside an ellipse).
var hill_height := 0.0
var hill_center := Vector2.ZERO
var hill_out := Vector2.UP      # unit (x, z) pointing away from home
var hill_half_width := 1.0
var hill_toward_home := 1.0
var hill_away := 1.0

## Field model materials that are ground, painted lines or handled analytically
## (donut); everything else in the model is solid.
const NO_COLLISION_MATERIALS := ["grass", "grass_b", "dirt", "rough", "track", "asphalt", "chalk", "dough", "frosting"]
## What the ball sounds like off each material; the rest are wood (Stage.touched).
const METAL := ["car", "car_blue", "car_tan", "chain", "glass", "rust", "steel", "tin_roof", "tire"]
const LEAVES := ["leaf", "leaf_b", "flag_cloth", "flag_faded"]
const NO_COLLISION_NODES := ["left_wall", "base", "home_plate", "rubber"]


func _init() -> void:
	stage_name = "Sandlot"


func build() -> void:
	_load_data()
	_environment()
	var scene: PackedScene = load(MODEL)
	var model := scene.instantiate()
	add_child(model)
	_build_scenery_collision(model)


func _load_data() -> void:
	var f := FileAccess.open(DATA, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	fence_poly = PackedVector2Array()
	for p in d.fence_corners_xz:
		fence_poly.append(Vector2(p[0], p[1]))
	fence_height = float(d.wall_height)
	# diamond size, when the field data gives it (else the 66 ft sandlot default)
	base_dist = float(d.get("base_distance", base_dist))
	mound_dist = float(d.get("mound_distance", mound_dist))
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
	var hl: Dictionary = d.get("hill", {})
	if not hl.is_empty() and float(hl.get("height", 0.0)) > 0.0:
		hill_height = float(hl.height)
		hill_center = Vector2(hl.center_xz[0], hl.center_xz[1])
		hill_out = hill_center.normalized()
		hill_half_width = float(hl.half_width)
		hill_toward_home = float(hl.toward_home)
		hill_away = float(hl.away)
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
	outfield_range = 1.1
	outfield_depth = float(d.get("outfield_depth", outfield_depth))
	outfield_range = float(d.get("outfield_range", outfield_range))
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
	for k in ["LF", "CF", "RF"]:
		s[k] = s[k] * outfield_depth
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


## The tall wall in left is corrugated tin, the rest is planks.
func fence_is_at(p: Vector3) -> StringName:
	return &"tin" if fence_height_at(p) > fence_height + 0.01 else &"wood"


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
		touched = &"donut"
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


func ground_height(x: float, z: float) -> float:
	if hill_height <= 0.0:
		return 0.0
	var rel := Vector2(x, z) - hill_center
	var out := rel.dot(hill_out)
	var across := rel.dot(Vector2(-hill_out.y, hill_out.x))
	var d := Vector2(across / hill_half_width, out / (hill_away if out > 0.0 else hill_toward_home)).length()
	if d >= 1.0:
		return 0.0
	var k := 1.0 - d * d
	return hill_height * k * k


## Collision from the field model itself, so stands, hedges, yard fences, cars,
## houses and trees all stop the ball. Skips the ground (terrain is analytic),
## painted lines, the donut, and the outfield wall, which ball.gd handles
## exactly (home runs, ground rule doubles).
func _build_scenery_collision(model: Node) -> void:
	var faces := {}   # what it's made of -> triangles
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var nm := String(mi.name)
		var skip := false
		for k in NO_COLLISION_NODES:
			if nm.begins_with(k):
				skip = true
		var mat := nm.trim_prefix("scenery_").rstrip("0123456789._")
		if skip or NO_COLLISION_MATERIALS.has(mat):
			continue
		var what := &"metal" if mat in METAL else (&"leaves" if mat in LEAVES else &"wood")
		var solid: PackedVector3Array = faces.get(what, PackedVector3Array())
		# model space -> stage space (works before the stage is in the tree)
		var xf := Transform3D()
		var up: Node = mi
		while up != null and up != self:
			if up is Node3D:
				xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var tri := mi.mesh.get_faces()
		for i in range(0, tri.size(), 3):
			var a := xf * tri[i]
			var b := xf * tri[i + 1]
			var c := xf * tri[i + 2]
			if maxf(a.y, maxf(b.y, c.y)) < 0.2:
				continue  # decals lying on the ground
			if _is_outfield_wall((a + b + c) / 3.0):
				continue
			solid.append(a)
			solid.append(b)
			solid.append(c)
		faces[what] = solid
	for what: StringName in faces:
		add_scenery_collision(faces[what], what)


func _is_outfield_wall(p: Vector3) -> bool:
	if -p.z <= 0.0:
		return false
	var r := Vector2(p.x, p.z).length()
	return absf(r - fence_distance_at(p)) < 1.3 and p.y < fence_height_at(p) + 0.6
