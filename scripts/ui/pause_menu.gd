class_name PauseMenu
extends CanvasLayer
## Stops the game: resume, or quit to the main menu. Opened with START (or
## Esc) during a game, and by itself when a player's controller drops out.

signal resumed
signal quit_to_menu

const ROWS := ["Resume", "Quit"]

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
			_view.queue_redraw()
	if (pressed & (InputFrame.START | InputFrame.B)) != 0:
		resumed.emit()
	elif (pressed & InputFrame.A) != 0:
		if sel == 0:
			resumed.emit()
		else:
			quit_to_menu.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		resumed.emit()


class View extends Control:
	var menu: PauseMenu

	func _draw() -> void:
		var S := size
		draw_rect(Rect2(Vector2.ZERO, S), Color(MenuArt.INK, 0.55))
		var mid := S * 0.5
		var tw := MenuArt.width("Paused", 84, MenuArt.BIG)
		MenuArt.arch(self, Vector2(mid.x - tw * 0.5, mid.y - 70), "Paused", 84, MenuArt.PINK, 16, 24)
		if menu.note != "":
			var nw := MenuArt.width(menu.note, 24)
			MenuArt.word(self, Vector2(mid.x - nw * 0.5, mid.y - 18), menu.note, 24, MenuArt.WHITE, MenuArt.SMALL, 10)
		for i in PauseMenu.ROWS.size():
			var on := i == menu.sel
			var fs := 46 if on else 36
			var w := MenuArt.width(PauseMenu.ROWS[i], fs, MenuArt.BIG)
			var at := Vector2(mid.x - w * 0.5, mid.y + 56 + i * 68)
			if on:
				MenuArt.ball(self, at + Vector2(-42, -16), 19.0)
			MenuArt.word(self, at, PauseMenu.ROWS[i], fs, MenuArt.YELLOW if on else MenuArt.WHITE, MenuArt.BIG, 16)
