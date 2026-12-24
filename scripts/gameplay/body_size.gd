class_name BodySize
extends SkeletonModifier3D
## Keeps a grown body's parts in proportion, on top of whatever clip plays:
## the club stretches further than the body, the mask stays the size it was.

const CLUB := "pseudopod"
const FIXED := ["mask"]

var size := 1.0
var club := 1.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or size == 1.0:
		return
	_scale(sk, CLUB, Vector3(1.0, club, 1.0))
	for bone: String in FIXED:
		_scale(sk, bone, Vector3.ONE / size)


func _scale(sk: Skeleton3D, bone: String, by: Vector3) -> void:
	var i := sk.find_bone(bone)
	if i >= 0:
		sk.set_bone_pose_scale(i, sk.get_bone_pose_scale(i) * by)
