class_name DonutPower
extends Power
## Home Run's power. RB while he waits for a pitch: he eats a donut and is sure
## the next one's going out. For the rest of that at-bat a homer is worth an
## extra run, but anything else he puts in play he assumes is gone, so he
## strolls to first. Once on first he runs like normal.

const EXTRA_RUNS := 1
const STROLL_SPEED := 0.55   # share of his own running speed on the way to first
const CPU_CHANCE := 0.35     # at the start of an at-bat
const BONUS_SOUND_AT := 0.9  # s after the ball goes out

var fed := false             # he's had his donut this at-bat


func display_name() -> String:
	return "DONUT"


func is_active_power() -> bool:
	return true


func activate(m) -> bool:
	if fed or m.phase != MatchController.Phase.PRE_PITCH or m.batter_char() != owner_character:
		return false
	if m.charging or m.bunting:
		return false   # hands full
	fed = true
	DonutSnack.eat(m.batter_fig, m)
	m._log("donut eaten")
	return true


func cpu_chance(m) -> float:
	return CPU_CHANCE if not fed and m.state.balls == 0 and m.state.strikes == 0 else 0.0


## Frosting on his face for the rest of the at-bat, so both players can see it.
func dress(fig: PlayerFigure) -> void:
	if fed:
		DonutSnack.smear(fig)


func on_batter_runs(_r: Runner, m) -> void:
	if fed:
		m.hud.sub_label.text = "%s thinks it's gone" % owner_character.display_name
		m.sound(&"powers/stroll")


func on_at_bat_over(_m) -> void:
	fed = false


func home_run_bonus(_m) -> int:
	return EXTRA_RUNS if fed else 0


## Once the noise of the homer has had its moment.
func on_home_run_bonus(m) -> void:
	m.create_tween().tween_callback(m.sound.bind(&"powers/bonus")).set_delay(BONUS_SOUND_AT)


func _strolling(r: Runner) -> bool:
	return fed and r.is_batter and r.base_from == 0


func modify_run_speed(speed: float, r: Runner) -> float:
	return speed * STROLL_SPEED if _strolling(r) else speed


func run_clip(r: Runner) -> String:
	return "stroll" if _strolling(r) else "sprint"
