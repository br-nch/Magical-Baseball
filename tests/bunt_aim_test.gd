extends SceneTree
## There is no contact circle on a bunt, so the bat has to show the aim. Checks,
## for every character, that the circle is hidden from the moment B goes down
## until it comes up (pitch after pitch), and that the bat's sweet spot is drawn
## where the bunt is aimed, all over the strike zone. Run:
##   godot --headless --fixed-fps 60 --path . -s tests/bunt_aim_test.gd

const CLOSE := 0.1   # metres; the smallest bunt reach is twice this

var m: MatchController
var fails := 0


class Pad extends InputSource:
	var buttons := 0

	func poll(_match) -> InputFrame:
		return finish(InputFrame.new(), buttons)


func _initialize() -> void:
	_run()


func _run() -> void:
	var ids: Array[StringName] = []
	for f in DirAccess.get_files_at("res://data/characters"):
		ids.append(StringName(f.trim_suffix(".remap").get_basename()))
	for half in 2:
		var bat := ids.slice(0, 9) if half == 0 else ids.slice(9, 18)
		var fld := ids.slice(9, 18) if half == 0 else ids.slice(0, 9)
		var pads: Array[InputSource] = [Pad.new(), Pad.new()]
		m = MatchController.new()
		m.setup(RosterFactory.team_from_ids("Away", "AWY", Color.RED, Color.WHITE, bat),
				RosterFactory.team_from_ids("Home", "HOM", Color.BLUE, Color.WHITE, fld), SandlotPark.new(), 99, pads)
		root.add_child(m)
		while m.phase != MatchController.Phase.PRE_PITCH:
			await physics_frame
		if half == 0:
			await _circle(pads[0], pads[1])
		pads[1].buttons = 0
		pads[0].buttons = InputFrame.B
		for i in 9:
			m.state.batter_idx[0] = i
			m._begin_pitch()
			await _bat_on_aim()
		m.queue_free()
		await process_frame
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _circle(batter: Pad, pitcher: Pad) -> void:
	await _ticks(3)
	_check("the circle shows before a swing", m.cursor_ring.is_visible_in_tree())
	batter.buttons = InputFrame.B
	await _ticks(2)
	_check("holding B hides it", m.bunting and not m.cursor_ring.is_visible_in_tree())
	batter.buttons = 0
	await _ticks(2)
	_check("pulling back brings it back", m.cursor_ring.is_visible_in_tree())
	batter.buttons = InputFrame.B
	await _ticks(2)
	# B held through several pitches, the bat kept up and away so they miss
	var seen := 0
	var flights := 0
	var was := m.phase
	for i in 60 * 30:
		if flights == 4:   # before three outs send the other side up
			break
		pitcher.buttons = InputFrame.A if m.phase == MatchController.Phase.PRE_PITCH and i % 40 < 5 else 0
		m.cursor = Vector2(1, 9)
		await physics_frame
		await process_frame
		if m.cursor_ring.is_visible_in_tree() or m.swing_charge_ring.is_visible_in_tree():
			seen += 1
		if m.phase != was and m.phase == MatchController.Phase.PITCH_FLIGHT:
			flights += 1
		was = m.phase
	_check("never seen in %d bunted pitches (%d frames)" % [flights, seen], flights >= 2 and seen == 0)


func _bat_on_aim() -> void:
	var worst := 0.0
	var lo := m.zone_min
	var hi := m.zone_max
	for y in [lo.y, (lo.y + hi.y) * 0.5, hi.y]:
		for x in [lo.x, 0.0, hi.x]:
			m.cursor = Vector2(x, y)
			await _ticks(45)
			await process_frame
			var bat := m.to_local(m.batter_anim.sweet_spot_world())
			worst = maxf(worst, Vector2(bat.x, bat.y).distance_to(m.cursor))
	_check("%s: bat within %.0f cm of the aim" % [m.batter_char().display_name, worst * 100.0], worst <= CLOSE)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1
