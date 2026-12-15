class_name ClassicPark
extends Stage
## The plain starter ballpark, built entirely in code from primitives.

const WALL_COLOR := Color(0.12, 0.36, 0.22)
const WALL_TRIM := Color(0.98, 0.82, 0.18)
const STAND_COLOR := Color(0.62, 0.64, 0.7)
const DIRT := Color(0.72, 0.49, 0.31)

var _crowd_xforms: Array[Transform3D] = []
var _crowd_colors: Array[Color] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	stage_name = "Classic Park"
	# the cylinder mound below: 0.2 tall, centred on the ground
	mound_top = 0.1
	mound_flat = 1.6
	mound_edge = 2.4


func build() -> void:
	_rng.seed = 1234
	_environment()
	_ground()
	_diamond_props()
	_fence_and_stands()
	_scoreboard()
	_scenery()
	_build_crowd()


static func mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _mesh(mesh: Mesh, pos: Vector3, c: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, c: Color, rot_y := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, pos, c, Vector3(0, rot_y, 0))


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.28, 0.5, 0.86)
	sm.sky_horizon_color = Color(0.72, 0.84, 0.95)
	sm.ground_horizon_color = Color(0.72, 0.84, 0.95)
	sm.ground_bottom_color = Color(0.3, 0.42, 0.3)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.85, 0.95)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/field_ground.gdshader")
	sm.set_shader_parameter("base_dist", base_dist)
	sm.set_shader_parameter("mound_dist", mound_dist)
	sm.set_shader_parameter("fence_line", fence_line)
	sm.set_shader_parameter("fence_center", fence_center)
	mi.material_override = sm
	add_child(mi)


func _diamond_props() -> void:
	# mound
	var mound := CylinderMesh.new()
	mound.top_radius = 1.6
	mound.bottom_radius = 2.4
	mound.height = 0.2
	mound.radial_segments = 16
	_mesh(mound, mound_position() + Vector3(0, 0.0, 0), DIRT)
	_box(Vector3(0.6, 0.04, 0.15), mound_position() + Vector3(0, 0.11, 0), Color.WHITE)
	# bases
	for i in [1, 2, 3]:
		_box(Vector3(0.38, 0.08, 0.38), base_position(i) + Vector3(0, 0.04, 0), Color(0.98, 0.98, 0.96), PI / 4.0)
	# home plate (pentagon from a prism + box)
	# game-sized like the sandlot's, to match the zone (ModelDB.GAME_PLATE_WIDTH)
	_box(Vector3(0.6, 0.03, 0.3), Vector3(0, 0.015, -0.15), Color(0.98, 0.98, 0.96))
	var tri := PrismMesh.new()
	tri.size = Vector3(0.6, 0.3, 0.03)
	var t := _mesh(tri, Vector3(0, 0.015, 0.147), Color(0.98, 0.98, 0.96), Vector3(-PI / 2.0, 0, 0))
	t.rotation = Vector3(PI / 2.0, 0, 0)


func _fence_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var a := -50.0
	while a <= 50.01:
		var r := fence_distance(deg_to_rad(a))
		pts.append(Vector3(sin(deg_to_rad(a)) * r, 0, -cos(deg_to_rad(a)) * r))
		a += 2.5
	return pts


func _wall_segment(a: Vector3, b: Vector3, h: float, c: Color, trim := true) -> void:
	var mid := (a + b) * 0.5
	var dir := b - a
	var len := dir.length()
	var yaw := atan2(dir.x, dir.z)
	_box(Vector3(0.4, h, len + 0.05), mid + Vector3(0, h * 0.5, 0), c, yaw)
	if trim:
		_box(Vector3(0.45, 0.15, len + 0.05), mid + Vector3(0, h + 0.07, 0), WALL_TRIM, yaw)


func _stands_segment(a: Vector3, b: Vector3, outward: Vector3, rows: int, base_h: float) -> void:
	var dir := b - a
	var len := dir.length()
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5
	for row in rows:
		var off := outward * (1.5 + row * 1.5)
		var h := base_h + row * 1.0
		_box(Vector3(1.5, h, len + 0.6 + row * 0.3), mid + off + Vector3(0, h * 0.5, 0), STAND_COLOR.darkened(0.05 * (row % 2)), yaw)
		var n := int(len / 0.75)
		for i in n:
			if _rng.randf() < 0.18:
				continue
			var p := a.lerp(b, (i + 0.5) / n) + off + Vector3(0, h + 0.35, 0)
			var xf := Transform3D(Basis(Vector3.UP, yaw + _rng.randf_range(-0.2, 0.2)), p)
			_crowd_xforms.append(xf)
			_crowd_colors.append(Color.from_hsv(_rng.randf(), _rng.randf_range(0.4, 0.9), _rng.randf_range(0.5, 1.0)))


