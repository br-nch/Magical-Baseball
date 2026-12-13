class_name BroadcastCamera
extends Camera3D
## Behind-the-plate view for pitching, a high follow view once the ball is in play.

enum Mode { PITCH, FOLLOW, OVERVIEW, PITCHER }

var mode := Mode.OVERVIEW
var follow_point := Vector3.ZERO
var _look := Vector3(0, 1, -15)
var zone_center := 0.53
var zone_height := 0.5
var _cut := false
var batter_side := -1.0   # x side of the plate the batter stands on (-1 righty, +1 lefty)

## Umpire's-eye batting view: just behind the catcher, eyes about a metre
## above the middle of the zone, in the slot on the batter's side of the plate.
const UMP_BACK := 3.4
const UMP_EYE := 1.45
const UMP_SLOT := 0.4
const UMP_FOV := 52.0
var mound_dist := 13.5     # from the stage: the pitcher and overview shots scale with the field
var fence_center := 58.0


func _ready() -> void:
	fov = 58.0
	far = 600.0
	position = Vector3(0, 25, 20)


## Re-aim the batting camera for this batter's strike zone (feet-relative metres).
func frame_zone(bottom: float, top: float, side := -1.0) -> void:
	zone_center = (bottom + top) * 0.5
	zone_height = top - bottom
	batter_side = side


func set_mode(m: Mode) -> void:
	# cut (like TV) from the umpire's view to the play: easing out from right
	# behind the plate would leave the batter-runner off screen for a moment
	_cut = mode == Mode.PITCH and m == Mode.FOLLOW
	mode = m


func _process(dt: float) -> void:
	var want_pos: Vector3
	var want_look: Vector3
	var k := 5.0
	var want_fov := 58.0
	match mode:
		Mode.PITCH:
			want_pos = Vector3(batter_side * UMP_SLOT, zone_center + UMP_EYE + maxf(0.0, zone_height - 0.5) * 0.5, UMP_BACK + maxf(0.0, zone_center - 0.55) * 0.8)
			var look_z := mound_dist * 0.89
			want_look = Vector3(batter_side * UMP_SLOT * 0.3, zone_center - 2.3 * look_z / 12.0, -look_z)   # zone low-middle of the screen, pitcher above
			want_fov = UMP_FOV
			k = 8.0
		Mode.PITCHER:
			# behind and above the mound, looking in at the batter and backstop
			want_pos = Vector3(1.1, 3.1 + maxf(0.0, zone_center - 0.55) * 0.5, -(mound_dist + 9.5))
			want_look = Vector3(0.0, zone_center - 0.1, 0.5)
			want_fov = 19.0
			k = 8.0
		Mode.FOLLOW:
			var t := follow_point
			var depth := clampf(-t.z, 0.0, fence_center * 1.2)
			want_pos = Vector3(t.x * 0.6, 9.0 + depth * 0.13, 12.0 - depth * 0.62)
			want_look = Vector3(t.x * 0.9, minf(t.y, 6.0) * 0.5, t.z * 0.92)
			k = 3.5
		_:
			want_pos = Vector3(0, fence_center * 0.38, fence_center * 0.38)
			want_look = Vector3(0, 0, -fence_center * 0.43)
			k = 1.5
	var a := 1.0 - exp(-k * dt)
	if _cut:
		a = 1.0
		_cut = false
	position = position.lerp(want_pos, a)
	fov = lerpf(fov, want_fov, a)
	_look = _look.lerp(want_look, a)
	look_at(_look, Vector3.UP)
