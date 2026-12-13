class_name FieldingIK
extends SkeletonModifier3D
## Procedural layer on top of the animation clips: bends the body and solves
## the arms and legs so a glove can meet a ball, a throwing hand can take the
## ball out of the glove, and a fielder can get low for a grounder with his
## feet still on the ground. Everything here is weight 0 unless a Fielder sets
## a target, so batters, runners and idle players are untouched.
##
## Targets are in world space. The bone names are the shared player rig
## (every character model has them).

var glove_target := Vector3.ZERO
var glove_w := 0.0          # 0..1 how much the glove arm goes to glove_target
var hand_target := Vector3.ZERO
var hand_w := 0.0           # 0..1 how much the throwing arm goes to hand_target
var crouch := 0.0           # world metres the hips drop (feet stay planted)
var lean := 0.0             # radians the upper body bends toward lean_dir
var lean_dir := Vector3.FORWARD   # world, horizontal
var twist := 0.0            # radians the chest turns (+ = toward the glove side)
var glove_face := Vector3.FORWARD    # world: which way the glove's pocket opens
var glove_fingers := Vector3.UP      # world: which way the glove's fingers point
## Middle of the glove's pocket in the hand bone's space (model metres): the
## glove model's fingers run along +Y and the pocket opens toward +Z.
const POCKET := Vector3(0.0, 0.12, 0.07)

var _ids := {}
var _ready_bones := false


func _setup() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in ["hips", "spine", "chest", "upper_arm.L", "forearm.L", "hand.L", "upper_arm.R", "forearm.R", "hand.R",
			"thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"]:
		_ids[b] = sk.find_bone(b)
	_ready_bones = not _ids.values().has(-1)


func active() -> bool:
	return glove_w > 0.001 or hand_w > 0.001 or crouch > 0.001 or absf(lean) > 0.001 or absf(twist) > 0.001


func _process_modification_with_delta(_delta: float) -> void:
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	if not active():
		return
	var sk := get_skeleton()
	var to_sk := sk.global_transform.affine_inverse()
	var unit := sk.global_transform.basis.get_scale().y   # world metres per skeleton unit
	if unit < 0.0001:
		return
	# 1. crouch: drop the hips, then bend the legs so the feet stay put
	if crouch > 0.001:
		var feet := {}
		for s in ["L", "R"]:
			feet[s] = sk.get_bone_global_pose(_ids["foot." + s])
		var hips := sk.get_bone_global_pose(_ids["hips"])
		var leg := sk.get_bone_global_pose(_ids["thigh.L"]).origin.distance_to(feet["L"].origin)
		var drop := minf(crouch / unit, leg * 0.55)
		hips.origin.y -= drop
		# sit back a little as you go down, like a fielder does
		hips.origin.z -= drop * 0.25
		sk.set_bone_global_pose(_ids["hips"], hips)
		for s in ["L", "R"]:
			var side := 1.0 if s == "L" else -1.0
			var hip_o := sk.get_bone_global_pose(_ids["thigh." + s]).origin
			var pole := hip_o + Vector3(side * 0.35, 0.0, 1.0)
			_two_bone("thigh." + s, "shin." + s, "foot." + s, feet[s].origin, pole, 1.0, 0.0)
			# keep the foot flat where it was
			var f: Transform3D = sk.get_bone_global_pose(_ids["foot." + s])
			sk.set_bone_global_pose(_ids["foot." + s], Transform3D(feet[s].basis, f.origin))
	# 2. bend and turn the upper body
	if absf(lean) > 0.001 or absf(twist) > 0.001:
		var d := to_sk.basis * lean_dir
		d.y = 0.0
		if d.length() < 0.001:
			d = Vector3(0, 0, 1)
		d = d.normalized()
		var axis := Vector3.UP.cross(d).normalized()
		for b in ["spine", "chest"]:
			var p := sk.get_bone_global_pose(_ids[b])
			var r := Basis(axis, lean * 0.5) * Basis(Vector3.UP, twist * 0.5)
			sk.set_bone_global_pose(_ids[b], Transform3D(r * p.basis, p.origin))
	# 3. arms
	if glove_w > 0.001:
		# turn the glove so its pocket faces the ball, then put the pocket on the target
		var face := (to_sk.basis * glove_face).normalized()
		var fing := (to_sk.basis * glove_fingers).normalized()
		fing = (fing - face * fing.dot(face)).normalized()
		var want := Basis(fing.cross(face), fing, face).orthonormalized()
		var hand := sk.get_bone_global_pose(_ids["hand.L"])
		var cur := hand.basis.orthonormalized()
		var rot := cur.slerp(want, clampf(glove_w, 0.0, 1.0))
		var wrist := to_sk * glove_target - rot * POCKET
		_arm("L", wrist, glove_w, 0.0)
		hand = sk.get_bone_global_pose(_ids["hand.L"])
		sk.set_bone_global_pose(_ids["hand.L"], Transform3D(rot.scaled(hand.basis.get_scale()), hand.origin))
	if hand_w > 0.001:
		_arm("R", to_sk * hand_target, hand_w, 0.04)


