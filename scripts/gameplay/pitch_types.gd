class_name PitchTypes
extends RefCounted
## duration: seconds from release to the plate.
## break_accel: how hard the pitcher can curve it with the stick in flight.
## arc: extra loft at mid-flight (metres).

const TABLE := {
	"fastball": {"name": "FASTBALL", "duration": 0.52, "break_accel": 1.2, "arc": 0.05, "wobble_amp": 0.0, "wobble_freq": 0.0},
	"changeup": {"name": "CHANGEUP", "duration": 0.92, "break_accel": 1.5, "arc": 0.4, "wobble_amp": 0.0, "wobble_freq": 0.0},
	"control": {"name": "CONTROL", "duration": 0.7, "break_accel": 3.8, "arc": 0.15, "wobble_amp": 0.0, "wobble_freq": 0.0},
}


static func make(kind: String, pitcher: CharacterData) -> Dictionary:
	var p: Dictionary
	if kind == "special":
		p = AbilityDB.special_pitch(pitcher.special_pitch_id).duplicate()
	else:
		p = TABLE[kind].duplicate()
	p.kind = kind
	p.duration = p.duration / pitcher.pitch_speed
	p.break_accel = p.break_accel * pitcher.pitch_control
	return p
