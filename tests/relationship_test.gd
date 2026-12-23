extends SceneTree
## The relationship file, and what friends and enemies do in a match. Run:
##   godot --headless --fixed-fps 60 -s tests/relationship_test.gd

var fails := 0
var m: MatchController


func _initialize() -> void:
	_check_file()
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22, away.ids())
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _process(_dt: float) -> bool:
	_check_batting()
	_check_throwing()
	print("relationship_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL: " + what)
		fails += 1


## Real ids, nobody paired with themselves, no pair listed twice.
func _check_file() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(Relationships.FILE))
	_check(data is Dictionary, "the file is valid JSON")
	if not data is Dictionary:
		return
	var seen := {}
	for kind in data:
		_check(kind in ["friends", "enemies"], "unknown list '%s'" % kind)
		for pair in data[kind]:
			_check(pair.size() == 2 and pair[0] != pair[1], "%s is two different characters" % [pair])
			for id in pair:
				_check(CharacterDB.get_character(id) != null, "no character '%s'" % id)
			var key := Relationships._key(pair[0], pair[1])
			_check(not seen.has(key), "%s is listed twice" % key)
			seen[key] = true


## Reach and swing window for the batter up, with these lineup slots on base.
func _at_bat(friends: Array, enemies: Array, bases: Array) -> Vector2:
	Relationships.use({"friends": friends, "enemies": enemies})
	m.state.bases = bases
	m._begin_pitch()
	return Vector2(m.swing_reach(), m._swing_window(false, false))


func _check_batting() -> void:
	var lineup := m.teams[m.bat_team()].lineup
	var up := m.batter_char().id
	var a := lineup[3].id
	var b := lineup[4].id
	var foe := m.pitcher().character.id
	var plain := _at_bat([], [], [3, -1, -1])
	var bunt := m.bunt_reach()
	_check(m.bat_mood == {"contact": 1.0, "power": 1.0}, "strangers change nothing")
	var friend := _at_bat([[up, a]], [], [3, -1, -1])
	_check(friend.x > plain.x and friend.y > plain.y, "a friend on base widens the ring and the window")
	_check(m.bat_mood.power > 1.0 and m.bunt_reach() > bunt, "a friend on base adds power and bunt reach")
	_check(_at_bat([[a, up]], [], [-1, 3, -1]) == friend, "pairs go both ways, on any base")
	_check(_at_bat([[up, a]], [], [-1, -1, -1]) == plain, "a friend on the bench does nothing")
	_check(_at_bat([[up, a], [up, b]], [], [3, 4, -1]) == friend, "two friends count once")
	var enemy := _at_bat([], [[up, a]], [3, -1, -1])
	_check(enemy.x < plain.x and enemy.y < plain.y and m.bat_mood.power < 1.0, "an enemy on base hurts")
	_check(_at_bat([[up, a]], [[up, b]], [3, 4, -1]) == plain, "a friend and an enemy cancel out")
	var grudge := _at_bat([], [[up, foe]], [-1, -1, -1])
	_check(grudge.x > plain.x and m.bat_mood.power > 1.0, "an enemy pitching is a bonus")
	_check(_at_bat([[up, foe]], [], [-1, -1, -1]) == plain, "a friend pitching does nothing")
	_check(_at_bat([[up, a]], [[up, foe]], [3, -1, -1]).x > friend.x, "friend on base and enemy pitching stack")


## Launches a real throw from the shortstop to first: ball speed over the ground.
func _throw(friends: Array, enemies: Array) -> float:
	Relationships.use({"friends": friends, "enemies": enemies})
	m._begin_pitch()
	m.play_was_bunt = false
	m.plate_pos = Vector3(0, 0.8, 0)
	m._launch_hit({"speed": 20.0, "launch": 5.0, "spray": -10.0, "quality": 0.5})
	m.holder = m.fielder_by_pos["SS"]
	m.rng.seed = 5
	m._launch_throw(1)
	return Vector2(m.ball.vel.x, m.ball.vel.z).length()


func _check_throwing() -> void:
	m.state.bases = [-1, -1, -1]
	var plain := _throw([], [])
	var ss := (m.fielder_by_pos["SS"] as Fielder).character
	var to := m.throw_receiver.character
	var pair := [[ss.id, to.id]]
	_check(_throw(pair, []) > plain * 1.05, "throws to a friend are faster")
	_check(_throw([], pair) < plain * 0.95, "throws to an enemy are slower")
	var f := Relationships.throwing(ss, to)
	_check(f.scatter > 1.0 and f.error > 1.0, "throws to an enemy are wilder")
	Relationships.use({"friends": pair})
	f = Relationships.throwing(ss, to)
	_check(f.scatter < 1.0 and f.error < 1.0, "throws to a friend are straighter")
