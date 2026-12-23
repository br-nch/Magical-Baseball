class_name PoseRig
extends RefCounted
## Runtime port of the art pipeline's pose solver (tools/blender/player.py
## solve() and characters.py retarget()), so new clips can be authored in code
## and baked straight into a model's AnimationPlayer when it loads: no Blender
## run, no GLB rebuild, and every body (Stilts, Gremlin, Entity, Butterfingers,
## ...) gets its own fitted version from its real bone positions.
##
## Poses use the pipeline's vocabulary and Blender's axes, so poses can be
## copied between the two: +X is the character's left, -Y is forward (the way
## the character faces), +Z is up, metres on the standard player's body.
##   off            hips offset from their rest spot
##   hips/chest/head  (yaw toward own left, lean forward, roll left) in degrees
##   handL/handR    wrist targets          elbowL/elbowR  elbow pole directions
##   gripL/gripR    held item's axis       fistL/fistR    knuckle direction
##   footL/footR    ankle targets          kneeL/kneeR    knee pole directions
##   toeL/toeR      foot (yaw, pitch, -) in degrees

const FPS := 30.0
## Blender (x, y, z) -> Godot (x, z, -y), as the glTF exporter writes it.
const C := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const SOLVED := ["root", "hips", "spine", "chest", "head",
		"upper_arm.L", "forearm.L", "hand.L", "upper_arm.R", "forearm.R", "hand.R",
		"thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"]
const STILT := 1.40

var skeleton: Skeleton3D
var kind := ""
var track_prefix := ""
var head := {}      # bone -> rest head position, Blender axes
var tail_hand := {} # "L"/"R" -> rest palm position (the hand bone's tail)
var parent := {}    # bone -> parent bone name ("" for the root)
var rest_g := {}    # bone -> global rest basis, Godot axes
var _idle_tracks := {}  # bone -> {type: value} for bones this rig doesn't solve


func _init(sk: Skeleton3D, model_kind: String, anim: AnimationPlayer) -> void:
	skeleton = sk
	kind = model_kind
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var g := sk.get_bone_global_rest(i)
		head[n] = C.transposed() * g.origin
		rest_g[n] = g.basis.orthonormalized()
		var p := sk.get_bone_parent(i)
		parent[n] = sk.get_bone_name(p) if p >= 0 else ""
	tail_hand["L"] = head.get("glove_socket", head["hand.L"])
	tail_hand["R"] = head.get("bat_socket", head["hand.R"])
	if parent.get("bat_socket", "hand.R") != "hand.R":  # Wilbur and Grok bat with the left hand
		tail_hand["R"] = head["hand.R"] + (head["hand.R"] - head["forearm.R"]).normalized() * 0.065
	track_prefix = String(anim.get_parent().get_path_to(sk)) if anim else "Armature/Skeleton3D"
	if anim and anim.has_animation("idle"):
		var idle := anim.get_animation("idle")
		track_prefix = String(idle.track_get_path(0)).get_slice(":", 0)
		for t in idle.get_track_count():
			var bone := String(idle.track_get_path(t)).get_slice(":", 1)
			if SOLVED.has(bone) or idle.track_get_key_count(t) == 0:
				continue
			if not _idle_tracks.has(bone):
				_idle_tracks[bone] = {}
			_idle_tracks[bone][idle.track_get_type(t)] = idle.track_get_key_value(t, 0)


# ---------------------------------------------------------------- pose helpers

static func neutral() -> Dictionary:
	var p := {"off": Vector3.ZERO, "hips": Vector3.ZERO, "chest": Vector3.ZERO, "head": Vector3.ZERO}
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		p["hand" + side] = Vector3(s * 0.40, -0.04, 0.60)
		p["elbow" + side] = Vector3(s * 0.6, 1.0, 0)
		p["fist" + side] = Vector3(s * 0.3, -0.1, -1)
		p["grip" + side] = Vector3(0, -1, 0.1)
		p["foot" + side] = Vector3(s * 0.14, 0, 0.10)
		p["toe" + side] = Vector3(s * 8, 0, 0)
		p["knee" + side] = Vector3(s * 0.15, -1, 0)
	return p


## A neutral pose with some values changed (or a copy of base with them changed).
static func pose(changes: Dictionary, base := {}) -> Dictionary:
	var p := neutral() if base.is_empty() else base.duplicate()
	for k in changes:
		p[k] = changes[k]
	return p


static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = (a[k] as Vector3).lerp(b[k], t)
	return out


