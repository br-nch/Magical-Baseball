extends SceneTree
## Headless checks for the strike zone, pitch aiming at raised zones and the
## swing's grace windows, for every character.
## godot --headless --fixed-fps 60 -s tests/zone_test.gd

var m: MatchController
var fails := 0
var ran := false


func _initialize() -> void:
	var away := RosterFactory.generic_team("Away", "AWY", Color.RED, Color.WHITE, 11)
	var home := RosterFactory.generic_team("Home", "HOM", Color.GREEN, Color.WHITE, 22)
	m = MatchController.new()
	var sources: Array[InputSource] = [InputSource.new(), InputSource.new()]
	m.setup(away, home, SandlotPark.new(), 3, sources)
	root.add_child(m)


func _check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func _process(_dt: float) -> bool:
	if ran:
		return true
	ran = true
	m._begin_pitch()
	var plain := ModelDB.strike_zone("", 1.0)
	var normal := (plain.x + plain.y) * 0.5
	for c in CharacterDB.all():
		var z := c.strike_zone()
		var grow := (z.y - z.x) * MatchController.ZONE_HEIGHT_GROW * 0.5
		m.zone_min.y = z.x - grow
		m.zone_max.y = z.y + grow
		var mid := m.zone_center().y
		var d := m.default_pitch_height()
		var raised := mid > normal + 0.0001
		_check("%s default height" % c.id, (d > normal and d < mid) if raised else is_equal_approx(d, mid), "zone %.2f-%.2f default %.2f" % [m.zone_min.y, m.zone_max.y, d])
		_check("%s full stick reaches the whole zone" % c.id, m.pitch_height_at(-MatchController.MOUND_BACK) >= m.zone_max.y - 0.001 and m.pitch_height_at(MatchController.MOUND_FWD) <= m.zone_min.y + 0.001)
		for y in [m.zone_min.y, mid, m.zone_max.y]:
			_check("%s aim round trip" % c.id, absf(m.pitch_height_at(m.mound_off_for_height(y)) - y) < 0.001)
	var w := ModelDB.GAME_PLATE_WIDTH * 0.5
	var y := m.zone_center().y
	_check("a sliver off the plate is a strike", m.in_zone(Vector2(w + 0.03, y)))
	_check("clearly off the plate is a ball", not m.in_zone(Vector2(w + 0.06, y)))
	for kind in ["fastball", "control", "changeup"]:
		m.pitch = PitchTypes.make(kind, m.pitcher().character, 0, 1.0)
		m._set_phase(MatchController.Phase.PITCH_FLIGHT)
		for at in [0.05, m._late_charge_until() + 0.02]:
			m.swing_time = -1.0
			m.charging = false
			m.pitch_t = at
			var f := InputFrame.new()
			f.held = InputFrame.A
			f.pressed = InputFrame.A
			m._batter_controls(1.0 / 60.0, f, true)
			var early: bool = at < 0.06
			_check("%s: A at %.2f s is a %s swing" % [kind, at, "power" if early else "contact"], m.charging == early and (m.swing_time >= 0.0) != early)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
	return true
