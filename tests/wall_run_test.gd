extends SceneTree
## Checks fielders can run along the outfield fence: being held off the wall
## must not push them sideways. Covers an ordinary fielder and Sonnet, who
## starts so slowly from a standstill that any sideways push pins him.
##   godot --headless -s tests/wall_run_test.gd

const DT := 1.0 / 60.0
var fails := 0


func check(what: String, ok: bool, info = "") -> void:
	print("%s %s %s" % ["ok  " if ok else "FAIL", what, info])
	if not ok:
		fails += 1


func _initialize() -> void:
	var park := SandlotPark.new()
	park._load_data()
	var team := RosterFactory.team_from_ids("Home", "HOM", Color.GREEN, Color.WHITE,
			RosterFactory.random_ids(RandomNumberGenerator.new(), 9, []))
	for id in [&"seamus", &"sonnet"]:
		var f := Fielder.new()
		root.add_child(f)
		if id == &"sonnet":
			f.power = RidiculousSpeed.new()
		f.setup(CharacterDB.get_character(id), "LF", Vector3(0, 0, -40), team)
		for i in park.fence_poly.size() - 1:
			var a := park.fence_poly[i]
			var b := park.fence_poly[i + 1]
			for flip in [false, true]:
				_run(park, f, id, i, b if flip else a, a if flip else b)
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


## From a quarter of the way along a stretch of fence to three quarters.
func _run(park: Stage, f: Fielder, id: StringName, i: int, a: Vector2, b: Vector2) -> void:
	var from := a.lerp(b, 0.25)
	var to := a.lerp(b, 0.75)
	f.reset_position()
	f.position = Vector3(from.x, 0, from.y)
	for n in 30:
		f.position = park.clamp_in_play(f.position)
	var drift := Vector2(f.position.x, f.position.z).distance_to(from)
	check("%s stands still against fence %d" % [id, i], drift < 0.65, "%.2f m" % drift)
	var need := from.distance_to(to) / f.speed_toward(Vector3(to.x - from.x, 0, to.y - from.y)) + 1.5
	var t := 0.0
	while t < need and Vector2(f.position.x, f.position.z).distance_to(to) > 1.0:
		f.move_dir(Vector3(to.x - f.position.x, 0, to.y - f.position.z).normalized() * 0.95, DT)
		f.position = park.clamp_in_play(f.position)
		t += DT
	check("%s runs along fence %d" % [id, i], t < need, "%.2f s" % t)