static func rot(v: Vector3) -> Basis:
	## (yaw toward own left, lean forward, roll left), as player.py rot().
	return Basis(Vector3(0, 0, 1), deg_to_rad(v.x)) * Basis(Vector3(1, 0, 0), deg_to_rad(v.y)) * Basis(Vector3(0, 1, 0), deg_to_rad(v.z))


static func _frame(dir: Vector3, hint: Vector3) -> Basis:
	var y := dir.normalized()
	var x := hint - y * hint.dot(y)
	if x.length() < 1e-4:
		x = Vector3(1, 0, 0) if absf(y.x) < 0.9 else Vector3(0, 1, 0)
		x = (x - y * x.dot(y))
	x = x.normalized()
	return Basis(x, y, x.cross(y))


static func _delta(rest_dir: Vector3, rest_hint: Vector3, new_dir: Vector3, new_hint: Vector3) -> Basis:
	return _frame(new_dir, new_hint) * _frame(rest_dir, rest_hint).inverse()


## R turned the shortest way so that a bone it carries along rest_dir points
## along new_dir. Limbs only ever swing at the joint, never roll. (Rolling them
## to face the elbow or knee pole spun them half a turn, twisting the skin,
## whenever they passed the pole.)
static func _swing(R: Basis, rest_dir: Vector3, new_dir: Vector3) -> Basis:
	return Basis(Quaternion((R * rest_dir).normalized(), new_dir.normalized())) * R


static func _two_bone(start: Vector3, target: Vector3, a: float, b: float, pole: Vector3) -> Array:
	var d := target - start
	var dist := clampf(d.length(), absf(a - b) + 1e-3, a + b - 1e-3)
	d = d.normalized()
	var cosv := (a * a + dist * dist - b * b) / (2 * a * dist)
	var side := (pole - d * pole.dot(d)).normalized()
	var mid := start + (d * cosv + side * sqrt(maxf(1 - cosv * cosv, 0))) * a
	return [mid, start + d * dist]


# ---------------------------------------------------------------- retargeting

## Move the standard player's hand and foot targets to suit this body
## (characters.py retarget()). Hips are rooted at this body's own rest hips.
func retarget(src: Dictionary) -> Dictionary:
	var p := src.duplicate()
	match kind:
		"entity":
			return _long_limbs(p, Vector3(0, 0.10, 1.72), [1.2, 1.7, 1.6, 2.5], 1.8, 2.0)
		"butterfingers":
			return _long_limbs(p, Vector3(0, 0.005, 1.54), [1.2, 1.4, 1.35, 1.6], 1.5, 1.6)
		"gremlin":
			for side: String in ["L", "R"]:
				var h: Vector3 = p["hand" + side]
				if h.y < 0.1:
					h.y -= 0.22 * maxf(1 - pow(h.x / 0.55, 2), 0)
				h.x *= 1.15
				h.z -= 0.36
				p["hand" + side] = h
				var f: Vector3 = p["foot" + side]
				f.x *= 1.3
				p["foot" + side] = f
		"blobber":
			for side: String in ["L", "R"]:
				var h: Vector3 = p["hand" + side]
				if h.y < 0.1:
					h.y -= 0.20 * maxf(1 - pow(h.x / 0.55, 2), 0)
				h.x *= 1.12
				h.z -= 0.34
				p["hand" + side] = h
				var f: Vector3 = p["foot" + side]
				f.x *= 1.25
				p["foot" + side] = f
		"goose":
			return _goose(p)
		"tratchuar":
			for side: String in ["L", "R"]:
				var h: Vector3 = p["hand" + side]
				if h.y < 0.1:
					h.y -= 0.07
				p["hand" + side] = h
			var g: Vector3 = p["gripR"]
			# squared to bunt (one hand above the other on the handle): wand level
			var apart: Vector3 = (p["handR"] as Vector3) - (p["handL"] as Vector3)
			var two_handed := apart.length() < 0.16 and apart.normalized().dot(g.normalized()) > 0.9
			if g.y < -0.9 and absf(g.x) < 0.1 and not two_handed:  # hands at rest: hold the wand upright
				p["gripR"] = Vector3(-0.30, -0.40, 0.87)
				p["fistR"] = Vector3(0, -1, 0)
		"triple_t":
			for side: String in ["L", "R"]:
				var h: Vector3 = p["hand" + side]
				if h.y < 0.1:
					h.y -= 0.11 * maxf(1 - pow(h.x / 0.40, 2), 0)
				p["hand" + side] = h
				var f: Vector3 = p["foot" + side]
				f.x *= 0.85
				p["foot" + side] = f
		"wilbur":  # bat in the left hand alone, the cannon hanging back by his hip
			var gl: Vector3 = p["gripL"]
			var gr: Vector3 = p["gripR"]
			if ((p["handL"] as Vector3) - (p["handR"] as Vector3)).length() < 0.16 and gl.normalized().dot(gr.normalized()) > 0.9:
				var turn := rot(Vector3((p["hips"] as Vector3).x, 0, 0))
				p["handL"] = p["handR"]
				p["gripL"] = gr
				p["fistL"] = p["fistR"]
				p["elbowL"] = Vector3(0.3, -0.5, -1)
				p["handR"] = (p["off"] as Vector3) + turn * Vector3(-0.46, 0.13, 0.60)
				p["elbowR"] = turn * Vector3(-1, 0.6, 0.1)
				p["gripR"] = turn * Vector3(-0.2, -0.3, -1)
				p["fistR"] = turn * Vector3(-1, 0, 0)
		"stilts":
			for side: String in ["L", "R"]:
				p["hand" + side] += Vector3(0, 0, STILT)
				p["foot" + side] += Vector3(0, 0, STILT)
	return p


