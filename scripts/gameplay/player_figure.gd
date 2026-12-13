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


func build(primary: Color, secondary: Color, skin: Color, with_bat: bool, with_glove: bool, scale_factor := 1.0, model_id := "", bat_id := "") -> void:
	var scene: PackedScene = load(ModelDB.scene_path(model_id))
	model = scene.instantiate()
	model.scale = Vector3.ONE * scale_factor
	add_child(model)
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
	play("idle")


## Flip left/right (left-handed batters). Godot corrects the face winding of a
## mirrored node itself, so only lettering (materials named "...Text") needs
## flipping back to stay readable.
func mirror() -> void:
	model.scale.x = -absf(model.scale.x)
	_flip_lettering(model)


func _flip_lettering(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_name.ends_with("Text"):
				var copy := m.duplicate() as BaseMaterial3D
				if copy:
					copy.uv1_scale = Vector3(-1, 1, 1)
					copy.uv1_offset = Vector3(1, 0, 0)
					mi.set_surface_override_material(s, copy)
	for c in n.get_children():
		_flip_lettering(c)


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
