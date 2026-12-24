class_name Heartbreak
extends Power
## Pierrot: every hit he gives up makes him sadder, and the sadder he is the
## more his pitches bend. A strikeout cheers him up and he starts over. Always
## on. How he looks while he's at it is SadMood.

const MAX_SADNESS := 4         # hits until he can't get any sadder (keeps him hittable)
const STEER_PER_HIT := 0.125   # share more the stick bends a pitch, per hit
const BOW_PER_HIT := 0.1       # metres a pitch swings out sideways on its way, per hit

var sadness := 0
var _side := 1.0               # which way the next pitch swings out


func display_name() -> String:
	return AbilityDB.power_name(&"heartbreak")


## 0..1: how sad he looks.
func mood() -> float:
	return float(sadness) / MAX_SADNESS


func modify_pitch(pitch: Dictionary) -> void:
	if sadness == 0:
		return
	pitch.break_accel = float(pitch.break_accel) * (1.0 + STEER_PER_HIT * sadness)
	pitch.bow = BOW_PER_HIT * sadness * _side
	_side = -_side


func on_hit_allowed(pitcher: Fielder, m) -> void:
	sadness = mini(sadness + 1, MAX_SADNESS)
	SadMood.of(pitcher.figure).amount = mood()
	pitcher.figure.play("slump")
	m.sound(&"powers/sob", 0.0, 1.0 - 0.05 * (sadness - 1))   # lower the sadder he is


func on_strikeout(pitcher: Fielder, m) -> void:
	if sadness == 0:
		return
	sadness = 0
	SadMood.of(pitcher.figure).amount = 0.0
	pitcher.figure.play("celebrate")
	m.sound(&"powers/cheer_up")


## A new pitch, or a new figure for a new inning: he's as sad as he was.
func on_fielder_reset(f: Fielder) -> void:
	if sadness > 0:
		SadMood.of(f.figure).amount = mood()
