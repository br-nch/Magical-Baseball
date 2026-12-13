class_name PitchSetPose
extends SkeletonModifier3D
## Procedural layer on top of the pitcher's animation that shows where the
## pitch is going up/down: amount > 0 crouches (low pitch), amount < 0 stands
## tall on the toes (high pitch). Works on any model with the shared rig
## (hips, chest, thigh/shin/foot .L/.R). The model faces +Z.

@export_range(-1.0, 1.0) var amount := 0.0

const CROUCH_KNEE := 0.75      # radians of thigh swing at full crouch
const CROUCH_LEAN := 0.3       # chest tips forward
const TALL_RISE := 0.07        # metres the hips rise on tiptoe (toes stay on the ground)
const TALL_TOE := 0.45        # radians the feet point down on tiptoe
const TALL_LEAN := -0.12       # chest leans back, stretching up

var _ids := {}


func _bone(sk: Skeleton3D, n: String) -> int:
	if not _ids.has(n):
		_ids[n] = sk.find_bone(n)
	return _ids[n]


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or absf(amount) < 0.001:
		return
	var hips := _bone(sk, "hips")
	var chest := _bone(sk, "chest")
	if hips < 0:
		return
	# snapshot the animated pose before changing anything
	var g := {}
	for n in ["hips", "chest", "thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"]:
		var i := _bone(sk, n)
		if i >= 0:
			g[n] = sk.get_bone_global_pose(i)
	if amount > 0.0:
		_crouch(sk, g, amount)
	else:
		_tall(sk, g, -amount)
	if chest >= 0 and g.has("chest"):
		var lean := CROUCH_LEAN * amount if amount > 0.0 else TALL_LEAN * -amount
		var c: Transform3D = sk.get_bone_global_pose(chest)
		c.basis = Basis(Vector3.RIGHT, lean) * c.basis
		sk.set_bone_global_pose(chest, c)


## Rotation about the model's side axis that swings a downward bone forward (+Z).
func _fwd(angle: float) -> Basis:
	return Basis(Vector3.RIGHT, -angle)


func _crouch(sk: Skeleton3D, g: Dictionary, k: float) -> void:
	var a := CROUCH_KNEE * k
	var drop := 0.0
	for side in ["L", "R"]:
		if g.has("thigh." + side) and g.has("shin." + side) and g.has("foot." + side):
			var l1: float = (g["shin." + side] as Transform3D).origin.distance_to((g["thigh." + side] as Transform3D).origin)
			var l2: float = (g["foot." + side] as Transform3D).origin.distance_to((g["shin." + side] as Transform3D).origin)
			drop = maxf(drop, (l1 + l2) * (1.0 - cos(a)))
	var down := Vector3(0, -drop, 0)
	var h: Transform3D = g["hips"]
	h.origin += down
	sk.set_bone_global_pose(_bone(sk, "hips"), h)
	for side in ["L", "R"]:
		if not (g.has("thigh." + side) and g.has("shin." + side) and g.has("foot." + side)):
			continue
		var t: Transform3D = g["thigh." + side]
		t.origin += down
		t.basis = _fwd(a) * t.basis
		sk.set_bone_global_pose(_bone(sk, "thigh." + side), t)
		var knee: Vector3 = t.origin + _fwd(a) * ((g["shin." + side] as Transform3D).origin - (g["thigh." + side] as Transform3D).origin)
		var s: Transform3D = g["shin." + side]
		s.origin = knee
		s.basis = _fwd(-a) * s.basis
		sk.set_bone_global_pose(_bone(sk, "shin." + side), s)
		var f: Transform3D = g["foot." + side]   # foot stays planted as animated
		f.origin = knee + _fwd(-a) * ((g["foot." + side] as Transform3D).origin - (g["shin." + side] as Transform3D).origin)
		sk.set_bone_global_pose(_bone(sk, "foot." + side), f)


func _tall(sk: Skeleton3D, g: Dictionary, k: float) -> void:
	var up := Vector3(0, TALL_RISE * k, 0)
	var h: Transform3D = g["hips"]
	h.origin += up
	sk.set_bone_global_pose(_bone(sk, "hips"), h)
	for side in ["L", "R"]:
		for part in ["thigh.", "shin."]:
			if g.has(part + side):
				var t: Transform3D = g[part + side]
				t.origin += up
				sk.set_bone_global_pose(_bone(sk, part + side), t)
		if g.has("foot." + side):
			var f: Transform3D = g["foot." + side]
			f.origin += up
			# toes point down so the heel comes off the ground
			f.basis = _fwd(-TALL_TOE * k) * f.basis
			sk.set_bone_global_pose(_bone(sk, "foot." + side), f)
