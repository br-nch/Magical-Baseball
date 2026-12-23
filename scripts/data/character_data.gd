class_name CharacterData
extends Resource
## One player. Each character is a file in res://data/characters/<id>.tres
## (see CharacterDB), editable in the Inspector.
##
## Stats come in two layers:
## - Hidden stats: 1-10 numbers the game actually reads (sliders here and live
##   in-game with F1). Gameplay never reads them raw: it calls the multiplier
##   helpers at the bottom, so retuning a stat's effect is one line.
## - Visible ratings: what players see, 0.5 to 5 stars in half steps, each made
##   from one or more hidden stats (see RATINGS / rating()).
## Things like body size and pitch personalities (the changeup) are never shown:
## players feel them out.

enum Trajectory { GROUND, LINE, FLY }          # how high batted balls usually go
enum Bats { RIGHT, LEFT, SWITCH }
enum HitDirection { PULL, STRAIGHT, OPPOSITE }  # favourite side of the field
enum Spread { TIGHT, NORMAL, SPRAY }           # how reliably it goes there

const STAT_NAMES := {
	"slap_power": "Slap Power", "charge_power": "Charge Power", "contact": "Contact",
	"bunting": "Bunting", "velocity": "Velocity", "control": "Control",
	"stamina": "Stamina", "changeup": "Changeup", "speed": "Speed", "arm": "Arm",
	"glove": "Glove", "reach": "Reach", "sure_hands": "Sure Hands",
}
## Hidden stats grouped under the visible rating they feed (Stat Lab layout).
const GROUPS := {
	"Power": ["slap_power", "charge_power"],
	"Contact": ["contact", "bunting"],
	"Speed": ["speed"],
	"Fielding": ["glove", "reach", "sure_hands"],
	"Arm": ["arm"],
	"Pitching": ["velocity", "control", "stamina", "changeup"],
}
## Visible ratings: hidden stat -> weight. Shown as stars on the select screen.
const RATINGS := {
	"power": {"slap_power": 1.0, "charge_power": 1.0},
	"contact": {"contact": 3.0, "bunting": 1.0},
	"speed": {"speed": 1.0},
	"fielding": {"glove": 1.0, "reach": 1.0, "sure_hands": 1.0},
	"arm": {"arm": 1.0},
	"pitching": {"velocity": 1.0, "control": 1.0, "stamina": 1.0},
}
const RATING_NAMES := {"power": "Power", "contact": "Contact", "speed": "Speed",
	"fielding": "Fielding", "arm": "Arm", "pitching": "Pitching"}
const MAIN_RATINGS := ["power", "contact", "speed", "fielding", "arm", "pitching"]
## The "pitching stats" submenu: these show as their own star rows.
const PITCHING_DETAIL := ["velocity", "control", "stamina"]

const TRAJECTORY_NAMES := ["Ground ball", "Line drive", "Fly ball"]
const BATS_NAMES := ["Right", "Left", "Switch"]
const DIRECTION_NAMES := ["Pull", "Straightaway", "Opposite field"]
const SPREAD_NAMES := ["Tight", "Normal", "Spray"]

@export var id: StringName = &""              # file name, used for best friend / rival links
@export var display_name := "Player"
## Full name with nickname, shown on the select screen's info page
## ('"Dead Ball" Dooley'). Blank = the display name is the whole name.
@export var full_name := ""
@export var number := 0
@export var placeholder := false              # stand-in until the real character is designed

@export_group("Batting")
@export_range(1, 10) var slap_power := 5      # exit speed on a normal swing
@export_range(1, 10) var charge_power := 5    # exit speed on a charged swing
@export_range(1, 10) var contact := 5         # timing window and swing ring size
@export_range(1, 10) var bunting := 5         # bunt ring size (folds into the Contact rating)

@export_group("Pitching")
@export_range(1, 10) var velocity := 5        # speed of every pitch, the fastball most of all
@export_range(1, 10) var control := 5         # how much they can steer a pitch in flight
@export_range(1, 10) var stamina := 5         # pitches before getting tired
@export_range(1, 10) var changeup := 5        # hidden: how slow and sneaky the changeup is

@export_group("Fielding and running")
@export_range(1, 10) var speed := 5           # running and fielding speed
## Hidden multiplier on top of Speed for characters faster than the scale
## allows (Sonnet). 1.0 for everyone else.
@export_range(1.0, 2.0, 0.05) var speed_boost := 1.0
## Frozen and slow while on camera, very fast off it (NeverSeenMoving). Was the
## Entity's gimmick; shelved for now (no character has it on).
@export var never_seen_moving := false
@export_range(1, 10) var arm := 5             # throw speed and carry
@export_range(1, 10) var glove := 5           # catch radius
@export_range(1, 10) var reach := 5           # how high they can catch (on top of body height)
@export_range(1, 10) var sure_hands := 5      # low = more bobbles and wild throws

@export_group("Fielding style")
## Positions they fit best, best first ("SS", "P", "LF"...). Auto lineups
## try these before anything else; never a restriction.
@export var natural_positions: Array[String] = []
@export var fields_with_bat := false          # holds the bat (a wand...) in the field instead of a glove
## No glove: catches with the bare left hand (Grok).
@export var barehanded := false
@export var catch_anim := "catch"             # animation played on a catch
## Metres. Above 0, a batted ball (or a throw to him) that passes within this
## range is pulled into his hand, like magic. The glove radius still applies.
@export var pull_catch_range := 0.0