## Hands and feet onto the wings and short legs (goose.py retarget()).
func _goose(p: Dictionary) -> Dictionary:
	const REACH := 0.55  # wing reach over the player's arm reach
	const STEP := 0.45   # leg length over the player's
	var reach := func(h: Vector3) -> Vector3:
		return Vector3(0, -0.02, 0.43) + (h - Vector3(0, 0, 0.955)) * REACH
	var left: Vector3 = p["handL"]
	var right: Vector3 = p["handR"]
	if (left - right).length() < 0.16:  # both on the bat: keep the grip
		var middle := (left + right) / 2
		var moved: Vector3 = reach.call(middle)
		p["handL"] = moved + (left - middle) * REACH
		p["handR"] = moved + (right - middle) * REACH
	else:
		for side: String in ["L", "R"]:
			var s := 1.0 if side == "L" else -1.0
			var h: Vector3 = p["hand" + side]
			# a hand hanging low at the side folds its wing back along the body
			var rest := clampf((0.82 - h.z) / 0.14, 0, 1) * clampf((h.y + 0.28) / 0.14, 0, 1)
			p["hand" + side] = (reach.call(h) as Vector3).lerp(Vector3(s * 0.165, 0.17, 0.33), rest)
			p["elbow" + side] = (p["elbow" + side] as Vector3).lerp(Vector3(s, 0.2, 0.6), rest)
	for side: String in ["L", "R"]:
		var f: Vector3 = p["foot" + side]
		p["foot" + side] = Vector3(f.x * 0.5, f.y * STEP, 0.045 + (f.z - 0.10) * STEP)
	p["off"] = p["off"] * STEP
	return p


func _long_limbs(p: Dictionary, shoulders: Vector3, gain: Array, stride: float, lift: float) -> Dictionary:
	var ps := Vector3(0, 0, 0.955)
	var reach := func(h: Vector3) -> Vector3:
		var d := h - ps
		return shoulders + Vector3(d.x * gain[0], d.y * gain[1], d.z * (gain[3] if d.z < 0 else gain[2]))
	var left: Vector3 = p["handL"]
	var right: Vector3 = p["handR"]
	if (left - right).length() < 0.16:
		var middle := (left + right) / 2
		var moved: Vector3 = reach.call(middle)
		p["handL"] = moved + (left - middle)
		p["handR"] = moved + (right - middle)
	else:
		p["handL"] = reach.call(left)
		p["handR"] = reach.call(right)
	for side: String in ["L", "R"]:
		var f: Vector3 = p["foot" + side]
		p["foot" + side] = Vector3(f.x * 1.1, f.y * stride, 0.10 + (f.z - 0.10) * lift)
	p["off"] = p["off"] * stride
	return p


# ---------------------------------------------------------------- solving

