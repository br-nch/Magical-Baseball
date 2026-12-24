class_name Ball
extends Node3D
## The ball. Free flight uses simple deterministic integration (no physics
## engine) so the same inputs always give the same flight, which keeps a
## future online mode in sync and lets us predict where it will land.

## It hit something: "ground", "fence", or what Stage.touched says for the
## scenery. `speed` is how hard (m/s into it). For sounds: the rules read the
## events step() returns.
signal hit(what: StringName, speed: float)

enum State { HELD, PITCHED, LIVE }

const RADIUS := 0.12
const MODEL := "res://assets/models/ball.glb"
const MODEL_SCALE := RADIUS / 0.075   # the model is drawn smaller
const GRAVITY := 8.0
const ROLL_FRICTION := 3.4
## Fastest the seams turn on screen (rad/s, about 5 turns a second). A real ball
## spins several times faster, which at 60 frames a second only flickers.
const MAX_SPIN := 30.0
const WALL_REBOUND := 0.6   # share of speed a ball keeps coming off the outfield wall

var state := State.HELD
var vel := Vector3.ZERO
var has_bounced := false
var on_ground := false
var allow_exit := true   # false once fielded: thrown balls bounce off the wall
var shadow: MeshInstance3D
var marker: MeshInstance3D
var outline: MeshInstance3D   # dark rim around the ball while it's pitched, so it reads against the field
var body: Node3D   # the ball model, turned by `spin` (the shadow and rim don't turn)
var spin := Vector3.ZERO   # axis * rad/s. Looks only: flight never reads it
var trail_time := 0.0
var stage: Stage   # set on the first step; used for terrain in predictions


func _ready() -> void:
	var item: Node3D = (load(MODEL) as PackedScene).instantiate()
	item.scale = Vector3.ONE * MODEL_SCALE
	body = Node3D.new()
	add_child(body)
	body.add_child(item)
	shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS * 1.2
	disc.bottom_radius = RADIUS * 1.2
	disc.height = 0.01
	disc.radial_segments = 12
	shadow.mesh = disc
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.45)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	shadow.top_level = true
	add_child(shadow)
	outline = MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a1), sin(a1), 0) * RADIUS * 1.4)
		st.add_vertex(Vector3(cos(a0), sin(a0), 0) * RADIUS * 1.4)
	outline.mesh = st.commit()
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.08, 0.05, 0.1, 0.85)
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	om.cull_mode = BaseMaterial3D.CULL_DISABLED
	outline.material_override = om
	outline.visible = false
	add_child(outline)
	marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.75
	ring.rings = 16
	ring.ring_segments = 4
	marker.mesh = ring
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.85, 0.1, 0.8)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm
	marker.top_level = true
	marker.scale = Vector3(1, 0.05, 1)
	add_child(marker)


func launch(from: Vector3, v: Vector3) -> void:
	position = from
	vel = v
	state = State.LIVE
	has_bounced = false
	on_ground = false
	visible = true
	# flies, liners and throws carry backspin; anything hit down has topspin
	var top := Vector3.UP.cross(v).normalized()
	spin = top * clampf(v.length() * 1.2, 8.0, MAX_SPIN) * (-1.0 if v.y > 0.0 else 1.0)


func hold() -> void:
	state = State.HELD
	vel = Vector3.ZERO
	spin = Vector3.ZERO
	on_ground = false


## Spin for a pitch heading to the plate (+Z). Backspin on the fast ones, less
## on a changeup, hardly any on a wobbling special, and the axis leans with the
## break so a curving ball turns the way it curves.
func spin_pitch(kind: String, break_vel: Vector2, wobbles: bool) -> void:
	var rate := MAX_SPIN
	var lift := 1.0
	if wobbles:
		rate = 4.0
	elif kind == "changeup":
		rate = 15.0
	elif kind != "fastball":
		rate = 24.0
		lift = 0.4
	var push := Vector3(break_vel.x, break_vel.y + lift, 0.0)
	if push.length() > 0.05:
		spin = Vector3.BACK.cross(push.normalized()) * rate


## The ground (or a wall) grabs the ball: it turns as if rolling along it.
func _grip(n: Vector3) -> void:
	spin = (n.cross(vel) / RADIUS).limit_length(MAX_SPIN)


## Velocity after hitting ground with normal n.
static func _ground_bounce(v: Vector3, n: Vector3) -> Vector3:
	var vn := v.dot(n)
	return (v - n * vn) * 0.7 - n * vn * 0.38


