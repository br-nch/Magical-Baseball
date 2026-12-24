class_name BatterAnimator
extends SkeletonModifier3D
## Procedural layer on top of a batter's clips: the swing goes where the
## player aimed and, on a hit, the bat's sweet spot is on the ball at contact.
##
## Works on every body that shares the standard rig (player, Stilts, Gremlin,
## Triple T, Tratchuar, Sonnet, ...) and on any bat on `bat_socket`, because it
## measures each body's own swing and bat once when it is attached. The clips
## and models are never changed; this only bends the pose after the clip plays:
##   - a stride toward or away from the plate for outside / inside pitches,
##   - the upper body tilted and turned from the spine (shoulder plane),
##   - the wrists, so the barrel drops for low balls.
## It also drives the swing clip's clock, so the contact frame lands exactly
## when the ball reaches the bat, and adds the power-swing coil, the squared
## bunt, the follow-through and a swing trail.
##
## Bunting plays its own pose ("bunt" in MotionClips): squared to the pitcher,
## bat level across the plate. The clip runs from standing taller (top of the
## zone) to knees bent (bottom), and is held at the frame that puts the bat at
## the aim's height, so the legs do most of the work; the arms then carry the
## bat the rest of the way. There is no contact circle while bunting, so the
## bat has to be where the bunt is aimed: it is what the player aims with.

const CONTACT_AT := 0.30        # "swing": bat crosses the plate
const LOAD_AT := 0.15           # "swing": hands loaded, just before the bat starts forward
const FINISH_AT := 0.50         # "swing": follow-through finished (the clip holds after this)
const SWEET_FRAC := 0.80        # sweet spot along the bat from knob to end
const MAX_STRIDE_IN := 0.32     # metres toward the plate (outside pitch)
const MAX_STRIDE_OUT := 0.22    # metres away from the plate (inside pitch)
const MAX_SPINE_DEG := 34.0
const SPINE_SHARE := 0.65       # how much of the aim the torso takes; the wrists do the rest
const MAX_WRIST_DEG := 38.0
const BUNT_WRIST_DEG := 20.0    # a bunt keeps the bat close to level; the arms do the rest
const COIL_DEG := 24.0          # torso turned away from the pitcher at full charge
const MAX_REACH_OFF := 0.55     # misses still aim for the reticle, within what a body can reach
const BUNT_SHUFFLE := 0.35      # metres a bunter slides his feet when the arms alone don't reach
const GRIP_NEAR := 0.2          # a hand this close to the bat's grip is holding it
const SQUARE_TIME := 0.16       # seconds to square around to bunt (and to pull back)

enum Mode { STANCE, CHARGE, SWING, BUNT }

var fig: PlayerFigure
var mode := Mode.STANCE

# measured once per body (skeleton space, contact frame of the clip)
var _spine := -1
var _bat := -1
var _root := -1
var _arms: Array[PackedInt32Array] = []   # upper arm, forearm, hand of each side
var _sweet_local := Vector3(0, 0.53, 0)   # sweet spot in bat_socket space
var _tip_local := Vector3(0, 0.67, 0)
var _pivot := Vector3.ZERO     # spine origin at contact
var _hands := Vector3.ZERO     # bat_socket origin at contact
var _sweet := Vector3.ZERO     # sweet spot at contact
var _bat_basis := Basis()      # bat_socket basis at contact
var _fwd := Vector3(0, 0, 1)   # toward the plate
var _toward_pitcher := 1.0     # sign of the pitcher side along skeleton x

# what the controller asks for
var aim_world := Vector3.ZERO  # reticle / ball target, world space
var aim_weight := 0.0          # stance: a little lean toward the reticle
var charge := 0.0              # 0..1 power-swing load
var bunt_height := 0.0         # bunt clip: 0 = top of its range, 1 = bottom
var _bunt_lo := {}             # bunt pose measured at each end of its range
var _bunt_hi := {}
var _swing_ref := {}           # the swing's contact frame (what the solver bends)
var _blend_from: Array = []    # local bone poses to ease out of (squaring around / pulling back)
var _blend_t := 1.0
var _last_pose: Array = []

