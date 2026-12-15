class_name Spectral
extends Node
## A see-through spirit (the Ghost): his glow flickers like an old newsreel and
## his body moves a little choppily, as if filmed at a low frame rate.
## Visual only. PlayerFigure adds one for models listed in ModelDB.SPECTRAL.
##
## Swings are driven by BatterAnimator seeking the clip every frame, and a seek
## updates the pose at once, so the swing itself stays smooth and on time.

## Poses per second for clips that play on their own (idle, run, fielding...).
const POSE_RATE := 14.0
## How much the glow and the brightness of his colours waver. He stays
## opaque: see-through skinned bodies sort badly (his painted face vanishes).
const GLOW_WAVER := 0.35
const SHADE_WAVER := 0.06
## Now and then the picture dips, like a skipped frame of film.
const DIP_CHANCE := 0.6   # per second
const DIP_TIME := 0.07

var _fig: PlayerFigure
var _mats: Array[BaseMaterial3D] = []
var _glow: Array[float] = []
var _albedo: Array[Color] = []
var _t := 0.0
var _pose_acc := 0.0
var _dip := 0.0
var _seed := randf() * 100.0


func setup(fig: PlayerFigure) -> void:
	_fig = fig
	_t = _seed
	_collect(fig)
	if fig.anim:
		fig.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


## Every material on his body, bat and glove, made his own.
func _collect(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m == null:
				continue
			var copy := m.duplicate() as BaseMaterial3D
			if not copy.emission_enabled:
				copy.emission_enabled = true
				copy.emission = copy.albedo_color
				copy.emission_energy_multiplier = 0.3
			mi.set_surface_override_material(s, copy)
			_mats.append(copy)
			_glow.append(copy.emission_energy_multiplier)
			_albedo.append(copy.albedo_color)
	for c in n.get_children():
		_collect(c)


func _process(dt: float) -> void:
	if _fig == null:
		return
	_step_pose(dt)
	_t += dt
	if _dip > 0.0:
		_dip -= dt
	elif randf() < DIP_CHANCE * dt:
		_dip = DIP_TIME
	# two slow waves and a fast one: a soft, uneven shimmer
	var w := 0.5 * sin(_t * 2.3) + 0.3 * sin(_t * 5.7 + 1.3) + 0.2 * sin(_t * 17.0)
	var glow := 1.0 + GLOW_WAVER * w
	var shade := 1.0 + SHADE_WAVER * w
	if _dip > 0.0:
		glow *= 0.4
		shade *= 0.8
	for i in _mats.size():
		var m := _mats[i]
		m.emission_energy_multiplier = _glow[i] * glow
		var c := _albedo[i] * shade
		c.a = _albedo[i].a
		m.albedo_color = c


## Advance the clips in steps instead of every frame.
func _step_pose(dt: float) -> void:
	var anim := _fig.anim
	if anim == null:
		return
	_pose_acc += dt
	if _pose_acc >= 1.0 / POSE_RATE:
		anim.advance(_pose_acc)
		_pose_acc = 0.0
