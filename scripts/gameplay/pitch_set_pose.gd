class_name PitchSetPose
extends SkeletonModifier3D
## Procedural layer on top of the pitcher's animation that shows where the
## pitch is going up/down: amount > 0 crouches (low pitch), amount < 0 stands
## tall on the toes (high pitch). Works on any model with the shared rig
## (hips, chest, thigh/shin/foot .L/.R). The model faces +Z.

@export_range(-1.0, 1.0) var amount := 0.0

const CROUCH_DROP := 0.3       # hips drop this share of the leg at full crouch (feet stay planted)
const CROUCH_SIT := 0.35       # and sit back this much per metre of drop
const CROUCH_LEAN := 0.35      # chest tips forward, taking the hands lower still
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
	# lower the whole body: the hips drop (and sit back a touch), then each
	# leg is solved so the ankle stays exactly where the clip put it
	var leg := 0.0
	for side in ["L", "R"]:
		if g.has("thigh." + side) and g.has("foot." + side):
			leg = maxf(leg, (g["thigh." + side] as Transform3D).origin.distance_to((g["foot." + side] as Transform3D).origin))
	var drop := CROUCH_DROP * leg * k
	var down := Vector3(0, -drop, -drop * CROUCH_SIT)
	var h: Transform3D = g["hips"]
	h.origin += down
	sk.set_bone_global_pose(_bone(sk, "hips"), h)
	for side in ["L", "R"]:
		if g.has("thigh." + side) and g.has("shin." + side) and g.has("foot." + side):
			_plant_leg(sk, g, side)


## Two-bone solve: thigh (already moved with the hips) to the original ankle,
## knee bending forward and a little out. The foot keeps its animated angle.
func _plant_leg(sk: Skeleton3D, g: Dictionary, side: String) -> void:
	var t0: Transform3D = g["thigh." + side]
	var s0: Transform3D = g["shin." + side]
	var f0: Transform3D = g["foot." + side]
	var ti := _bone(sk, "thigh." + side)
	var t: Transform3D = sk.get_bone_global_pose(ti)   # moved with the hips
	var la := t0.origin.distance_to(s0.origin)
	var lb := s0.origin.distance_to(f0.origin)
	var to_f := f0.origin - t.origin
	var d := clampf(to_f.length(), absf(la - lb) + 0.001, la + lb - 0.001)
	var dir := to_f.normalized()
	var out := 1.0 if side == "L" else -1.0   # +X is his left
	var pole := Vector3(out * 0.25, 0.0, 1.0)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var cos_a := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var knee := t.origin + dir * la * cos_a + pole * la * sqrt(1.0 - cos_a * cos_a)
	var ankle := t.origin + dir * d
	# turn each bone from its animated direction to the solved one
	var r1 := Basis(Quaternion((s0.origin - t0.origin).normalized(), (knee - t.origin).normalized()))
	sk.set_bone_global_pose(ti, Transform3D(r1 * t0.basis, t.origin))
	var r2 := Basis(Quaternion((f0.origin - s0.origin).normalized(), (ankle - knee).normalized()))
	sk.set_bone_global_pose(_bone(sk, "shin." + side), Transform3D(r2 * s0.basis, knee))
	sk.set_bone_global_pose(_bone(sk, "foot." + side), Transform3D(f0.basis, ankle))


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
