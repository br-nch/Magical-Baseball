class_name DonutSnack
extends Node3D
## Home Run's donut (see DonutPower): the prop, the bites, the chewing and the
## frosting left on his face, on top of his "eat_donut" clip (MotionClips).
## Visual only. It follows the clip's own clock, so if the pitcher starts his
## windup the whole thing just speeds up and he bolts the rest down in time.

const CLIP := "eat_donut"
const OUT_AT := 9.0               # clip frame the donut comes out from behind him
const BITES := [24.0, 32.0, 40.0]   # clip frames; the last one finishes it
const GULP_AT := 50.0
const RUSH_TIME := 0.4            # seconds to finish once the pitcher commits
const STUFF_TIME := 0.12          # and if he has to swing right now

const RING := 0.078               # donut: middle of the dough to its centre (metres)
const DOUGH := 0.043              # and how thick
const GRIP := 0.105               # palm to the donut's centre
const PINK := Color(0.96, 0.45, 0.66)
const DOUGH_COLOR := Color(0.85, 0.58, 0.29)
const CRUMB_COLOR := Color(0.97, 0.82, 0.55)
const CHEEK := Color("c8a05a")
const MOUTH_COLOR := Color("5c221e")
const SPRINKLES := [Color(1, 1, 1), Color(0.3, 0.75, 1.0), Color(1, 0.85, 0.2), Color(0.4, 0.85, 0.4)]
## On his face, in the model's own rest space (+Y up, +Z the way he faces).
const MOUTH := Vector3(0, 1.106, 0.215)

var fig: PlayerFigure
var match_node                    # for the phase; null = never rush (tests)
var donut: MeshInstance3D
var face: Node3D
var cheeks: Array[MeshInstance3D] = []
var mouth: MeshInstance3D
var crumbs: CPUParticles3D
var bites := 0
var _stuff := -1.0                # seconds since he had to stuff it in, -1 = not
var _stuff_from := Vector3.ZERO
var _open := 0.0                  # how wide his mouth is for a bite (0..1)
var _done := false
var _gulped := false


static func eat(f: PlayerFigure, m = null) -> DonutSnack:
	if f == null or f.skeleton == null or not f.has_anim(CLIP):
		return null
	var s := DonutSnack.new()
	s.fig = f
	s.match_node = m
	f.add_child(s)
	return s


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	donut = MeshInstance3D.new()
	donut.mesh = donut_mesh(0)
	donut.visible = false
	add_child(donut)
	face = _face_anchor(fig)
	for s: float in [1.0, -1.0]:
		var c := _ball(face, Vector3(s * 0.072, 1.098, 0.150), Vector3(0.045, 0.050, 0.055), CHEEK)
		c.visible = false
		cheeks.append(c)
	mouth = _ball(face, MOUTH - Vector3(0, 0, 0.012), Vector3(0.062, 0.05, 0.022), MOUTH_COLOR)
	mouth.visible = false
	crumbs = CPUParticles3D.new()
	crumbs.emitting = false
	crumbs.one_shot = true
	crumbs.amount = 16
	crumbs.lifetime = 0.55
	crumbs.explosiveness = 0.95
	crumbs.direction = Vector3.UP
	crumbs.spread = 75.0
	crumbs.initial_velocity_min = 0.5
	crumbs.initial_velocity_max = 1.4
	crumbs.gravity = Vector3(0, -6.0, 0)
	crumbs.angle_max = 360.0
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.017
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	box.material = bm
	crumbs.mesh = box
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 0.75])
	ramp.colors = PackedColorArray([DOUGH_COLOR, CRUMB_COLOR, PINK])
	crumbs.color_initial_ramp = ramp
	add_child(crumbs)
	fig.posed.connect(_follow)
	fig.anim.speed_scale = 1.0
	fig.play(CLIP)


## Clip frame he's on.
func frame() -> float:
	return fig.anim.current_animation_position * PoseRig.FPS if fig.anim.current_animation == CLIP else 999.0


