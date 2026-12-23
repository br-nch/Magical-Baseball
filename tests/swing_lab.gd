extends SceneTree
## Dev helper: plays scripted pitches at a batter so the swing animation can be
## checked frame by frame. Record it with Godot's movie writer:
##   godot --path . --fixed-fps 30 --write-movie /tmp/lab/f.png -s res://tests/swing_lab.gd -- [view=side|behind|pitcher] [only=N]
## Each case: body, left-handed, swing kind, ball crossing (x, height), reticle
## (x, height) and timing error (s, negative = early). Heights are fractions of
## the batter's strike zone (0 = bottom, 1 = top) so every body gets a fair pitch.

const CASES := [
	["", false, "contact", Vector2(0.0, 0.5), Vector2(0.0, 0.5), 0.0],
	["", false, "contact", Vector2(0.18, 0.05), Vector2(0.16, 0.1), -0.05],
	["", false, "contact", Vector2(-0.18, 0.95), Vector2(-0.15, 0.9), 0.03],
	["", false, "contact", Vector2(-0.1, 0.4), Vector2(0.3, 1.05), 0.0],
	["", false, "power", Vector2(0.05, 0.6), Vector2(0.05, 0.6), -0.02],
	["", false, "power", Vector2(0.15, 0.2), Vector2(-0.25, 0.9), 0.0],
	["", false, "bunt", Vector2(0.05, 0.5), Vector2(0.0, 0.55), 0.0],
	["", true, "contact", Vector2(0.12, 0.3), Vector2(0.1, 0.3), 0.0],
	["", true, "star", Vector2(-0.1, 0.75), Vector2(-0.1, 0.75), -0.03],
	["stilts", false, "contact", Vector2(0.0, 0.4), Vector2(0.0, 0.45), 0.0],
	["gremlin", false, "contact", Vector2(0.1, 0.5), Vector2(0.1, 0.5), 0.0],
	["triple_t", false, "power", Vector2(-0.05, 0.5), Vector2(-0.05, 0.5), 0.0],
	["tratchuar", false, "contact", Vector2(0.1, 0.6), Vector2(0.1, 0.6), 0.0],
	["hedgehog", true, "contact", Vector2(0.0, 0.3), Vector2(0.0, 0.3), 0.0],
	["grok", true, "contact", Vector2(0.1, 0.5), Vector2(0.1, 0.5), 0.0],
	["grok", true, "power", Vector2(-0.12, 0.2), Vector2(-0.12, 0.2), 0.0],
	["grok", true, "bunt", Vector2(0.05, 0.5), Vector2(0.0, 0.55), 0.0],
	["wilbur", true, "contact", Vector2(0.1, 0.5), Vector2(0.1, 0.5), 0.0],
	["wilbur", true, "power", Vector2(-0.12, 0.2), Vector2(-0.12, 0.2), 0.0],
	["wilbur", true, "bunt", Vector2(0.05, 0.5), Vector2(0.0, 0.55), 0.0],
	["blobber", false, "contact", Vector2(0.1, 0.5), Vector2(0.1, 0.5), 0.0],
	["blobber", false, "bunt", Vector2(0.05, 0.5), Vector2(0.0, 0.55), 0.0],
	["goose", false, "contact", Vector2(0.1, 0.5), Vector2(0.1, 0.5), 0.0],
	["goose", false, "bunt", Vector2(0.05, 0.5), Vector2(0.0, 0.55), 0.0],
	["sterling", false, "contact", Vector2(0.1, 0.5), Vector2(0.1, 0.5), 0.0],
]
const DUR := 0.6
const LAB_FPS := 60
const BATTER_X := 1.0

var view := "behind"
var only := -1
var root3d: Node3D
var cam: Camera3D
var label: Label
var ball: MeshInstance3D
var fig: PlayerFigure
var anim: BatterAnimator
var case_i := -1
var t := 0.0
var case_len := 2.0
var c: Array
var zone := Vector2(0.45, 1.05)
var start := Vector3(-0.35, 1.9, -17.6)
var swung := false
var hit := false
var held := false
var launched := false
var vel := Vector3.ZERO
var contact_t := 0.0
var contact_z := 0.0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv[0] == "view":
			view = kv[1]
		elif kv[0] == "only":
			only = int(kv[1])
	process_frame.connect(_tick)


func _setup() -> void:
	root3d = Node3D.new()
	root.add_child(root3d)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.7, 0.85)
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment.ambient_light_energy = 0.6
	root3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	root3d.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.5, 0.36)
	ground.material_override = gm
	root3d.add_child(ground)
	var plate := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.43, 0.02, 0.43)
	plate.mesh = bm
	plate.position = Vector3(0, 0.01, 0.2)
	root3d.add_child(plate)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	ball.mesh = sm
	root3d.add_child(ball)
	cam = Camera3D.new()
	root3d.add_child(cam)
	cam.make_current()
	var ui := CanvasLayer.new()
	root.add_child(ui)
	label = Label.new()
	label.position = Vector2(12, 8)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.BLACK)
	ui.add_child(label)
	_next_case()


