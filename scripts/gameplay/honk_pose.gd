class_name HonkPose
extends SkeletonModifier3D
## Goose's honk, laid over his batting stance: neck thrown out at the pitcher,
## beak wide open, a little hop. His wings stay on the bat. Sits after the
## batting layer and before the mirroring, so it's always posed right-handed:
## the pitcher is off his own left (+X). Frees itself when it's done.

const THRUST := 0.09     # s to throw the neck out
const HOLD_TO := 0.55
const DONE := 0.85
const NECK_LEAN := 40.0  # degrees along REACH
## The neck goes out over the plate more than at the pitcher (+X), or the bat
## would hide the whole thing from the camera behind the plate.
const REACH := Vector3(0.2, 0.0, 0.98)
const FACE_YAW := 52.0   # degrees the head turns toward the pitcher (90 = square at him); less shows the open beak
const CHEST_LEAN := 16.0
const BEAK_OPEN := 48.0
const HOP := 0.16        # metres

var fig: PlayerFigure
var t := 0.0
## Tip of the open beak as drawn, world space.
var beak := Vector3.ZERO


static func start(f: PlayerFigure) -> HonkPose:
	var p := HonkPose.new()
	p.fig = f
	f.skeleton.add_child(p)
	if f.pose_mirror:
		f.skeleton.move_child(f.pose_mirror, -1)
	p.beak = f.global_position + Vector3(0, 0.9, 0)
	return p


func _process(dt: float) -> void:
	t += dt
	fig.body_shift = Vector3.UP * HOP * maxf(0.0, sin(PI * minf(t / 0.24, 1.0)))
	if t >= DONE:
		fig.body_shift = Vector3.ZERO
		queue_free()


## How far into the honk pose he is, 0..1, shooting a little past 1 at first.
func _weight() -> float:
	if t < THRUST:
		return sin(t / THRUST * PI * 0.5) * 1.12
	if t < HOLD_TO:
		return 1.0 + 0.12 * exp(-(t - THRUST) * 14.0)
	return 1.0 - smoothstep(HOLD_TO, DONE, t)


func _process_modification() -> void:
	var sk := get_skeleton()
	var head := sk.find_bone("head")
	if head < 0:
		return
	var w := _weight()
	var tip := Vector3.UP.cross(REACH)   # tilting about this leans him along REACH
	var chest := sk.find_bone("chest")
	var c := sk.get_bone_global_pose(chest)
	c.basis = Basis(tip, deg_to_rad(CHEST_LEAN) * w) * c.basis
	sk.set_bone_global_pose(chest, c)
	# the head bone carries the whole neck: tip it at the pitcher, rattling
	var shake := sin(t * 70.0) * 2.5 * w
	var h := sk.get_bone_global_pose(head)
	var want := Basis(tip, deg_to_rad(NECK_LEAN + shake)) * Basis(Vector3.UP, deg_to_rad(FACE_YAW))
	h.basis = Basis(h.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), minf(w, 1.0)))
	sk.set_bone_global_pose(head, h)
	var jaw := sk.find_bone("jaw")
	if jaw >= 0:
		# half shut for a moment between the two halves of "ha-ronk"
		var gape := w * (0.45 if t > 0.11 and t < 0.16 else 1.0)
		sk.set_bone_pose_rotation(jaw, Quaternion(Vector3.RIGHT, deg_to_rad(BEAK_OPEN) * gape) * sk.get_bone_rest(jaw).basis.get_rotation_quaternion())
	var b := h * Vector3(0, 0.23, 0.24)
	if fig.pose_mirror:
		b.x = -b.x
	beak = sk.global_transform * b
