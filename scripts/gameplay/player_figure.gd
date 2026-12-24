class_name PlayerFigure
extends Node3D
## The visual body of one player: the shared player.glb with team colours,
## skin tone, an optional bat or glove, and simple animation helpers.
## Faces +Z. Later each character can supply its own model scene here.

const PLAYER_SCENE := "res://assets/models/player.glb"
const LOOPING := ["idle", "run", "bat_idle", "pitch_set", "shuffle_side", "shuffle_fwd", "sprint", "lead", "celebrate", "slump", "crouch", "carry", "poise", "stroll"]
## Clips baked by PoseRig, shared by every figure on the same model.
static var _baked := {}

var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var current := ""
var _height_tween: Tween
var bat_node: Node3D
var glove_node: Node3D
var ik: FieldingIK   # procedural reach / crouch layer (see fielding_ik.gd)
## Whole-body moves on top of the clip (world space): a lunge or hop toward a
## ball, and a tilt (radians about the figure's own forward and side axes) for
## dives. Applied to the model every frame.
var body_shift := Vector3.ZERO
var body_tilt := Vector2.ZERO   # x: roll toward +X (the glove side), y: pitch forward
var _model_base := Vector3.ZERO
var _body_applied := false
var pose_mirror: PoseMirror
var platter_node: Node3D   # Sterling's silver platter, out only while the ball is on it
var platter_out := false
var bat_kept := false   # a prop the character keeps (Tratchuar's wand), never tossed
var model_id := ""
## Launcher forearm: metres past the wrist, along the forearm, where a held
## ball sits (ModelDB.launcher_reach). 0 = an ordinary hand.
var launcher_reach := 0.0
## Pitcher before the pitch: moving the figure plays the mound shuffle.
var shuffle_enabled := false
## Runners bank into turns.
var lean_into_turns := false
var _built_scale := 1.0
var _size: BodySize      # only on bodies that have grown (set_size)
var _meals: Array[Node3D] = []
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _lean := 0.0


func build(primary: Color, secondary: Color, skin: Color, with_bat: bool, with_glove: bool, scale_factor := 1.0, model_id := "", bat_id := "") -> void:
	var scene: PackedScene = load(ModelDB.scene_path(model_id))
	model = scene.instantiate()
	_built_scale = scale_factor
	model.scale = Vector3.ONE * scale_factor
	add_child(model)
	_model_base = model.position
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	self.model_id = model_id
	launcher_reach = ModelDB.launcher_reach(model_id)
	_install_motion()
	for a in LOOPING:
		if anim and anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_keep_detail(model)
	_recolor(model, {"TeamPrimary": primary, "TeamSecondary": secondary, "Skin": skin, "SkinDark": skin.darkened(0.25)})
	if with_bat and ModelDB.body_bat_length(model_id) > 0.0:
		bat_node = _attach_node(Node3D.new(), "bat_socket")   # just marks the grip: the club is in the model
		bat_kept = true
	elif with_bat:
		bat_node = _attach(ModelDB.bat_scene_path(model_id, bat_id), "bat_socket")
		bat_kept = ModelDB.bat_scene_path(model_id, bat_id).contains("wand")
	if with_glove:
		glove_node = _attach(ModelDB.glove_scene_path(model_id), "glove_socket")
	var platter := ModelDB.platter_scene_path(model_id)
	if platter != "" and not with_bat:
		platter_node = _attach(platter, "platter_socket")
		platter_node.visible = false
		_add_poise()
	if ModelDB.is_spectral(model_id):
		var sp := Spectral.new()
		sp.name = "Spectral"
		add_child(sp)
		sp.setup(self)
	if skeleton:
		ik = FieldingIK.new()
		ik.name = "FieldingIK"
		skeleton.add_child(ik)
		skeleton.skeleton_updated.connect(_on_skeleton_updated)
	play("idle")


## World position of a hand bone ("L" = glove hand, "R" = throwing hand),
## pushed `beyond` model metres past the wrist (into the palm or glove).
func hand_world(side := "R", beyond := 0.0) -> Vector3:
	var i := skeleton.find_bone("hand." + side) if skeleton else -1
	if i < 0:
		return global_position + Vector3(0, 1.3, 0)
	var p := bone_pose(i)
	return skeleton.global_transform * (p.origin + p.basis.y.normalized() * beyond)


