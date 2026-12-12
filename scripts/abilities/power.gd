class_name Power
extends RefCounted
## Base class for a character's power. Override what you need.
## Passive hooks are called by the match every time; activate() runs when the
## player presses the power button (RB) while this character is the one in use.

var owner_character: CharacterData


func display_name() -> String:
	return "Power"


func is_active_power() -> bool:
	return false


## Return true if the power was used.
func activate(_match) -> bool:
	return false


func modify_hit(_hit: Dictionary) -> void:
	pass


func modify_pitch(_pitch: Dictionary) -> void:
	pass


func modify_run_speed(speed: float) -> float:
	return speed
