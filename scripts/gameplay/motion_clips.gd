class_name MotionClips
extends RefCounted
## Pitching and locomotion clips, authored as poses for PoseRig and baked into
## every model when it loads. Same axes as tools/blender/player.py: +X is the
## character's left, -Y forward, +Z up; a right-handed thrower.
## Deadpan and grounded: compact, readable shapes, no flourish.



static func P(changes: Dictionary, base := {}) -> Dictionary:
	return PoseRig.pose(changes, base)


# ---------------------------------------------------------------- the pipeline's own poses (reference)

static func ready_pose() -> Dictionary:
	return P({off = Vector3(0, 0, -0.035), chest = Vector3(0, 6, 0),
			handL = Vector3(0.36, -0.14, 0.66), handR = Vector3(-0.36, -0.14, 0.66),
			footL = Vector3(0.19, 0, 0.10), footR = Vector3(-0.19, 0, 0.10)})


static func stride(s: float) -> Dictionary:
	return P({off = Vector3(0, 0, -0.03), hips = Vector3(-9 * s, 14, 0), chest = Vector3(14 * s, 18, 0), head = Vector3(0, 4, 0),
			footL = Vector3(0.11, -0.27 * s, 0.12 if s > 0 else 0.24),
			footR = Vector3(-0.11, 0.27 * s, 0.24 if s > 0 else 0.12),
			toeL = Vector3(0, -10 if s > 0 else 35, 0), toeR = Vector3(0, 35 if s > 0 else -10, 0),
			handL = Vector3(0.31, 0.27 * s - 0.07, 0.80 - 0.10 * s),
			handR = Vector3(-0.31, -0.27 * s - 0.07, 0.80 + 0.10 * s),
			fistL = Vector3(0, -0.6 * -s, -0.5), fistR = Vector3(0, -0.6 * s, -0.5)})


static func passing(s: float) -> Dictionary:
	return P({off = Vector3(0, 0, 0.04), hips = Vector3(0, 14, 0), chest = Vector3(0, 18, 0), head = Vector3(0, 4, 0),
			footL = Vector3(0.11, -0.02, 0.33 if s > 0 else 0.10),
			footR = Vector3(-0.11, -0.02, 0.10 if s > 0 else 0.33),
			handL = Vector3(0.33, -0.06, 0.70), handR = Vector3(-0.33, -0.06, 0.70)})


## The original "pitch" clip, kept so tests can check the port against the GLB.
static func reference_pitch() -> Array:
	var set_pos := P({off = Vector3(0, 0, -0.03), chest = Vector3(0, 4, 0),
			handL = Vector3(0.06, -0.27, 0.86), handR = Vector3(-0.02, -0.27, 0.86),
			fistL = Vector3(-1, -0.2, 0), fistR = Vector3(1, -0.2, 0),
			footL = Vector3(0.15, 0, 0.10), footR = Vector3(-0.15, 0, 0.10)})
	var kick := P({off = Vector3(-0.03, 0.02, -0.02), hips = Vector3(-55, -4, 0), chest = Vector3(-60, -6, 0), head = Vector3(-6, 2, 0),
			handL = Vector3(-0.14, -0.20, 0.92), handR = Vector3(-0.20, -0.17, 0.90),
			footL = Vector3(0.02, -0.24, 0.45), kneeL = Vector3(0, -1, 0.3), toeL = Vector3(-50, 20, 0),
			footR = Vector3(-0.13, 0, 0.10), toeR = Vector3(-55, 0, 0), kneeR = Vector3(-0.8, -0.6, 0)})
	var cock := P({off = Vector3(0, -0.10, -0.12), hips = Vector3(-20, 4, 0), chest = Vector3(-45, -12, 0), head = Vector3(-2, 6, 0),
			handR = Vector3(-0.45, 0.28, 1.08), elbowR = Vector3(-1, 0.5, -0.4), fistR = Vector3(0, 0.2, 1), gripR = Vector3(-1, 0, 0),
			handL = Vector3(0.20, -0.52, 0.98), elbowL = Vector3(1, 0, -0.5),
			footL = Vector3(0.12, -0.42, 0.11), footR = Vector3(-0.15, 0.10, 0.10), toeR = Vector3(-60, 10, 0)})
	var release := P({off = Vector3(0.02, -0.22, -0.13), hips = Vector3(20, 16, 0), chest = Vector3(32, 28, 0), head = Vector3(-6, 4, 0),
			handR = Vector3(-0.40, -0.55, 1.08), elbowR = Vector3(-1, 0.2, 0.3), fistR = Vector3(0, -1, 0.2), gripR = Vector3(-1, 0, 0),
			handL = Vector3(0.34, -0.14, 0.66),
			footL = Vector3(0.13, -0.43, 0.10), footR = Vector3(-0.18, 0.12, 0.20), toeR = Vector3(-10, 55, 0)})
	var follow := P({off = Vector3(0.04, -0.27, -0.15), hips = Vector3(35, 26, 0), chest = Vector3(48, 48, 0), head = Vector3(-18, -6, 0),
			handR = Vector3(0.16, -0.62, 0.40), elbowR = Vector3(-1, -0.2, 0), fistR = Vector3(0.3, -0.3, -1),
			handL = Vector3(0.32, -0.02, 0.56),
			footL = Vector3(0.13, -0.43, 0.10), footR = Vector3(-0.22, -0.02, 0.34), toeR = Vector3(0, 60, 0)})
	return [[0, set_pos], [10, kick], [18, kick], [25, cock], [29, release], [34, follow], [48, follow]]


static func reference_run() -> Array:
	return [[0, stride(1)], [4, passing(-1)], [8, stride(-1)], [12, passing(1)], [16, stride(1)]]


# ---------------------------------------------------------------- what gets baked

const RELEASE_FRAME := 18   # every delivery lets go of the ball on this frame
const SHUFFLE_SIDE_STEP := 0.24   # metres the body travels per shuffle cycle
const SHUFFLE_FWD_STEP := 0.30
const SHUFFLE_FRAMES := 16
const SPRINT_FRAMES := 16


## name -> {keys, loop, linear}
static func all() -> Dictionary:
	return {
		"pitch_set": {keys = pitch_set(), loop = true},
		"pitch_fastball": {keys = delivery("fastball")},
		"pitch_control": {keys = delivery("control")},
		"pitch_changeup": {keys = delivery("changeup")},
		"pitch_special": {keys = delivery("special")},
		"shuffle_side": {keys = shuffle_side(), loop = true, linear = true},
		"shuffle_fwd": {keys = shuffle_fwd(), loop = true, linear = true},
		"sprint": {keys = sprint(), loop = true, linear = true},
		"lead": {keys = lead(), loop = true},
		"slide": {keys = slide()},
		"celebrate": {keys = celebrate(), loop = true},
		"slump": {keys = slump(), loop = true},
		"bunt": {keys = bunt(), linear = true},
		"startle": {keys = startle()},
	}


## The clips for one body: all() with that model's own versions swapped in.
static func for_model(model_id: String) -> Dictionary:
	var clips := all()
	if model_id == "grok":
		clips.merge(grok_clips(), true)
	elif model_id == "entity":
		clips.merge({"loom": {keys = loom()}, "lunge": {keys = lunge()}}, true)
	elif model_id == "home_run":
		clips.merge({"eat_donut": {keys = eat_donut()}, "stroll": {keys = stroll(), loop = true, linear = true}})
	return clips


