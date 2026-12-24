class_name HonkFx
extends Node3D
## Everything seen and heard when Goose honks: his pose (HonkPose), rings of
## sound flying from his beak to the mound, the sound itself, and a startled
## pitcher. Visual only. Frees itself.

const RINGS := 4
const RING_EVERY := 0.07
const RING_TIME := 0.42    # s from the beak to the pitcher
const LIFE := 1.2

var _t := 0.0
var _pose: HonkPose
var _pitcher: Fielder
var _rings: Array[MeshInstance3D] = []
var _bang: Label3D


static func start(m: MatchController, goose: PlayerFigure, pitcher: Fielder) -> void:
	var fx := HonkFx.new()
	fx._pitcher = pitcher
	fx._pose = HonkPose.start(goose)
	m.add_child(fx)
	m.sound(&"powers/honk", -5.0)


func _ready() -> void:
	for i in RINGS:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.9
		tm.outer_radius = 1.0
		tm.rings = 32
		tm.ring_segments = 6
		r.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.95, 0.7)
		r.material_override = mat
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visible = false
		add_child(r)
		_rings.append(r)
	_bang = Label3D.new()
	_bang.text = "!"
	_bang.font = MenuStyle.font(0.9)
	_bang.font_size = 160
	_bang.outline_size = 40
	_bang.pixel_size = 0.006
	_bang.modulate = Color(1.0, 0.85, 0.2)
	_bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bang.visible = false
	add_child(_bang)


func _process(dt: float) -> void:
	_t += dt
	var to := _pitcher.global_position + Vector3(0, 1.3, 0)
	for i in RINGS:
		var r := _rings[i]
		var born := HonkPose.THRUST + i * RING_EVERY
		var u := (_t - born) / RING_TIME
		if u < 0.0 or u >= 1.0:
			r.visible = false
			continue
		if not r.visible:
			r.visible = true
			r.set_meta("from", _pose.beak if is_instance_valid(_pose) else to)
		var from: Vector3 = r.get_meta("from")
		var dir := (to - from).normalized()
		# the torus lies flat: stand it up to face where it's going
		r.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, dir)).scaled(Vector3.ONE * lerpf(0.1, 1.0, u)), from.lerp(to, u))
		(r.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - u * u)
	# the first ring reaches him: he jumps
	var s := _t - HonkPose.THRUST
	_bang.visible = s >= 0.0 and s < 0.6
	if _bang.visible:
		_bang.global_position = _pitcher.global_position + Vector3(0, 2.45, 0)
		_bang.scale = Vector3.ONE * lerpf(1.7, 1.0, clampf(s / 0.12, 0.0, 1.0))
	if s >= 0.0 and s < 0.3:
		_pitcher.figure.body_shift = Vector3.UP * 0.28 * sin(PI * s / 0.3)
	if _t >= LIFE:
		queue_free()
