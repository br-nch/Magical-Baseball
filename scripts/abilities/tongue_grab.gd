class_name TongueGrab
extends Power
## Gremlin: the dive button shoots his tongue out instead (see TongueMove).

var _out := false       # it's out, or coming back
var _reeling := false   # coming back empty


func display_name() -> String:
	return "Tongue Grab"


func dive_move() -> DiveMove:
	return TongueMove.new()


func on_play_tick(body: Node3D, m, _dt: float) -> void:
	var f := body as Fielder
	if f == null:
		return
	if f.diving() and not _out:
		_reeling = false
		m.sound(&"powers/tongue", 0.0, 1.0, f.position)
	_out = f.diving()
	if _out and not _reeling and not f.has_ball and not f.going_for_it():
		_reeling = true
		m.sound(&"powers/tongue_miss", 0.0, 1.0, f.position)


func on_catch(f: Fielder, m) -> void:
	if f.diving():
		m.sound(&"powers/tongue_catch", 0.0, 1.0, f.position)
