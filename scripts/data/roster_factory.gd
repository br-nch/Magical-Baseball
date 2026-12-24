class_name RosterFactory
extends RefCounted
## Builds TeamData from the character files (CharacterDB): from a list of
## picked ids (character select, later the draft), or a random fill.

## What each spot wants most (the CPU manager weighs arrangements by this).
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


## Nine ids in batting order. positions (code -> batting index) comes from the
## lineup screen; left empty, the CPU manager sets them (cpu_positions).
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
	t.positions = positions.duplicate() if positions.size() == t.lineup.size() else cpu_positions(t.lineup)
	return t


## Positions dealt out at random: what a human manager starts from (and
## what Y on the lineup screen re-deals). No hints about who suits where.
static func random_positions(count: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var idx: Array[int] = []
	for i in count:
		idx.append(i)
	for i in range(idx.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := idx[i]
		idx[i] = idx[j]
		idx[j] = t
	var out := {}
	for k in mini(count, TeamData.POSITIONS.size()):
		out[TeamData.POSITIONS[k]] = idx[k]
	return out


## The CPU manager: a little better than random, nowhere near optimal. It
## deals CPU_TRIES random arrangements and keeps the one that fits best.
const CPU_TRIES := 3

static func cpu_positions(lineup: Array[CharacterData], rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var best := {}
	var best_score := -INF
	for n in CPU_TRIES:
		var cand := random_positions(lineup.size(), rng)
		var sc := fit_score(lineup, cand)
		if sc > best_score:
			best_score = sc
			best = cand
	return best


## Where the CPU puts one drafted player: the best of CPU_TRIES open spots
## drawn at random, so again only a little better than random.
static func cpu_spot(c: CharacterData, open: Array[String]) -> String:
	var lineup: Array[CharacterData] = [c]
	var best := ""
	var best_score := -INF
	for n in CPU_TRIES:
		var spot: String = open.pick_random()
		var sc := fit_score(lineup, {spot: 0})
		if sc > best_score:
			best_score = sc
			best = spot
	return best


## How well an arrangement suits its players (POSITION_WANTS stats, plus a
## bonus for natural positions). Only the CPU looks at this.
static func fit_score(lineup: Array[CharacterData], positions: Dictionary) -> float:
	var score := 0.0
	for pw in POSITION_WANTS:
		if not positions.has(pw[0]):
			continue
		var c: CharacterData = lineup[positions[pw[0]]]
		for k in pw[1]:
			score += c.get_stat(k) * float(pw[1][k])
		if pw[0] in c.natural_positions:
			score += 10.0
	return score


## Nine random characters, for the attract game and quick starts. The same
## seed gives the same nine. Pass the other team's ids as exclude so nobody
## plays for both sides.
static func generic_team(team_name: String, short: String, primary: Color, secondary: Color, seed_value: int, exclude: Array[StringName] = []) -> TeamData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return team_from_ids(team_name, short, primary, secondary, random_ids(rng, 9, exclude))


## Random nine from the whole roster (the CPU's pick on character select).
static func random_ids(rng: RandomNumberGenerator, count := 9, exclude: Array[StringName] = []) -> Array[StringName]:
	var pool: Array[StringName] = []
	for c in CharacterDB.all():
		if not c.id in exclude:
			pool.append(c.id)
	var ids: Array[StringName] = []
	while ids.size() < count and not pool.is_empty():
		ids.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return ids
