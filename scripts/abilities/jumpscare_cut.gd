class_name JumpscareCut
extends CanvasLayer
## The Entity's jumpscare on screen: the picture cuts to TV static, he stands
## far off in it, is suddenly closer, closer. The picture dies: black, dead
## quiet. Then he's in your face, mouth torn open, screaming and thrashing.
## Static again, and it clears on the play with him already behind the runner.
##
## The whole match is switched off meanwhile (players, ball, camera and CPU
## alike), so nobody loses time to it. Pausing the game pauses this too.
##
## The static keeps an even brightness on purpose: grain and rolling bands, no
## full-screen flashing.

const STALK_AT: Array[float] = [0.3, 0.47, 0.62]   # s: each time he's suddenly nearer
const STALK_DIST: Array[float] = [6.5, 4.2, 2.7]   # m from the camera
const DARK_AT := 0.8           # the picture and the sound cut out
const LUNGE_AT := 1.1          # and he's there, with the scream
const LUNGE_TIME := 0.09
const SNOW_AT := 1.95          # static swallows him again
const CLEAR_AT := 2.05         # and starts to break up over the play
const END_AT := 2.3
const FACE_DIST := 0.40        # m: how close his face gets
const SWALLOW_DIST := 0.29     # by the end you're nearly in his mouth
const STATIC_DB := -4.0
const SCREAM_DB := 0.0
const EYES_UP := 0.33          # m from the base of his skull to between the eyes and the mouth
const FACE_BELOW := -0.07      # m: the camera looks this far under his eyes, the jaw hangs so low
const MOUTH_BELOW := -0.13     # and sinks to here, into his mouth
const FLESH := Color(0.80, 0.80, 0.77)
const HEIGHT := 360            # px: an old tape, not a crisp render

var t := 0.0
var _match: Node
var _match_mode: ProcessMode
var _who: CharacterData
var _vp: SubViewport
var _cam: Camera3D
var _lamp: OmniLight3D
var _fig: PlayerFigure
var _face: JumpscareFace
var _hiss: AudioStreamPlayer
var _screamed := false
var _rect: ColorRect
var _mat: ShaderMaterial


func _init(match_node: Node, who: CharacterData) -> void:
	_match = match_node
	_who = who
	layer = 5   # over the HUD, under the menus
	process_mode = Node.PROCESS_MODE_PAUSABLE   # keeps going while the match it sits in is off


func _ready() -> void:
	_match_mode = _match.process_mode
	_match.process_mode = Node.PROCESS_MODE_DISABLED
	_build_stage()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/jumpscare.gdshader")
	_mat.set_shader_parameter("picture", _vp.get_texture())
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)
	if _match.audible:
		_hiss = Sfx.loop(self, &"powers/static", STATIC_DB)
	_show(0.0)


## He's filmed in a little black room of his own.
func _build_stage() -> void:
	var view := get_viewport().get_visible_rect().size
	_vp = SubViewport.new()
	_vp.size = Vector2i(int(HEIGHT * view.x / maxf(view.y, 1.0)), HEIGHT)
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.55, 0.6)
	env.environment.ambient_light_energy = 0.12
	_vp.add_child(env)
	_cam = Camera3D.new()
	_cam.near = 0.02
	_vp.add_child(_cam)
	# lit from under the chin
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.1, -0.2, 0.1)
	_lamp.light_color = Color(0.85, 1.0, 0.95)
	_lamp.omni_range = 9.0
	_cam.add_child(_lamp)
	var team: TeamData = _match.teams[_match.fld_team()]
	_fig = PlayerFigure.new()
	_vp.add_child(_fig)
	_fig.build(team.primary, team.secondary, _who.skin_color, false, false, _who.model_scale, _who.model_id)
	_fig.play("loom")


func _physics_process(dt: float) -> void:
	t += dt
	if t >= END_AT:
		_finish()
		return
	_show(t)


func _finish() -> void:
	_match.process_mode = _match_mode
	queue_free()


