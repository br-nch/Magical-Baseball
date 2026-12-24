class_name MainMenu
extends CanvasLayer
## The main menu, drawn over the CPU-vs-CPU game running in the park behind it.
## Entries come from GameModes.MENU; picking one emits `chosen(id)`.

signal chosen(id: String)

const LEFT := 110.0
const TOP := 352.0     # baseline of the first row
const ROW_H := 68.0
const REPEAT_DELAY := 0.38
const REPEAT_RATE := 0.11

var settings: Dictionary
var page := "main"
var sel := 0
var _sel_main := 0
var _view: View
var _pads: Array[PlayerInput] = [PlayerInput.new(0), PlayerInput.new(1)]
var _stick_dir := 0
var _stick_time := 0.0
var _t := 0.0


func _init(settings_: Dictionary) -> void:
	settings = settings_


func _ready() -> void:
	layer = 10
	_view = View.new()
	_view.menu = self
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	# a key held from the previous screen must not count as a fresh press
	for p in _pads:
		p.poll(null)


func open_page(p: String) -> void:
	if page == "main":
		_sel_main = sel
	page = p
	sel = _sel_main if p == "main" else 0
	_t = 0.0


func rows() -> Array:
	if page == "main":
		return GameModes.MENU
	return [
		{"id": "innings", "title": "Innings"},
		{"id": "park", "title": "Park"},
		{"id": "sound", "title": "Sound"},
		{"id": "crowd", "title": "Crowd"},
		{"id": "back", "title": "Back"},
	]


func value_text(id: String) -> String:
	match id:
		"innings":
			return str(settings.innings)
		"park":
			return GameModes.PARK_NAMES[settings.park]
		"sound", "crowd":
			return "Off" if int(settings[id]) == 0 else str(settings[id])
	return ""


## Whether left and right do anything on this row.
func has_choices(id: String) -> bool:
	return id in ["innings", "sound", "crowd"] or (id == "park" and GameModes.PARKS.size() > 1)


func _physics_process(dt: float) -> void:
	_t += dt
	var f0 := _pads[0].poll(null)
	var f1 := _pads[1].poll(null)
	var pressed := f0.pressed | f1.pressed
	var stick := f0.stick if f0.stick.length() > f1.stick.length() else f1.stick
	var dir := 0
	if absf(stick.y) > 0.55 and absf(stick.y) >= absf(stick.x):
		dir = -1 if stick.y > 0.0 else 1  # up moves up the list
	elif absf(stick.x) > 0.55:
		dir = 2 if stick.x > 0.0 else -2
	var fire := false
	if dir != _stick_dir:
		_stick_dir = dir
		_stick_time = 0.0
		fire = dir != 0
	elif dir != 0:
		_stick_time += dt
		if _stick_time > REPEAT_DELAY:
			_stick_time -= REPEAT_RATE
			fire = true
	if fire:
		if absi(dir) == 1:
			sel = wrapi(sel + dir, 0, rows().size())
		elif page == "options":
			_change(rows()[sel].id, signi(dir))
	if (pressed & (InputFrame.A | InputFrame.START)) != 0:
		_activate()
	elif (pressed & InputFrame.B) != 0 and page == "options":
		GameModes.save_settings(settings)
		open_page("main")
	_view.queue_redraw()


func _activate() -> void:
	var row: Dictionary = rows()[sel]
	match row.id:
		"options":
			open_page("options")
		"back":
			GameModes.save_settings(settings)
			open_page("main")
		"innings", "park", "sound", "crowd":
			_change(row.id, 1)
		_:
			chosen.emit(row.id)


func _change(id: String, step: int) -> void:
	match id:
		"innings":
			settings.innings = wrapi(int(settings.innings) + step, 1, 10)
		"park":
			var i := GameModes.PARKS.find(settings.park)
			settings.park = GameModes.PARKS[wrapi(i + step, 0, GameModes.PARKS.size())]
		"sound", "crowd":
			settings[id] = wrapi(int(settings[id]) + step, 0, Sfx.FULL_VOLUME + 1)
			Sfx.apply_volumes(settings)


class View extends Control:
	var menu: MainMenu

	func _draw() -> void:
		var x := MainMenu.LEFT
		MenuArt.arch(self, Vector2(x + 6, 128), "Magical", 62, MenuArt.PINK, 14, 20)
		MenuArt.arch(self, Vector2(x - 34, 226), "Baseball", 96, MenuArt.YELLOW, 24, 26)

		var rows := menu.rows()
		for i in rows.size():
			var row: Dictionary = rows[i]
			var on := i == menu.sel
			# rows drop in one after another
			var k := clampf((menu._t - i * 0.035) / 0.2, 0.0, 1.0)
			var pos := Vector2(x - 50.0 * pow(1.0 - k, 3.0), MainMenu.TOP + i * MainMenu.ROW_H)
			var size_ := 46 if on else 36
			var col := MenuArt.YELLOW if on else MenuArt.WHITE
			if on:
				MenuArt.ball(self, pos + Vector2(-42, -16), 19.0, menu._t * 2.5)
			MenuArt.word(self, pos, row.title, size_, col, MenuArt.BIG, 16)
			var value := menu.value_text(row.id)
			if value != "":
				var vx := x + 330.0
				if on and menu.has_choices(row.id):
					MenuArt.arrow(self, Vector2(vx - 34, pos.y - 15), -1, 11, MenuArt.WHITE)
					MenuArt.arrow(self, Vector2(vx + MenuArt.width(value, size_, MenuArt.BIG) + 34, pos.y - 15), 1, 11, MenuArt.WHITE)
				MenuArt.word(self, Vector2(vx, pos.y), value, size_, col, MenuArt.BIG, 16)
