class_name PauseMenu
extends CanvasLayer
## Stops the game: resume, or quit to the main menu. Opened with START (or
## Esc) during a game, and by itself when a player's controller drops out.

signal resumed
signal quit_to_menu

const ROWS := ["RESUME", "QUIT TO MENU"]
const W := 420.0
const H := 270.0

var note := "":   # why the game paused itself ("" when a player asked)
	set(v):
		note = v
		if _view:
			_view.queue_redraw()
var sel := 0
var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _view: View
var _stick_dir := 0


func _init(note_ := "") -> void:
	note = note_


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = View.new()
	_view.menu = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	# the press that paused the game must not count here
	for p in _pads:
		p.poll(null)


func _physics_process(_dt: float) -> void:
	var f0 := _pads[0].poll(null)
	var f1 := _pads[1].poll(null)
	var pressed := f0.pressed | f1.pressed
	var y := f0.stick.y if absf(f0.stick.y) > absf(f1.stick.y) else f1.stick.y
	var dir := -signi(int(signf(y))) if absf(y) > 0.55 else 0
	if dir != _stick_dir:
		_stick_dir = dir
		if dir != 0:
			sel = wrapi(sel + dir, 0, ROWS.size())
			Sfx.ui(&"ui/move")
			_view.queue_redraw()
	if (pressed & (InputFrame.START | InputFrame.B)) != 0:
		resumed.emit()
	elif (pressed & InputFrame.A) != 0:
		if sel == 0:
			resumed.emit()
		else:
			Sfx.ui(&"ui/back")
			quit_to_menu.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		resumed.emit()


class View extends Control:
	var menu: PauseMenu

	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.45))
		var p := Vector2((S.x - PauseMenu.W) * 0.5, (S.y - PauseMenu.H) * 0.5)
		MenuStyle.slab(self, p, Vector2(PauseMenu.W, PauseMenu.H), MenuStyle.PANEL, 20)
		MenuStyle.slab(self, p + Vector2(0, PauseMenu.H - 6), Vector2(PauseMenu.W, 6), MenuStyle.GOLD, 0.5)
		var x := p.x + 44
		MenuStyle.text(self, Vector2(x, p.y + 56), "PAUSED", 34, MenuStyle.CHALK, MenuStyle.font(0.7, 3))
		if menu.note != "":
			MenuStyle.text(self, Vector2(x, p.y + 82), menu.note, 14, MenuStyle.GOLD, MenuStyle.font(0.2))
		for i in PauseMenu.ROWS.size():
			var at := Vector2(x, p.y + 98 + i * 54)
			var on := i == menu.sel
			MenuStyle.slab(self, at, Vector2(320, 44), MenuStyle.GOLD if on else MenuStyle.ROW)
			MenuStyle.text(self, at + Vector2(24, 30), PauseMenu.ROWS[i], 20, MenuStyle.INK if on else MenuStyle.CHALK, MenuStyle.font(0.55, 2))
		var bx := MenuStyle.button(self, Vector2(x + 11, p.y + PauseMenu.H - 32), "A", "SELECT")
		MenuStyle.button(self, Vector2(bx + 11, p.y + PauseMenu.H - 32), "B", "RESUME")