## Where a held ball is drawn in the throwing hand, and where throws and
## pitches leave from: the palm, or the mouth of a launcher forearm, straight
## on from the elbow through the wrist.
func hold_world() -> Vector3:
	if launcher_reach <= 0.0 or skeleton == null:
		return hand_world("R", 0.07)
	var fi := skeleton.find_bone("forearm.R")
	var hi := skeleton.find_bone("hand.R")
	if fi < 0 or hi < 0:
		return hand_world("R", 0.07)
	var elbow := bone_pose(fi).origin
	var wrist := bone_pose(hi).origin
	return skeleton.global_transform * (wrist + (wrist - elbow).normalized() * launcher_reach)


## Bring the platter out (or put it away). While it's out he runs and stands
## holding it level instead of with the ordinary clips.
func show_platter(on: bool) -> void:
	if platter_node == null or platter_out == on:
		return
	platter_out = on
	platter_node.visible = on
	if on:
		platter_node.scale = Vector3.ONE * 0.2
		create_tween().tween_property(platter_node, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif current in ["carry", "poise", "serve"]:
		play("idle")


## Centre of a ball resting on the platter.
func platter_world() -> Vector3:
	var i := skeleton.find_bone("platter_ball") if skeleton else -1
	return skeleton.global_transform * bone_pose(i).origin if i >= 0 else hold_world()


## `poise`: standing still with the platter up, the pose `serve` starts from.
func _add_poise() -> void:
	var lib := anim.get_animation_library("")
	if lib.has_animation("poise"):
		return
	var from := anim.get_animation("serve")
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	for t in from.get_track_count():
		if from.track_get_key_count(t) == 0:
			continue
		var n := a.add_track(from.track_get_type(t))
		a.track_set_path(n, from.track_get_path(t))
		a.track_insert_key(n, 0.0, from.track_get_key_value(t, 0))
	lib.add_animation("poise", a)


## Emitted once the skeleton has its final pose for the frame (clip plus the
## IK and pitch-height layers): the moment to put things in his hands.
signal posed

## The final (drawn) bone poses, skeleton space. Godot puts the clip-only
## pose back after drawing, so get_bone_global_pose outside the update misses
## the IK and crouch layers; this keeps what was actually drawn.
var _posed := {}
var _posed_frame := -10


## A bone's pose as last drawn (skeleton space), falling back to the live
## pose if the skeleton hasn't updated lately.
func bone_pose(i: int) -> Transform3D:
	if _posed.has(i) and Engine.get_process_frames() - _posed_frame <= 2:
		return _posed[i]
	return skeleton.get_bone_global_pose(i)


func _on_skeleton_updated() -> void:
	for n in ["hand.L", "hand.R", "forearm.R", "bat_socket", "tongue_tip", "platter_ball"]:
		var i := skeleton.find_bone(n)
		if i >= 0:
			_posed[i] = skeleton.get_bone_global_pose(i)
	_posed_frame = Engine.get_process_frames()
	posed.emit()


## Grow the whole body to `size` times what it was built at, with a bat that is
## part of it `club` times longer again.
func set_size(size: float, club := 1.0) -> void:
	model.scale = Vector3.ONE * _built_scale * size
	_proportions.clear()
	if _size == null and skeleton:
		_size = BodySize.new()
		_size.name = "BodySize"
		skeleton.add_child(_size)
		skeleton.move_child(_size, 0)
	if _size:
		_size.size = size
		_size.club = club
	for meal in _meals:
		meal.scale = Vector3.ONE / model.scale.x


func body_size() -> float:
	return _size.size if _size else 1.0


func bat_stretch() -> float:
	return _size.club if _size else 1.0


## Grow to a new size over `time`, with a wobble at the end.
func swell(size: float, club: float, time: float) -> void:
	var s0 := body_size()
	var c0 := bat_stretch()
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: set_size(lerpf(s0, size, k), lerpf(c0, club, k)), 0.0, 1.0, time) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The middle of the belly (belly_socket on the model), else the chest.
func belly_world() -> Vector3:
	var i := skeleton.find_bone("belly_socket") if skeleton else -1
	if i < 0:
		return global_position + Vector3(0, proportions().hip, 0)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin


## A swallowed baseball floating in the belly, real size however big the body
## is. `n` picks its spot, so the same balls sit in the same places all game.
func add_meal(n: int) -> void:
	var spot := _attach_node(Node3D.new(), "belly_socket")
	if spot == null:
		return
	var a := n * 2.4
	var r := 0.07 + 0.025 * (n % 4)
	spot.position = Vector3(cos(a) * r, 0.05 * ((n * 3) % 5) - 0.12, sin(a) * r)
	spot.rotation = Vector3(a, a * 1.7, 0)
	spot.scale = Vector3.ONE / model.scale.x
	var item: Node3D = (load(Ball.MODEL) as PackedScene).instantiate()
	item.scale = Vector3.ONE * Ball.MODEL_SCALE
	spot.add_child(item)
	_meals.append(spot)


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
	var i := skeleton.find_bone("hand.L") if skeleton and ik else -1
	if i >= 0:
		var hand := bone_pose(i)
		return skeleton.global_transform * (hand.origin + hand.basis.orthonormalized() * FieldingIK.POCKET)
	return hand_world("L", 0.12)


## Tip of whatever is on the bat socket (Tratchuar's wand), else the hand.
func bat_tip_world(length := 0.45) -> Vector3:
	if skeleton == null:
		return hand_world("R")
	var i := skeleton.find_bone("bat_socket")
	if i < 0:
		return hand_world("R")
	var p := bone_pose(i)
	return skeleton.global_transform * (p.origin + p.basis.y.normalized() * length)


## Flip left/right (left-handed batters). A mirrored skinned mesh turns
## inside out, so cull the other side to keep the outside faces and lighting.
func _install_motion() -> void:
	if anim == null or skeleton == null:
		return
	var key := model_id if model_id != "" else "player"
	if not _baked.has(key):
		var rig := PoseRig.new(skeleton, key, anim)
		var made := {}
		var clips := MotionClips.for_model(key)
		for n in clips:
			var c: Dictionary = clips[n]
			made[n] = rig.bake(c.keys, c.get("loop", false), c.get("linear", false))
		if ModelDB.body_bat_length(key) > 0.0:
			# baked clips tuck the club away as idle does; a bunt needs it out
			var club := (made["bunt"] as Animation).find_track(NodePath(rig.track_prefix + ":pseudopod"), Animation.TYPE_SCALE_3D)
			if club >= 0:
				(made["bunt"] as Animation).track_set_key_value(club, 0, Vector3.ONE)
			# and straight out of the hands, where the swing holds it
			club = (made["bunt"] as Animation).find_track(NodePath(rig.track_prefix + ":pseudopod"), Animation.TYPE_ROTATION_3D)
			if club >= 0:
				var straight := skeleton.get_bone_rest(skeleton.find_bone("pseudopod")).basis.get_rotation_quaternion()
				for k in (made["bunt"] as Animation).track_get_key_count(club):
					(made["bunt"] as Animation).track_set_key_value(club, k, straight)
		_baked[key] = made
	var lib := anim.get_animation_library("")
	for n in _baked[key]:
		if not lib.has_animation(n):
			lib.add_animation(n, _baked[key][n])


## Pitch delivery for a pitch kind, timed so the ball leaves the hand
## windup_time seconds from now.
func deliver(kind: String, windup_time: float) -> void:
	shuffle_enabled = false
	var clip := "pitch_" + kind
	if anim == null or not anim.has_animation(clip):
		clip = "pitch_fastball"
	var spd := (MotionClips.RELEASE_FRAME / PoseRig.FPS) / maxf(windup_time, 0.05)
	current = clip
	anim.speed_scale = 1.0
	anim.play(clip, 0.06, spd)


## Pitch-height cue layered over whatever clip is playing (set, shuffle and
## the delivery itself, so the release hand really goes lower or higher):
## +1 = full crouch (low pitch), -1 = tall on the toes (high pitch), 0 = off.
func set_pitch_height(amount: float) -> void:
	if skeleton == null:
		return
	if _height_tween:
		_height_tween.kill()
		_height_tween = null
	_height_pose().amount = amount


func ease_pitch_height_out(time: float) -> void:
	if skeleton == null:
		return
	if _height_tween:
		_height_tween.kill()
	_height_tween = create_tween()
	_height_tween.tween_property(_height_pose(), "amount", 0.0, time)