func _arm(s: String, target: Vector3, w: float, reach_beyond: float) -> void:
	var sk := get_skeleton()
	var side := 1.0 if s == "L" else -1.0
	var sh := sk.get_bone_global_pose(_ids["upper_arm." + s]).origin
	# elbow down and out; when reaching up high it swings out to the side
	var up := clampf((target.y - sh.y) * 2.0, 0.0, 1.0)
	var pole := sh + Vector3(side * (0.6 + up), -1.0 + up * 0.8, -0.4)
	_two_bone("upper_arm." + s, "forearm." + s, "hand." + s, target, pole, w, reach_beyond)


## Where the middle of the glove pocket is right now, in world space.
func pocket_world() -> Vector3:
	var sk := get_skeleton()
	if sk == null or not _ready_bones:
		return global_position
	var hand := sk.get_bone_global_pose(_ids["hand.L"])
	return sk.global_transform * (hand.origin + hand.basis.orthonormalized() * POCKET)


## Classic two-bone solve in skeleton space. The effector is the c bone's
## origin pushed `beyond` further along the reach (the glove pocket).
func _two_bone(a: String, b: String, c: String, target: Vector3, pole: Vector3, w: float, beyond: float) -> void:
	var sk := get_skeleton()
	var ia: int = _ids[a]
	var ib: int = _ids[b]
	var ic: int = _ids[c]
	var pa := sk.get_bone_global_pose(ia)
	var pb := sk.get_bone_global_pose(ib)
	var pc := sk.get_bone_global_pose(ic)
	var la := pa.origin.distance_to(pb.origin)
	var lb := pb.origin.distance_to(pc.origin)
	var s := pa.origin
	var to_t := target - s
	if to_t.length() < 0.001:
		return
	# the hand goes short of the target by the pocket, so the glove's middle lands on it
	var goal := target - to_t.normalized() * beyond
	goal = pc.origin.lerp(goal, clampf(w, 0.0, 1.0))
	var dir := goal - s
	var d := clampf(dir.length(), 0.01, (la + lb) * 0.999)
	dir = dir.normalized()
	var pv := pole - s
	pv = pv - dir * pv.dot(dir)
	if pv.length() < 0.001:
		pv = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	pv = pv.normalized()
	var cos_a := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var ang := acos(cos_a)
	var elbow := s + (dir * cos(ang) + pv * sin(ang)) * la
	var wrist := s + dir * d
	_aim(ia, pa, pb.origin - pa.origin, elbow - s)
	var pb2 := sk.get_bone_global_pose(ib)
	var pc2 := sk.get_bone_global_pose(ic)
	_aim(ib, pb2, pc2.origin - pb2.origin, wrist - pb2.origin)


func _aim(i: int, pose: Transform3D, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var q := Quaternion(from.normalized(), to.normalized())
	get_skeleton().set_bone_global_pose(i, Transform3D(Basis(q) * pose.basis, pose.origin))