# ---------------------------------------------------------------- pitcher

## Set position: ball hidden in the glove at the chest, eyes in on the plate.
static func set_pose() -> Dictionary:
	return P({off = Vector3(0, 0, -0.03), chest = Vector3(0, 5, 0), head = Vector3(0, -3, 0),
			handL = Vector3(0.05, -0.26, 0.87), handR = Vector3(-0.02, -0.26, 0.87),
			fistL = Vector3(-1, -0.2, 0), fistR = Vector3(1, -0.2, 0),
			elbowL = Vector3(0.6, 0.6, -0.6), elbowR = Vector3(-0.6, 0.6, -0.6),
			footL = Vector3(0.15, -0.02, 0.10), footR = Vector3(-0.15, 0.02, 0.10),
			toeL = Vector3(10, 0, 0), toeR = Vector3(-14, 0, 0)})


static func pitch_set() -> Array:
	var a := set_pose()
	var b := P({off = Vector3(0, 0, -0.045), chest = Vector3(0, 7, 0), head = Vector3(0, -2, 0),
			handL = Vector3(0.05, -0.26, 0.85), handR = Vector3(-0.02, -0.26, 0.85)}, a)
	return [[0, a], [24, b], [48, a]]


## Every delivery: set at frame 0, ball leaves the hand at RELEASE_FRAME,
## then a follow-through that ends square to the plate in a fielding crouch.
##
## The arms move as directions on the turning chest (which way
## the upper arm and forearm point), not as hand positions: a hand sliding in
## straight lines between spots makes the elbow fold and pop. Everything runs
## through one smooth curve per value (flow()), so nothing stops dead or
## changes speed at a key. Chest directions: -X out to his right, -Y ahead, +Z up.
static func delivery(kind: String) -> Array:
	var s := throwing(set_pose())
	# leg up, turned side-on, hands still together
	var lift := throwing(P({off = Vector3(-0.03, 0.04, 0.0), hips = Vector3(-52, -4, 0), chest = Vector3(-60, -4, 0), head = Vector3(-10, 0, 0),
			handL = Vector3(-0.12, -0.23, 0.93), handR = Vector3(-0.17, -0.20, 0.92),
			fistL = Vector3(-1, -0.2, 0.3), fistR = Vector3(1, -0.2, 0.3),
			elbowL = Vector3(0.8, 0.2, -0.6), elbowR = Vector3(-0.8, 0.2, -0.6),
			footL = Vector3(0.0, -0.22, 0.48), kneeL = Vector3(0, -1, 0.3), toeL = Vector3(-45, 25, 0),
			footR = Vector3(-0.14, 0.02, 0.10), toeR = Vector3(-60, 0, 0), kneeR = Vector3(-0.8, -0.6, 0)}))
	# hands break: the ball drops down and back as he falls toward the plate
	var part := arm(Vector3(-0.70, 0.10, -0.70), Vector3(-0.15, -0.10, -1), {
			off = Vector3(-0.02, -0.05, -0.05), hips = Vector3(-50, 0, 0), chest = Vector3(-62, -4, 0), head = Vector3(-8, 2, 0),
			handL = Vector3(-0.02, -0.38, 0.92), fistL = Vector3(-0.5, -0.8, 0.2), elbowL = Vector3(0.7, 0.3, -1),
			footL = Vector3(0.06, -0.32, 0.30), kneeL = Vector3(0, -1, 0.1), toeL = Vector3(-35, 5, 0)}, lift)
	var swing := arm(Vector3(-0.90, 0.38, -0.20), Vector3(-0.62, 0.45, -0.45), {
			off = Vector3(-0.01, -0.09, -0.10), hips = Vector3(-38, 3, 0), chest = Vector3(-58, -6, 0), head = Vector3(-6, 4, 0),
			handL = Vector3(0.10, -0.48, 0.97), fistL = Vector3(0, -1, 0.2),
			footL = Vector3(0.12, -0.42, 0.15), kneeL = Vector3(0.1, -1, 0), toeL = Vector3(-14, -6, 0),
			toeR = Vector3(-60, 8, 0)}, part)
	# front foot down, elbow up at the shoulder line, ball up behind the ear
	var cock := arm(Vector3(-0.95, 0.25, 0.10), Vector3(-0.20, 0.35, 1), {
			off = Vector3(0, -0.13, -0.13), hips = Vector3(-14, 6, 0), chest = Vector3(-40, -6, 0), head = Vector3(-5, 5, 0),
			handL = Vector3(0.22, -0.46, 0.92), elbowL = Vector3(0.7, 0.4, -1),
			footL = Vector3(0.13, -0.44, 0.10), toeL = Vector3(-8, 0, 0), kneeL = Vector3(0.15, -1, 0),
			footR = Vector3(-0.15, 0.10, 0.12), toeR = Vector3(-50, 22, 0), kneeR = Vector3(-0.5, -0.9, 0)}, swing)
	# hips lead, chest comes round, the forearm lays back
	var drive := arm(Vector3(-0.96, -0.02, 0.22), Vector3(-0.30, 0.62, 0.75), {
			off = Vector3(0.01, -0.18, -0.14), hips = Vector3(12, 11, 0), chest = Vector3(-6, 8, -3), head = Vector3(-5, 4, 0),
			gloveU = Vector3(0.62, -0.30, -0.72), gloveF = Vector3(-0.10, -0.80, 0.60), fistL = Vector3(0.1, -0.8, 0.6),
			footR = Vector3(-0.16, 0.11, 0.15), toeR = Vector3(-30, 40, 0), kneeR = Vector3(-0.3, -1, 0)}, cock)
	var release := arm(Vector3(-0.82, -0.40, 0.46), Vector3(-0.30, -0.66, 0.78), {
			off = Vector3(0.02, -0.22, -0.14), hips = Vector3(24, 16, 0), chest = Vector3(26, 24, -6), head = Vector3(-5, 2, 0),
			gloveU = Vector3(0.50, 0.05, -0.86), gloveF = Vector3(-0.15, -0.85, 0.50), fistL = Vector3(0.1, -0.7, 0.7),
			footR = Vector3(-0.17, 0.10, 0.21), toeR = Vector3(-12, 55, 0), kneeR = Vector3(-0.15, -1, 0)}, drive)
	var out := arm(Vector3(-0.42, -0.88, 0.0), Vector3(0.12, -0.88, -0.45), {
			off = Vector3(0.03, -0.25, -0.15), hips = Vector3(31, 21, 0), chest = Vector3(39, 35, -4), head = Vector3(-8, -3, 0),
			gloveU = Vector3(0.46, 0.18, -0.87), gloveF = Vector3(-0.18, -0.88, 0.42),
			footR = Vector3(-0.19, 0.07, 0.28), toeR = Vector3(-4, 58, 0)}, release)
	# the arm finishes across the body, outside the front knee
	var follow := arm(Vector3(-0.05, -0.85, -0.52), Vector3(0.50, -0.55, -0.67), {
			off = Vector3(0.04, -0.28, -0.16), hips = Vector3(37, 26, 0), chest = Vector3(48, 44, 0), head = Vector3(-12, -8, 0),
			gloveU = Vector3(0.44, 0.22, -0.87), gloveF = Vector3(-0.20, -0.92, 0.32),
			footR = Vector3(-0.22, 0.0, 0.33), toeR = Vector3(0, 55, 0)}, out)
	var settle := arm(Vector3(-0.12, -0.72, -0.68), Vector3(0.42, -0.50, -0.76), {
			off = Vector3(0.04, -0.29, -0.16), hips = Vector3(32, 25, 0), chest = Vector3(42, 42, 0), head = Vector3(-8, -12, 0),
			gloveU = Vector3(0.42, 0.10, -0.90), gloveF = Vector3(-0.20, -0.94, 0.20),
			footR = Vector3(-0.24, -0.12, 0.27), toeR = Vector3(-4, 35, 0)}, follow)
	var finish := throwing(P({off = Vector3(0.01, -0.33, -0.09), hips = Vector3(4, 14, 0), chest = Vector3(4, 20, 0), head = Vector3(0, -8, 0),
			handL = Vector3(0.20, -0.55, 0.66), fistL = Vector3(0, -0.6, 0.8), gripL = Vector3(0, -1, 0.3), elbowL = Vector3(0.7, 0.5, -0.7),
			handR = Vector3(-0.22, -0.52, 0.66), elbowR = Vector3(-0.7, 0.5, -0.7), fistR = Vector3(0.1, -0.8, -0.3),
			footL = Vector3(0.13, -0.44, 0.10), footR = Vector3(-0.24, -0.34, 0.10),
			toeL = Vector3(-8, 0, 0), toeR = Vector3(-10, 0, 0)}))
	match kind:
		"control":
			# slide step: barely a leg lift, quick hands, a three-quarter arm slot
			var step := func(p: Dictionary, k: Dictionary) -> Dictionary:
				var c := P({off = (p["off"] as Vector3) * Vector3(1, 0.85, 0.85), footL = Vector3(0.13, -0.36, 0.10)}, p)
				return P(k, c)
			var hitch := throwing(P({off = Vector3(-0.02, 0.01, -0.05), hips = Vector3(-32, 2, 0), chest = Vector3(-38, 0, 0), head = Vector3(-6, 0, 0),
					handL = Vector3(-0.04, -0.26, 0.89), handR = Vector3(-0.10, -0.24, 0.88),
					fistL = Vector3(-1, -0.2, 0.3), fistR = Vector3(1, -0.2, 0.3),
					elbowL = Vector3(0.7, 0.4, -0.6), elbowR = Vector3(-0.7, 0.4, -0.6),
					footL = Vector3(0.10, -0.13, 0.22), kneeL = Vector3(0, -1, 0.2), toeL = Vector3(-30, 10, 0),
					footR = Vector3(-0.14, 0.03, 0.10), toeR = Vector3(-50, 0, 0), kneeR = Vector3(-0.8, -0.6, 0)}))
			var c_part: Dictionary = step.call(part, {footL = Vector3(0.12, -0.26, 0.20), chest = Vector3(-52, -2, 0), hips = Vector3(-40, 1, 0)})
			var c_swing: Dictionary = step.call(swing, {footL = Vector3(0.13, -0.35, 0.13), chest = Vector3(-50, -4, 0)})
			var c_cock: Dictionary = step.call(cock, {armU = Vector3(-0.97, 0.22, 0.0), chest = Vector3(-34, -2, 0)})
			var c_drive: Dictionary = step.call(drive, {armU = Vector3(-0.98, -0.05, 0.05), armF = Vector3(-0.45, 0.60, 0.65), chest = Vector3(-4, 8, 0)})
			var c_release: Dictionary = step.call(release, {armU = Vector3(-0.90, -0.40, 0.26), armF = Vector3(-0.42, -0.74, 0.58), chest = Vector3(24, 20, 0)})
			var c_out: Dictionary = step.call(out, {armU = Vector3(-0.45, -0.86, -0.12), chest = Vector3(33, 28, 0)})
			var c_follow: Dictionary = step.call(follow, {chest = Vector3(40, 34, 0), hips = Vector3(30, 20, 0), footR = Vector3(-0.21, 0.0, 0.26)})
			var c_settle: Dictionary = step.call(settle, {chest = Vector3(34, 33, 0), hips = Vector3(26, 20, 0), footR = Vector3(-0.23, -0.10, 0.21)})
			var c_finish: Dictionary = step.call(finish, {footR = Vector3(-0.24, -0.27, 0.10)})
			return flow([[0, s], [5, hitch], [9, c_part], [11.7, c_swing], [14, c_cock], [16, c_drive], [18, c_release], [20, c_out], [23, c_follow], [29, c_settle], [40, c_finish], [46, c_finish]])
		"changeup":
			# sells the fastball, but the arm drags and the body stays tall
			var u_release := P({chest = Vector3(23, 19, -4), armF = Vector3(-0.32, -0.60, 0.82), wrist = Vector3(-0.30, -1, 0.3)}, release)
			var u_out := P({chest = Vector3(32, 26, -2), hips = Vector3(28, 17, 0)}, out)
			var u_follow := P({chest = Vector3(38, 32, 0), hips = Vector3(30, 19, 0), head = Vector3(-10, -10, 0), footR = Vector3(-0.21, 0.02, 0.27)}, follow)
			var u_settle := P({chest = Vector3(33, 32, 0), hips = Vector3(26, 19, 0), footR = Vector3(-0.23, -0.10, 0.22)}, settle)
			return flow([[0, s], [7, lift], [10, part], [12, swing], [14, cock], [16, drive], [18, u_release], [20, u_out], [24, u_follow], [30, u_settle], [41, finish], [47, finish]])
		"special":
			# full windup: hands over the head first
			var over := throwing(P({off = Vector3(0, 0.03, 0.0), chest = Vector3(-8, -6, 0), head = Vector3(0, -8, 0),
					handL = Vector3(0.05, -0.10, 1.38), handR = Vector3(-0.02, -0.10, 1.38),
					fistL = Vector3(-1, 0.2, 0), fistR = Vector3(1, 0.2, 0), gripL = Vector3(0, -0.2, 1), gripR = Vector3(0, -0.2, 1),
					elbowL = Vector3(1, -0.2, 0), elbowR = Vector3(-1, -0.2, 0),
					footL = Vector3(0.15, 0.06, 0.10), footR = Vector3(-0.15, 0.02, 0.10)}))
			var hi_lift := P({footL = Vector3(0.0, -0.18, 0.58)}, lift)
			return flow([[0, s], [4, over], [8, hi_lift], [10.5, part], [12.3, swing], [14, cock], [16, drive], [18, release], [20, out], [23, follow], [29, settle], [41, finish], [47, finish]])
	return flow([[0, s], [7, lift], [10, part], [12, swing], [14, cock], [16, drive], [18, release], [20, out], [23, follow], [29, settle], [41, finish], [47, finish]])


