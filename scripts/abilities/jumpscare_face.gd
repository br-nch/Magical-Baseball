class_name JumpscareFace
extends BoneAttachment3D
## What the Entity's face turns into when he lunges at the screen: his smile
## tears open into a long mouth full of teeth and his eyes sink into black
## holes with a pinprick of light. Only ever seen in JumpscareCut.
##
## Everything is placed in rest-pose metres (where his face sits in the model)
## and rides on his head bone.

const SMILE := Vector3(0.0, 1.958, 0.34)   # the top lip stays here; the jaw drops from it
const DROP := 0.215                        # m from lip to chin with the mouth wide open
const EYE := Vector3(0.043, 2.012, 0.345)
const TEETH := 7                           # per row

var open := 0.0:
	set(v):
		open = v
		_pose()

var _rest: Transform3D   # rest pose space -> head bone
var _jaw: MeshInstance3D
var _hole: MeshInstance3D
var _teeth: Array[MeshInstance3D] = []


func _init(skeleton: Skeleton3D, skin: Color) -> void:
	bone_name = "head"
	_rest = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse()
	var flesh := StandardMaterial3D.new()
	flesh.albedo_color = skin
	flesh.roughness = 1.0
	_jaw = _part(_plate(), flesh)
	_hole = _part(_plate(), _flat(Color(0.012, 0.0, 0.0)))
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.86, 0.82, 0.66)
	for i in TEETH * 2:
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = 0.5
		spike.height = 1.0
		spike.radial_segments = 4
		spike.rings = 1
		_teeth.append(_part(spike, enamel))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(EYE.x * side, EYE.y, EYE.z)
		_put(_part(_ball(9, 6), _flat(Color.BLACK)), at, Vector3(0.076, 0.088, 0.076))
		_put(_part(_ball(8, 6), _flat(Color(1.0, 0.16, 0.08))), at + Vector3(0.0, -0.004, 0.036), Vector3.ONE * 0.014)
	_pose()


func _pose() -> void:
	var half := maxf(0.02, DROP * open * 0.5)
	var mid := SMILE - Vector3(0, half, 0)
	var wide := lerpf(0.125, 0.140, open)   # covers the smile he had
	_put(_jaw, mid - Vector3(0, 0.014, 0.010), Vector3(wide + 0.030, half * 2.0 + 0.040, 0.060))
	_put(_hole, mid, Vector3(wide, half * 2.0, 0.060))
	for i in _teeth.size():
		var up := i < TEETH
		var u := (float(i % TEETH) + 0.5) / TEETH * 2.0 - 1.0
		# along the lip: the rim of the oval, a different length for each
		var rim := sqrt(1.0 - u * u * 0.9)
		var size := (0.034 + 0.024 * absf(sin(i * 2.3))) * open
		var dir := -1.0 if up else 1.0
		var at := mid + Vector3(u * wide * 0.47, -dir * half * rim * 0.93 + dir * size * 0.5, 0.034)
		var tooth := _teeth[i]
		tooth.visible = open > 0.05
		tooth.transform = _rest * Transform3D(Basis(Vector3(0, 0, 1), sin(i * 5.1) * 0.12).scaled_local(Vector3(0.019, maxf(size, 0.001) * dir, 0.012)), at)


func _put(m: MeshInstance3D, at: Vector3, size: Vector3) -> void:
	m.transform = _rest * Transform3D(Basis.from_scale(size), at)


func _part(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	add_child(m)
	return m


## A flat-fronted disc facing forwards, 1 m across, for the mouth: a ball would
## sink into his face at the lips.
func _plate() -> ArrayMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.5
	c.height = 1.0
	c.radial_segments = 12
	c.rings = 1
	var st := SurfaceTool.new()
	st.append_from(c, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
	return st.commit()


## Low-poly like the rest of him, 1 m across.
func _ball(around: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radial_segments = around
	s.rings = rings
	return s


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