# swing clock
var _t := 0.0                  # seconds since the swing started
var _a0 := 0.22                # clip time the swing started from
var _tt := 0.08                # seconds from start to contact
var _kind := "contact"
var _power := 0.0
var _coil0 := 0.0              # coil carried into the swing
var _missed := false
var _contact_done := false

# current solved correction (smoothed)
var _stride := 0.0
var _shuffle := 0.0            # bunt: feet slid along the plate line to make up what the arms can't
var _spine_rot := Quaternion.IDENTITY
var _wrist_rot := Quaternion.IDENTITY   # in bat_socket space
var _w := 0.0
var _target_sk := Vector3.ZERO
var _have_target := false

var trail: SwingTrail
var held: Node3D               # the ball, riding the sweet spot through contact
var _held_back := 0.0          # metres from the sweet spot toward the hands the ball is held
var _sweet_now := Vector3.ZERO # sweet spot as drawn this frame (world)
var _tip_now := Vector3.ZERO
var _hands_now := Vector3.ZERO


static func attach(f: PlayerFigure) -> BatterAnimator:
	if f.skeleton == null or f.bat_node == null:
		return null
	var b := BatterAnimator.new()
	b.fig = f
	f.skeleton.add_child(b)
	if f.pose_mirror:
		# mirroring has to come after the aiming
		f.skeleton.move_child(f.pose_mirror, -1)
	b._calibrate()
	b.trail = SwingTrail.new()
	f.add_child(b.trail)
	b.trail.top_level = true
	b.trail.global_transform = Transform3D.IDENTITY
	return b


