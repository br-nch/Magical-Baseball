class_name InputFrame
extends RefCounted
## One tick of input for one player. The match only ever reads these, never
## the raw devices, so a later network layer can feed remote frames in.

const A := 1
const B := 2
const X := 4
const Y := 8
const RB := 16
const START := 32
const LB := 64
const LT := 128
const RT := 256

var stick := Vector2.ZERO  # x = right, y = up
var held := 0
var pressed := 0
var released := 0


func is_held(button: int) -> bool:
	return (held & button) != 0


func just(button: int) -> bool:
	return (pressed & button) != 0


func let_go(button: int) -> bool:
	return (released & button) != 0


func to_dict() -> Dictionary:
	return {"sx": stick.x, "sy": stick.y, "h": held}
