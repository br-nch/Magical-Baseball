extends SceneTree
## Character files and team building. Run:
##   godot --headless -s tests/character_test.gd


func _init() -> void:
	var fails := 0
	var all := CharacterDB.all()
	fails += _check(all.size() >= 18, "at least 18 characters (got %d)" % all.size())
	var ids := {}
	for c in all:
		fails += _check(not ids.has(c.id), "unique id %s" % c.id)
		ids[c.id] = true
		for k in CharacterData.RATINGS.keys() + CharacterData.PITCHING_DETAIL:
			var s := c.stars(k)
			fails += _check(s >= 0.5 and s <= 5.0 and fmod(s * 2.0, 1.0) == 0.0, "%s %s stars %.2f" % [c.id, k, s])
		for link in [c.best_friend, c.rival]:
			fails += _check(link == &"" or CharacterDB.get_character(link) != null, "%s links to missing %s" % [c.id, link])
		var z := c.strike_zone()
		fails += _check(z.y > z.x, "%s strike zone" % c.id)
	# picks become a team with every position filled once
	var picks: Array[StringName] = []
	for i in 9:
		picks.append(all[i].id)
	var t := RosterFactory.team_from_ids("A", "A", Color.RED, Color.WHITE, picks)
	fails += _check(t.lineup.size() == 9, "lineup of nine")
	var used := {}
	for pos in TeamData.POSITIONS:
		fails += _check(t.positions.has(pos), "position %s filled" % pos)
		used[t.positions.get(pos, -1)] = true
	fails += _check(used.size() == 9, "nobody plays two positions")
	# natural positions win
	var t2 := RosterFactory.team_from_ids("B", "B", Color.RED, Color.WHITE, [&"gary", &"pam", &"tratchuar", &"butterfingers", &"bev", &"biff", &"dale", &"doug", &"earl"])
	fails += _check(t2.player_at("SS").id == &"tratchuar", "Tratchuar plays short")
	fails += _check(t2.player_at("P").id == &"butterfingers", "Butterfingers pitches")
	var t3 := RosterFactory.team_from_ids("C", "C", Color.RED, Color.WHITE, [&"triple_t", &"stilts", &"gremlin", &"sonnet", &"entity", &"seamus", &"tratchuar", &"gary", &"pam"])
	fails += _check(t3.player_at("1B").id == &"stilts" and t3.player_at("2B").id == &"gremlin" and t3.player_at("CF").id == &"sonnet" and t3.player_at("RF").id == &"entity" and t3.player_at("P").id == &"seamus" and t3.player_at("SS").id == &"tratchuar", "natural positions honoured")
	# team copies are independent of the file
	t.lineup[0].set_stat("speed", 1)
	t.lineup[0].set_stat("speed", 10)
	fails += _check(CharacterDB.get_character(picks[0]).speed != 10 or all[0].speed == 10, "team copy doesn't touch the file")
	# switch hitters bat opposite the pitcher's arm
	var g := CharacterDB.instance(&"gremlin")
	var lefty := CharacterData.new()
	lefty.throws_left = true
	g.face_pitcher(lefty)
	fails += _check(g.bats == CharacterData.Bats.SWITCH and not g.bats_left, "switch hitter bats right vs a lefty")
	g.face_pitcher(CharacterData.new())
	fails += _check(g.bats_left, "switch hitter bats left vs a righty")
	# errors: worse hands and harder chances go wrong more
	var bad := CharacterData.new()
	bad.sure_hands = 1
	var good := CharacterData.new()
	good.sure_hands = 10
	fails += _check(bad.error_chance(0.0) > good.error_chance(0.0), "sure hands lowers errors")
	fails += _check(good.error_chance(1.0) > good.error_chance(0.0), "hard chances err more")
	print("character_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)


func _check(ok: bool, what: String) -> int:
	if not ok:
		print("FAIL: " + what)
	return 0 if ok else 1