## Armature-space rotation delta R (Blender axes) and head position H per bone.
func solve(p: Dictionary) -> Array:
	var R := {"root": Basis.IDENTITY}
	var H := {"root": Vector3.ZERO}
	var place := func(n: String) -> void:
		var par: String = parent[n]
		H[n] = H[par] + (R[par] as Basis) * (head[n] - head[par])
	R["hips"] = rot(p["hips"])
	H["hips"] = head["hips"] + p["off"]
	place.call("spine")
	R["spine"] = Basis(rot(p["hips"]).get_rotation_quaternion().slerp(rot(p["chest"]).get_rotation_quaternion(), 0.5))
	place.call("chest")
	R["chest"] = rot(p["chest"])
	place.call("head")
	R["head"] = rot(p["head"])
	for side: String in ["L", "R"]:
		for limb in [["upper_arm.", "forearm.", "hand.", "hand", "elbow"],
				["thigh.", "shin.", "foot.", "foot", "knee"]]:
			var up: String = limb[0] + side
			var low: String = limb[1] + side
			var end: String = limb[2] + side
			var pole: Vector3 = p[limb[4] + side]
			place.call(up)
			var a: Vector3 = head[low] - head[up]
			var b: Vector3 = head[end] - head[low]
			var mt := _two_bone(H[up], p[limb[3] + side], a.length(), b.length(), pole)
			R[up] = _swing(R[parent[up]], a, mt[0] - H[up])
			H[low] = mt[0]
			R[low] = _swing(R[up], b, mt[1] - mt[0])
			H[end] = mt[1]
		var hand := "hand." + side
		var rest_dir: Vector3 = tail_hand[side] - head[hand]
		var grip: Vector3 = (p["grip" + side] as Vector3).normalized()
		var fist: Vector3 = p["fist" + side]
		fist = (fist - grip * fist.dot(grip)).normalized()
		var down := Vector3(0, -1, 0)
		var rest_fist := rest_dir - down * rest_dir.dot(down)
		R[hand] = _delta(down, rest_fist, grip, fist)
		var toe: Vector3 = p["toe" + side]
		R["foot." + side] = rot(Vector3(toe.x, toe.y, 0))
		if head.has("stilt." + side):
			R["stilt." + side] = rot(Vector3(toe.x, 0, 0))
			H["stilt." + side] = H["foot." + side]
	return [R, H]


## Local bone rotations (Godot axes) for a pose, plus the hips position.
func local_pose(p: Dictionary) -> Dictionary:
	var rh := solve(retarget(p))
	var R: Dictionary = rh[0]
	var H: Dictionary = rh[1]
	var G := {}
	var out := {}
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		var par: String = parent[n]
		var r_b: Basis = R.get(n, R.get(par, Basis.IDENTITY))
		if n.begins_with("tongue"):
			r_b = R["chest"]
		G[n] = (C * r_b * C.transposed()) * (rest_g[n] as Basis)
		var local: Basis = (G[par] as Basis).inverse() * G[n] if par != "" else G[n]
		out[n] = local.get_rotation_quaternion()
	out["@hips_pos"] = C * (H["hips"] as Vector3)
	return out


# ---------------------------------------------------------------- baking

## keys: [[frame, pose], ...] at 30 fps. Eases each long segment in and out,
## like the pipeline does, unless linear.
func bake(keys: Array, loop := false, linear := false) -> Animation:
	var end: int = keys[-1][0]
	var anim := Animation.new()
	anim.length = end / FPS
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if _idle_tracks.has(n) and not n.begins_with("stilt"):
			for ty in _idle_tracks[n]:
				var t := anim.add_track(ty)
				anim.track_set_path(t, NodePath(track_prefix + ":" + n))
				anim.track_insert_key(t, 0.0, _idle_tracks[n][ty])
			if (_idle_tracks[n] as Dictionary).has(Animation.TYPE_ROTATION_3D):
				continue
		var rt := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(rt, NodePath(track_prefix + ":" + n))
		tracks[n] = rt
	var pt := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pt, NodePath(track_prefix + ":hips"))
	var prev := {}
	for f in end + 1:
		var k := 0
		while k < keys.size() - 2 and f > int(keys[k + 1][0]):
			k += 1
		var f0: int = keys[k][0]
		var f1: int = keys[k + 1][0]
		var t := 0.0 if f1 == f0 else float(f - f0) / float(f1 - f0)
		if not linear and (loop or f1 - f0 > 5):
			t = t * t * (3 - 2 * t)
		var lp := local_pose(mix(keys[k][1], keys[k + 1][1], t))
		for n in tracks:
			var q: Quaternion = lp[n]
			if prev.has(n) and q.dot(prev[n]) < 0:
				q = -q
			prev[n] = q
			anim.rotation_track_insert_key(tracks[n], f / FPS, q)
		anim.position_track_insert_key(pt, f / FPS, lp["@hips_pos"])
	return anim


## Bakes clips into the AnimationPlayer's default library (replacing any of the same name).
static func install(anim: AnimationPlayer, rig: PoseRig, clips: Dictionary) -> void:
	var lib := anim.get_animation_library("")
	for name in clips:
		var c: Dictionary = clips[name]
		var a := rig.bake(c.keys, c.get("loop", false), c.get("linear", false))
		if lib.has_animation(name):
			lib.remove_animation(name)
		lib.add_animation(name, a)