@export_group("Profile")
@export var bats := Bats.RIGHT
@export var throws_left := false
@export var trajectory := Trajectory.LINE
@export var hit_direction := HitDirection.STRAIGHT
@export var spread := Spread.NORMAL

@export_group("Chemistry")
@export var best_friend: StringName = &""     # character id; effects come later
@export var rival: StringName = &""

@export_group("Abilities")
@export var star_swing_id: StringName = &"moonshot"
@export var special_pitch_id: StringName = &"wobbler"
@export var powers: Array[StringName] = []    # one or more; see AbilityDB

@export_group("Look")
@export var model_id := ""                    # "" = player.glb, else assets/models/characters/<id>.glb
@export var bat_id := ""                      # "" = <model_id>_bat.glb if it exists, else the standard bat
@export var skin_color := Color(0.93, 0.76, 0.6)
@export var model_scale := 1.0
## Headshot framing for the select screen, in metres at model scale 1:
## x = height of the face's centre, y = half the height to show. (0, 0) = auto
## (from the head bone up), which suits most bodies.
@export var headshot_frame := Vector2.ZERO
## Leave at (0, 0) to use the art pipeline's measured zone (strike_zones.json).
@export var strike_zone_override := Vector2.ZERO

## Which box they're standing in for the current at-bat (switch hitters pick
## the side opposite the pitcher's arm). Set by face_pitcher(), not saved.
var bats_left := false

## First power, for code that only handles one so far.
var power_id: StringName:
	get:
		return powers[0] if powers.size() > 0 else &""


static func scale(stat: int, lo: float, hi: float) -> float:
	return lerpf(lo, hi, (clampi(stat, 1, 10) - 1) / 9.0)


func get_stat(key: String) -> int:
	return get(key)


func set_stat(key: String, value: int) -> void:
	set(key, clampi(value, 1, 10))


## A visible rating (or a single hidden stat) as stars: 0.5 to 5.0 in halves.
func stars(key: String) -> float:
	var v: float
	if RATINGS.has(key):
		var total := 0.0
		var w := 0.0
		for k in RATINGS[key]:
			total += get_stat(k) * float(RATINGS[key][k])
			w += float(RATINGS[key][k])
		v = total / w
	else:
		v = get_stat(key)
	return clampf(roundf(v) * 0.5, 0.5, 5.0)


func face_pitcher(pitcher: CharacterData) -> void:
	match bats:
		Bats.LEFT: bats_left = true
		Bats.RIGHT: bats_left = false
		Bats.SWITCH: bats_left = not (pitcher != null and pitcher.throws_left)


func bats_text() -> String:
	return BATS_NAMES[bats]


## Scorecard shorthand, bats/throws: "L/R", or "S/L" for a switch hitter.
func hands_text() -> String:
	return "%s/%s" % [BATS_NAMES[bats][0], "L" if throws_left else "R"]


func strike_zone() -> Vector2:
	if strike_zone_override != Vector2.ZERO:
		return strike_zone_override * model_scale
	return ModelDB.strike_zone(model_id, model_scale)


func duplicate_for_team() -> CharacterData:
	return duplicate(true) as CharacterData


# ---- multipliers used by the match ----

func slap_power_mult() -> float: return scale(slap_power, 0.8, 1.2)
func charge_power_mult() -> float: return scale(charge_power, 0.9, 1.45)
func contact_mult() -> float: return scale(contact, 0.78, 1.22)
func bunt_mult() -> float: return scale(bunting, 0.65, 1.35)
func launch_bias() -> float: return [-7.0, 0.0, 7.0][trajectory]
## Degrees added toward the pull side (negative = opposite field).
func pull_bias() -> float: return [10.0, 0.0, -10.0][hit_direction] * [1.3, 1.0, 0.6][spread]
## Scales the random scatter on batted balls.
func spread_mult() -> float: return [0.55, 1.0, 1.7][spread]
func fastball_mult() -> float: return scale(velocity, 0.85, 1.2)     # divides flight time
func curve_mult() -> float: return scale(control, 0.55, 1.6)
func changeup_mult() -> float: return scale(changeup, 0.9, 1.2)      # multiplies changeup flight time
func stamina_pitches() -> int: return int(scale(stamina, 30, 120))
func speed_mult() -> float: return scale(speed, 0.8, 1.22) * speed_boost
func arm_mult() -> float: return scale(arm, 0.75, 1.25)
func glove_mult() -> float: return scale(glove, 0.75, 1.3)
## Catch height: a bigger body reaches higher, plus the stat.
func catch_height(base: float) -> float: return base * model_scale + scale(reach, -0.3, 0.5)
## Chance of botching a play. difficulty 0 = routine, 1 = as hard as it gets.
## Fielders aren't pros: even a 10 boots the odd hard one.
func error_chance(difficulty: float) -> float:
	var d := clampf(difficulty, 0.0, 1.0)
	return scale(sure_hands, 0.035, 0.005) + d * d * scale(sure_hands, 0.3, 0.06)
## Metres a throw can miss its target by (before sure-hands errors).
func throw_scatter() -> float: return scale(arm, 0.6, 0.25)
