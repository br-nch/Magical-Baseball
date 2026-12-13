class_name RosterFactory
extends RefCounted
## Builds TeamData from the character files (CharacterDB): from a list of
## picked ids (character select, later the draft), or a random fill.

## Fill order for auto positions, with what each spot wants most.
const POSITION_WANTS := [
	["P", {"velocity": 1.0, "control": 1.0, "stamina": 1.0}],
	["C", {"arm": 2.0, "glove": 1.0, "sure_hands": 1.0}],
	["SS", {"glove": 2.0, "speed": 1.0, "arm": 1.0, "sure_hands": 1.0}],
	["CF", {"speed": 2.0, "glove": 1.0, "reach": 1.0}],
	["2B", {"glove": 2.0, "speed": 1.0, "sure_hands": 1.0}],
	["3B", {"arm": 2.0, "glove": 1.0, "sure_hands": 1.0}],
	["RF", {"arm": 2.0, "speed": 1.0, "reach": 1.0}],
	["LF", {"speed": 1.0, "reach": 1.0, "glove": 1.0}],
	["1B", {"reach": 2.0, "glove": 1.0, "sure_hands": 1.0}],
]
const TEST_IDS := {"CF": &"sonnet", "1B": &"stilts", "2B": &"gremlin", "LF": &"triple_t", "SS": &"tratchuar", "P": &"butterfingers", "RF": &"entity", "3B": &"seamus", "C": &"occasius"}


## Nine ids in batting order. positions (code -> batting index) comes from the
## lineup card; left empty, they are handed out by who suits them.
static func team_from_ids(team_name: String, short: String, primary: Color, secondary: Color, ids: Array, positions := {}) -> TeamData:
	var t := TeamData.new()
	t.team_name = team_name
	t.short_name = short
	t.primary = primary
	t.secondary = secondary
	for id in ids:
		var c := CharacterDB.instance(id)
		if c:
			t.lineup.append(c)
	t.positions = positions.duplicate() if positions.size() == t.lineup.size() else auto_positions(t.lineup)
	return t


## Greedy: each position in POSITION_WANTS order takes the best player left.
## Natural positions are only a head start here; anyone can play anywhere.
static func auto_positions(lineup: Array[CharacterData]) -> Dictionary:
	var free: Array[int] = []
	for i in lineup.size():
		free.append(i)
	var out := {}
	# natural positions first, in pick order
	for i in lineup.size():
		for np in lineup[i].natural_positions:
			if not out.has(np):
				out[np] = i
				free.erase(i)
				break
	for pw in POSITION_WANTS:
		if free.is_empty():
			break
		if out.has(pw[0]):
			continue
		var best := free[0]
		var best_score := -INF
		for i in free:
			var score := 0.0
			for k in pw[1]:
				score += lineup[i].get_stat(k) * float(pw[1][k])
			if score > best_score:
				best_score = score
				best = i
		out[pw[0]] = best
		free.erase(best)
	return out


## Nine random characters (placeholders first unless the pool runs out),
## for the attract game and quick starts.
static func generic_team(team_name: String, short: String, primary: Color, secondary: Color, seed_value: int) -> TeamData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array[StringName] = []
	for c in CharacterDB.all():
		if c.placeholder:
			pool.append(c.id)
	var ids: Array[StringName] = []
	while ids.size() < 9 and not pool.is_empty():
		ids.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return team_from_ids(team_name, short, primary, secondary, ids)


## Random nine from the whole roster (the CPU's pick on character select).
static func random_ids(rng: RandomNumberGenerator, count := 9) -> Array[StringName]:
	var pool: Array[StringName] = []
	for c in CharacterDB.all():
		pool.append(c.id)
	var ids: Array[StringName] = []
	while ids.size() < count and not pool.is_empty():
		ids.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return ids


## The art pipeline's finished characters, swapped into a team for trying them out.
static func add_test_characters(t: TeamData) -> void:
	for pos in TEST_IDS:
		var c := CharacterDB.instance(TEST_IDS[pos])
		if c and t.positions.has(pos):
			t.lineup[t.positions[pos]] = c