func _process(dt: float) -> void:
	if _done:
		return
	if fig.current != CLIP:
		# he has to swing, bunt or load up: down in one
		if _stuff < 0.0:
			_stuff = 0.0
			_stuff_from = donut.global_position
		_stuff += dt
		if _stuff >= STUFF_TIME:
			while bites < BITES.size():
				_bite()
			_finish()
		return
	if not fig.anim.is_playing():
		fig.play("bat_idle")
		_finish()
		return
	var f := frame()
	if match_node and match_node.phase != MatchController.Phase.PRE_PITCH and fig.anim.speed_scale <= 1.0:
		var left: float = fig.anim.current_animation_length - fig.anim.current_animation_position
		fig.anim.speed_scale = maxf(1.0, left / RUSH_TIME)
	donut.visible = f >= OUT_AT and bites < BITES.size()
	donut.scale = Vector3.ONE * clampf((f - OUT_AT) / 4.0, 0.05, 1.0)
	while bites < BITES.size() and f >= BITES[bites]:
		_bite()
	if f >= GULP_AT:
		_gulp()
	# mouth opens for each bite, wider for the last
	var open := 0.0
	for i in BITES.size():
		var d: float = f - BITES[i]
		var size := 1.0 if i == BITES.size() - 1 else 0.75
		open = maxf(open, size * (smoothstep(-6.0, -2.0, d) if d < 0.0 else 1.0 - smoothstep(0.0, 1.5, d)))
	_open = open
	mouth.visible = open > 0.05
	mouth.scale = Vector3(1.0, open, 1.0)
	# cheeks fill with each bite and work away at it until the gulp
	var full := 0.0
	if bites > 0:
		full = (0.35 + 0.3 * bites) * (1.0 - smoothstep(GULP_AT - 1.0, GULP_AT + 2.0, f))
	for i in 2:
		cheeks[i].visible = full > 0.05
		var chew := 1.0 + 0.22 * sin(f * 1.35 + (PI if i == 1 else 0.0))
		cheeks[i].scale = Vector3.ONE * maxf(full * chew, 0.01)


func _bite() -> void:
	bites += 1
	if bites < BITES.size():
		donut.mesh = donut_mesh(bites)
	else:
		donut.visible = false
	if bites == 1:
		smear(fig)
	crumbs.global_position = _mouth_world()
	crumbs.restart()
	if _stuff < 0.0 or bites == BITES.size():   # stuffing it in is one big bite
		_sound(&"powers/last_bite" if bites == BITES.size() else &"powers/bite")


func _sound(sound: StringName) -> void:
	if match_node:
		match_node.sound(sound)


func _gulp() -> void:
	if not _gulped:
		_gulped = true
		_sound(&"powers/swallow")


func _finish() -> void:
	_gulp()
	_done = true
	donut.visible = false
	mouth.visible = false
	for c in cheeks:
		c.visible = false
	if fig.anim.speed_scale > 1.0:
		fig.anim.speed_scale = 1.0
	get_tree().create_timer(1.0).timeout.connect(queue_free)


func _exit_tree() -> void:
	if is_instance_valid(face):
		face.queue_free()


func _mouth_world() -> Vector3:
	return face.global_transform * MOUTH


## Runs once the skeleton has its final pose, so the donut sits in his hand.
func _follow() -> void:
	if _done or not is_inside_tree():
		return
	var lips := _mouth_world()
	var ahead := face.global_transform.basis.z.normalized()
	var hand := fig.hand_world("R" if fig.is_mirrored() else "L", 0.07)
	var up := lips - hand
	up = Vector3.UP if up.length() < 0.02 else up.normalized()
	# before it's near his face he just holds it upright
	up = Vector3.UP.lerp(up, 1.0 - smoothstep(0.25, 0.45, hand.distance_to(lips))).normalized()
	# frosting toward whoever he's facing, bitten edge toward his mouth
	var front := (ahead - up * ahead.dot(up)).normalized()
	var at := hand + up * GRIP
	# each bite goes in his mouth, not next to it
	at = at.lerp(lips + ahead * 0.02 - up * (RING + DOUGH * 0.6), minf(_open * 1.3, 1.0))
	if _stuff >= 0.0:
		at = _stuff_from.lerp(lips, clampf(_stuff / STUFF_TIME, 0.0, 1.0))
	var sc := donut.scale
	donut.global_transform = Transform3D(Basis(up, front, up.cross(front)), at)
	donut.scale = sc


# ---------------------------------------------------------------- bits and pieces

## A node that rides the head, whose children are placed in the model's rest space.
static func _face_anchor(f: PlayerFigure) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "head"
	f.skeleton.add_child(ba)
	var n := Node3D.new()
	n.transform = f.skeleton.get_bone_global_rest(f.skeleton.find_bone("head")).affine_inverse()
	ba.add_child(n)
	return n