# The standard player's joints (tools/blender/player.py), for turning the
# throwing arm's directions into the wrist target and elbow pole PoseRig takes.
const HIPS_AT := Vector3(0, 0, 0.60)
const SPINE_AT := Vector3(0, 0, 0.70)
const CHEST_AT := Vector3(0, 0, 0.85)
const SHOULDER_R := Vector3(-0.215, 0, 0.955)
const UPPER_ARM := 0.248
const FOREARM := 0.234


static func _shoulder(p: Dictionary, side := -1.0) -> Vector3:
	var h := PoseRig.rot(p["hips"])
	var c := PoseRig.rot(p["chest"])
	var sp := Basis(h.get_rotation_quaternion().slerp(c.get_rotation_quaternion(), 0.5))
	return HIPS_AT + (p["off"] as Vector3) + h * (SPINE_AT - HIPS_AT) + sp * (CHEST_AT - SPINE_AT) + c * (SHOULDER_R * Vector3(-side, 1, 1) - CHEST_AT)


## A pose with the throwing arm given on the chest: armU the upper arm, armF
## the forearm. The hand follows the forearm, fingers over the ball.
static func arm(upper: Vector3, fore: Vector3, changes: Dictionary, base: Dictionary) -> Dictionary:
	var p := P(changes, base)
	p["armU"] = upper.normalized()
	p["armF"] = fore.normalized()
	p["wrist"] = fore.normalized()
	p["palm"] = Vector3(-1, 0, 0)
	return p


