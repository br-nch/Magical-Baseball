class_name HonkFx
extends Node3D
## Everything seen and heard when Goose honks: his pose (HonkPose), rings of
## sound flying from his beak to the mound, the sound itself, and a startled
## pitcher. Visual only. Frees itself.

const RINGS := 4
const RING_EVERY := 0.07
const RING_TIME := 0.42    # s from the beak to the pitcher
const LIFE := 1.2
const RATE := 22050

static var _sound: AudioStreamWAV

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
	# the menu's background game stays quiet
	if m.inputs[0] is PlayerInput or m.inputs[1] is PlayerInput:
		fx._play()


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


func _play() -> void:
	if _sound == null:
		_sound = _make_sound()
	var p := AudioStreamPlayer.new()
	p.stream = _sound
	p.volume_db = -5.0
	add_child(p)
	p.play()


## "Ha-ronk": a short low note that cracks up into a long brassy one. Built
## from the overtones of a buzzing reed, loudest around a goose's nasal bands.
static func _make_sound() -> AudioStreamWAV:
	var n := int(RATE * 0.62)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var noise := 0.0
	var peak := 0.001
	for i in n:
		var t := float(i) / RATE
		var f := 290.0 if t < 0.12 else 470.0 - 150.0 * smoothstep(0.2, 0.6, t)
		f *= 1.0 + 0.012 * sin(TAU * 31.0 * t)   # the rattle in it
		ph = fmod(ph + f / RATE, 1.0)
		var v := 0.0
		for h in range(1, 15):
			var hz := f * h
			var amp := 0.25 / h + exp(-pow((hz - 1150.0) / 380.0, 2.0)) + 0.55 * exp(-pow((hz - 2600.0) / 600.0, 2.0))
			v += amp * sin(TAU * ph * h)
		noise = lerpf(noise, randf_range(-1.0, 1.0), 0.5)
		v += noise * 0.35
		var env := smoothstep(0.0, 0.015, t) * (1.0 - 0.75 * exp(-pow((t - 0.125) / 0.014, 2.0))) * (1.0 - smoothstep(0.42, 0.61, t))
		out[i] = v * env * (0.7 if t < 0.12 else 1.0)
		peak = maxf(peak, absf(out[i]))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(out[i] / peak * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
