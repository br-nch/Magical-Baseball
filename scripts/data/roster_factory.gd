class_name RosterFactory
extends RefCounted
## Placeholder teams of plain players until the draft exists.

const FIRST := ["Gary", "Dale", "Rhonda", "Biff", "Marge", "Tito", "Lou", "Pam", "Skip", "Doug", "Wanda", "Earl", "Bev", "Chet", "Nell", "Hank", "Gus", "Trish"]
const SKINS := [Color(0.98, 0.84, 0.7), Color(0.9, 0.72, 0.55), Color(0.76, 0.56, 0.4), Color(0.55, 0.38, 0.26), Color(0.4, 0.27, 0.18)]


static func generic_team(team_name: String, short: String, primary: Color, secondary: Color, seed_value: int) -> TeamData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var t := TeamData.new()
	t.team_name = team_name
	t.short_name = short
	t.primary = primary
	t.secondary = secondary
	var names := FIRST.duplicate()
	for i in 9:
		var c := CharacterData.new()
		var n: String = names.pop_at(rng.randi_range(0, names.size() - 1))
		c.display_name = n
		c.number = rng.randi_range(1, 99)
		c.power = rng.randf_range(0.9, 1.1)
		c.contact = rng.randf_range(0.92, 1.08)
		c.speed = rng.randf_range(0.9, 1.1)
		c.arm = rng.randf_range(0.9, 1.1)
		c.pitch_speed = rng.randf_range(0.95, 1.05)
		c.pitch_control = rng.randf_range(0.9, 1.1)
		c.skin_color = SKINS[rng.randi_range(0, SKINS.size() - 1)]
		c.model_scale = rng.randf_range(0.93, 1.07)
		t.lineup.append(c)
	# batting order 1..9 plays CF, SS, 2B, 1B, 3B, LF, RF, C, P
	var order := ["CF", "SS", "2B", "1B", "3B", "LF", "RF", "C", "P"]
	for i in 9:
		t.positions[order[i]] = i
	return t