## The same for a pose that places the right hand (hands together, at rest).
static func throwing(src: Dictionary) -> Dictionary:
	var p := src.duplicate()
	var inv := PoseRig.rot(p["chest"]).transposed()
	var sh := _shoulder(p)
	var j := PoseRig._two_bone(sh, p["handR"], UPPER_ARM, FOREARM, p["elbowR"])
	p["armU"] = inv * ((j[0] as Vector3) - sh).normalized()
	p["armF"] = inv * ((j[1] as Vector3) - (j[0] as Vector3)).normalized()
	p["wrist"] = inv * (p["fistR"] as Vector3).normalized()
	p["palm"] = inv * (p["gripR"] as Vector3).normalized()
	return p


## The glove arm's directions (gloveU, gloveF): the pose's own if it has them,
## else worked out from its hand target and elbow side.
static func _glove_arm(src: Dictionary) -> Dictionary:
	var p := src.duplicate()
	if p.has("gloveU"):
		return p
	var inv := PoseRig.rot(p["chest"]).transposed()
	var sh := _shoulder(p, 1.0)
	var j := PoseRig._two_bone(sh, p["handL"], UPPER_ARM, FOREARM, p["elbowL"])
	p["gloveU"] = inv * ((j[0] as Vector3) - sh).normalized()
	p["gloveF"] = inv * ((j[1] as Vector3) - (j[0] as Vector3)).normalized()
	return p


## One pose per frame along a smooth curve through the keys (a cubic whose
## slopes never overshoot, so a planted foot stays planted).
static func flow(poses: Array) -> Array:
	var keys := poses.map(func(k: Array) -> Array: return [k[0], _glove_arm(k[1])])
	var n := keys.size()
	var slopes := []
	for i in n:
		var m := {}
		for k in keys[i][1]:
			if i == 0 or i == n - 1:
				m[k] = Vector3.ZERO
				continue
			var h0 := float(keys[i][0]) - float(keys[i - 1][0])
			var h1 := float(keys[i + 1][0]) - float(keys[i][0])
			var d0: Vector3 = (keys[i][1][k] - keys[i - 1][1][k]) / h0
			var d1: Vector3 = (keys[i + 1][1][k] - keys[i][1][k]) / h1
			var v := Vector3.ZERO
			for a in 3:
				if d0[a] * d1[a] > 0.0:
					var w0 := 2.0 * h1 + h0
					var w1 := h1 + 2.0 * h0
					v[a] = (w0 + w1) / (w0 / d0[a] + w1 / d1[a])
			m[k] = v
		slopes.append(m)
	var out := []
	var i := 0
	for f in int(keys[-1][0]) + 1:
		while i < n - 2 and f > float(keys[i + 1][0]):
			i += 1
		var h := float(keys[i + 1][0]) - float(keys[i][0])
		var t := (f - float(keys[i][0])) / h
		var p := {}
		for k in keys[i][1]:
			var a: Vector3 = keys[i][1][k]
			var b: Vector3 = keys[i + 1][1][k]
			p[k] = a * (1 + 2 * t) * (1 - t) * (1 - t) + b * t * t * (3 - 2 * t) \
					+ (slopes[i][k] as Vector3) * h * t * (1 - t) * (1 - t) - (slopes[i + 1][k] as Vector3) * h * t * t * (1 - t)
		out.append([f, _place_arms(p)])
	return out


static func _place_arms(p: Dictionary) -> Dictionary:
	var c := PoseRig.rot(p["chest"])
	var u := c * (p["armU"] as Vector3).normalized() * UPPER_ARM
	var f := c * (p["armF"] as Vector3).normalized() * FOREARM
	p["handR"] = _shoulder(p) + u + f
	p["elbowR"] = (u.normalized() - f.normalized()).normalized()
	p["fistR"] = c * (p["wrist"] as Vector3)
	p["gripR"] = c * (p["palm"] as Vector3)
	var gu := c * (p["gloveU"] as Vector3).normalized() * UPPER_ARM
	var gf := c * (p["gloveF"] as Vector3).normalized() * FOREARM
	p["handL"] = _shoulder(p, 1.0) + gu + gf
	p["elbowL"] = (gu.normalized() - gf.normalized()).normalized()
	for k in ["armU", "armF", "wrist", "palm", "gloveU", "gloveF"]:
		p.erase(k)
	return p


## Pitcher moving on the mound before the pitch, toward his own left (play it
## backwards to go right). The planted foot slides back as the body travels,
## so feet don't skate: SHUFFLE_SIDE_STEP metres per cycle.
static func shuffle_side() -> Array:
	var s := set_pose()
	var h := SHUFFLE_SIDE_STEP / 2.0
	var a := P({footL = Vector3(0.15, -0.02, 0.10), footR = Vector3(-0.15, 0.02, 0.10)}, s)
	var b := P({footL = Vector3(0.15 + h * 0.5, -0.02, 0.17), footR = Vector3(-0.15 - h * 0.5, 0.02, 0.10),
			off = Vector3(0, 0, -0.035), chest = Vector3(-4, 5, 3)}, s)
	var c := P({footL = Vector3(0.15 + h, -0.02, 0.10), footR = Vector3(-0.15 - h, 0.02, 0.10),
			off = Vector3(0, 0, -0.06), toeL = Vector3(16, 0, 0)}, s)
	var d := P({footL = Vector3(0.15 + h * 0.5, -0.02, 0.10), footR = Vector3(-0.15 - h * 0.5, 0.02, 0.16),
			off = Vector3(0, 0, -0.035), chest = Vector3(4, 5, -3)}, s)
	return [[0, a], [4, b], [8, c], [12, d], [16, a]]