func _fence_and_stands() -> void:
	var pts := _fence_points()
	for i in pts.size() - 1:
		_wall_segment(pts[i], pts[i + 1], fence_height, WALL_COLOR)
		var mid := (pts[i] + pts[i + 1]) * 0.5
		var outward := Vector3(mid.x, 0, mid.z).normalized()
		_stands_segment(pts[i], pts[i + 1], outward, 6, fence_height + 0.5)
	# side walls and backstop
	var right_end := pts[pts.size() - 1]
	var left_end := pts[0]
	var side := [left_end, Vector3(-11, 0, 6), Vector3(-4.5, 0, backstop_z), Vector3(4.5, 0, backstop_z), Vector3(11, 0, 6), right_end]
	for i in side.size() - 1:
		var a: Vector3 = side[i]
		var b: Vector3 = side[i + 1]
		var h := 4.0 if absf(a.x) < 5 and absf(b.x) < 5 else 1.3
		_wall_segment(a, b, h, Color(0.2, 0.25, 0.32), false)
		var mid := (a + b) * 0.5
		var seg := b - a
		var outward := Vector3(seg.z, 0, -seg.x).normalized()
		if outward.dot(mid - Vector3(0, 0, -15)) < 0:
			outward = -outward
		if absf(a.x) < 5 and absf(b.x) < 5:
			_stands_segment(a, b, outward, 5, 4.5)
		else:
			_stands_segment(a + outward * 4.0, b + outward * 4.0, outward, 3, 1.4)
	# foul poles
	for s in [-1.0, 1.0]:
		var ang: float = s * PI / 4.0
		var r := fence_distance(ang)
		var pole := CylinderMesh.new()
		pole.top_radius = 0.15
		pole.bottom_radius = 0.15
		pole.height = 14.0
		pole.radial_segments = 6
		_mesh(pole, Vector3(sin(ang) * r, 7.0, -cos(ang) * r), WALL_TRIM)


func _scoreboard() -> void:
	var z := -fence_center - 13.0
	_box(Vector3(20, 9, 1), Vector3(0, 13, z), Color(0.1, 0.12, 0.14))
	_box(Vector3(1, 9, 1), Vector3(-6, 4.5, z), Color(0.3, 0.3, 0.32))
	_box(Vector3(1, 9, 1), Vector3(6, 4.5, z), Color(0.3, 0.3, 0.32))
	scoreboard = Label3D.new()
	scoreboard.font_size = 160
	scoreboard.pixel_size = 0.012
	scoreboard.outline_size = 24
	scoreboard.modulate = Color(1.0, 0.9, 0.35)
	scoreboard.position = Vector3(0, 13, z + 0.6)
	scoreboard.text = "MAGICAL BASEBALL"
	add_child(scoreboard)


func _scenery() -> void:
	for i in 14:
		var ang := deg_to_rad(-110 + i * 17.0 + _rng.randf_range(-5, 5))
		var r := _rng.randf_range(115, 150)
		var hill := SphereMesh.new()
		hill.radius = _rng.randf_range(18, 32)
		hill.height = hill.radius * 0.9
		hill.radial_segments = 12
		hill.rings = 6
		_mesh(hill, Vector3(sin(ang) * r, -4, -cos(ang) * r), Color(0.3, 0.5, 0.28).lightened(_rng.randf_range(0, 0.15)))
	for i in 40:
		var ang := deg_to_rad(_rng.randf_range(-100, 100))
		var r := _rng.randf_range(85, 110)
		var p := Vector3(sin(ang) * r, 0, -cos(ang) * r)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.3
		trunk.bottom_radius = 0.4
		trunk.height = 3
		trunk.radial_segments = 5
		_mesh(trunk, p + Vector3(0, 1.5, 0), Color(0.42, 0.28, 0.16))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = _rng.randf_range(2.2, 3.5)
		cone.height = _rng.randf_range(6, 10)
		cone.radial_segments = 6
		_mesh(cone, p + Vector3(0, 3 + cone.height * 0.5, 0), Color(0.16, 0.38, 0.2).lightened(_rng.randf_range(0, 0.12)))


func _build_crowd() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var body := BoxMesh.new()
	body.size = Vector3(0.45, 0.7, 0.35)
	mm.mesh = body
	mm.instance_count = _crowd_xforms.size()
	for i in _crowd_xforms.size():
		mm.set_instance_transform(i, _crowd_xforms[i])
		mm.set_instance_color(i, _crowd_colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mmi.material_override = m
	add_child(mmi)
