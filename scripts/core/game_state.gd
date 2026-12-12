class_name GameState
extends RefCounted
## The rules-level state of a game: everything that must agree between two
## machines once online play exists. Kept plain and serialisable on purpose.

var innings_total := 3
var inning := 1
var top := true
var outs := 0
var balls := 0
var strikes := 0
var score := [0, 0]           # [away, home]
var bases := [-1, -1, -1]     # lineup index of runner on 1B, 2B, 3B (-1 = empty)
var batter_idx := [0, 0]      # next batter per team
var stars := [3, 3]           # star swings / special pitches left per team
var pitch_count := [0, 0]     # pitches thrown by each team's pitcher
var game_over := false


func batting_team() -> int:
	return 0 if top else 1


func fielding_team() -> int:
	return 1 - batting_team()


func reset_count() -> void:
	balls = 0
	strikes = 0


func advance_batter(lineup_size: int) -> void:
	var t := batting_team()
	batter_idx[t] = (batter_idx[t] + 1) % lineup_size


func to_dict() -> Dictionary:
	return {
		"innings_total": innings_total, "inning": inning, "top": top,
		"outs": outs, "balls": balls, "strikes": strikes,
		"score": score.duplicate(), "bases": bases.duplicate(),
		"batter_idx": batter_idx.duplicate(), "stars": stars.duplicate(), "pitch_count": pitch_count.duplicate(),
		"game_over": game_over,
	}


func from_dict(d: Dictionary) -> void:
	for k in d.keys():
		set(k, d[k])
