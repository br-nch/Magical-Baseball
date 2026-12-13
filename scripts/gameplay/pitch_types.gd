class_name PitchTypes
extends RefCounted
## duration: seconds from release to the plate.
## break_accel: how hard the pitcher can curve it with the stick in flight.
## arc: extra loft at mid-flight (metres).

const TABLE := {
	"fastball": {"name": "FASTBALL", "duration": 0.5, "break_accel": 1.2, "arc": 0.05, "wobble_amp": 0.0, "wobble_freq": 0.0},
	"changeup": {"name": "CHANGEUP", "duration": 0.92, "break_accel": 1.5, "arc": 0.4, "wobble_amp": 0.0, "wobble_freq": 0.0},
	"control": {"name": "CONTROL", "duration": 0.7, "break_accel": 3.8, "arc": 0.15, "wobble_amp": 0.0, "wobble_freq": 0.0},
}


## fatigue = pitches thrown past the pitcher's stamina.
## quality (fastball only) = 0..1 release timing: 1 is a perfect release.
static func make(kind: String, pitcher: CharacterData, fatigue := 0, quality := 1.0) -> Dictionary:
	var p: Dictionary
	if kind == "special":
		p = AbilityDB.special_pitch(pitcher.special_pitch_id).duplicate()
	else:
		p = TABLE[kind].duplicate()
	p.kind = kind
	if kind == "fastball":
		# a mistimed release is barely faster than a control pitch, and the
		# harder it's thrown the less it can be steered (both axes)
		var q := clampf(quality, 0.0, 1.0)
		p.duration = lerpf(TABLE.control.duration * 0.95, p.duration, q) / pitcher.fastball_mult()
		p.break_accel = lerpf(2.6, p.break_accel, q)
		p.name = "PERFECT FASTBALL" if q >= 1.0 else "FASTBALL"
	elif kind == "changeup":
		p.duration = p.duration * pitcher.changeup_mult()
	else:
		p.duration = p.duration / lerpf(1.0, pitcher.fastball_mult(), 0.4)
	p.break_accel = p.break_accel * pitcher.curve_mult()
	var tired := minf(fatigue * 0.006, 0.3)
	p.duration = p.duration * (1.0 + tired)
	p.break_accel = p.break_accel * (1.0 - tired)
	p.tired = tired
	return p
