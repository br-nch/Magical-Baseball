class_name CharacterData
extends Resource
## One draftable player. Stats are visible 1-10 sliders (editable in the
## Inspector and live in-game with F1). Gameplay never reads the raw numbers:
## it calls the multiplier helpers below, so retuning a stat's effect is one line.
## Inspired by Mario Superstar Baseball's hidden stats, but shown to players.

enum Trajectory { LOW, MEDIUM, HIGH }

const STAT_NAMES := {
	"slap_power": "Slap Power", "charge_power": "Charge Power", "contact": "Contact",
	"bunting": "Bunting", "fastball": "Fastball", "curve": "Curve",
	"changeup": "Changeup", "stamina": "Stamina", "speed": "Speed",
	"arm": "Arm", "glove": "Glove", "reach": "Reach",
}
const GROUPS := {
	"Batting": ["slap_power", "charge_power", "contact", "bunting"],
	"Pitching": ["fastball", "curve", "changeup", "stamina"],
	"Fielding & running": ["speed", "arm", "glove", "reach"],
}

@export var display_name := "Player"
@export var number := 0
@export_group("Batting")
@export_range(1, 10) var slap_power := 5      # exit speed on a normal swing
@export_range(1, 10) var charge_power := 5    # exit speed on a charged swing
@export_range(1, 10) var contact := 5         # timing window and swing ring size
@export_range(1, 10) var bunting := 5         # bunt ring size and control
@export var trajectory := Trajectory.MEDIUM   # launch-angle tendency
@export var bats_left := false
@export var star_swing_id: StringName = &"moonshot"
@export_group("Pitching")
@export_range(1, 10) var fastball := 5        # fastball speed
@export_range(1, 10) var curve := 5           # how hard you can bend pitches
@export_range(1, 10) var changeup := 5        # how slow (deceptive) the changeup is
@export_range(1, 10) var stamina := 5         # pitches before getting tired
@export var special_pitch_id: StringName = &"wobbler"
@export_group("Fielding and running")
@export_range(1, 10) var speed := 5           # running and fielding speed
@export_range(1, 10) var arm := 5             # throw speed
@export_range(1, 10) var glove := 5           # catch radius
@export_range(1, 10) var reach := 5           # how high you can catch
@export_group("Power")
@export var power_id: StringName = &""        # one-button active or passive power
@export_group("Look")
@export var skin_color := Color(0.93, 0.76, 0.6)
@export var model_scale := 1.0
@export var model_id := ""                    # "", "stilts", "hedgehog", "gremlin"... (see ModelDB)


static func scale(stat: int, lo: float, hi: float) -> float:
	return lerpf(lo, hi, (clampi(stat, 1, 10) - 1) / 9.0)


func get_stat(key: String) -> int:
	return get(key)


func set_stat(key: String, value: int) -> void:
	set(key, clampi(value, 1, 10))


# ---- multipliers used by the match ----

func slap_power_mult() -> float: return scale(slap_power, 0.8, 1.2)
func charge_power_mult() -> float: return scale(charge_power, 0.9, 1.45)
func contact_mult() -> float: return scale(contact, 0.78, 1.22)
func bunt_mult() -> float: return scale(bunting, 0.65, 1.35)
func launch_bias() -> float: return [-7.0, 0.0, 7.0][trajectory]
func fastball_mult() -> float: return scale(fastball, 0.85, 1.2)     # divides flight time
func curve_mult() -> float: return scale(curve, 0.55, 1.6)
func changeup_mult() -> float: return scale(changeup, 0.9, 1.2)      # multiplies changeup flight time
func stamina_pitches() -> int: return int(scale(stamina, 30, 120))
func speed_mult() -> float: return scale(speed, 0.8, 1.22)
func arm_mult() -> float: return scale(arm, 0.75, 1.25)
func glove_mult() -> float: return scale(glove, 0.75, 1.3)
## Catch height: a bigger body reaches higher, plus the stat.
func catch_height(base: float) -> float: return base * model_scale + scale(reach, -0.3, 0.5)
