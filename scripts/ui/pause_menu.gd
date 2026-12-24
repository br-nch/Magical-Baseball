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

	func _init() -> void:
		material = MenuArt.felt()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(MenuArt.INK, 0.55))
		var mid := size * 0.5
		var tw := MenuArt.width("Paused", 110, MenuArt.SCRIPT)
		MenuArt.jersey(self, Vector2(mid.x - tw * 0.5, mid.y - 70), "Paused", 110)
		if menu.note != "":
			var nw := MenuArt.width(menu.note, 24)
			MenuArt.word(self, Vector2(mid.x - nw * 0.5, mid.y + 16), menu.note, 24, MenuArt.CREAM, MenuArt.SMALL, 6)
		for i in PauseMenu.ROWS.size():
			var on := i == menu.sel
			MenuArt.pennant(self, Vector2(mid.x - (160 if on else 180), mid.y + 74 + i * 80), 380 if on else 340,
				PauseMenu.ROWS[i], MenuArt.FELTS[i], MenuArt.TILTS[i], on)
