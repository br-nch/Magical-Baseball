class_name BatSounds
extends RefCounted
## Picks the sound of a ball coming off the bat. The files are made by
## tools/sounds/bat.py: a snap off the sweet spot, a hollow knock off the end,
## a dull buzz in by the hands, a thin slap over or under the ball, each at
## different strengths.

const CLEAN := 0.68          # contact this good sounds like the sweet spot wherever it was
const FIRM := 18.5           # m/s off the bat
const HARD := 23.5
const CRUSHED := 29.0        # about what clears a fence with ease
const MISHIT_HARD := 19.5    # off the sweet spot there are only two strengths
const WAND := "tratchuar_wand"
const PITCH := {"triple_t": 0.88}   # his club is thicker than a bat


## off: where the ball met the bat as fractions of the bat's reach: x toward
## the end (+) or the hands (-), y ball above (+) or below (-) the barrel.
static func swing(m: MatchController, off: Vector2, quality: float, speed: float) -> void:
	_hit(m, swing_sound(off, quality, speed), speed)


static func bunt(m: MatchController, kind: String) -> void:
	# popped or chopped is off the edge of the barrel
	_hit(m, &"bunt" if kind == "bunt" else &"skim_soft", 0.0)


static func tip(m: MatchController) -> void:
	m.sound(&"bat/tip", 0.0, randf_range(0.95, 1.05))


static func swing_sound(off: Vector2, quality: float, speed: float) -> StringName:
	if quality >= CLEAN:
		if speed >= CRUSHED:
			return &"sweet_crush"
		return &"sweet_hard" if speed >= HARD else (&"sweet_firm" if speed >= FIRM else &"sweet_soft")
	var hard := speed >= MISHIT_HARD
	if absf(off.y) > absf(off.x):
		return &"skim_hard" if hard else &"skim_soft"
	if off.x > 0.0:
		return &"end_hard" if hard else &"end_soft"
	return &"handle_hard" if hard else &"handle_soft"


static func _hit(m: MatchController, name: StringName, speed: float) -> void:
	var c := m.batter_char()
	# on top of the steps in the files, every bit harder is a bit louder
	var db := remap(clampf(speed, 12.0, 32.0), 12.0, 32.0, -4.0, 1.0)
	var pitch: float = PITCH.get(c.model_id, 1.0) * randf_range(0.97, 1.03)
	if ModelDB.body_bat_length(c.model_id) > 0.0:
		# no bat at all: Blobber hits it with himself
		name = &"jelly_hard" if speed >= MISHIT_HARD else &"jelly_soft"
	m.sound("bat/" + name, db, pitch)
	if c.bat_id == WAND:
		m.sound(&"bat/chime", db - 2.0)
