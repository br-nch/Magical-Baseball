class_name BroadcastCamera
extends Camera3D
## Behind-the-plate view for pitching, a high follow view once the ball is in play.

enum Mode { PITCH, FOLLOW, OVERVIEW }

var mode := Mode.OVERVIEW
var follow_point := Vector3.ZERO
var _look := Vector3(0, 1, -15)


func _ready() -> void:
	fov = 58.0
	far = 600.0
	position = Vector3(0, 25, 20)


func set_mode(m: Mode) -> void:
	mode = m


func _process(dt: float) -> void:
	var want_pos: Vector3
	var want_look: Vector3
	var k := 5.0
	match mode:
		Mode.PITCH:
			want_pos = Vector3(0.0, 2.8, 5.4)
			want_look = Vector3(0.0, 1.05, -12.0)
			k = 8.0
		Mode.FOLLOW:
			var t := follow_point
			var depth := clampf(-t.z, 0.0, 70.0)
			want_pos = Vector3(t.x * 0.6, 9.0 + depth * 0.13, 12.0 - depth * 0.62)
			want_look = Vector3(t.x * 0.9, minf(t.y, 6.0) * 0.5, t.z * 0.92)
			k = 3.5
		_:
			want_pos = Vector3(0, 22, 22)
			want_look = Vector3(0, 0, -25)
			k = 1.5
	var a := 1.0 - exp(-k * dt)
	position = position.lerp(want_pos, a)
	_look = _look.lerp(want_look, a)
	look_at(_look, Vector3.UP)
