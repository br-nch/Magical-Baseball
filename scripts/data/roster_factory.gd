class_name RosterFactory
extends RefCounted
## Placeholder teams of plain players until the draft exists. Each player gets
## an archetype so the stat sliders already make people feel different.

const FIRST := ["Gary", "Dale", "Rhonda", "Biff", "Marge", "Tito", "Lou", "Pam", "Skip", "Doug", "Wanda", "Earl", "Bev", "Chet", "Nell", "Hank", "Gus", "Trish"]
const SKINS := [Color(0.98, 0.84, 0.7), Color(0.9, 0.72, 0.55), Color(0.76, 0.56, 0.4), Color(0.55, 0.38, 0.26), Color(0.4, 0.27, 0.18)]

# slap, charge, contact, bunt, fastball, curve, changeup, stamina, speed, arm, glove, reach
const ARCHETYPES := {
	"slugger": [5, 9, 4, 2, 4, 3, 4, 4, 3, 6, 4, 6],
	"speedster": [6, 3, 7, 8, 3, 4, 5, 4, 9, 4, 6, 4],
	"contact": [8, 5, 8, 6, 4, 4, 4, 5, 6, 5, 5, 5],
	"glove": [4, 4, 5, 5, 4, 5, 5, 5, 6, 7, 9, 6],
	"cannon": [5, 6, 5, 3, 6, 4, 4, 5, 5, 9, 6, 5],
	"ace": [3, 3, 4, 4, 8, 7, 6, 8, 4, 7, 5, 5],
	"junkballer": [3, 3, 5, 5, 4, 9, 8, 7, 4, 5, 5, 4],
}
const KEYS := ["slap_power", "charge_power", "contact", "bunting", "fastball", "curve", "changeup", "stamina", "speed", "arm", "glove", "reach"]


static func generic_team(team_name: String, short: String, primary: Color, secondary: Color, seed_value: int) -> TeamData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var t := TeamData.new()
	t.team_name = team_name
	t.short_name = short
	t.primary = primary
	t.secondary = secondary
	var names := FIRST.duplicate()
	# batting order 1..9 plays CF, SS, 2B, 1B, 3B, LF, RF, C, P
	var order := ["CF", "SS", "2B", "1B", "3B", "LF", "RF", "C", "P"]
	var kinds := ["speedster", "glove", "contact", "slugger", "cannon", "contact", "slugger", "cannon",
		"ace" if rng.randf() < 0.5 else "junkballer"]
	for i in 9:
		var c := CharacterData.new()
		c.display_name = names.pop_at(rng.randi_range(0, names.size() - 1))
		c.number = rng.randi_range(1, 99)
		var base: Array = ARCHETYPES[kinds[i]]
		for k in KEYS.size():
			c.set_stat(KEYS[k], base[k] + rng.randi_range(-1, 1))
		c.trajectory = rng.randi_range(0, 2) as CharacterData.Trajectory
		if kinds[i] == "slugger":
			c.trajectory = CharacterData.Trajectory.HIGH
		c.bats_left = rng.randf() < 0.3
		c.skin_color = SKINS[rng.randi_range(0, SKINS.size() - 1)]
		c.model_scale = rng.randf_range(0.93, 1.07)
		t.lineup.append(c)
		t.positions[order[i]] = i
	return t


## The art pipeline's test characters, swapped into a team for trying them out.
static func add_test_characters(t: TeamData) -> void:
	var specs := [
		["CF", "Sonnet", "hedgehog", {"slap_power": 6, "charge_power": 3, "contact": 7, "bunting": 8, "speed": 10, "arm": 5, "glove": 6, "reach": 4, "fastball": 6, "curve": 3, "changeup": 3, "stamina": 3}, CharacterData.Trajectory.LOW],
		["1B", "Stilts", "stilts", {"slap_power": 5, "charge_power": 8, "contact": 4, "bunting": 1, "speed": 4, "arm": 6, "glove": 5, "reach": 10, "fastball": 7, "curve": 4, "changeup": 4, "stamina": 5}, CharacterData.Trajectory.HIGH],
		["SS", "Gremlin", "gremlin", {"slap_power": 4, "charge_power": 2, "contact": 8, "bunting": 9, "speed": 6, "arm": 4, "glove": 9, "reach": 2, "fastball": 3, "curve": 8, "changeup": 7, "stamina": 6}, CharacterData.Trajectory.MEDIUM],
		["LF", "Triple T", "triple_t", {"slap_power": 6, "charge_power": 9, "contact": 5, "bunting": 2, "speed": 3, "arm": 6, "glove": 4, "reach": 6, "fastball": 5, "curve": 2, "changeup": 3, "stamina": 8}, CharacterData.Trajectory.HIGH],
	]
	for s in specs:
		var c: CharacterData = t.player_at(s[0])
		c.display_name = s[1]
		c.model_id = s[2]
		c.model_scale = 1.0
		for k in s[3].keys():
			c.set_stat(k, s[3][k])
		c.trajectory = s[4]