class_name AbilityDB
extends RefCounted
## Lookup for star swings, special pitches and powers by id. New characters
## add entries here (or new Power scripts) rather than touching the match.


static func star_swing_name(id: StringName) -> String:
	match id:
		&"moonshot": return "MOONSHOT"
		&"luck_o_the_irish": return "LUCK O' THE IRISH"
	return "STAR SWING"


## hit has keys speed (m/s), launch (deg), spray (deg). Mutate in place.
static func apply_star_swing(id: StringName, hit: Dictionary) -> void:
	match id:
		&"moonshot":
			hit.speed *= 1.3
			hit.launch = clampf(hit.launch + 10.0, 18.0, 45.0)
		_:
			hit.speed *= 1.2


## Returns a pitch profile, same shape as PitchTypes.TABLE entries.
static func special_pitch(id: StringName) -> Dictionary:
	match id:
		&"four_leaf_clover":
			# placeholder until it's designed: a gentle looping wobble
			return {"name": "FOUR LEAF CLOVER", "duration": 0.75, "break_accel": 2.4, "arc": 0.25, "wobble_amp": 0.3, "wobble_freq": 4.0}
		&"wobbler":
			return {"name": "WOBBLER", "duration": 0.8, "break_accel": 2.0, "arc": 0.2, "wobble_amp": 0.45, "wobble_freq": 2.5}
	return {"name": "SPECIAL", "duration": 0.6, "break_accel": 3.0, "arc": 0.1, "wobble_amp": 0.0, "wobble_freq": 0.0}


## Powers named in character files but not built yet (no warning for these).
const PLANNED_POWERS: Array[StringName] = []

## Name and one-line description of each power, for the select screen.
const POWER_INFO := {
	&"tongue_grab": ["TONGUE GRAB", "The dive button shoots his tongue out instead. Aim it with the stick."],
	&"long_legs": ["LONG LEGS", "Catches balls nobody else can reach, but can't bend: grounders roll between his stilts."],
	&"pitch_eater": ["CHOMP", "RB at bat: eats the pitch and grows for the rest of the game. Always a strike."],
	&"ridiculous_speed": ["RIDICULOUS SPEED", "Stupidly fast. Good luck stopping in the field."],
	&"overturned_call": ["OVERTURNED", "Use it before the pitch, then take it: a strike becomes a ball, but a ball becomes a strike."],
	&"donut": ["DONUT", "RB before a pitch: he eats a donut. A homer in that at-bat scores an extra run, but on any other hit he strolls to first."],
	&"honk": ["HONK", "At bat: if the pitcher dawdles, honk to make him throw right now."],
	&"platter_run": ["PLATTER RUN", "Sprints with the ball on his platter. Don't make him throw it."],
	&"jumpscare": ["JUMPSCARE", "RB with the ball, for a star: appears right behind the lead runner between bases."],
	&"heartbreak": ["HEARTBREAK", "Every hit he gives up makes him sadder and his pitches bend more. A strikeout cheers him up."],
}


static func power_name(id: StringName) -> String:
	return POWER_INFO[id][0] if POWER_INFO.has(id) else String(id).to_upper().replace("_", " ")


static func power_blurb(id: StringName) -> String:
	return POWER_INFO[id][1] if POWER_INFO.has(id) else ""


static func special_pitch_name(id: StringName) -> String:
	return special_pitch(id).name


## A new power with nothing remembered yet. During a game ask
## MatchController.power_of instead, which keeps one per character.
static func create_power(id: StringName) -> Power:
	match id:
		&"":
			return null
		&"tongue_grab":
			return TongueGrab.new()
		&"long_legs":
			return LongLegs.new()
		&"overturned_call":
			return OverturnedCall.new()
		&"donut":
			return DonutPower.new()
		&"pitch_eater":
			return PitchEater.new()
		&"ridiculous_speed":
			return RidiculousSpeed.new()
		&"honk":
			return HonkPower.new()
		&"platter_run":
			return PlatterRun.new()
		&"jumpscare":
			return Jumpscare.new()
		&"heartbreak":
			return Heartbreak.new()
	if id in PLANNED_POWERS:
		return null
	push_warning("Unknown power id %s" % id)
	return null