static func _ball(parent: Node3D, at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	var holder := Node3D.new()   # keeps the squash, so the ball's own scale can animate
	holder.position = at
	holder.scale = size
	parent.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	mi.material_override = m
	holder.add_child(mi)
	return mi


## Pink frosting and a couple of sprinkles round his mouth.
static func smear(f: PlayerFigure) -> void:
	if f == null or f.skeleton == null or f.skeleton.has_node("Frosting"):
		return
	var n := _face_anchor(f)
	n.get_parent().name = "Frosting"
	for b in [[Vector3(-0.066, 1.122, 0.186), Vector3(0.026, 0.020, 0.018)], [Vector3(-0.040, 1.138, 0.200), Vector3(0.024, 0.013, 0.014)],
			[Vector3(0.064, 1.116, 0.188), Vector3(0.024, 0.024, 0.018)], [Vector3(0.026, 1.071, 0.200), Vector3(0.030, 0.014, 0.014)],
			[Vector3(-0.056, 1.082, 0.188), Vector3(0.018, 0.014, 0.014)]]:
		_ball(n, b[0], b[1], PINK)
	var at := [Vector3(-0.068, 1.128, 0.203), Vector3(0.064, 1.122, 0.206), Vector3(0.030, 1.072, 0.214)]
	for i in at.size():
		_ball(n, at[i], Vector3(0.009, 0.005, 0.005), SPRINKLES[i])


static var _meshes := {}


## The donut with `bitten` bites gone. Lies in the XZ plane, frosting up (+Y),
## the bites taken from the +X side.
static func donut_mesh(bitten: int) -> ArrayMesh:
	if _meshes.has(bitten):
		return _meshes[bitten]
	var gone: float = deg_to_rad([0.0, 42.0, 98.0][clampi(bitten, 0, 2)])   # either side of +X
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	var k := 10
	var ring := func(i: int, j: int, grow: float) -> Vector3:
		var ph := TAU * j / k
		var a := lerpf(gone, TAU - gone, float(i) / n)
		if gone > 0.0 and (i == 0 or i == n):
			a += (0.10 if i == 0 else -0.10) * absf(sin(ph * 1.5))   # tooth marks
		var r := RING + cos(ph) * DOUGH * grow
		return Vector3(cos(a) * r, sin(ph) * DOUGH * 0.85 * grow, sin(a) * r)
	for i in n:
		for j in k:
			_quad(st, ring.call(i, j, 1.0), ring.call(i, j + 1, 1.0), ring.call(i + 1, j + 1, 1.0), ring.call(i + 1, j, 1.0), DOUGH_COLOR)
			# frosting: a fatter skin over the top, its edge dripping unevenly
			if j < k / 2 or (j == k - 1 and i % 3 != 1) or (j == k / 2 and i % 4 == 0):
				_quad(st, ring.call(i, j, 1.12), ring.call(i, j + 1, 1.12), ring.call(i + 1, j + 1, 1.12), ring.call(i + 1, j, 1.12), PINK)
	if gone > 0.0:
		for i: int in [0, n]:
			var mid := Vector3.ZERO
			for j in k:
				mid += ring.call(i, j, 1.0) / k
			for j in k:
				var tri := [mid, ring.call(i, j + 1, 1.0), ring.call(i, j, 1.0)]
				if i == n:
					tri = [mid, ring.call(i, j, 1.0), ring.call(i, j + 1, 1.0)]
				st.set_color(CRUMB_COLOR)
				for v: Vector3 in tri:
					st.add_vertex(v)
	# sprinkles lying on the frosting
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for s in 30:
		var a := r.randf() * TAU
		var ph := r.randf_range(0.5, PI - 0.5)
		var turn := r.randf() * PI
		if gone > 0.0 and absf(wrapf(a, -PI, PI)) < gone + 0.12:
			continue
		var out := Vector3(cos(a), 0, sin(a))
		var up := out * cos(ph) + Vector3.UP * sin(ph)
		var at := out * RING + up * Vector3(DOUGH * 1.15, DOUGH * 1.0, DOUGH * 1.15)
		var round_ := Vector3(-sin(a), 0, cos(a))
		var along := round_ * cos(turn) + up.cross(round_) * sin(turn)
		_sprinkle(st, at, along * 0.010, up.cross(along) * 0.0035, up * 0.005, SPRINKLES[s % SPRINKLES.size()])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	_meshes[bitten] = st.commit()
	return _meshes[bitten]


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


static func _sprinkle(st: SurfaceTool, at: Vector3, x: Vector3, z: Vector3, y: Vector3, col: Color) -> void:
	_quad(st, at + y - x - z, at + y + x - z, at + y + x + z, at + y - x + z, col)
	for e in [[-x - z, x - z], [x - z, x + z], [x + z, -x + z], [-x + z, -x - z]]:
		_quad(st, at - y + e[0], at - y + e[1], at + y + e[1], at + y + e[0], col)