func _calibrate() -> void:
	var sk := fig.skeleton
	_spine = sk.find_bone("spine")
	_bat = sk.find_bone("bat_socket")
	_root = sk.find_bone("root")
	for side: String in ["L", "R"]:
		var ids := PackedInt32Array([sk.find_bone("upper_arm." + side), sk.find_bone("forearm." + side), sk.find_bone("hand." + side)])
		if not ids.has(-1):
			_arms.append(ids)
	# bat length from its mesh, in bat_socket space (the knob end is at the hands)
	var box := AABB()
	var first := true
	for mi in fig.bat_node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a := (fig.bat_node.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if not first:
		var lo := box.position.y
		var hi := box.end.y
		var xz := box.get_center()
		_sweet_local = fig.bat_node.transform * Vector3(xz.x, lerpf(lo, hi, SWEET_FRAC), xz.z)
		_tip_local = fig.bat_node.transform * Vector3(xz.x, hi, xz.z)
	var club := ModelDB.body_bat_length(fig.model_id) * fig.bat_stretch()
	if club > 0.0:   # the bat is part of the body, so there is no mesh to measure
		_sweet_local = Vector3(0, club * SWEET_FRAC, 0)
		_tip_local = Vector3(0, club, 0)
	# sample the clip's contact frame without our own bending (right-handed space)
	active = false
	if fig.pose_mirror:
		fig.pose_mirror.active = false
	fig.anim.play("swing")
	fig.anim.seek(CONTACT_AT, true)
	fig.anim.pause()
	_swing_ref = _measure()
	_use_ref(_swing_ref)
	if fig.anim.has_animation("bunt"):
		fig.anim.play("bunt")
		fig.anim.pause()
		fig.anim.seek(0.0, true)
		_bunt_hi = _measure()
		fig.anim.seek(MotionClips.BUNT_LOW_FRAME / PoseRig.FPS, true)
		_bunt_lo = _measure()
		fig.anim.play("swing")
		fig.anim.pause()
		fig.anim.seek(CONTACT_AT, true)
	var flat := Vector3(_sweet.x - _pivot.x, 0, _sweet.z - _pivot.z)
	if flat.length() > 0.01:
		_fwd = flat.normalized()
	# the follow-through wraps toward the pitcher
	fig.anim.seek(FINISH_AT, true)
	sk.force_update_all_bone_transforms()
	var fin := sk.get_bone_global_pose(_bat).origin
	_toward_pitcher = signf(_fwd.cross(Vector3.UP).dot(fin - _hands)) * -1.0
	if _toward_pitcher == 0.0:
		_toward_pitcher = 1.0
	active = true
	if fig.pose_mirror:
		fig.pose_mirror.active = true
	stance()


## Where the solver's reference points sit in the pose the clip shows now.
func _measure() -> Dictionary:
	var sk := fig.skeleton
	sk.force_update_all_bone_transforms()
	var g := sk.get_bone_global_pose(_bat)
	return {"hands": g.origin, "basis": g.basis.orthonormalized(), "sweet": g * _sweet_local,
			"pivot": sk.get_bone_global_pose(_spine).origin}


## Metres from his feet to the sweet spot at contact, along the ground toward
## the plate, if his body were `size` and a bat that's part of it `club` longer.
func plate_reach(size: float, club: float) -> float:
	var sweet: Vector3 = _swing_ref.sweet
	var own := ModelDB.body_bat_length(fig.model_id)
	if own > 0.0:
		sweet = (_swing_ref.hands as Vector3) + (_swing_ref.basis as Basis).y * own * club * SWEET_FRAC
	return sweet.dot(_fwd) * fig.model.scale.x / fig.body_size() * size


func _use_ref(r: Dictionary) -> void:
	_hands = r.hands
	_bat_basis = r.basis
	_sweet = r.sweet
	_pivot = r.pivot


func _bunt_ref(h: float) -> Dictionary:
	return {"hands": (_bunt_hi.hands as Vector3).lerp(_bunt_lo.hands, h),
			"basis": Basis((_bunt_hi.basis as Basis).get_rotation_quaternion().slerp((_bunt_lo.basis as Basis).get_rotation_quaternion(), h)),
			"sweet": (_bunt_hi.sweet as Vector3).lerp(_bunt_lo.sweet, h),
			"pivot": (_bunt_hi.pivot as Vector3).lerp(_bunt_lo.pivot, h)}


func can_bunt() -> bool:
	return not _bunt_lo.is_empty()


## Ease from the pose as drawn right now into whatever the clip shows next.
func _start_blend() -> void:
	if _last_pose.is_empty():
		return
	_blend_from = _last_pose.duplicate()
	_blend_t = 0.0


## Called into action partway through a clip of his own (Home Run's donut):
## ease out of it instead of jumping.
func _leave_other_clip() -> void:
	if mode == Mode.STANCE and fig.current != "bat_idle":
		_start_blend()


## Batting stance, idling. A light lean toward the reticle reads as "tracking".
func stance() -> void:
	mode = Mode.STANCE
	_kind = "contact"
	_missed = false
	_contact_done = false
	charge = 0.0
	if fig.anim:
		fig.anim.speed_scale = 1.0
	fig.play("bat_idle")
	if trail:
		trail.stop()


func start_charge() -> void:
	if mode == Mode.SWING:
		return
	_leave_other_clip()
	mode = Mode.CHARGE
	fig.current = "swing"
	fig.anim.speed_scale = 1.0
	fig.anim.play("swing")
	fig.anim.pause()


func cancel_charge() -> void:
	if mode == Mode.CHARGE:
		stance()


func set_bunt(on: bool) -> void:
	if mode == Mode.SWING:
		return
	if on and mode != Mode.BUNT and can_bunt():
		mode = Mode.BUNT
		_start_blend()
		fig.current = "bunt"
		fig.anim.speed_scale = 1.0
		fig.anim.play("bunt")
		fig.anim.pause()
		bunt_height = _height_for(aim_world)
		_seek_bunt()
	elif not on and mode == Mode.BUNT:
		# pull the bat back
		_start_blend()
		stance()
		_use_ref(_swing_ref)


## Bunt clip position (0 top, 1 bottom) that puts the bat at this height.
func _height_for(world: Vector3) -> float:
	var sk := fig.skeleton
	var y := (sk.global_transform.affine_inverse() * world).y
	return clampf(inverse_lerp(float(_bunt_hi.sweet.y), float(_bunt_lo.sweet.y), y), 0.0, 1.0)


func _seek_bunt() -> void:
	fig.anim.seek(bunt_height * MotionClips.BUNT_LOW_FRAME / PoseRig.FPS, true)
	_use_ref(_bunt_ref(bunt_height))


## Start a swing. time_to_contact is when the ball reaches the bat (the clip's
## contact frame is moved there); kind is "contact", "power", "star" or "bunt".
func swing(time_to_contact: float, kind: String, power := 0.0) -> void:
	if kind == "bunt" and mode == Mode.BUNT:
		# the ball comes to the bat: stay squared, the clock just runs
		_kind = "bunt"
		_t = 0.0
		_tt = maxf(time_to_contact, 0.03)
		return
	_use_ref(_swing_ref)
	_leave_other_clip()
	_coil0 = charge if mode == Mode.CHARGE else 0.0
	var from_bunt := mode == Mode.BUNT
	mode = Mode.SWING
	_kind = kind
	_power = power
	_t = 0.0
	_missed = false
	_contact_done = false
	_tt = maxf(time_to_contact, 0.03)
	if kind == "bunt" or from_bunt:
		_kind = "bunt"
		_a0 = CONTACT_AT
	else:
		# start earlier in the clip when there's time, so the load is seen;
		# a charged swing starts from its load
		var start := LOAD_AT if _coil0 > 0.0 else CONTACT_AT - _tt
		_a0 = clampf(start, 0.0, CONTACT_AT - 0.02)
	fig.current = "swing"
	fig.anim.speed_scale = 1.0
	if fig.anim.current_animation != "swing":
		fig.anim.play("swing")
	fig.anim.pause()
	if trail and kind != "bunt":
		var c := Color(1.0, 0.82, 0.25, 0.75) if kind == "star" else Color(1, 1, 1, 0.38 + 0.3 * power)
		trail.start(c)


## The pitch went by without the bat touching it.
func missed() -> void:
	_missed = true


func contact() -> void:
	_contact_done = true


func swinging() -> bool:
	return mode == Mode.SWING


## Where the sweet spot is as drawn (world space).
func sweet_spot_world() -> Vector3:
	return _sweet_now


## Keep a node (the ball) on the sweet spot, exactly in step with the pose,
## or this many metres down the bat toward the hands.
func hold(n: Node3D, back := 0.0) -> void:
	held = n
	_held_back = back
	if n:
		n.global_position = _held_at()


func _held_at() -> Vector3:
	return _sweet_now.move_toward(_hands_now, _held_back)


func _record_bat(sk: Skeleton3D) -> void:
	var g := sk.get_bone_global_pose(_bat)
	if fig.pose_mirror:
		g = PoseMirror.reflect(g)
	var x := sk.global_transform * g
	_sweet_now = x * _sweet_local
	_tip_now = x * _tip_local
	_hands_now = x.origin
	if held:
		held.global_position = _held_at()


## Clip time and bending weight for the swing clock.
func _swing_clock() -> Vector2:
	var clip: float
	if _t < _tt:
		var s := _t / _tt
		# accelerate into the ball: slow load, fast bat
		clip = lerpf(_a0, CONTACT_AT, s * s * (2.0 - s) if _kind == "bunt" else s * s)
	else:
		var after := _t - _tt
		var rate := 1.0
		if _kind == "bunt":
			rate = 0.0   # bunts just give a little and hold
		elif _kind == "power" or _kind == "star":
			rate = 0.85 + 0.2 * _power
		clip = minf(CONTACT_AT + after * rate, FINISH_AT)
	var w := 1.0
	if _t > _tt:
		# hold the aimed plane through contact, then let the finish come home
		w = clampf(1.0 - (_t - _tt - 0.08) / 0.35, 0.35, 1.0)
	return Vector2(clip, w)


func _process(dt: float) -> void:
	if fig == null:
		return
	match mode:
		Mode.SWING:
			_t += dt
			var cw := _swing_clock()
			fig.anim.seek(cw.x, true)
			_w = cw.y
		Mode.CHARGE:
			fig.anim.seek(lerpf(0.0, LOAD_AT, charge), true)
			_w = move_toward(_w, aim_weight, dt * 3.0)
		Mode.BUNT:
			# the legs follow the reticle up and down
			bunt_height = move_toward(bunt_height, _height_for(aim_world), dt * 4.0)
			_seek_bunt()
			_w = move_toward(_w, 1.0, dt * 6.0)
		_:
			_w = move_toward(_w, aim_weight, dt * 3.0)
	if trail and trail.running:
		trail.add(_hands_now.lerp(_tip_now, 0.35), _tip_now)
		if mode != Mode.SWING or _t > _tt + 0.3:
			trail.stop()


# ---------------------------------------------------------------- solving

## Correction that puts the contact frame's sweet spot on target (skeleton space).
func _solve(target: Vector3) -> void:
	# keep misses within what a body could plausibly reach
	var off := target - _sweet
	if off.length() > MAX_REACH_OFF:
		target = _sweet + off.normalized() * MAX_REACH_OFF
	var r := (_sweet - _pivot).length()
	var d := target - _pivot
	var df := d.dot(_fwd)
	# stride along the plate line so the target sits at the arms' reach
	var disc := df * df - (d.length_squared() - r * r)
	var stride := df - sqrt(disc) if disc >= 0.0 else df * 0.6
	stride = clampf(stride, -MAX_STRIDE_OUT, MAX_STRIDE_IN)
	var piv := _pivot + _fwd * stride
	# torso: tilt / turn the shoulder plane
	var from := (_sweet - _pivot).normalized()
	var to := (target - piv).normalized()
	var spine := _arc(from, to, MAX_SPINE_DEG, SPINE_SHARE)
	# wrists: the rest, rotating the bat about the hands
	var hands := piv + spine * (_hands - _pivot)
	var sweet := piv + spine * (_sweet - _pivot)
	var wr := _arc((sweet - hands).normalized(), (target - hands).normalized(), BUNT_WRIST_DEG if mode == Mode.BUNT else MAX_WRIST_DEG, 1.0)
	# keep the wrist turn in the bat's own frame so it rides along the whole swing
	var bb := (Basis(spine) * _bat_basis).orthonormalized()
	var wrist_local := Quaternion(bb.inverse() * Basis(wr) * bb)
	var k := 0.5 if mode == Mode.SWING else 0.25
	_stride = lerpf(_stride, stride, k)
	_spine_rot = _spine_rot.slerp(spine, k)
	_wrist_rot = _wrist_rot.slerp(wrist_local, k)


static func _arc(from: Vector3, to: Vector3, max_deg: float, share: float) -> Quaternion:
	var axis := from.cross(to)
	if axis.length() < 1e-5:
		return Quaternion.IDENTITY
	var ang := minf(from.angle_to(to) * share, deg_to_rad(max_deg))
	return Quaternion(axis.normalized(), ang)


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _blend_t < 1.0:
		_blend_t = minf(_blend_t + delta / SQUARE_TIME, 1.0)
		var e := _blend_t * _blend_t * (3.0 - 2.0 * _blend_t)
		for i in mini(_blend_from.size(), sk.get_bone_count()):
			var b: Array = _blend_from[i]
			sk.set_bone_pose_position(i, (b[0] as Vector3).lerp(sk.get_bone_pose_position(i), e))
			sk.set_bone_pose_rotation(i, (b[1] as Quaternion).slerp(sk.get_bone_pose_rotation(i), e))
	# the clip's pose before our own bending (and before mirroring), to blend out of later
	_last_pose.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		_last_pose[i] = [sk.get_bone_pose_position(i), sk.get_bone_pose_rotation(i)]
	var target := sk.global_transform.affine_inverse() * aim_world
	if fig.pose_mirror:
		# everything is solved right-handed, then mirrored
		target.x = -target.x
	_solve(target)
	var w := _w
	if w <= 0.001 and mode == Mode.STANCE:
		_record_bat(sk)
		return
	# stride: slide the whole body along the plate line
	if mode != Mode.BUNT:
		_shuffle = 0.0
	var step := _stride * w + _shuffle
	if _root >= 0 and absf(step) > 0.0005:
		var g := sk.get_bone_global_pose(_root)
		g.origin += _fwd * step
		sk.set_bone_global_pose(_root, g)
	# torso: aim + power-swing coil (and an over-turn after a big miss)
	var yaw := 0.0
	match mode:
		Mode.CHARGE:
			yaw = -COIL_DEG * charge * _toward_pitcher
		Mode.SWING:
			if _t < _tt:
				yaw = -COIL_DEG * _coil0 * _toward_pitcher * (1.0 - _t / _tt)
			elif _missed and (_kind == "power" or _kind == "star"):
				var u := clampf((_t - _tt) / 0.25, 0.0, 1.0)
				yaw = 28.0 * _power * _toward_pitcher * sin(u * PI * 0.5) * clampf(1.6 - (_t - _tt) * 1.5, 0.0, 1.0)
	var q := Quaternion.IDENTITY.slerp(_spine_rot, w)
	if yaw != 0.0:
		q = Quaternion(Vector3.UP, deg_to_rad(yaw)) * q
	if _spine >= 0 and not q.is_equal_approx(Quaternion.IDENTITY):
		var g := sk.get_bone_global_pose(_spine)
		g.basis = Basis(q) * g.basis
		sk.set_bone_global_pose(_spine, g)
	# wrists
	var wq := Quaternion.IDENTITY.slerp(_wrist_rot, w)
	if _bat >= 0 and not wq.is_equal_approx(Quaternion.IDENTITY):
		var g := sk.get_bone_global_pose(_bat)
		g.basis = g.basis * Basis(wq)
		sk.set_bone_global_pose(_bat, g)
	if mode == Mode.BUNT and _bat >= 0:
		_carry_bat(sk, (target - sk.get_bone_global_pose(_bat) * _sweet_local) * w)
		var short := (target - sk.get_bone_global_pose(_bat) * _sweet_local).dot(_fwd)
		# always easing back, so he only stands as far over as this aim needs
		_shuffle = clampf(_shuffle * 0.98 + short * w * 0.25, -BUNT_SHUFFLE, BUNT_SHUFFLE)
	_record_bat(sk)


## Move the hands on the bat (both, or the only one for one-handed hitters) by
## this much, as far as the arms go, bending the elbows and keeping the grip.
func _carry_bat(sk: Skeleton3D, by: Vector3) -> void:
	var grip := sk.get_bone_global_pose(_bat).origin
	var holding: Array[PackedInt32Array] = []
	for arm in _arms:
		var hand := sk.get_bone_global_pose(arm[2]).origin
		if hand.distance_to(grip) > GRIP_NEAR:
			continue
		holding.append(arm)
		# both hands move together, so neither may be asked for more than its arm has
		var shoulder := sk.get_bone_global_pose(arm[0]).origin
		var elbow := sk.get_bone_global_pose(arm[1]).origin
		var length := shoulder.distance_to(elbow) + elbow.distance_to(hand)
		by = (hand + by - shoulder).limit_length(length * 0.995) + shoulder - hand
	for arm in holding:
		var a := sk.get_bone_global_pose(arm[0])
		var b := sk.get_bone_global_pose(arm[1])
		var c := sk.get_bone_global_pose(arm[2])
		var bend := PoseRig._two_bone(a.origin, c.origin + by, a.origin.distance_to(b.origin),
				b.origin.distance_to(c.origin), b.origin - a.origin)
		a.basis = Basis(_arc(b.origin - a.origin, (bend[0] as Vector3) - a.origin, 180.0, 1.0)) * a.basis
		sk.set_bone_global_pose(arm[0], a)
		b = sk.get_bone_global_pose(arm[1])
		var wrist := sk.get_bone_global_pose(arm[2]).origin
		b.basis = Basis(_arc(wrist - b.origin, (bend[1] as Vector3) - b.origin, 180.0, 1.0)) * b.basis
		sk.set_bone_global_pose(arm[1], b)
		c.origin = sk.get_bone_global_pose(arm[2]).origin
		sk.set_bone_global_pose(arm[2], c)


# ---------------------------------------------------------------- trail

## A short ribbon behind the barrel, N64 sword-trail style.
class SwingTrail extends MeshInstance3D:
	const N := 12
	var running := false
	var _pts: Array = []
	var _col := Color.WHITE
	var _im := ImmediateMesh.new()

	func _init() -> void:
		mesh = _im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func start(c: Color) -> void:
		_col = c
		_pts.clear()
		running = true
		visible = true

	func stop() -> void:
		running = false

	func add(a: Vector3, b: Vector3) -> void:
		_pts.append([a, b])
		while _pts.size() > N:
			_pts.pop_front()

	func _process(_dt: float) -> void:
		if not running and not _pts.is_empty():
			_pts.pop_front()
		_im.clear_surfaces()
		if _pts.size() < 2:
			return
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _pts.size():
			var f := float(i) / float(_pts.size() - 1)
			var c := _col
			c.a *= f * f
			_im.surface_set_color(c)
			_im.surface_add_vertex(_pts[i][0])
			_im.surface_set_color(c)
			_im.surface_add_vertex(_pts[i][1])
		_im.surface_end()


# ---------------------------------------------------------------- bat toss

## After a hit the batter drops the bat on the way to first. Returns the loose
## bat (free it when the play is over), or null for props that are kept, like
## Tratchuar's wand.
func toss_bat(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var bat := fig.bat_node
	if bat == null or not is_instance_valid(bat) or fig.bat_kept:
		return null
	var xf := bat.global_transform
	bat.get_parent().remove_child(bat)
	var toss := LooseBat.new()
	parent.add_child(toss)
	toss.global_transform = xf
	toss.add_child(bat)
	bat.transform = Transform3D.IDENTITY
	fig.bat_node = null
	# back toward the catcher's side, low, tumbling end over end
	var side := -1.0 if fig.is_mirrored() else 1.0
	var out := (parent.global_transform.basis * Vector3(-side * 1.2, 0, 1.0)).normalized()
	toss.vel = out * rng.randf_range(2.2, 3.2) + Vector3.UP * rng.randf_range(2.0, 2.8)
	toss.spin = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized() * rng.randf_range(9.0, 13.0)
	return toss


class LooseBat extends Node3D:
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var resting := false

	func _physics_process(dt: float) -> void:
		if resting:
			return
		vel.y -= 9.8 * dt
		global_position += vel * dt
		if spin.length() > 0.01:
			global_basis = Basis(spin.normalized(), spin.length() * dt) * global_basis
		if global_position.y < 0.05 and vel.y < 0.0:
			global_position.y = 0.05
			if absf(vel.y) < 1.2:
				# settle flat on the dirt, lying along its length
				resting = true
				var along := global_basis.y
				along.y = 0.0
				if along.length() < 0.01:
					along = Vector3.RIGHT
				along = along.normalized()
				var side := along.cross(Vector3.UP).normalized()
				global_basis = Basis(side, along, side.cross(along)).orthonormalized()
				return
			vel.y = -vel.y * 0.3
			vel.x *= 0.5
			vel.z *= 0.5
			spin *= 0.4
