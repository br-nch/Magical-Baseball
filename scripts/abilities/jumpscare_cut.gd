class_name JumpscareCut
extends CanvasLayer
## The Entity's jumpscare on screen: the picture cuts to TV static, and out of
## it, with no warning, his face is right there, screaming. Static again, and it
## clears on the play with him already behind the runner.
##
## The whole match is switched off meanwhile (players, ball, camera and CPU
## alike), so nobody loses time to it. Pausing the game pauses this too.
##
## The static keeps an even brightness on purpose: grain and rolling bands, no
## full-screen flashing.

const LUNGE_AT := 0.4          # s: his face, with the scream
const LUNGE_TIME := 0.07
const SNOW_AT := 1.0           # static swallows him again
const CLEAR_AT := 1.1          # and starts to break up over the play
const END_AT := 1.35
const FROM_DIST := 0.9         # m: where his face starts from...
const FACE_DIST := 0.42        # ...and how close it gets
const JAW := 0.62              # how far his mouth opens (1 = unhinged)
const STATIC_DB := -4.0
const SCREAM_DB := -5.0
const FACE_BELOW := -0.03      # m: the camera looks this far under his eyes, to fit the open mouth in
const EYES_UP := 0.33           # m from the base of his skull to his eyes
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
	_fig.play("lunge")
	_face = JumpscareFace.new(_fig.skeleton, FLESH)
	_fig.skeleton.add_child(_face)
	_lamp.light_energy = 1.2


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
	_mat.set_shader_parameter("clear", smoothstep(CLEAR_AT, END_AT, now))
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if now < CLEAR_AT else SubViewport.UPDATE_DISABLED
	_frame(now)
	_hear(now)


## The scream comes with the face and is over when the static is back.
func _hear(now: float) -> void:
	if _hiss == null:
		return
	_hiss.stream_paused = now >= LUNGE_AT and now < SNOW_AT
	_hiss.volume_db = STATIC_DB - 30.0 * smoothstep(CLEAR_AT, END_AT, now)
	if now >= LUNGE_AT and not _screamed:
		_screamed = true
		Sfx.play(self, &"powers/scream", SCREAM_DB)


## How much of the picture is static: all of it, but for the moment he's there.
func _snow(now: float) -> float:
	if now < LUNGE_AT:
		return 1.0
	return lerpf(0.10, 1.0, smoothstep(SNOW_AT - 0.06, SNOW_AT, now))


func _frame(now: float) -> void:
	var held := maxf(0.0, now - LUNGE_AT)
	var rush := 1.0 - pow(1.0 - clampf(held / LUNGE_TIME, 0.0, 1.0), 2.0)
	_face.open = JAW * rush
	# in fast, then only a tremble that dies down
	var jolt := Vector3(sin(now * 97.0), sin(now * 121.0 + 1.0), 0.0) * (0.003 + 0.010 * exp(-held * 7.0)) * rush
	var aim := _head() + Vector3(0.0, FACE_BELOW, 0.0)
	_cam.fov = 62.0
	_cam.position = aim + Vector3(0.0, -0.02, lerpf(FROM_DIST, FACE_DIST, rush)) + jolt
	_cam.look_at(aim + jolt * 0.4)


## Middle of his face, wherever the pose has put it.
func _head() -> Vector3:
	var sk := _fig.skeleton
	var p := _fig.bone_pose(sk.find_bone("head"))
	return sk.global_transform * (p.origin + p.basis.y.normalized() * EYES_UP)
