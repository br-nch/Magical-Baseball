class_name Portraits
extends Node
## Headshots rendered from each character's 3D model, so every character has
## a picture without any extra art. One render per character, cached for the
## session. Add one Portraits node to the tree (Main does) and call
## Portraits.headshot(c) from anywhere: it returns null until the picture is
## ready, so draw code just tries again next frame.
##
## icon(c) is the small picture used next to names: a hand-made
## res://assets/icons/<id>.png if the art exists, otherwise the headshot.

const SIZE := 256
const ICON_DIR := "res://assets/icons"
const ICON_SCALE := 4

static var _shots := {}      # id -> Texture2D
static var _icons := {}      # id -> Texture2D or null (no file)
static var _queue: Array[CharacterData] = []
static var _studio: Portraits

var _vp: SubViewport
var _cam: Camera3D
var _busy := false


static func headshot(c: CharacterData) -> Texture2D:
	if c == null:
		return null
	if _shots.has(c.id):
		return _shots[c.id]
	if _studio and not _queue.any(func(q: CharacterData) -> bool: return q.id == c.id):
		_queue.append(c)
	return null


static func icon(c: CharacterData) -> Texture2D:
	if c == null:
		return null
	if not _icons.has(c.id):
		_icons[c.id] = _load_icon("%s/%s.png" % [ICON_DIR, c.id])
	if _icons[c.id]:
		return _icons[c.id]
	return headshot(c)


## The icons are 24x24 pixel art. They're blown up 4x here with nearest
## neighbour, so they stay crisp anywhere they're drawn without each canvas
## item having to switch its texture filter.
static func _load_icon(path: String) -> Texture2D:
	var img: Image = null
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex:
			img = tex.get_image()
	elif FileAccess.file_exists(path):   # not imported yet
		img = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.resize(img.get_width() * ICON_SCALE, img.get_height() * ICON_SCALE, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


## Start rendering every character now so the select screen fills in fast.
static func warm_up() -> void:
	for c in CharacterDB.all():
		headshot(c)


func _ready() -> void:
	_studio = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.7
	_vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_energy = 1.2
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	_vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	_vp.add_child(_cam)


func _process(_dt: float) -> void:
	if _busy or _queue.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		_queue.clear()
		return
	_render(_queue.pop_front())


func _render(c: CharacterData) -> void:
	_busy = true
	var fig := PlayerFigure.new()
	_vp.add_child(fig)
	fig.build(Color(0.92, 0.92, 0.9), Color(0.3, 0.32, 0.36), c.skin_color, false, false, c.model_scale, c.model_id)
	if fig.anim and fig.anim.has_animation("idle"):
		fig.anim.play("idle")
		fig.anim.seek(0.0, true)
		fig.anim.pause()
	var head := _head_point(fig, c)
	# figures face +Z: look at the face from slightly to one side and above
	var radius := 0.32 * c.model_scale
	if fig.skeleton and fig.skeleton.find_bone("head") >= 0:
		radius = _head_radius(fig, c)
	if c.headshot_frame != Vector2.ZERO:
		head = Vector3(0, c.headshot_frame.x * c.model_scale, 0)
		radius = c.headshot_frame.y * c.model_scale
	var dist := radius / tan(deg_to_rad(_cam.fov * 0.5)) * 1.25
	_cam.position = head + Vector3(0.35, 0.18, 1.0).normalized() * dist
	_cam.look_at(head, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	_shots[c.id] = ImageTexture.create_from_image(img)
	fig.queue_free()
	_busy = false


## Centre of the head: midway between the head bone and its tip, in world space.
func _head_point(fig: PlayerFigure, c: CharacterData) -> Vector3:
	var sk := fig.skeleton
	if sk == null or sk.find_bone("head") < 0:
		return Vector3(0, 1.0 * c.model_scale, 0)
	var b := sk.find_bone("head")
	var pose := sk.global_transform * sk.get_bone_global_pose(b)
	# along the bone, so a head craning forward is still centred
	return pose.origin + pose.basis.y.normalized() * _head_radius(fig, c) * 0.8


## Rough head size from the mesh bounds above the head bone.
func _head_radius(fig: PlayerFigure, c: CharacterData) -> float:
	var sk := fig.skeleton
	var b := sk.find_bone("head")
	var base := (sk.global_transform * sk.get_bone_global_pose(b).origin).y
	var top := base
	var half_w := 0.0
	for mi in fig.find_children("*", "MeshInstance3D", true, false):
		var aabb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		top = maxf(top, aabb.end.y)
		half_w = maxf(half_w, aabb.size.x * 0.5)
	var r := (top - base) * 0.5
	return clampf(r, 0.12 * c.model_scale, maxf(half_w, 0.2))
