class_name InputSource
extends RefCounted
## Base for anything that produces InputFrames: a local pad, a bot, or later
## a network peer.

var _prev := 0


func poll(_match) -> InputFrame:
	return finish(InputFrame.new(), 0)


func describe() -> String:
	return "None"


## A short private buzz for this player only (controllers).
func nudge() -> void:
	pass


func finish(f: InputFrame, held: int) -> InputFrame:
	f.held = held
	f.pressed = held & ~_prev
	f.released = _prev & ~held
	_prev = held
	f.stick = f.stick.limit_length(1.0)
	return f
