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
	}


## The clips for one body: all() with that model's own versions swapped in.
static func for_model(model_id: String) -> Dictionary:
	var clips := all()
	if model_id == "grok":
		clips.merge(grok_clips(), true)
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
static func delivery(kind: String) -> Array:
	var s := set_pose()
	var finish := P({off = Vector3(0.02, -0.30, -0.10), hips = Vector3(8, 14, 0), chest = Vector3(6, 18, 0), head = Vector3(0, -8, 0),
			handL = Vector3(0.30, -0.30, 0.78), fistL = Vector3(0.3, -0.2, 1), gripL = Vector3(0, -1, 0.3), elbowL = Vector3(1, 0.2, -0.6),
			handR = Vector3(-0.30, -0.26, 0.70), elbowR = Vector3(-1, 0.4, -0.4),
			footL = Vector3(0.20, -0.43, 0.10), footR = Vector3(-0.22, -0.30, 0.10),
			toeL = Vector3(10, 0, 0), toeR = Vector3(-10, 0, 0)})
	var lift := P({off = Vector3(-0.03, 0.03, 0.0), hips = Vector3(-60, -4, 0), chest = Vector3(-66, -4, 0), head = Vector3(-10, 0, 0),
			handL = Vector3(-0.10, -0.22, 0.96), handR = Vector3(-0.15, -0.20, 0.94),
			fistL = Vector3(-1, -0.2, 0.3), fistR = Vector3(1, -0.2, 0.3),
			footL = Vector3(0.0, -0.22, 0.50), kneeL = Vector3(0, -1, 0.3), toeL = Vector3(-50, 25, 0),
			footR = Vector3(-0.13, 0.02, 0.10), toeR = Vector3(-60, 0, 0), kneeR = Vector3(-0.8, -0.6, 0)})
	var drop := P({off = Vector3(-0.02, -0.06, -0.08), hips = Vector3(-55, -2, 0), chest = Vector3(-62, -8, 0), head = Vector3(-8, 2, 0),
			handL = Vector3(0.06, -0.30, 0.90), handR = Vector3(-0.32, 0.12, 0.84),
			fistR = Vector3(0, 0, -1), gripR = Vector3(-1, 0.2, -0.3), elbowR = Vector3(-1, 0.4, 0),
			footL = Vector3(0.06, -0.30, 0.30), kneeL = Vector3(0, -1, 0.1), toeL = Vector3(-40, 10, 0),
			footR = Vector3(-0.13, 0.04, 0.10), toeR = Vector3(-60, 0, 0), kneeR = Vector3(-0.8, -0.6, 0)})
	var cock := P({off = Vector3(0, -0.12, -0.13), hips = Vector3(-25, 4, 0), chest = Vector3(-48, -10, 0), head = Vector3(-4, 6, 0),
			handR = Vector3(-0.46, 0.26, 1.10), elbowR = Vector3(-1, 0.5, -0.4), fistR = Vector3(0, 0.2, 1), gripR = Vector3(-1, 0, 0),
			handL = Vector3(0.18, -0.52, 0.98), elbowL = Vector3(1, 0, -0.5), fistL = Vector3(0, -1, 0.2),
			footL = Vector3(0.12, -0.44, 0.11), toeL = Vector3(-10, 0, 0),
			footR = Vector3(-0.15, 0.12, 0.10), toeR = Vector3(-60, 10, 0)})
	var drive := P({off = Vector3(0.01, -0.18, -0.15), hips = Vector3(5, 10, 0), chest = Vector3(-5, 12, 0), head = Vector3(-6, 6, 0),
			handR = Vector3(-0.36, 0.02, 1.26), elbowR = Vector3(-1, 0.3, 0.1), fistR = Vector3(0, -0.2, 1), gripR = Vector3(-1, 0, 0.2),
			handL = Vector3(0.30, -0.36, 0.86), elbowL = Vector3(1, 0, -0.6),
			footL = Vector3(0.13, -0.44, 0.10), footR = Vector3(-0.16, 0.12, 0.12), toeR = Vector3(-40, 30, 0)})
	var release := P({off = Vector3(0.02, -0.22, -0.14), hips = Vector3(20, 16, 0), chest = Vector3(30, 28, 0), head = Vector3(-6, 2, 0),
			handR = Vector3(-0.38, -0.55, 1.08), elbowR = Vector3(-1, 0.2, 0.3), fistR = Vector3(0, -1, 0.2), gripR = Vector3(-1, 0, 0),
			handL = Vector3(0.34, -0.10, 0.70), elbowL = Vector3(1, 0.3, -0.5),
			footL = Vector3(0.13, -0.44, 0.10), footR = Vector3(-0.18, 0.12, 0.20), toeR = Vector3(-10, 55, 0)})
	var follow := P({off = Vector3(0.04, -0.28, -0.16), hips = Vector3(35, 26, 0), chest = Vector3(46, 46, 0), head = Vector3(-18, -8, 0),
			handR = Vector3(0.16, -0.60, 0.40), elbowR = Vector3(-1, -0.2, 0), fistR = Vector3(0.3, -0.3, -1),
			handL = Vector3(0.32, -0.02, 0.58),
			footL = Vector3(0.13, -0.44, 0.10), footR = Vector3(-0.22, -0.04, 0.34), toeR = Vector3(0, 60, 0)})
	match kind:
		"control":
			# slide step: barely a leg lift, quick hands, a three-quarter arm slot
			var hitch := P({off = Vector3(-0.02, 0.0, -0.06), hips = Vector3(-35, 2, 0), chest = Vector3(-40, 0, 0), head = Vector3(-6, 0, 0),
					handL = Vector3(0.0, -0.26, 0.90), handR = Vector3(-0.06, -0.24, 0.89),
					fistL = Vector3(-1, -0.2, 0.3), fistR = Vector3(1, -0.2, 0.3),
					footL = Vector3(0.10, -0.14, 0.20), kneeL = Vector3(0, -1, 0.2), toeL = Vector3(-30, 10, 0),
					footR = Vector3(-0.14, 0.03, 0.10), toeR = Vector3(-50, 0, 0), kneeR = Vector3(-0.8, -0.6, 0)})
			var c_cock := P({handR = Vector3(-0.52, 0.20, 0.98), elbowR = Vector3(-1, 0.4, -0.6),
					footL = Vector3(0.13, -0.36, 0.10), off = Vector3(0, -0.09, -0.11)}, cock)
			var c_drive := P({handR = Vector3(-0.50, -0.06, 1.08), elbowR = Vector3(-1, 0.2, -0.3),
					footL = Vector3(0.13, -0.36, 0.10), off = Vector3(0.01, -0.14, -0.12)}, drive)
			var c_release := P({handR = Vector3(-0.50, -0.50, 0.98), elbowR = Vector3(-1, 0.1, -0.2), chest = Vector3(26, 22, -8),
					footL = Vector3(0.13, -0.36, 0.10), off = Vector3(0.02, -0.18, -0.12)}, release)
			var c_follow := P({handR = Vector3(0.10, -0.52, 0.55), chest = Vector3(36, 34, 0), hips = Vector3(28, 18, 0),
					footL = Vector3(0.13, -0.36, 0.10), footR = Vector3(-0.20, -0.06, 0.22), off = Vector3(0.03, -0.22, -0.12)}, follow)
			return [[0, s], [6, hitch], [11, c_cock], [15, c_drive], [18, c_release], [23, c_follow], [30, c_follow], [44, finish]]
		"changeup":
			# sells the fastball, but the arm drags and the body stays tall
			var u_release := P({chest = Vector3(24, 20, 0), head = Vector3(-4, -2, 0), handR = Vector3(-0.36, -0.48, 1.02),
					fistR = Vector3(0, -1, -0.3), off = Vector3(0.02, -0.20, -0.11)}, release)
			var u_follow := P({handR = Vector3(0.02, -0.46, 0.50), chest = Vector3(34, 30, 0), hips = Vector3(28, 18, 0),
					head = Vector3(-10, -12, 0), footR = Vector3(-0.20, 0.0, 0.26), off = Vector3(0.03, -0.24, -0.12)}, follow)
			return [[0, s], [6, lift], [9, lift], [12, drop], [14, cock], [16, drive], [18, u_release], [24, u_follow], [32, u_follow], [46, finish]]
		"special":
			# full windup: hands over the head first
			var over := P({off = Vector3(0, 0.03, 0.0), chest = Vector3(0, -6, 0), head = Vector3(0, -8, 0),
					handL = Vector3(0.05, -0.08, 1.40), handR = Vector3(-0.02, -0.08, 1.40),
					fistL = Vector3(-1, 0.2, 0), fistR = Vector3(1, 0.2, 0), gripL = Vector3(0, -0.2, 1), gripR = Vector3(0, -0.2, 1),
					elbowL = Vector3(1, -0.2, 0), elbowR = Vector3(-1, -0.2, 0),
					footL = Vector3(0.15, 0.06, 0.10), footR = Vector3(-0.15, 0.02, 0.10)})
			var hi_lift := P({footL = Vector3(0.0, -0.18, 0.58)}, lift)
			return [[0, s], [4, over], [8, hi_lift], [12, drop], [14, cock], [16, drive], [18, release], [23, follow], [32, follow], [46, finish]]
	return [[0, s], [6, lift], [9, lift], [12, drop], [14, cock], [16, drive], [18, release], [23, follow], [32, follow], [46, finish]]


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
	return out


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
