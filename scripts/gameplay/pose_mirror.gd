class_name PoseMirror
extends SkeletonModifier3D
## Plays every clip as its mirror image (left-handed batting from the
## right-handed swing) without flipping the model, so jersey lettering, faces
## and other painted detail still read the right way round.
##
## Each bone's movement away from its rest pose is reflected across the body's
## centre plane (skeleton x = 0) and handed to its partner (".L" <-> ".R").
## Bodies are close enough to symmetric that the skin follows; sockets (bat,
## glove) are reflected directly so props land in the mirrored hands.
##
## Characters who bat with one hand (their bat_socket hangs off the left hand:
## Grok, Wilbur) can't trade arms: the other one is a launcher or a cannon.
## While they bat, the bat arm reaches for the mirrored bat itself, and the
## other arm keeps its own tuck, carried round by the mirrored chest.

const M := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

const BAT_CLIPS := ["bat_idle", "swing", "bunt"]
const BAT_ARM_EASE := 0.15   # seconds to hand the arms over when a batting clip starts or ends

var fig: PlayerFigure        # whose clips these are (one-handed arms are for batting clips only)

var _bat_side := ""          # "L" / "R": the only hand a one-handed batter uses, "" = both
var _one_hand := 1.0         # 1 = one-handed batting arms, 0 = plain mirror
var _pair: PackedInt32Array = []
var _socket: PackedByteArray = []
var _rest: Array[Transform3D] = []


func _ready() -> void:
	_build()


func _skeleton_changed(_old: Skeleton3D, _new: Skeleton3D) -> void:
	_build()


func _build() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var n := sk.get_bone_count()
	_pair.resize(n)
	_socket.resize(n)
	_rest.clear()
	for i in n:
		var name := sk.get_bone_name(i)
		var other := name
		if name.ends_with(".L"):
			other = name.trim_suffix(".L") + ".R"
		elif name.ends_with(".R"):
			other = name.trim_suffix(".R") + ".L"
		var j := sk.find_bone(other)
		_pair[i] = j if j >= 0 else i
		_socket[i] = 1 if name.ends_with("_socket") else 0
		_rest.append(sk.get_bone_global_rest(i))
	# the standard rig hangs the bat off the right hand
	var bat := sk.find_bone("bat_socket")
	_bat_side = "L" if bat >= 0 and sk.get_bone_parent(bat) == sk.find_bone("hand.L") else ""


static func reflect(t: Transform3D) -> Transform3D:
	return Transform3D(M * t.basis * M, M * t.origin)


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _rest.size() != sk.get_bone_count():
		return
	var n := sk.get_bone_count()
	var src: Array[Transform3D] = []
	src.resize(n)
	for i in n:
		src[i] = sk.get_bone_global_pose(i)
	var out: Array[Transform3D] = []
	out.resize(n)
	for i in n:
		var g: Transform3D
		if _socket[i]:
			g = reflect(src[i])
		else:
			# movement of the partner bone, relative to its rest, mirrored onto this bone's rest
			var j := _pair[i]
			var moved := src[j] * _rest[j].affine_inverse()
			g = reflect(moved) * _rest[i]
		out[i] = g
	if _bat_side != "":
		_one_hand = move_toward(_one_hand, 1.0 if fig == null or BAT_CLIPS.has(fig.current) else 0.0, delta / BAT_ARM_EASE)
		if _one_hand > 0.0:
			_one_handed(sk, src, out)
	for i in n:
		sk.set_bone_global_pose(i, out[i])


## Replaces the mirrored arms in `out` with a one-handed batter's.
func _one_handed(sk: Skeleton3D, src: Array[Transform3D], out: Array[Transform3D]) -> void:
	var up := sk.find_bone("upper_arm." + _bat_side)
	var low := sk.find_bone("forearm." + _bat_side)
	var hand := sk.find_bone("hand." + _bat_side)
	var socket := sk.find_bone("bat_socket")
	# the hand holds the mirrored bat the way it held the real one. Mirroring
	# a hand makes it the other hand, so undo that across the hand's own middle
	# plane: the handle and the knuckles stay put, only the palm turns over
	var grip := _rest[socket].basis.y.normalized()
	var fist := _rest[socket].origin - _rest[hand].origin
	var across := grip.cross(fist).normalized()
	var flip := Basis.IDENTITY
	flip.x -= 2.0 * across.x * across
	flip.y -= 2.0 * across.y * across
	flip.z -= 2.0 * across.z * across
	var turn := src[hand].basis * _rest[hand].basis.inverse()
	var hand_basis := M * turn * flip * _rest[hand].basis
	# arm: shoulder where the mirrored body puts it, elbow down and a little out
	var shoulder := out[up].origin
	var a := _rest[up].origin.distance_to(_rest[low].origin)
	var b := _rest[low].origin.distance_to(_rest[hand].origin)
	var to := M * src[hand].origin - shoulder
	var dist := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir := to.normalized()
	var chest := sk.find_bone("chest")
	var body := out[chest].basis * _rest[chest].basis.inverse()
	var pole := body * Vector3(1.0 if _bat_side == "L" else -1.0, -1.0, -0.5)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var along := (a * a + dist * dist - b * b) / (2.0 * a * dist)
	var elbow := shoulder + (dir * along + pole * sqrt(maxf(1.0 - along * along, 0.0))) * a
	var wrist := shoulder + dir * dist
	var upper := PoseRig._swing(body, _rest[low].origin - _rest[up].origin, elbow - shoulder)
	var fore := PoseRig._swing(upper, _rest[hand].origin - _rest[low].origin, wrist - elbow)
	_set_arm(out, up, Transform3D(upper * _rest[up].basis, shoulder))
	_set_arm(out, low, Transform3D(fore * _rest[low].basis, elbow))
	_set_arm(out, hand, Transform3D(hand_basis, wrist))
	# the arm that stays out of it
	var other := "R" if _bat_side == "L" else "L"
	var carry := out[chest] * src[chest].affine_inverse()
	for n: String in ["upper_arm.", "forearm.", "hand."]:
		var i := sk.find_bone(n + other)
		_set_arm(out, i, carry * src[i])


func _set_arm(out: Array[Transform3D], i: int, t: Transform3D) -> void:
	out[i] = out[i].interpolate_with(t, _one_hand) if _one_hand < 1.0 else t
