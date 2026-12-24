class_name Tutorial
extends CanvasLayer
## Tutorial: one card with every control, over the game running in the park.
## A starts a practice game against the CPU, B goes back to the menu.

signal play
signal back

const SECTIONS := [
	["PITCHING", [
		["STICK", "Before: walk the mound, stand tall (high) or crouch (low)"],
		["A", "Tap for a control pitch"],
		["A", "Hold, let go when the ring is smallest: fastball"],
		["B", "Tap: changeup. Hold, let go on smallest ring: nastier one"],
		["Y", "Special pitch (uses a star)"],
		["STICK", "After the release: bend the pitch"]]],
	["BATTING", [
		["STICK", "Put the dot (sweet spot) on the ball. Dashed circle = can hit"],
		["A", "Once it's thrown: swing. Early pulls, late goes opposite"],
		["A", "Hold before the throw, let go to swing: power swing"],
		["B", "Hold to bunt"],
		["Y", "Arm a star swing (three a game)"]]],
	["FIELDING", [
		["STICK", "Run"],
		["LT", "Dive the way you're running"],
		["RT", "Jump"],
		["B", "Throw to first"],
		["Y", "Throw to second"],
		["X", "Throw to third"],
		["A", "Throw home"]]],
	["RUNNING", [
		["X", "All runners go. Hold: they keep going base to base"],
		["B", "All runners back"]]],
	["ANY TIME", [
		["START", "Pause, or quit to the menu"],
		["RB", "Power"],
		["F1", "Stat Lab"]]],
]

var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _view: Control


func _ready() -> void:
	layer = 10
	_view = View.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	for p in _pads:
		p.poll(null)


func _physics_process(_dt: float) -> void:
	var pressed := _pads[0].poll(null).pressed | _pads[1].poll(null).pressed
	if (pressed & (InputFrame.A | InputFrame.START)) != 0:
		play.emit()
	elif (pressed & InputFrame.B) != 0:
		Sfx.ui(&"ui/back")
		back.emit()


class View extends Control:
	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.35))
		var w := 1040.0
		var h := 650.0
		var p := Vector2((S.x - w) * 0.5, (S.y - h) * 0.5)
		MenuStyle.slab(self, p, Vector2(w, h), MenuStyle.PANEL, 24)
		MenuStyle.slab(self, p + Vector2(0, h - 6), Vector2(w, 6), MenuStyle.GOLD, 0.3)
		var x0 := p.x + 52
		MenuStyle.text(self, Vector2(x0, p.y + 46), "TUTORIAL", 14, MenuStyle.GOLD, MenuStyle.font(0.35, 4))
		MenuStyle.text(self, Vector2(x0, p.y + 92), "CONTROLS", 40, MenuStyle.CHALK, MenuStyle.font(0.7, 2))
		# two columns: pitching + batting left, the rest right
		var cols := [[0, 1], [2, 3, 4]]
		for c in 2:
			var x := x0 + c * 500.0
			var y := p.y + 140.0
			for si in cols[c]:
				var sec: Array = Tutorial.SECTIONS[si]
				MenuStyle.text(self, Vector2(x, y), sec[0], 13, MenuStyle.GOLD, MenuStyle.font(0.35, 4))
				y += 26.0
				for row in sec[1]:
					_key(Vector2(x, y), row[0])
					MenuStyle.text(self, Vector2(x + 70, y + 5), row[1], 15, MenuStyle.CHALK, MenuStyle.font(0.1))
					y += 27.0
				y += 14.0
		MenuStyle.text(self, Vector2(x0, p.y + h - 70), "Keyboard: P1 = WASD + J K U I O, E dive, Space jump, Enter.   P2 = arrows + numpad 1 2 4 5 6, 7 dive, 0 jump, numpad Enter.", 14, MenuStyle.DIM, MenuStyle.font(0.1))
		var bx := MenuStyle.button(self, Vector2(x0 + 11, p.y + h - 34), "A", "PRACTICE GAME")
		MenuStyle.button(self, Vector2(bx + 11, p.y + h - 34), "B", "MAIN MENU")

	## Key glyph in a fixed 60 px column, centred.
	func _key(pos: Vector2, k: String) -> void:
		var f := MenuStyle.font(0.5)
		var tw := MenuStyle.text_width(k, 13, f)
		if k.length() == 1:
			MenuStyle.button(self, pos + Vector2(26, 0), k, "")
		else:
			var bw := tw + 14
			var bx := pos.x + 26 - bw * 0.5
			MenuStyle.slab(self, Vector2(bx, pos.y - 11), Vector2(bw, 22), MenuStyle.CHALK, 5)
			draw_string(f, Vector2(bx + 9, pos.y + 5), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MenuStyle.INK)