## Small steps toward the plate (play backwards to back up), SHUFFLE_FWD_STEP per cycle.
static func shuffle_fwd() -> Array:
	var s := set_pose()
	var q := SHUFFLE_FWD_STEP / 4.0
	var a := P({footL = Vector3(0.15, q, 0.10), footR = Vector3(-0.15, -q, 0.10)}, s)
	var b := P({footL = Vector3(0.14, 0.0, 0.17), footR = Vector3(-0.15, 0.0, 0.10), off = Vector3(0, 0, -0.025), hips = Vector3(4, 0, 0)}, s)
	var c := P({footL = Vector3(0.15, -q, 0.10), footR = Vector3(-0.15, q, 0.10), off = Vector3(0, 0, -0.04)}, s)
	var d := P({footL = Vector3(0.15, 0.0, 0.10), footR = Vector3(-0.14, 0.0, 0.17), off = Vector3(0, 0, -0.025), hips = Vector3(-4, 0, 0)}, s)
	return [[0, a], [4, b], [8, c], [12, d], [16, a]]


# ---------------------------------------------------------------- running

## Flat-out baserunning: lower, longer strides, elbows bent and pumping.
static func sprint() -> Array:
	var st := func(s: float) -> Dictionary:
		return P({off = Vector3(0, -0.02, -0.06), hips = Vector3(-10 * s, 20, 0), chest = Vector3(16 * s, 26, 0), head = Vector3(-4 * s, -6, 0),
				footL = Vector3(0.11, -0.36 * s, 0.12 if s > 0 else 0.30),
				footR = Vector3(-0.11, 0.36 * s, 0.30 if s > 0 else 0.12),
				toeL = Vector3(0, -12 if s > 0 else 50, 0), toeR = Vector3(0, 50 if s > 0 else -12, 0),
				kneeL = Vector3(0.1, -1, 0), kneeR = Vector3(-0.1, -1, 0),
				handL = Vector3(0.26, 0.24 * s - 0.12, 0.84 - 0.12 * s),
				handR = Vector3(-0.26, -0.24 * s - 0.12, 0.84 + 0.12 * s),
				elbowL = Vector3(0.4, 1, -0.4 * s), elbowR = Vector3(-0.4, 1, 0.4 * s),
				fistL = Vector3(-0.3, -0.6 * -s, -0.4), fistR = Vector3(0.3, -0.6 * s, -0.4)})
	var ps := func(s: float) -> Dictionary:
		return P({off = Vector3(0, -0.02, 0.03), hips = Vector3(0, 20, 0), chest = Vector3(0, 26, 0), head = Vector3(0, -6, 0),
				footL = Vector3(0.11, -0.04, 0.40 if s > 0 else 0.10),
				footR = Vector3(-0.11, -0.04, 0.10 if s > 0 else 0.40),
				toeL = Vector3(0, 20 if s > 0 else 0, 0), toeR = Vector3(0, 0 if s > 0 else 20, 0),
				handL = Vector3(0.28, -0.10, 0.78), handR = Vector3(-0.28, -0.10, 0.78),
				elbowL = Vector3(0.4, 1, 0), elbowR = Vector3(-0.4, 1, 0)})
	return [[0, st.call(1.0)], [4, ps.call(-1.0)], [8, st.call(-1.0)], [12, ps.call(1.0)], [16, st.call(1.0)]]


## Leading off a base: low, wide, hands loose by the knees, weight shifting.
static func lead() -> Array:
	var a := P({off = Vector3(0, 0, -0.12), hips = Vector3(0, 22, 0), chest = Vector3(0, 30, 0), head = Vector3(0, -24, 0),
			handL = Vector3(0.30, -0.24, 0.52), handR = Vector3(-0.30, -0.24, 0.52),
			fistL = Vector3(0, -0.5, -1), fistR = Vector3(0, -0.5, -1),
			footL = Vector3(0.30, -0.02, 0.10), footR = Vector3(-0.30, 0.02, 0.10),
			kneeL = Vector3(0.5, -1, 0), kneeR = Vector3(-0.5, -1, 0), toeL = Vector3(20, 0, 0), toeR = Vector3(-20, 0, 0)})
	var b := P({off = Vector3(0.03, 0, -0.13), chest = Vector3(-4, 30, 0)}, a)
	var c := P({off = Vector3(-0.03, 0, -0.13), chest = Vector3(4, 30, 0)}, a)
	return [[0, a], [14, b], [28, a], [42, c], [56, a]]


## Feet-first slide into a base. The body travels on its own; this is the shape.
static func slide() -> Array:
	var st := P({off = Vector3(0, -0.02, -0.06), hips = Vector3(0, 20, 0), chest = Vector3(0, 26, 0),
			footL = Vector3(0.11, -0.30, 0.14), footR = Vector3(-0.11, 0.30, 0.26),
			handL = Vector3(0.26, 0.10, 0.80), handR = Vector3(-0.26, -0.30, 0.90)})
	var drop := P({off = Vector3(0, 0.08, -0.26), hips = Vector3(0, -30, 0), chest = Vector3(0, -20, 0), head = Vector3(0, 10, 0),
			footL = Vector3(0.10, -0.50, 0.20), footR = Vector3(-0.12, -0.10, 0.12), kneeR = Vector3(-1, -0.2, 0),
			handL = Vector3(0.32, 0.06, 0.95), handR = Vector3(-0.32, 0.06, 0.95), elbowL = Vector3(1, 0, -0.3), elbowR = Vector3(-1, 0, -0.3)})
	var down := P({off = Vector3(0, 0.16, -0.44), hips = Vector3(0, -62, 0), chest = Vector3(0, -52, 0), head = Vector3(0, 42, 0),
			footL = Vector3(0.08, -0.62, 0.10), toeL = Vector3(0, -30, 0), kneeL = Vector3(0, -1, 1),
			footR = Vector3(-0.14, -0.30, 0.06), kneeR = Vector3(-1, -0.3, 0.6), toeR = Vector3(-40, 0, 0),
			handL = Vector3(0.36, 0.30, 0.62), handR = Vector3(-0.36, 0.30, 0.62),
			fistL = Vector3(0, 0, 1), fistR = Vector3(0, 0, 1), elbowL = Vector3(1, 0, 0), elbowR = Vector3(-1, 0, 0)})
	var rest := P({head = Vector3(0, 46, 0), off = Vector3(0, 0.16, -0.45)}, down)
	return [[0, st], [4, drop], [9, down], [24, rest], [40, rest]]


## A runner scared out of his skin: a jump with the arms thrown up, then
## rooted to the spot and shaking.
static func startle() -> Array:
	var flinch := P({off = Vector3(0, 0, -0.10), chest = Vector3(0, 16, 0), head = Vector3(0, 10, 0),
			handL = Vector3(0.30, -0.22, 0.86), handR = Vector3(-0.30, -0.22, 0.86)})
	var jump := P({off = Vector3(0, -0.02, 0.24), chest = Vector3(0, -12, 0), head = Vector3(0, -10, 0),
			handL = Vector3(0.46, -0.10, 1.36), handR = Vector3(-0.46, -0.10, 1.36), fistL = Vector3(0.3, 0, 1), fistR = Vector3(-0.3, 0, 1),
			elbowL = Vector3(1, 0.3, -0.3), elbowR = Vector3(-1, 0.3, -0.3),
			footL = Vector3(0.24, 0.02, 0.38), footR = Vector3(-0.24, 0.02, 0.38), toeL = Vector3(14, 35, 0), toeR = Vector3(-14, 35, 0)})
	var rooted := P({off = Vector3(0, 0, -0.10), chest = Vector3(0, 8, 0), head = Vector3(0, -4, 0),
			handL = Vector3(0.20, -0.26, 1.02), handR = Vector3(-0.20, -0.26, 1.02), fistL = Vector3(0, -0.2, 1), fistR = Vector3(0, -0.2, 1),
			footL = Vector3(0.12, 0, 0.10), footR = Vector3(-0.12, 0, 0.10), toeL = Vector3(-14, 0, 0), toeR = Vector3(14, 0, 0),
			kneeL = Vector3(-0.3, -1, 0), kneeR = Vector3(0.3, -1, 0)})
	var keys := [[0, flinch], [4, jump], [9, rooted]]
	for i in 8:
		var s := 1.0 if i % 2 == 0 else -1.0
		keys.append([11 + i * 2, P({off = Vector3(0.018 * s, 0, -0.10), chest = Vector3(3 * s, 9, 0), head = Vector3(-5 * s, -4, 0)}, rooted)])
	return keys


