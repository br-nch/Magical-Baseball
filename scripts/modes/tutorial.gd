class_name Tutorial
extends Node
## Tutorial mode: a real game in the park, run one lesson at a time. Player 1
## is the away side; the CPU plays the other side gently. Each lesson sets who
## bats, shows a card, then waits until its goals are met. START skips a lesson.

signal finished

const LESSONS := [
	{"group": "PITCHING", "title": "THE STRIKE ZONE", "bats": false, "bot": "take",
		"body": "Move the stick to place your aim. It moves up and down as well as side to side. Tap A to throw a control pitch to that spot.",
		"goals": [{"id": "high", "label": "Strike, top of the zone", "need": 1},
			{"id": "low", "label": "Strike, bottom of the zone", "need": 1},
			{"id": "corner", "label": "Strike on a corner", "need": 1}]},
	{"group": "PITCHING", "title": "THE FASTBALL", "bats": false, "bot": "take",
		"body": "Hold A. A ring closes in on your aim. Let go when it is smallest and it turns gold. Early or late, the pitch is barely faster than a control pitch, and a good one tires your pitcher twice as fast.",
		"goals": [{"id": "perfect", "label": "Perfect fastball", "need": 1}]},
	{"group": "PITCHING", "title": "BENDING A PITCH", "bats": false, "bot": "take",
		"body": "Once the ball leaves the hand, push the stick to bend it. Control pitches bend the most. A perfect fastball hardly bends at all.",
		"goals": [{"id": "bent", "label": "Pitches bent", "need": 2}]},
	{"group": "BATTING", "title": "TIMING", "bats": true, "bot": "soft",
		"body": "The ring is where you swing. Put it on the ball and press A as it reaches the plate. Early pulls the ball, late sends it the other way. Ring above the ball hits it on the ground, below it lifts it.",
		"goals": [{"id": "inplay", "label": "Balls in play", "need": 2}]},
	{"group": "BATTING", "title": "THE BUNT", "bats": true, "bot": "soft",
		"body": "Hold B before the pitch arrives and keep the ring on the ball. Don't swing. The ball dies in front of the plate.",
		"goals": [{"id": "bunt", "label": "Bunt in play", "need": 1}]},
	{"group": "BATTING", "title": "STAR SWING", "bats": true, "bot": "soft",
		"body": "Press Y to arm a star swing, then swing as normal. Each team gets three a game and they don't come back. Here they are free.",
		"goals": [{"id": "star", "label": "Star swing in play", "need": 1}]},
	{"group": "FIELDING", "title": "FIELDING", "bats": false, "bot": "hit",
		"body": "Pitch as before. Once the ball is hit you control the ringed fielder. Run with the stick. A plus a direction throws: right to first, up to second, left to third, down to home. A alone throws ahead of the lead runner.",
		"goals": [{"id": "out", "label": "Outs", "need": 2}]},
]

var m: MatchController
var bot: BotInput
var idx := -1
var counts := {}
var card_up := false
var lesson_done := false
var _pad := PlayerInput.new(0)
var _layer: CanvasLayer
var _view: TutorialView
var _card_time := 0.0
## Soak tests (--autoplay): cards close themselves after this many seconds.
var auto_begin := -1.0


func begin(match_node: MatchController, bot_input: BotInput, start_at := 0) -> void:
	m = match_node
	bot = bot_input
	m.scripted = true
	m.hud.minimal = true
	m.pitch_thrown.connect(_on_pitch_thrown)
	m.pitch_arrived.connect(_on_pitch_arrived)
	m.ball_in_play.connect(_on_ball_in_play)
	m.out_recorded.connect(_on_out)
	m.play_ended.connect(_on_play_ended)
	_layer = CanvasLayer.new()
	_layer.layer = 9
	add_child(_layer)
	_view = TutorialView.new()
	_view.tut = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_view)
	_pad.poll(null)
	_show_lesson(clampi(start_at, 0, LESSONS.size()))


func lesson() -> Dictionary:
	return LESSONS[idx] if idx < LESSONS.size() else {}


func _show_lesson(i: int) -> void:
	idx = i
	counts.clear()
	lesson_done = false
	card_up = true
	_card_time = 0.0
	if m.log_events:
		print("TUTORIAL lesson %d" % (idx + 1))
	if idx < LESSONS.size():
		var l := lesson()
		bot.tutor = l.bot
		m.restage(l.bats)
	m.hold = true
	_view.queue_redraw()


func _physics_process(dt: float) -> void:
	if m == null:
		return
	var f := _pad.poll(null)
	if card_up:
		_card_time += dt
		if (f.pressed & (InputFrame.A | InputFrame.START)) != 0 or (auto_begin >= 0.0 and _card_time > auto_begin):
			dismiss_card()
	elif (f.pressed & InputFrame.START) != 0:
		_show_lesson(idx + 1)
	_view.queue_redraw()


func dismiss_card() -> void:
	card_up = false
	if idx >= LESSONS.size():
		finished.emit()
		return
	m.hold = false


func _bump(id: String) -> void:
	if card_up or lesson_done:
		return
	for g in lesson().goals:
		if g.id == id and counts.get(id, 0) < g.need:
			counts[id] = counts.get(id, 0) + 1
	for g in lesson().goals:
		if counts.get(g.id, 0) < g.need:
			return
	lesson_done = true
	m.hud.flash("LESSON COMPLETE", MenuStyle.GOLD, 1.4)


