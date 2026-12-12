class_name Hud
extends CanvasLayer
## On-screen scoreboard, count, base diamond, big messages and control hints.

var score_label: Label
var count_label: Label
var matchup_label: Label
var center_label: Label
var sub_label: Label
var hint_labels: Array[Label] = []
var diamond: BaseDiamond
var charge_bar: ProgressBar
var batter_card: StatCard
var pitcher_card: StatCard
var _msg_time := 0.0
## Tutorial: no scoreboard or stat cards, just the count, bases and hints.
var minimal := false:
	set(v):
		minimal = v
		if score_label:
			score_label.visible = not v
			matchup_label.visible = not v
			batter_card.visible = false
			pitcher_card.visible = false


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	score_label = _label(root, 26, Vector2(20, 14))
	matchup_label = _label(root, 18, Vector2(20, 84))

	count_label = _label(root, 22, Vector2.ZERO)
	_place(count_label, 1, 0, 1, 0, -330, 118, -20, 150)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	diamond = BaseDiamond.new()
	root.add_child(diamond)
	_place(diamond, 1, 0, 1, 0, -130, 10, -20, 110)

	center_label = _label(root, 56, Vector2.ZERO)
	_place(center_label, 0, 0, 1, 0, 0, 160, 0, 240)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	sub_label = _label(root, 24, Vector2.ZERO)
	_place(sub_label, 0, 0, 1, 0, 0, 236, 0, 276)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	charge_bar = ProgressBar.new()
	charge_bar.max_value = 1.0
	charge_bar.show_percentage = false
	charge_bar.visible = false
	root.add_child(charge_bar)
	_place(charge_bar, 0.5, 1, 0.5, 1, -120, -140, 120, -120)

	batter_card = StatCard.new()
	root.add_child(batter_card)
	_place(batter_card, 0, 0, 0, 0, 20, 150, 250, 256)
	pitcher_card = StatCard.new()
	root.add_child(pitcher_card)
	_place(pitcher_card, 1, 0, 1, 0, -250, 160, -20, 266)

	for i in 2:
		var l := _label(root, 16, Vector2.ZERO)
		if i == 0:
			_place(l, 0, 1, 0.5, 1, 20, -110, -10, -12)
		else:
			_place(l, 0.5, 1, 1, 1, 10, -110, -20, -12)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint_labels.append(l)


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = o_r
	c.offset_bottom = ob

func _label(parent: Control, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func flash(text: String, color := Color.WHITE, duration := 1.4) -> void:
	center_label.text = text
	center_label.add_theme_color_override("font_color", color)
	center_label.modulate.a = 1.0
	_msg_time = duration


func _process(dt: float) -> void:
	if _msg_time > 0.0:
		_msg_time -= dt
		center_label.modulate.a = clampf(_msg_time / 0.3, 0.0, 1.0)


class BaseDiamond extends Control:
	var occupied := [false, false, false]

	func set_bases(b: Array) -> void:
		for i in 3:
			occupied[i] = b[i]
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := 16.0
		var spots := [c + Vector2(34, 0), c + Vector2(0, -34), c + Vector2(-34, 0)]
		for i in 3:
			var p: Vector2 = spots[i]
			var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			draw_colored_polygon(pts, Color(1.0, 0.85, 0.2) if occupied[i] else Color(0.15, 0.15, 0.15, 0.7))
			pts.append(pts[0])
			draw_polyline(pts, Color.WHITE, 2.0)
