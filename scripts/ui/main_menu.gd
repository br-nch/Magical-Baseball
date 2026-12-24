class_name MainMenu
extends CanvasLayer
## The main menu, drawn over the CPU-vs-CPU game running in the park behind it.
## Entries come from GameModes.MENU; picking one emits `chosen(id)`.

signal chosen(id: String)

const LEFT := 70.0
const TOP := 330.0     # middle of the first pennant
const ROW_H := 77.0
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
			Sfx.ui(&"ui/move")
		elif page == "options":
			_change(rows()[sel].id, signi(dir))
	if (pressed & (InputFrame.A | InputFrame.START)) != 0:
		_activate()
	elif (pressed & InputFrame.B) != 0 and page == "options":
		Sfx.ui(&"ui/back")
		GameModes.save_settings(settings)
		open_page("main")
	_view.queue_redraw()


func _activate() -> void:
	var row: Dictionary = rows()[sel]
	match row.id:
		"options":
			Sfx.ui(&"ui/select")
			open_page("options")
		"back":
			Sfx.ui(&"ui/back")
			GameModes.save_settings(settings)
			open_page("main")
		"innings", "park", "sound", "crowd":
			_change(row.id, 1)
		_:
			Sfx.ui(&"ui/select")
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
	if has_choices(id):
		Sfx.ui(&"ui/change")   # after the volume, so you hear the new one


class View extends Control:
	var menu: MainMenu

	func _init() -> void:
		material = MenuArt.felt()

	func _draw() -> void:
		MenuArt.jersey(self, Vector2(48, 216), "Baseball", 128, "MAGICAL")
		var rows := menu.rows()
		for i in rows.size():
			var id: String = rows[i].id
			var on := i == menu.sel
			# rows swing in one after another
			var k := pow(1.0 - clampf((menu._t - i * 0.035) / 0.2, 0.0, 1.0), 3.0)
			var pos := Vector2(MainMenu.LEFT + (28.0 if on else 0.0) - 60.0 * k, MainMenu.TOP + i * MainMenu.ROW_H)
			var value := menu.value_text(id)
			var length := (430.0 if on else 380.0) + (240.0 if menu.page == "options" else 0.0)
			MenuArt.pennant(self, pos, length, rows[i].title, MenuArt.FELTS[i % MenuArt.FELTS.size()],
				MenuArt.TILTS[i % MenuArt.TILTS.size()], on, menu._t, value, 226.0, menu.has_choices(id))
