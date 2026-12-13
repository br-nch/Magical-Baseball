class_name FieldingPose
extends RefCounted
## Turns "put the glove here" into a whole-body pose for FieldingIK: how far
## to get down, how much to bend over and how far to reach. Shared by every
## character; proportions come from the model's own skeleton, so it works for
## a 1 m Gremlin and a 3 m Stilts alike.


## Pose the figure so its glove reaches `target` (world), blended by w.
## Returns how far (world metres) the glove still is from the target.
static func aim(fig: PlayerFigure, target: Vector3, w: float, side := "L") -> float:
	var ik := fig.ik
	if ik == null:
		return 0.0
	var p := fig.proportions()
	var local := fig.global_transform.affine_inverse() * target
	var h := local.y
	var r := Vector2(local.x, local.z).length()
	var shoulder: float = p.shoulder
	var arm: float = p.arm
	var hip: float = p.hip
	# how low the target is, 0 at the belly, 1 at the ground
	var low := clampf((shoulder - arm * 0.7 - h) / maxf(shoulder - arm * 0.7, 0.01), 0.0, 1.0)
	# how far out it is past an easy reach
	var far := clampf((r - arm * 0.9) / maxf(hip, 0.3), 0.0, 1.0)
	# step into it: lunge toward a ball out of easy reach, hop for a high one
	var lunge := clampf(r - arm * 0.8, 0.0, hip * 0.9) * w
	var hop := clampf(h - (shoulder + arm * 0.85), 0.0, hip * 0.8) * w
	var dir_h := Vector3(target.x - fig.global_position.x, 0, target.z - fig.global_position.z)
	dir_h = dir_h.normalized() if dir_h.length() > 0.001 else Vector3.ZERO
	fig.body_shift = dir_h * lunge + Vector3.UP * hop
	far = clampf(far - lunge / maxf(hip, 0.3), 0.0, 1.0)
	ik.crouch = w * hip * (0.42 * low + 0.12 * far * low)
	ik.lean = w * (low * 1.05 + far * 0.35)
	ik.lean_dir = Vector3(target.x - fig.global_position.x, 0, target.z - fig.global_position.z)
	# backhands turn the chest across, forehands open it up
	var across := clampf(-local.x / maxf(r, 0.2), -1.0, 1.0)
	ik.twist = w * across * 0.5
	# pocket toward the fielder's front (where the ball comes from), fingers
	# up above the belt and down below it, like they teach it
	var fwd := fig.global_transform.basis.z.normalized()
	var belt: float = hip * 1.25
	var fdown := clampf((belt - h) / maxf(belt * 0.5, 0.1), -1.0, 1.0)
	ik.glove_face = (fwd + Vector3.UP * fdown * 0.35).normalized()
	ik.glove_fingers = (Vector3.UP * -fdown + (target - fig.global_position).normalized() * 0.4).normalized()
	if side == "L":
		ik.glove_target = target
		ik.glove_w = w
	else:
		ik.hand_target = target
		ik.hand_w = w
	return 0.0


## Ease every IK channel back toward rest.
static func relax(fig: PlayerFigure, dt: float, rate := 8.0) -> void:
	var ik := fig.ik
	if ik == null:
		return
	var k := clampf(dt * rate, 0.0, 1.0)
	fig.body_shift = fig.body_shift.lerp(Vector3.ZERO, k)
	ik.glove_w = lerpf(ik.glove_w, 0.0, k)
	ik.hand_w = lerpf(ik.hand_w, 0.0, k)
	ik.crouch = lerpf(ik.crouch, 0.0, k)
	ik.lean = lerpf(ik.lean, 0.0, k)
	ik.twist = lerpf(ik.twist, 0.0, k)
	if ik.glove_w < 0.002: ik.glove_w = 0.0
	if ik.hand_w < 0.002: ik.hand_w = 0.0
	if ik.crouch < 0.002: ik.crouch = 0.0
	if absf(ik.lean) < 0.002: ik.lean = 0.0
	if absf(ik.twist) < 0.002: ik.twist = 0.0