## Advances a live ball. Returns events: "landed" (first touch of ground),
## "wall", "over_fence".
func step(dt: float, stage_: Stage) -> Array[String]:
	var ev: Array[String] = []
	stage = stage_
	var prev := position
	if on_ground:
		# rolling: the slope pulls the ball downhill (5/7 g for a rolling ball)
		var grad := stage.ground_gradient(position.x, position.z)
		vel.x -= GRAVITY * grad.x * 0.71 * dt
		vel.z -= GRAVITY * grad.y * 0.71 * dt
		var h := Vector3(vel.x, 0, vel.z)
		var sp := maxf(0.0, h.length() - stage.roll_friction(position.x, position.z) * dt)
		vel = h.normalized() * sp if sp > 0.0 else Vector3.ZERO
		position += vel * dt
		position.y = stage.stand_height(position.x, position.z) + RADIUS
		_grip(Vector3.UP)
	else:
		vel.y -= GRAVITY * dt
		position += vel * dt
		var gh := stage.stand_height(position.x, position.z)
		if position.y <= gh + RADIUS:
			position.y = gh + RADIUS
			if not has_bounced:
				ev.append("landed")
			has_bounced = true
			var n := stage.ground_normal(position.x, position.z)
			var vn := vel.dot(n)
			if vn < 0.0:
				hit.emit(&"ground", -vn)
				if -vn < 2.2:
					on_ground = true
					vel -= n * vn
					vel.y = 0.0
				else:
					vel = _ground_bounce(vel, n)
			_grip(n)
	# outfield fence
	var flat := Vector2(position.x, position.z)
	var fence := stage.fence_distance_at(position)
	var prev_flat := Vector2(prev.x, prev.z)
	if flat.length() > fence and prev_flat.length() <= stage.fence_distance_at(prev) + 0.01 and -position.z > 0:
		if allow_exit and position.y > stage.fence_height_at(position):
			ev.append("over_fence")
		else:
			var n := stage.fence_normal_at(position)
			var vh := Vector2(vel.x, vel.z)
			hit.emit(&"fence", absf(vh.dot(n)))
			vh = vh - 2.0 * vh.dot(n) * n
			vh *= WALL_REBOUND
			vel.x = vh.x
			vel.z = vh.y
			_grip(Vector3(-n.x, 0, -n.y))
			var back := flat.normalized() * (fence - 0.25)
			position.x = back.x
			position.z = back.y
			has_bounced = true  # off the wall is a live ball, never a fly out
			ev.append("wall")
	# in-play obstacles (flagpole, donut, ...)
	var before := vel
	if stage.collide_obstacles(self):
		hit.emit(stage.touched, (vel - before).length() * 0.6)
		has_bounced = true
		ev.append("wall")
	# everything else in the park: stands, hedges, cars, houses, trees ...
	before = vel
	if stage.collide_scenery(self, prev):
		hit.emit(stage.touched, (vel - before).length() * 0.6)
		has_bounced = true
		ev.append("wall")
	# parks without real scenery stop the ball at the backstop and far foul ground
	var far := 200.0 if stage.has_scenery else stage.fence_center + 15.0
	if (not stage.has_scenery and position.z > stage.backstop_z) or flat.length() > far:
		vel = Vector3.ZERO
		position.y = maxf(position.y, RADIUS)
		on_ground = position.y <= RADIUS + 0.01
	return ev


## Bounces the ball off a surface with normal n (restitution and friction).
func bounce(n: Vector3, restitution := 0.45, friction := 0.75) -> void:
	var vn := vel.dot(n)
	if vn < 0.0:
		vel = (vel - n * vn) * friction - n * vn * restitution
	if on_ground and vel.y > 0.6:
		on_ground = false
	elif on_ground:
		vel.y = 0.0
	_grip(n)


## Where a ball in flight will next touch the ground.
func predict_landing() -> Vector3:
	if on_ground:
		return position
	var h := position.y - RADIUS
	var t := (vel.y + sqrt(maxf(vel.y * vel.y + 2.0 * GRAVITY * h, 0.0))) / GRAVITY
	return Vector3(position.x + vel.x * t, 0, position.z + vel.z * t)


## Simulated future positions (every `dt` for `steps` steps), ignoring walls.
func predict_path(dt := 0.05, steps := 80) -> PackedVector3Array:
	var out := PackedVector3Array()
	var p := position
	var v := vel
	var grounded := on_ground
	for i in steps:
		if grounded:
			var h := Vector3(v.x, 0, v.z)
			var sp := maxf(0.0, h.length() - (stage.roll_friction(p.x, p.z) if stage else ROLL_FRICTION) * dt)
			v = h.normalized() * sp if sp > 0.0 else Vector3.ZERO
			p += v * dt
			if stage:
				p.y = stage.stand_height(p.x, p.z) + RADIUS
		else:
			v.y -= GRAVITY * dt
			p += v * dt
			var gh := stage.stand_height(p.x, p.z) if stage else 0.0
			if p.y <= gh + RADIUS:
				p.y = gh + RADIUS
				var n := stage.ground_normal(p.x, p.z) if stage else Vector3.UP
				var vn := v.dot(n)
				if vn < -2.2:
					v = _ground_bounce(v, n)
				elif vn < 0.0:
					grounded = true
					v -= n * vn
					v.y = 0.0
		out.append(p)
	return out


func time_to_landing() -> float:
	if on_ground:
		return 0.0
	var h := position.y - RADIUS
	return (vel.y + sqrt(maxf(vel.y * vel.y + 2.0 * GRAVITY * h, 0.0))) / GRAVITY


func _process(dt: float) -> void:
	if spin.length() > 0.01:
		body.basis = (Basis(spin.normalized(), spin.length() * dt) * body.basis).orthonormalized()
	shadow.visible = visible
	outline.visible = visible and state == State.PITCHED
	var gy := stage.stand_height(global_position.x, global_position.z) if stage else 0.0
	var gn := stage.ground_normal(global_position.x, global_position.z) if stage else Vector3.UP
	shadow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, gn)),
		Vector3(global_position.x, gy, global_position.z) + gn * 0.04)
	marker.visible = visible and state == State.LIVE and not on_ground and position.y > 1.0 and vel.y > -40.0
	if marker.visible:
		var p := predict_landing()
		marker.global_position = Vector3(p.x, (stage.stand_height(p.x, p.z) if stage else 0.0) + 0.05, p.z)
