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


## fatigue = pitches thrown past the pitcher's stamina.
static func make(kind: String, pitcher: CharacterData, fatigue := 0) -> Dictionary:
	var p: Dictionary
	if kind == "special":
		p = AbilityDB.special_pitch(pitcher.special_pitch_id).duplicate()
	else:
		p = TABLE[kind].duplicate()
	p.kind = kind
	if kind == "fastball":
		p.duration = p.duration / pitcher.fastball_mult()
	elif kind == "changeup":
		p.duration = p.duration * pitcher.changeup_mult()
	else:
		p.duration = p.duration / lerpf(1.0, pitcher.fastball_mult(), 0.4)
	p.break_accel = p.break_accel * pitcher.curve_mult()
	var tired := minf(fatigue * 0.006, 0.3)
	p.duration = p.duration * (1.0 + tired)
	p.break_accel = p.break_accel * (1.0 - tired)
	return p
