extends SceneTree
## Clubs, made-up teams and colour clashes. Run:
##   godot --headless -s tests/clubs_test.gd

var fails := 0


func _init() -> void:
	var shorts := {}
	for t in Clubs.ALL + Clubs.NICKNAMES:
		_check(not shorts.has(t.short), "short name %s used once" % t.short)
		shorts[t.short] = true
		_check(ResourceLoader.exists("res://assets/teams/%s.png" % t.short.to_lower()), "logo for %s" % t.short)
	for t in Clubs.ALL:
		_check(Clubs.CLUB_PLACES.any(func(p: String) -> bool: return t.name.begins_with(p + " ")), "%s has a place" % t.name)
	# every pair of clubs can be told apart on the field, either way round
	for a in Clubs.ALL:
		for b in Clubs.ALL:
			if a != b:
				_apart(a, b)
	# and any colours a made-up team can have, against every club and each other
	for main in Clubs.COLORS.size():
		for trim in Clubs.COLORS.size():
			var made := Clubs.from_parts({"place": 0, "nickname": 0, "main": main, "trim": trim})
			for c in Clubs.ALL:
				_apart(c, made)
				_apart(made, c)
			for other in Clubs.COLORS.size():
				_apart(Clubs.from_parts({"place": 1, "nickname": 1, "main": other, "trim": main}), made)
	# saving and loading, and a file with nonsense in it
	var path := "user://clubs_test.cfg"
	var teams := Clubs.load_custom("user://no_such_file.cfg")
	_check(teams.size() == 2, "two made-up teams by default")
	teams[1].place = 7
	Clubs.save_custom(teams, path)
	_check(Clubs.load_custom(path)[1].place == 7, "a made-up team is remembered")
	teams[0].main = 999
	Clubs.save_custom(teams, path)
	_check(Clubs.load_custom(path)[0].main < Clubs.COLORS.size(), "an unknown colour is pulled back in range")
	DirAccess.remove_absolute(path)
	print("clubs_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


func _apart(a: Dictionary, b: Dictionary) -> void:
	var m := Clubs.matchup(a, b)
	_check(not Clubs._close(m[0].primary, m[1].primary), "%s and %s look different" % [a.name, b.name])


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)
