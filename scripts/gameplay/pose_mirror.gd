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

const M := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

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


static func reflect(t: Transform3D) -> Transform3D:
	return Transform3D(M * t.basis * M, M * t.origin)


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _rest.size() != sk.get_bone_count():
		return
	var n := sk.get_bone_count()
	var src: Array[Transform3D] = []
	src.resize(n)
	for i in n:
		src[i] = sk.get_bone_global_pose(i)
	for i in n:
		var g: Transform3D
		if _socket[i]:
			g = reflect(src[i])
		else:
			# movement of the partner bone, relative to its rest, mirrored onto this bone's rest
			var j := _pair[i]
			var moved := src[j] * _rest[j].affine_inverse()
			g = reflect(moved) * _rest[i]
		sk.set_bone_global_pose(i, g)