func _on_pitch_thrown(kind: String, quality: float) -> void:
	if kind == "fastball" and quality >= 1.0:
		_bump("perfect")


func _on_pitch_arrived(spot: Vector2, strike: bool, bend: float) -> void:
	if m.state.batting_team() == 0:
		return
	if bend >= 0.2:
		_bump("bent")
	if not strike:
		return
	var h := m.zone_max.y - m.zone_min.y
	if spot.y >= m.zone_min.y + h * 0.62:
		_bump("high")
	if spot.y <= m.zone_min.y + h * 0.38:
		_bump("low")
	if absf(spot.x) >= m.zone_max.x * 0.5:
		_bump("corner")


func _on_ball_in_play(bunt: bool, star: bool) -> void:
	if m.state.batting_team() != 0:
		return
	if bunt:
		_bump("bunt")
	else:
		_bump("inplay")
	if star:
		_bump("star")


func _on_out(_msg: String) -> void:
	if m.state.batting_team() == 1:
		_bump("out")


func _on_play_ended() -> void:
	if lesson_done:
		_show_lesson(idx + 1)
		return
	var st := m.state
	st.stars[0] = 3
	# keep the count going through balls and strikes; start clean after anything else
	if st.outs > 0 or st.bases != [-1, -1, -1]:
		m.restage(lesson().bats)
	else:
		m.next_pitch()


class TutorialView extends Control:
	var tut: Tutorial

	func _draw() -> void:
		if tut.card_up:
			_card()
		elif tut.idx < Tutorial.LESSONS.size():
			_strip()

	func _goal_rows(origin: Vector2, size_: int) -> float:
		var y := origin.y
		for g in tut.lesson().goals:
			var n: int = tut.counts.get(g.id, 0)
			MenuStyle.pip(self, Vector2(origin.x + 8, y - 6), 7.0, n >= g.need)
			var label: String = g.label
			if g.need > 1:
				label += "   %d / %d" % [n, g.need]
			MenuStyle.text(self, Vector2(origin.x + 26, y), label, size_, MenuStyle.CHALK, MenuStyle.font(0.2))
			y += size_ + 12
		return y

	func _card() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.35))
		var w := 640.0
		var final := tut.idx >= Tutorial.LESSONS.size()
		var body: String = "That is everything the league requires. The rest is practice." if final else tut.lesson().body
		var body_h := MenuStyle.font().get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, w - 96, 18).y
		var goals: int = 0 if final else tut.lesson().goals.size()
		var h := 140.0 + body_h + (42.0 + goals * 29.0 if goals > 0 else 0.0) + 84.0
		var p := Vector2((S.x - w) * 0.5, (S.y - h) * 0.5 - 20)
		MenuStyle.slab(self, p, Vector2(w, h), MenuStyle.PANEL, 24)
		MenuStyle.slab(self, p + Vector2(0, h - 6), Vector2(w, 6), MenuStyle.GOLD, 0.4)
		var x := p.x + 48
		var y := p.y + 48
		var head := "TUTORIAL" if final else "LESSON %d OF %d     %s" % [tut.idx + 1, Tutorial.LESSONS.size(), tut.lesson().group]
		var title: String = "COURSE COMPLETE" if final else tut.lesson().title
		MenuStyle.text(self, Vector2(x, y), head, 14, MenuStyle.GOLD, MenuStyle.font(0.35, 4))
		MenuStyle.text(self, Vector2(x, y + 50), title, 40, MenuStyle.CHALK, MenuStyle.font(0.7, 2))
		MenuStyle.para(self, Vector2(x, y + 92), body, 18, MenuStyle.DIM, w - 96)
		if goals > 0:
			var gy := y + 92 + body_h + 24
			MenuStyle.text(self, Vector2(x, gy), "TO PASS", 13, MenuStyle.MUTED, MenuStyle.font(0.35, 4))
			_goal_rows(Vector2(x, gy + 28), 17)
		var by := p.y + h - 40
		if final:
			MenuStyle.button(self, Vector2(x + 11, by), "A", "MAIN MENU")
		else:
			var bx := MenuStyle.button(self, Vector2(x + 11, by), "A", "BEGIN")
			MenuStyle.button(self, Vector2(bx + 11, by), "START", "SKIP LESSON", MenuStyle.DIM)

	func _strip() -> void:
		var S := size
		var l := tut.lesson()
		var w := 420.0
		var h: float = 40.0 + l.goals.size() * 29.0
		var p := Vector2((S.x - w) * 0.5, 14)
		MenuStyle.slab(self, p, Vector2(w, h), MenuStyle.PANEL, 12)
		MenuStyle.slab(self, p, Vector2(6, h), MenuStyle.GOLD, 12)
		MenuStyle.text(self, p + Vector2(28, 26), "%d / %d   %s" % [tut.idx + 1, Tutorial.LESSONS.size(), l.title], 15, MenuStyle.GOLD, MenuStyle.font(0.4, 3))
		MenuStyle.text(self, p + Vector2(w - 120, 26), "START: SKIP", 12, MenuStyle.MUTED, MenuStyle.font(0.3, 2))
		_goal_rows(p + Vector2(26, 56), 15)