func _show(now: float) -> void:
	_mat.set_shader_parameter("clock", now)
	_mat.set_shader_parameter("snow", _snow(now))
	_mat.set_shader_parameter("tear", 0.7 if now >= LUNGE_AT else 0.35)
	_mat.set_shader_parameter("dark", 1.0 if now >= DARK_AT and now < LUNGE_AT else 0.0)
	_mat.set_shader_parameter("clear", smoothstep(CLEAR_AT, END_AT, now))
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if now < CLEAR_AT else SubViewport.UPDATE_DISABLED
	_frame(now)
	_hear(now)


## The static drops out with the picture, the scream comes with the face and
## is cut off by the static coming back.
func _hear(now: float) -> void:
	if _hiss == null:
		return
	_hiss.stream_paused = now >= DARK_AT and now < SNOW_AT
	_hiss.volume_db = STATIC_DB - 30.0 * smoothstep(CLEAR_AT, END_AT, now)
	if now >= LUNGE_AT and not _screamed:
		_screamed = true
		Sfx.play(self, &"powers/scream", SCREAM_DB)


## How much of the picture is static: all of it, then thinner each time he is
## nearer (with a burst that hides each step), then all of it again.
func _snow(now: float) -> float:
	if now < STALK_AT[0] or now >= SNOW_AT:
		return 1.0
	if now >= LUNGE_AT:
		return lerpf(0.06, 1.0, smoothstep(SNOW_AT - 0.06, SNOW_AT, now))
	var since := now
	for a in STALK_AT:
		if now >= a:
			since = now - a
	return lerpf(0.75, 0.3, clampf(since / 0.07, 0.0, 1.0))


func _frame(now: float) -> void:
	var head := _head()
	if now < LUNGE_AT:
		var i := 0
		while i < STALK_AT.size() - 1 and now >= STALK_AT[i + 1]:
			i += 1
		_cam.fov = 40.0
		_lamp.light_energy = STALK_DIST[i] * 2.5
		_cam.position = Vector3(0.0, head.y - 0.25, head.z + STALK_DIST[i])
		_cam.look_at(Vector3(0.0, head.y - 0.25, 0.0))
		_cam.rotation.z = [0.0, 0.05, -0.08][i]
		return
	if _face == null:
		_face = JumpscareFace.new(_fig.skeleton, FLESH)
		_fig.skeleton.add_child(_face)
		_fig.play("lunge")
	var held := now - LUNGE_AT
	var rush := 1.0 - pow(1.0 - clampf(held / LUNGE_TIME, 0.0, 1.0), 2.0)
	var in_close := smoothstep(0.48, SNOW_AT - LUNGE_AT, held)
	# the jaw snaps open and keeps quivering, wider towards the end
	_face.open = clampf(rush * (0.72 + 0.10 * sin(now * 83.0)) + in_close * 0.2, 0.0, 1.0)
	var dist := lerpf(STALK_DIST[-1] * 0.5, lerpf(FACE_DIST, SWALLOW_DIST, in_close), rush)
	# it never lets up: he thrashes at the glass from one side to the other
	var jolt := Vector3(sin(now * 97.0) + 0.6 * sin(now * 53.0), sin(now * 121.0 + 1.0), 0.0) * 0.016 * rush
	var aim := head + Vector3(0.0, lerpf(FACE_BELOW, MOUTH_BELOW, in_close), 0.0)
	_cam.fov = lerpf(50.0, 74.0, rush)
	_lamp.light_energy = lerpf(2.4, 1.2, rush)
	_cam.position = aim + Vector3(0.0, -0.03, dist) + jolt
	_cam.look_at(aim + jolt * 0.4)
	_cam.rotation.z += sin(now * 71.0) * 0.07 * rush


## Middle of his face, wherever the pose has put it.
func _head() -> Vector3:
	var sk := _fig.skeleton
	var p := _fig.bone_pose(sk.find_bone("head"))
	return sk.global_transform * (p.origin + p.basis.y.normalized() * EYES_UP)