# ---------------------------------------------------------------- the Entity's jumpscare (JumpscareCut)

## Standing far off, arms hanging, head tipping over to one side.
static func loom() -> Array:
	var still := P({handL = Vector3(0.36, -0.06, 0.52), handR = Vector3(-0.36, -0.06, 0.52), head = Vector3(0, 8, 0)})
	return [[0, still], [9, still], [22, P({head = Vector3(0, 6, 26), chest = Vector3(0, 10, 0)}, still)]]


## Up against the glass: arms reaching past the camera on both sides, the head
## thrashing from side to side the whole time.
static func lunge() -> Array:
	var a := P({off = Vector3(0, -0.10, -0.06), chest = Vector3(0, 22, 0), head = Vector3(0, -12, 0),
			handL = Vector3(0.34, -0.62, 1.16), handR = Vector3(-0.34, -0.62, 1.16), fistL = Vector3(0.2, -0.3, 1), fistR = Vector3(-0.2, -0.3, 1),
			elbowL = Vector3(1, 0.2, -0.2), elbowR = Vector3(-1, 0.2, -0.2)})
	var keys := [[0, a]]
	for i in 16:
		var s := 1.0 if i % 2 == 0 else -1.0
		var much := 0.6 + 0.4 * absf(sin(i * 1.7))
		keys.append([2 + i * 2, P({head = Vector3(9 * s * much, -12 + 5 * sin(i * 2.9), 19 * s * much), chest = Vector3(4 * s, 22, 5 * s)}, a)])
	return keys


# ---------------------------------------------------------------- batting

## A batting pose in player.py's bat() style: both hands on the handle at
## `hands`, the bat pointing along `bat_dir`. The pitcher is on the left (+X).
static func bat(hands: Vector3, bat_dir: Vector3, changes: Dictionary) -> Dictionary:
	var d := bat_dir.normalized()
	var p := {handR = hands + d * 0.035, handL = hands - d * 0.04, gripR = d, gripL = d,
			fistR = Vector3(0.6, -0.8, 0), fistL = Vector3(-0.6, -0.8, 0)}
	p.merge(changes, true)
	return P(p)


## Squared around to bunt, facing the pitcher, bat level across the plate and
## held out front. Not played: BatterAnimator seeks it by pitch height,
## frame 0 = top of the zone (standing taller), BUNT_LOW_FRAME = bottom of the
## zone (knees bent, chest down), so the body does the work, not just the bat.
const BUNT_LOW_FRAME := 10

static func bunt() -> Array:
	var feet := {footL = Vector3(0.20, 0.14, 0.10), footR = Vector3(-0.02, -0.24, 0.10),
			toeL = Vector3(60, 0, 0), toeR = Vector3(50, 0, 0),
			kneeL = Vector3(1, 0.3, -0.1), kneeR = Vector3(1, -0.3, -0.1)}
	var high := bat(Vector3(0.34, -0.40, 0.98), Vector3(0.05, -1, 0.12), feet.merged({
			off = Vector3(0.05, -0.04, -0.09), hips = Vector3(50, 6, 0), chest = Vector3(62, 14, 0), head = Vector3(8, -4, 0),
			elbowL = Vector3(0.1, 0.6, -1), elbowR = Vector3(0.1, -0.6, -1)}))
	var low := bat(Vector3(0.36, -0.42, 0.66), Vector3(0.05, -1, 0.16), feet.merged({
			off = Vector3(0.07, -0.05, -0.27), hips = Vector3(50, 20, 0), chest = Vector3(62, 32, 0), head = Vector3(8, -20, 0),
			elbowL = Vector3(0.1, 0.6, -1), elbowR = Vector3(0.1, -0.6, -1)}))
	return [[0, high], [BUNT_LOW_FRAME, low]]


# ---------------------------------------------------------------- after the game

## Winning: one fist up, a small hop, done. Deadpan.
static func celebrate() -> Array:
	var up := P({off = Vector3(0, 0, -0.02), chest = Vector3(0, -4, 0), head = Vector3(0, -8, 0),
			handR = Vector3(-0.22, -0.04, 1.50), fistR = Vector3(0, -1, 0), gripR = Vector3(0, 0, 1), elbowR = Vector3(-1, 0.3, 0),
			handL = Vector3(0.36, -0.06, 0.60),
			footL = Vector3(0.16, 0, 0.10), footR = Vector3(-0.16, 0, 0.10)})
	var crouch := P({off = Vector3(0, 0, -0.10), chest = Vector3(0, 10, 0), handR = Vector3(-0.24, -0.10, 1.22)}, up)
	var hop := P({off = Vector3(0, 0, 0.10), footL = Vector3(0.16, 0, 0.18), footR = Vector3(-0.16, 0, 0.18),
			toeL = Vector3(8, 30, 0), toeR = Vector3(-8, 30, 0), handR = Vector3(-0.22, -0.04, 1.58)}, up)
	return [[0, up], [10, crouch], [16, hop], [22, up], [40, up]]


## Losing: head down, arms hanging.
static func slump() -> Array:
	var a := P({off = Vector3(0, 0, -0.05), chest = Vector3(0, 14, 0), head = Vector3(0, 34, 0),
			handL = Vector3(0.30, -0.04, 0.56), handR = Vector3(-0.30, -0.04, 0.56),
			footL = Vector3(0.12, 0, 0.10), footR = Vector3(-0.12, 0, 0.10)})
	var b := P({off = Vector3(0, 0, -0.06), chest = Vector3(0, 17, 0), head = Vector3(6, 38, 0)}, a)
	return [[0, a], [40, b], [80, a]]


# ---------------------------------------------------------------- Grok

## Grok's right forearm is a ball launcher (a rigid barrel: it points where
## the forearm points) and her bat hangs off her left hand alone (see
## tools/blender/grok.py). She pitches like a pitching machine:
## feed the ball into the hopper, square up, level the barrel at the plate,
## fire on RELEASE_FRAME and take the recoil. No leg kick, no arm slot.
static func grok_clips() -> Dictionary:
	var out := {
		"pitch_fastball": {keys = grok_delivery("fastball")},
		"pitch_control": {keys = grok_delivery("control")},
		"pitch_changeup": {keys = grok_delivery("changeup")},
		"pitch_special": {keys = grok_delivery("special")},
	}
	var b := []
	for k in bunt():
		b.append([k[0], grok_one_hand(k[1])])
	out["bunt"] = {keys = b, linear = true}
	out["fact_think"] = {keys = fact_think(), loop = true}
	out["fact_verdict"] = {keys = fact_verdict()}
	return out


