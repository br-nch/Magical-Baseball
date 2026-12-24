class_name Tutorial
extends CanvasLayer
## How to Play: one card with every button, over the game running in the park.
## A starts a practice game against the CPU, B goes back to the menu.

signal play
signal back

## The four boxes: title, Hud.CONTROLS role, rows the in-game strip leaves
## out, and the one thing you wouldn't guess. Buttons come from Hud.CONTROLS,
## so a new binding there shows up here by itself.
const SECTIONS := [
	["Batting", "batting", [["S", "Aim"]], "Charge before the throw, let go to swing."],
	["Pitching", "pitching", [], "Let go when the ring is smallest. Then steer!"],
	["Fielding", "fielding", [], ""],
	["Running", "running", [], ""],
]
## Keyboard stand-ins, shown for a player with no controller (see PlayerInput).
const KEYS := [
	[["S", "WASD"], ["A", "J"], ["B", "K"], ["X", "U"], ["Y", "I"], ["RB", "O"], ["LT", "E"], ["RT", "Space"], ["START", "Enter"]],
	[["S", "Arrows"], ["A", "Num 1"], ["B", "Num 2"], ["X", "Num 4"], ["Y", "Num 5"], ["RB", "Num 6"], ["LT", "Num 7"], ["RT", "Num 0"], ["START", "Num Enter"]],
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
	const BOX := Vector2(560, 220)
	const GAP := 20.0

	func _init() -> void:
		material = MenuArt.felt()

	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(MenuArt.INK, 0.6))
		var o := Vector2((S.x - BOX.x * 2 - GAP) * 0.5, 92)
		MenuArt.word(self, Vector2(o.x + 6, 66), "How to Play", 44, MenuArt.CREAM, MenuArt.VARSITY, 14, MenuArt.MAROON)
		for i in Tutorial.SECTIONS.size():
			_box(i, o + Vector2((i % 2) * (BOX.x + GAP), (i / 2) * (BOX.y + GAP)))
		var y := o.y + BOX.y * 2 + GAP + 38
		for p in 2:
			if PlayerInput.seats[p] == -1:
				_keys(p, Vector2(o.x + 6, y))
				y += 34
		var x := MenuArt.hint(self, Vector2(o.x + 6, S.y - 28), "A", "Practice", 24, 1.4)
		x = MenuArt.hint(self, Vector2(x, S.y - 28), "B", "Back", 24, 1.4)
		MenuArt.hint(self, Vector2(x, S.y - 28), "START", "Pause", 24, 1.2)

	## One role: its buttons in three columns, and the tip under them.
	func _box(which: int, at: Vector2) -> void:
		var sec: Array = Tutorial.SECTIONS[which]
		MenuArt.banner(self, Rect2(at, BOX), MenuArt.FELTS[which])
		MenuArt.word(self, at + Vector2(40, 46), sec[0], 26, MenuArt.CREAM, MenuArt.VARSITY)
		var items: Array = sec[2] + Hud.CONTROLS[sec[1]]
		for i in items.size():
			var p := at + Vector2(40 + (i % 3) * 168, 84 + (i / 3) * 46)
			MenuArt.hint(self, p, items[i][0], items[i][1], 22, 1.4)
		if sec[3] != "":
			MenuArt.word(self, at + Vector2(40, BOX.y - 24), sec[3], 19, MenuArt.CREAM)

	func _keys(p: int, at: Vector2) -> void:
		MenuArt.word(self, at + Vector2(0, 7), "P%d" % (p + 1), 20, MenuArt.GOLD)
		var x := at.x + 44
		for k in Tutorial.KEYS[p]:
			x = MenuArt.hint(self, Vector2(x, at.y), k[0], k[1], 18, 1.0)
