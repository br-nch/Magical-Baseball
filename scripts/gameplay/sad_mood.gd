class_name SadMood
extends SkeletonModifier3D
## A sad player: his head hangs, his shoulders sag and he cries, from a drip
## to two cartoon fountains that show from behind the mound as well as from the
## plate. A layer on top of whatever clip is playing. Visual only.

const HEAD_DROOP := 0.24       # radians at full sadness
const CHEST_SAG := 0.2
const EASE := 2.0              # share of the way per second
const EYES := Vector3(0.075, 0.17, 0.2)   # from the head bone; the other eye is at -x
## Clips that leave the chest free. In any other he's after the ball, and
## moving the chest would pull the glove off it.
const SAG_CLIPS := ["pitch_set", "shuffle_side", "shuffle_fwd"]

var amount := 0.0              # 0..1, eased toward
var _shown := 0.0
var _sag := 0.0
var _fig: PlayerFigure
var _tears: Array[CPUParticles3D] = []


## The mood layer of this figure, added the first time it's asked for.
static func of(fig: PlayerFigure) -> SadMood:
	var mood := fig.skeleton.get_node_or_null("SadMood") as SadMood
	if mood == null:
		mood = SadMood.new()
		mood.name = "SadMood"
		mood._fig = fig
		fig.skeleton.add_child(mood)
		mood._add_tears()
	return mood


func _add_tears() -> void:
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	_fig.skeleton.add_child(head)
	var drop := SphereMesh.new()
	drop.radius = 0.032
	drop.height = 0.085
	drop.radial_segments = 8
	drop.rings = 4
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.35, 0.68, 1.0)
	blue.emission_enabled = true
	blue.emission = Color(0.2, 0.5, 0.95)
	blue.emission_energy_multiplier = 0.5
	drop.material = blue
	for side in [1.0, -1.0]:
		var t := CPUParticles3D.new()
		t.mesh = drop
		t.amount = 26
		t.lifetime = 0.75
		t.local_coords = false
		t.position = EYES * Vector3(side, 1, 1)
		t.direction = Vector3(side * 0.75, 1.0, 0.45)
		t.spread = 6.0
		t.emitting = false
		head.add_child(t)
		_tears.append(t)


func _process(dt: float) -> void:
	_shown = move_toward(_shown, amount, EASE * dt)
	var sags := _fig.current in SAG_CLIPS or _fig.current.begins_with("pitch_")
	_sag = move_toward(_sag, 1.0 if sags else 0.0, 5.0 * dt)
	for t in _tears:
		t.emitting = _shown > 0.05
		# a trickle down the cheeks at first, a fountain at the end
		var v := lerpf(0.3, 2.5, _shown)
		t.initial_velocity_min = v * 0.9
		t.initial_velocity_max = v * 1.1
		t.scale_amount_min = lerpf(0.6, 1.0, _shown)
		t.scale_amount_max = lerpf(0.7, 1.2, _shown)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _shown < 0.001:
		return
	_tip(sk, "chest", CHEST_SAG * _shown * _sag)
	_tip(sk, "head", HEAD_DROOP * _shown)


## Tips a bone (and all it carries) forward about the model's side axis.
func _tip(sk: Skeleton3D, bone: String, angle: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0:
		return
	var pose := sk.get_bone_global_pose(i)
	pose.basis = Basis(Vector3.RIGHT, angle) * pose.basis
	sk.set_bone_global_pose(i, pose)
