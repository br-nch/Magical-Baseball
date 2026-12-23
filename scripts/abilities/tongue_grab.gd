class_name TongueGrab
extends Power
## Gremlin: the dive button shoots his tongue out instead (see TongueMove).


func display_name() -> String:
	return "Tongue Grab"


func dive_move() -> DiveMove:
	return TongueMove.new()