func _height_pose() -> PitchSetPose:
	var pose := skeleton.get_node_or_null("PitchSetPose") as PitchSetPose
	if pose == null:
		pose = PitchSetPose.new()
		pose.name = "PitchSetPose"
		skeleton.add_child(pose)
	return pose


## Pitcher set position on the mound; moving the figure from here shuffles.
func set_on_mound() -> void:
	play("pitch_set")
	shuffle_enabled = true
	_last_pos = global_position


func _physics_process(dt: float) -> void:
	if not is_inside_tree() or dt <= 0.0:
		return
	var pos: Vector3 = global_position
	var vel := (pos - _last_pos) / dt
	_last_pos = pos
	if shuffle_enabled and not is_one_shot_playing():
		_shuffle(vel)
	if lean_into_turns and model:
		var turn := wrapf(rotation.y - _last_yaw, -PI, PI) / dt
		var spd := Vector2(vel.x, vel.z).length()
		var want := clampf(-turn * spd * 0.012, -0.35, 0.35)
		_lean = lerpf(_lean, want, clampf(dt * 8.0, 0, 1))
		model.rotation.z = _lean
	_last_yaw = rotation.y


func _shuffle(vel: Vector3) -> void:
	vel.y = 0
	var local := global_transform.basis.inverse() * vel
	var spd := local.length()
	if spd < 0.08 or spd > 6.0:
		play("pitch_set")
		return
	var cycle := MotionClips.SHUFFLE_FRAMES / PoseRig.FPS
	if absf(local.x) >= absf(local.z):
		# local +X is the figure's own left
		var rate := clampf(absf(local.x) / (MotionClips.SHUFFLE_SIDE_STEP / cycle), 0.5, 3.2)
		_play_signed("shuffle_side", rate * signf(local.x))
	else:
		var rate := clampf(absf(local.z) / (MotionClips.SHUFFLE_FWD_STEP / cycle), 0.5, 3.2)
		_play_signed("shuffle_fwd", rate * signf(local.z))


func _play_signed(clip: String, spd: float) -> void:
	if not anim.has_animation(clip):
		return
	if current != clip:
		current = clip
		anim.play(clip, 0.12)
	anim.speed_scale = spd


## Feet-first slide into a base (Stilts can't, he just runs through).
func slide() -> void:
	if model_id == "stilts" or current == "slide":
		return
	play("slide")


## Play everything as its mirror image (left-handed batters). The pose is
## mirrored, not the model, so lettering and faces still read correctly.
func mirror() -> void:
	if pose_mirror == null and skeleton:
		pose_mirror = PoseMirror.new()
		pose_mirror.fig = self
		skeleton.add_child(pose_mirror)


func is_mirrored() -> bool:
	return pose_mirror != null


func _attach(path: String, bone: String) -> Node3D:
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return null
	return _attach_node((load(path) as PackedScene).instantiate(), bone)


func _attach_node(item: Node3D, bone: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	ba.add_child(item)
	return item


## Always draw the full mesh. The importer's simplified far-away versions drop
## small features first, like the pupils on the pitcher's mound.
func _keep_detail(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).lod_bias = 128.0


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
		if _body_applied:
			_body_applied = false
			model.position = _model_base
			model.rotation = Vector3(0, model.rotation.y, _lean if lean_into_turns else 0.0)
		return
	_body_applied = true
	model.position = _model_base + global_transform.basis.orthonormalized().inverse() * body_shift
	model.rotation = Vector3(body_tilt.y, model.rotation.y, -body_tilt.x)


## Turn to face a horizontal direction.
func face(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.001:
		rotation.y = atan2(dir.x, dir.z)


## Pick idle or run from how fast we're moving, unless a one-shot is playing.
func locomotion(speed: float, idle_anim := "idle", run_anim := "run") -> void:
	if is_one_shot_playing():
		return
	if platter_out:
		if speed > 0.5:
			play("carry", 0.0, clampf(speed / 5.0, 0.6, 2.4))
		else:
			play("poise")
		return
	if speed > 0.5:
		play(run_anim, 0.0, clampf(speed / 6.0, 0.6, 2.6))
	else:
		play(idle_anim)


func has_anim(name: String) -> bool:
	return anim != null and anim.has_animation(name)