## Being asked "grok is this true?" (CallReview): bat on the shoulder, muzzle
## to the chin, head tipping one way and then the other.
static func fact_think() -> Array:
	var a := P({off = Vector3(0, 0, -0.03), chest = Vector3(0, 3, 0), head = Vector3(-8, -8, 9),
			handR = Vector3(-0.28, -0.27, 1.00), elbowR = Vector3(-0.45, -0.1, -1), fistR = Vector3(0.35, -0.1, 1), gripR = Vector3(-1, 0, 0),
			handL = Vector3(0.36, -0.20, 0.92), elbowL = Vector3(1, 0.3, -0.8), fistL = Vector3(0, -0.6, 0.6), gripL = Vector3(0.25, 0.55, 0.8),
			footL = Vector3(0.17, 0, 0.10), footR = Vector3(-0.17, 0, 0.10)})
	var b := P({off = Vector3(0.02, 0, -0.045), chest = Vector3(0, 5, 2), head = Vector3(8, -10, -9),
			handR = Vector3(-0.26, -0.27, 1.02)}, a)
	return [[0, a], [6, a], [15, b], [21, b], [30, a]]


## "No.": the barrel goes up like a finger while she shakes her head.
static func fact_verdict() -> Array:
	var a: Dictionary = fact_think()[0][1]
	var dip := P({off = Vector3(0, 0, -0.08), chest = Vector3(0, 10, 0), head = Vector3(0, 8, 0),
			handR = Vector3(-0.30, -0.32, 0.90)}, a)
	var up := P({off = Vector3(0, -0.02, 0.0), chest = Vector3(0, -3, 0), head = Vector3(0, -4, 0),
			handR = Vector3(-0.42, -0.26, 1.22), elbowR = Vector3(-1, 0, -0.8), fistR = Vector3(0, -0.12, 1)}, a)
	var left := P({head = Vector3(24, -2, 0), handR = Vector3(-0.38, -0.27, 1.22), fistR = Vector3(0.22, -0.12, 1)}, up)
	var right := P({head = Vector3(-24, -2, 0), handR = Vector3(-0.45, -0.25, 1.21), fistR = Vector3(-0.22, -0.12, 1)}, up)
	return [[0, a], [4, dip], [9, up], [13, left], [18, right], [23, left], [28, right], [34, up], [60, up]]


## Batting one-handed (left): the launcher tucks at her right side, barrel
## forward, turning with the chest. The left hand moves up the handle by the
## gap between the hands, so the bat ends up where a two-handed grip puts it.
static func grok_one_hand(src: Dictionary) -> Dictionary:
	var p := src.duplicate()
	var r := PoseRig.rot(p["chest"])
	var c := Vector3(0, 0, 0.85) + (p["off"] as Vector3)
	p["handL"] = (p["handL"] as Vector3) + (p["gripL"] as Vector3).normalized() * 0.075
	p["handR"] = c + r * Vector3(-0.30, -0.12, -0.10)
	p["elbowR"] = r * Vector3(-1, 0.6, -0.3)
	p["fistR"] = r * Vector3(0, -1, 0.25)
	p["gripR"] = r * Vector3(-1, 0, 0)
	return p


static func grok_delivery(kind: String) -> Array:
	var s := set_pose()
	var feet := {footL = Vector3(0.19, -0.12, 0.10), footR = Vector3(-0.19, 0.08, 0.10),
			toeL = Vector3(8, 0, 0), toeR = Vector3(-12, 0, 0)}
	# the left hand drops the ball into the hopper on top of the barrel
	var feed := P({off = Vector3(0, 0, -0.05), chest = Vector3(0, 8, 0), head = Vector3(0, 6, 0),
			handR = Vector3(-0.24, -0.32, 0.82), elbowR = Vector3(-1, 0.4, -0.4), fistR = Vector3(0, -1, 0), gripR = Vector3(-1, 0, 0),
			handL = Vector3(-0.10, -0.26, 1.04), elbowL = Vector3(1, 0.2, -0.3), fistL = Vector3(-0.3, -0.3, -1), gripL = Vector3(-1, 0, 0),
			footL = Vector3(0.17, -0.02, 0.10), footR = Vector3(-0.17, 0.02, 0.10)})
	# barrel level at the plate, left hand bracing under it
	var aim := P(feet.merged({off = Vector3(0, -0.03, -0.08), hips = Vector3(0, 6, 0), chest = Vector3(-6, 4, 0), head = Vector3(0, -2, 0),
			handR = Vector3(-0.20, -0.44, 0.98), elbowR = Vector3(-1, 0.3, -0.4), fistR = Vector3(0, -1, 0.02), gripR = Vector3(-1, 0, 0),
			handL = Vector3(0.08, -0.34, 0.88), elbowL = Vector3(1, 0.2, -0.6), fistL = Vector3(-0.4, -0.6, 0.6)}))
	var hum := P({off = Vector3(0, -0.03, -0.10), chest = Vector3(-6, 6, 0)}, aim)   # a beat to spin up
	var kick := P({off = Vector3(0, 0.04, -0.07), chest = Vector3(-6, -6, 0), head = Vector3(0, -10, 0),
			handR = Vector3(-0.21, -0.32, 1.08), fistR = Vector3(0, -0.72, 0.68),
			handL = Vector3(0.10, -0.28, 0.86)}, aim)
	var finish := P({off = Vector3(0, -0.05, -0.10), hips = Vector3(0, 14, 0), chest = Vector3(0, 18, 0), head = Vector3(0, -6, 0),
			handL = Vector3(0.30, -0.30, 0.76), fistL = Vector3(0.3, -0.2, 1), gripL = Vector3(0, -1, 0.3), elbowL = Vector3(1, 0.2, -0.6),
			handR = Vector3(-0.30, -0.28, 0.72), elbowR = Vector3(-1, 0.4, -0.4), fistR = Vector3(0, -1, 0), gripR = Vector3(-1, 0, 0),
			footL = Vector3(0.20, -0.10, 0.10), footR = Vector3(-0.20, -0.02, 0.10),
			toeL = Vector3(10, 0, 0), toeR = Vector3(-10, 0, 0)})
	match kind:
		"control":
			# a softer pop: half the kick
			var soft := PoseRig.mix(aim, kick, 0.45)
			return [[0, s], [6, feed], [12, aim], [16, hum], [18, aim], [21, soft], [30, aim], [44, finish]]
		"changeup":
			# looks the same until the release, then a sputter: the barrel droops
			var sputter := P({handR = Vector3(-0.22, -0.40, 0.90), fistR = Vector3(0, -0.85, -0.5), head = Vector3(0, 6, 0)}, PoseRig.mix(aim, kick, 0.3))
			return [[0, s], [6, feed], [12, aim], [16, hum], [18, aim], [22, sputter], [32, sputter], [46, finish]]
		"special":
			# the barrel goes once round overhead before it levels off
			var up := P({off = Vector3(0, 0, -0.04), chest = Vector3(-4, -4, 0), head = Vector3(0, -10, 0),
					handR = Vector3(-0.26, -0.06, 1.40), elbowR = Vector3(-1, 0.2, 0), fistR = Vector3(0, 0, 1), gripR = Vector3(-1, 0, 0),
					handL = Vector3(0.28, -0.20, 0.80)})
			var back := P({handR = Vector3(-0.34, 0.26, 1.10), fistR = Vector3(0, 1, 0.2), elbowR = Vector3(-1, -0.2, -0.4)}, up)
			return [[0, s], [4, feed], [8, up], [11, back], [15, aim], [17, hum], [18, aim], [21, kick], [30, aim], [44, finish]]
	return [[0, s], [6, feed], [12, aim], [16, hum], [18, aim], [21, kick], [30, aim], [44, finish]]


