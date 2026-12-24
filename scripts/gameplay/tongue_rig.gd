class_name TongueRig
extends SkeletonModifier3D
## Stretches Gremlin's tongue from his mouth to a point in the world, on top
## of whatever clip is playing. Off unless FielderAnim sets `out`.

const REST_LENGTH := 0.05   # model metres the tongue bone's mesh covers at scale 1

var out := false
var tip := Vector3.ZERO     # world


## The root of the tongue as last drawn, in the world.
static func mouth_world(fig: PlayerFigure) -> Vector3:
	var i := fig.skeleton.find_bone("tongue") if fig.skeleton else -1
	if i < 0:
		return fig.global_position + Vector3.UP * fig.proportions().shoulder
	return fig.skeleton.global_transform * fig.bone_pose(i).origin


func _process_modification_with_delta(_delta: float) -> void:
	if not out:
		return
	var sk := get_skeleton()
	var root_i := sk.find_bone("tongue")
	var tip_i := sk.find_bone("tongue_tip")
	if root_i < 0 or tip_i < 0:
		return
	var from := sk.get_bone_global_pose(root_i).origin
	var to := sk.global_transform.affine_inverse() * tip
	var dir := to - from
	if dir.length() < 0.01:
		return
	# the bones run along their own Y
	var turn := Basis(Quaternion(Vector3.UP, dir.normalized()))
	sk.set_bone_global_pose(root_i, Transform3D(turn * Basis.from_scale(Vector3(1.0, dir.length() / REST_LENGTH, 1.0)), from))
	sk.set_bone_global_pose(tip_i, Transform3D(turn * Basis.from_scale(Vector3.ONE * 1.5), to))