func _next_case() -> void:
	case_i += 1
	if only >= 0:
		if case_i > only:
			quit()
			return
		case_i = only
	if case_i >= CASES.size():
		quit()
		return
	c = CASES[case_i]
	if fig:
		fig.queue_free()
	fig = PlayerFigure.new()
	root3d.add_child(fig)
	var mid: String = c[0]
	fig.build(Color(0.75, 0.15, 0.15), Color(0.95, 0.95, 0.9), Color(0.85, 0.66, 0.5), true, false, 1.0, mid, "tratchuar_wand" if mid == "tratchuar" else "")
	var left: bool = c[1]
	var side := 1.0 if left else -1.0
	fig.position = Vector3(BATTER_X * side, 0, 0)
	fig.face(Vector3(-side, 0, 0))
	if left:
		fig.mirror()
	anim = BatterAnimator.attach(fig)
	var zones: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/strike_zones.json")) as Dictionary).get("batters", {})
	var key := mid if mid != "" else "player"
	zone = Vector2(0.45, 1.05)
	if zones.has(key):
		var z = zones[key]
		if z is Dictionary:
			zone = Vector2(float(z.get("bottom", 0.45)), float(z.get("top", 1.05)))
		elif z is Array:
			zone = Vector2(float(z[0]), float(z[1]))
	t = 0.0
	swung = false
	hit = false
	held = false
	launched = false
	ball.visible = false
	label.text = "%d  %s %s  %s" % [case_i, mid if mid != "" else "player", "L" if left else "R", c[2]]
	var zc := (zone.x + zone.y) * 0.5
	match view:
		"side":
			cam.fov = 40
			cam.position = Vector3(-0.4, zc + 0.5, -4.2)
			cam.look_at(Vector3(-0.3, zc + 0.15, 0))
		"catcher":
			cam.fov = 40
			cam.position = Vector3(0.0, zc + 0.7, 4.0)
			cam.look_at(Vector3(-0.2, zc + 0.2, 0))
		"pitcher":
			cam.fov = 26
			cam.position = Vector3(1.1, 3.1, -17.0)
			cam.look_at(Vector3(0, zc, 0.5))
		_:
			cam.fov = 58
			cam.position = Vector3(0.0, zc + 2.3, 5.4)
			cam.look_at(Vector3(0, zc * 0.9 + 0.35, -12))


func _h(f: float) -> float:
	return lerpf(zone.x, zone.y, f)


func _ball_at(pt: float) -> Vector3:
	var cross: Vector2 = c[3]
	var target := Vector3(cross.x, _h(cross.y), 0)
	var s := pt / DUR
	var p := start.lerp(target, s)
	if s < 1.0:
		p.y += 0.15 * 4.0 * s * (1.0 - s)
	return p


func _tick() -> void:
	if root3d == null:
		_setup()
		return
	if fig == null or anim == null:
		return
	var dt := 1.0 / float(Engine.get_frames_per_second() if false else LAB_FPS)
	t += dt
	var pitch_t := t - 0.5
	var kind: String = c[2]
	var ret: Vector2 = c[4]
	var reticle := Vector3(ret.x, _h(ret.y), 0)
	var cross: Vector2 = c[3]
	var will_hit := Vector2(cross.x, _h(cross.y)).distance_to(Vector2(ret.x, _h(ret.y))) <= 0.25 and absf(float(c[5])) <= 0.1
	if kind == "power" and t > 0.05 and not swung:
		if anim.mode != BatterAnimator.Mode.CHARGE:
			anim.start_charge()
		anim.charge = clampf(t / 0.9, 0.0, 1.0)
	if kind == "bunt" and not swung:
		anim.set_bunt(true)   # the bunt clip squares the body to the pitcher
	if not swung:
		anim.aim_world = reticle
		anim.aim_weight = 0.15
	if pitch_t >= 0.0 and not launched:
		ball.visible = true
		var err: float = c[5]
		var press_at := DUR - 0.08 + err
		if not swung and pitch_t >= press_at:
			swung = true
			# contact point in front of / behind the plate from the timing
			contact_z = clampf(err * 4.0, -0.35, 0.2) if will_hit else 0.0
			contact_t = DUR + contact_z / 30.0
			var k := "bunt" if kind == "bunt" else kind
			anim.swing(contact_t - pitch_t, k, 1.0 if kind == "power" else 0.0)
			print("LAB case=%d press=%d contact=%d" % [case_i, Engine.get_process_frames(), Engine.get_process_frames() + roundi((contact_t - pitch_t) * LAB_FPS)])
		if swung:
			anim.aim_world = _ball_at(contact_t) if will_hit else reticle
		if will_hit and swung and pitch_t >= contact_t:
			held = true
		if held:
			anim.hold(ball)
			anim.contact()
			if pitch_t >= contact_t + 0.035:
				launched = true
				anim.hold(null)
				ball.global_position = anim.sweet_spot_world()
				vel = Vector3(-0.3 if kind != "bunt" else 0.1, 0.35 if kind != "bunt" else -0.1, -1).normalized() * (30.0 if kind != "bunt" else 5.0)
		else:
			ball.position = _ball_at(pitch_t)
			if swung and pitch_t > contact_t + 0.05:
				anim.missed()
	elif launched:
		vel.y -= 9.8 * dt
		ball.position += vel * dt
	if t > case_len:
		_next_case()