# ---------------------------------------------------------------- Home Run

## Something held out in front of a body turned `yaw` degrees: x to his left,
## -y ahead of him.
static func _turned(yaw: float, v: Vector3) -> Vector3:
	return Basis(Vector3(0, 0, 1), deg_to_rad(yaw)) * v


## His power, from the batting stance and back to it: he turns out of the box
## toward the camera with the bat planted like a cane, brings a donut out from
## behind his back, admires it, finishes it in three bites, gulps and pats his
## belly. DonutSnack puts the donut, the bites and the chewing on top and
## goes by the same frame numbers.
static func eat_donut() -> Array:
	var stance := bat(Vector3(-0.19, -0.24, 0.88), Vector3(-0.45, 0.20, 0.87), {off = Vector3(-0.02, 0, -0.07),
			hips = Vector3(-8, 6, 0), chest = Vector3(-22, 8, 0), head = Vector3(48, 4, 0),
			elbowL = Vector3(0.2, -0.4, -1), elbowR = Vector3(-1, 0.4, -0.5),
			footL = Vector3(0.25, -0.02, 0.10), footR = Vector3(-0.25, 0.0, 0.10), toeL = Vector3(14, 0, 0), toeR = Vector3(-10, 0, 0)})
	var yaw := -48.0
	# bat planted, free hand digging behind his back
	var dig := P({off = Vector3(-0.02, 0, -0.03), hips = Vector3(-28, 2, 0), chest = Vector3(-36, 4, 4), head = Vector3(-30, 6, 0),
			handR = _turned(yaw, Vector3(-0.42, -0.14, 0.70)), gripR = _turned(yaw, Vector3(-0.12, -0.22, -1)), fistR = _turned(yaw, Vector3(-0.3, -1, 0)),
			elbowR = _turned(yaw, Vector3(-1, 0.5, 0)),
			handL = _turned(yaw, Vector3(0.24, 0.24, 0.66)), elbowL = _turned(yaw, Vector3(1, 0.6, 0)),
			gripL = _turned(yaw, Vector3(-1, 0, 0)), fistL = _turned(yaw, Vector3(0, 0, -1)),
			footL = Vector3(0.22, -0.06, 0.10), footR = Vector3(-0.22, 0.0, 0.10), toeL = Vector3(-18, 0, 0), toeR = Vector3(-46, 0, 0)})
	var hold := {gripL = _turned(yaw, Vector3(-1, 0, 0)), fistL = _turned(yaw, Vector3(0, -0.35, 1)), elbowL = _turned(yaw, Vector3(1, -0.1, -0.5))}
	# there you are
	var admire := P({off = Vector3(-0.02, 0, -0.02), hips = Vector3(-34, -4, 0), chest = Vector3(yaw, -6, -3), head = Vector3(-46, 10, 7),
			handL = _turned(yaw, Vector3(0.15, -0.47, 0.86))}.merged(hold), dig)
	var gaze := P({handL = _turned(yaw, Vector3(0.13, -0.45, 0.90)), head = Vector3(-46, 7, -7)}, admire)
	var bite := func(deep: float, lean: float) -> Dictionary:
		return P({chest = Vector3(yaw, 6 + lean, 0), head = Vector3(-52, 10 + lean, 0), off = Vector3(-0.02, 0, -0.04),
				handL = _turned(yaw, Vector3(-0.04, -0.40 - lean * 0.004, 0.80 + deep))}, admire)
	var chew := func(side: float) -> Dictionary:
		return P({chest = Vector3(yaw, 0, side * 2), head = Vector3(-52 + side * 5, 0, side * 6), off = Vector3(-0.02, 0, -0.025),
				handL = _turned(yaw, Vector3(0.12, -0.45, 0.80))}, admire)
	var shove := P({handL = _turned(yaw, Vector3(-0.04, -0.33, 0.96)), head = Vector3(-52, -8, 0), chest = Vector3(yaw, -2, 0)}, bite.call(0.10, 0.0))
	var munch := P({handL = _turned(yaw, Vector3(0.18, -0.38, 0.78))}, chew.call(1.0))
	# down it goes, chin up, hand on a happy belly
	var belly := {fistL = _turned(yaw, Vector3(-0.8, -0.4, 0)), gripL = _turned(yaw, Vector3(0, 0, 1)), elbowL = _turned(yaw, Vector3(1, 0, -0.3))}
	var gulp := P({off = Vector3(-0.02, 0, 0.0), chest = Vector3(yaw, -10, 0), head = Vector3(-50, -20, 0),
			handL = _turned(yaw, Vector3(0.0, -0.37, 0.78))}.merged(belly), admire)
	var pat := P({handL = _turned(yaw, Vector3(0.02, -0.42, 0.70)), chest = Vector3(yaw, -8, 0), head = Vector3(-50, -8, 0)}, gulp)
	return [[0, stance], [7, dig], [14, admire], [19, gaze], [24, bite.call(0.0, 6.0)], [28, chew.call(1.0)], [32, bite.call(0.03, 6.0)],
			[36, chew.call(-1.0)], [40, shove], [45, munch], [50, gulp], [54, pat], [58, gulp], [68, stance]]


## No hurry, that ball's gone: chest out, eyes on the outfield (on his left all
## the way to first), one arm swinging, the other waving to the crowd.
static func stroll() -> Array:
	var keys := []
	for i in 9:
		var a := TAU * i / 8.0
		var s := cos(a)          # +1 = left foot forward
		var lift := sin(a)       # which foot is in the air
		var wave := sin(a * 2.0)
		keys.append([i * 2, P({off = Vector3(0.018 * lift, 0, 0.012 - 0.03 * absf(s)), hips = Vector3(-10 * s, -5, 3 * lift),
				chest = Vector3(9 * s, -11, -2 * lift), head = Vector3(34, -14, 4 * lift),
				footL = Vector3(0.12, -0.27 * s, 0.10 + 0.09 * maxf(-lift, 0.0)), footR = Vector3(-0.12, 0.27 * s, 0.10 + 0.09 * maxf(lift, 0.0)),
				toeL = Vector3(14, 22 * maxf(-s, 0.0) - 14 * maxf(s, 0.0), 0), toeR = Vector3(-14, 22 * maxf(s, 0.0) - 14 * maxf(-s, 0.0), 0),
				handL = Vector3(0.42, 0.20 * s - 0.04, 0.66 + 0.04 * absf(s)), elbowL = Vector3(1, 0.6, 0),
				handR = Vector3(-0.36 + 0.15 * wave, -0.10, 1.42), elbowR = Vector3(-1, 0.1, -0.4),
				gripR = Vector3(1, 0, 0), fistR = Vector3(0.35 * wave, 0, 1)})])
	return keys
