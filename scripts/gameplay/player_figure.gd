class_name PlayerFigure
extends Node3D
## The visual body of one player: the shared player.glb with team colours,
## skin tone, an optional bat or glove, and simple animation helpers.
## Faces +Z. Later each character can supply its own model scene here.

const PLAYER_SCENE := "res://assets/models/player.glb"
const GLOVE_SCENE := "res://assets/models/glove.glb"
const LOOPING := ["idle", "run", "bat_idle"]

var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var current := ""
var bat_node: Node3D
var glove_node: Node3D
var ik: FieldingIK   # procedural reach / crouch layer (see fielding_ik.gd)
## Whole-body moves on top of the clip (world space): a lunge or hop toward a
## ball, and a tilt (radians about the figure's own forward and side axes) for
## dives. Applied to the model every frame.
var body_shift := Vector3.ZERO
var body_tilt := Vector2.ZERO   # x: roll toward +X (the glove side), y: pitch forward
var _model_base := Vector3.ZERO


func build(primary: Color, secondary: Color, skin: Color, with_bat: bool, with_glove: bool, scale_factor := 1.0, model_id := "", bat_id := "") -> void:
	var scene: PackedScene = load(ModelDB.scene_path(model_id))
	model = scene.instantiate()
	model.scale = Vector3.ONE * scale_factor
	add_child(model)
	_model_base = model.position
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for a in LOOPING:
		if anim and anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_recolor(model, {"TeamPrimary": primary, "TeamSecondary": secondary, "Skin": skin, "SkinDark": skin.darkened(0.25)})
	if with_bat:
		bat_node = _attach(ModelDB.bat_scene_path(model_id, bat_id), "bat_socket")
	if with_glove:
		glove_node = _attach(GLOVE_SCENE, "glove_socket")
	if skeleton:
		ik = FieldingIK.new()
		ik.name = "FieldingIK"
		skeleton.add_child(ik)
	play("idle")


## World position of a hand bone ("L" = glove hand, "R" = throwing hand),
## pushed `beyond` model metres past the wrist (into the palm or glove).
func hand_world(side := "R", beyond := 0.0) -> Vector3:
	if skeleton == null:
		return global_position + Vector3(0, 1.3, 0)
	var i := skeleton.find_bone("hand." + side)
	var p := skeleton.get_bone_global_pose(i)
	return skeleton.global_transform * (p.origin + p.basis.y.normalized() * beyond)


var _proportions := {}


## Body measurements in world metres from the rest pose: shoulder height,
## arm length (to the glove pocket), hip height.
func proportions() -> Dictionary:
	if not _proportions.is_empty():
		return _proportions
	var sc := absf(model.scale.y) if model else 1.0
	if skeleton == null:
		_proportions = {"shoulder": 1.0 * sc, "arm": 0.5 * sc, "hip": 0.6 * sc}
		return _proportions
	var g := func(b: String) -> Vector3: return skeleton.get_bone_global_rest(skeleton.find_bone(b)).origin
	var sh: Vector3 = g.call("upper_arm.L")
	var el: Vector3 = g.call("forearm.L")
	var wr: Vector3 = g.call("hand.L")
	var hp: Vector3 = g.call("thigh.L")
	_proportions = {
		"shoulder": sh.y * sc,
		"arm": (sh.distance_to(el) + el.distance_to(wr) + 0.12) * sc,
		"hip": hp.y * sc,
	}
	return _proportions


## The middle of the glove's pocket, where a caught ball sits.
func glove_world() -> Vector3:
	if ik:
		return ik.pocket_world()
	return hand_world("L", 0.12)


## Tip of whatever is on the bat socket (Tratchuar's wand), else the hand.
func bat_tip_world(length := 0.45) -> Vector3:
	if skeleton == null:
		return hand_world("R")
	var i := skeleton.find_bone("bat_socket")
	if i < 0:
		return hand_world("R")
	var p := skeleton.get_bone_global_pose(i)
	return skeleton.global_transform * (p.origin + p.basis.y.normalized() * length)


## Flip left/right (left-handed batters). A mirrored skinned mesh turns
## inside out, so cull the other side to keep the outside faces and lighting.
func mirror() -> void:
	model.scale.x = -absf(model.scale.x)
	_flip_cull(model)


func _flip_cull(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m == null:
				m = mi.mesh.surface_get_material(s)
			var copy := m.duplicate() as BaseMaterial3D if m else null
			if copy:
				copy.cull_mode = BaseMaterial3D.CULL_FRONT
				mi.set_surface_override_material(s, copy)
	for c in n.get_children():
		_flip_cull(c)


func _attach(path: String, bone: String) -> Node3D:
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var item: Node3D = (load(path) as PackedScene).instantiate()
	ba.add_child(item)
	return item


func _recolor(n: Node, colors: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and colors.has(m.resource_name):
				var copy := m.duplicate() as BaseMaterial3D
				if copy:
					copy.albedo_color = colors[m.resource_name]
					mi.set_surface_override_material(s, copy)
	for c in n.get_children():
		_recolor(c, colors)


func play(name: String, from := 0.0, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(name):
		return
	if name == current and LOOPING.has(name) and anim.is_playing():
		anim.speed_scale = speed
		return
	current = name
	anim.play(name, 0.08)
	anim.speed_scale = speed
	if from > 0.0:
		anim.seek(from, true)


func is_one_shot_playing() -> bool:
	return anim != null and anim.is_playing() and not LOOPING.has(current)


func _process(_dt: float) -> void:
	if model == null:
		return
	if body_shift == Vector3.ZERO and body_tilt == Vector2.ZERO:
		if model.position != _model_base or model.rotation.x != 0.0 or model.rotation.z != 0.0:
			model.position = _model_base
			model.rotation = Vector3(0, model.rotation.y, 0)
		return
	model.position = _model_base + global_transform.basis.orthonormalized().inverse() * body_shift
	model.rotation = Vector3(body_tilt.y, model.rotation.y, -body_tilt.x)


## Turn to face a horizontal direction.
func face(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.001:
		rotation.y = atan2(dir.x, dir.z)


## Pick idle or run from how fast we're moving, unless a one-shot is playing.
func locomotion(speed: float, idle_anim := "idle") -> void:
	if is_one_shot_playing():
		return
	if speed > 0.5:
		play("run", 0.0, clampf(speed / 6.0, 0.6, 1.6))
	else:
		play(idle_anim)
