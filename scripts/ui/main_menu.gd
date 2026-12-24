class_name MainMenu
extends CanvasLayer
## The main menu, drawn over the CPU-vs-CPU game running in the park behind it.
## Entries come from GameModes.MENU; picking one emits `chosen(id)`.

signal chosen(id: String)

const ROW_H := 46.0
const ROW_GAP := 12.0
const ROW_W := 360.0
const LEFT := 64.0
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
var _deny_t := 0.0
var _attendance := 0


func _init(settings_: Dictionary) -> void:
	settings = settings_


func _ready() -> void:
	layer = 10
	_attendance = randi_range(9, 31)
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
		{"id": "innings", "title": "INNINGS", "enabled": true, "blurb": "How long a game lasts. Extra innings if it's tied."},
		{"id": "park", "title": "PARK", "enabled": true, "blurb": "Where the game is played."},
		{"id": "sound", "title": "SOUND", "enabled": true, "blurb": "How loud everything is."},
		{"id": "crowd", "title": "CROWD", "enabled": true, "blurb": "How loud the crowd is."},
		{"id": "back", "title": "BACK", "enabled": true, "blurb": ""},
	]


func value_text(id: String) -> String:
	match id:
		"innings":
			return str(settings.innings)
		"park":
			return GameModes.PARK_NAMES[settings.park]
		"sound", "crowd":
			return "OFF" if int(settings[id]) == 0 else str(settings[id])
	return ""


func _physics_process(dt: float) -> void:
	_t += dt
	_deny_t = maxf(0.0, _deny_t - dt)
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
	if not row.enabled:
		_deny_t = 0.5
		Sfx.ui(&"ui/deny")
		return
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
	Sfx.ui(&"ui/change")   # after the volume, so you hear the new one


class View extends Control:
	var menu: MainMenu

	func _draw() -> void:
		var S := size
		var t := menu._t
		var ease := func(delay: float) -> float: return 1.0 - pow(1.0 - clampf((t - delay) / 0.28, 0.0, 1.0), 3.0)
		# dim the park, then the angled panel down the left with its gold edge
		draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.18))
		var pw := 540.0
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(pw, 0), Vector2(pw - 110, S.y), Vector2(0, S.y)]), MenuStyle.PANEL)
		draw_colored_polygon(PackedVector2Array([Vector2(pw, 0), Vector2(pw + 9, 0), Vector2(pw - 101, S.y), Vector2(pw - 110, S.y)]), MenuStyle.GOLD)

		# masthead
		var x := MainMenu.LEFT
		MenuStyle.text(self, Vector2(x + 2, 96), "MAGICAL", 30, MenuStyle.GOLD, MenuStyle.font(0.35, 9))
		MenuStyle.text(self, Vector2(x, 160), "BASEBALL", 68, MenuStyle.CHALK, MenuStyle.font(0.7, 3))
		MenuStyle.slab(self, Vector2(x, 176), Vector2(250, 7), MenuStyle.GOLD, 7)
		MenuStyle.slab(self, Vector2(x + 262, 176), Vector2(60, 7), MenuStyle.MUTED, 7)

		# section label
		var y := 236.0
		var section := "MAIN MENU" if menu.page == "main" else "OPTIONS"
		MenuStyle.text(self, Vector2(x, y), section, 14, MenuStyle.DIM, MenuStyle.font(0.3, 4))
		y += 16.0

		var rows := menu.rows()
		for i in rows.size():
			var row: Dictionary = rows[i]
			var k: float = ease.call(i * 0.035)
			var on := i == menu.sel
			var rx := x - 40.0 * (1.0 - k) + (14.0 if on else 0.0)
			var pos := Vector2(rx, y)
			var col := MenuStyle.CHALK if row.enabled else MenuStyle.MUTED
			if on and row.enabled:
				MenuStyle.slab(self, pos, Vector2(MainMenu.ROW_W, MainMenu.ROW_H), Color(MenuStyle.GOLD, k))
				col = MenuStyle.INK
			elif on:
				MenuStyle.slab(self, pos, Vector2(MainMenu.ROW_W, MainMenu.ROW_H), Color(1, 1, 1, 0.14 * k))
			else:
				MenuStyle.slab(self, pos, Vector2(MainMenu.ROW_W, MainMenu.ROW_H), Color(1, 1, 1, 0.05 * k))
				MenuStyle.slab(self, pos, Vector2(5, MainMenu.ROW_H), Color(MenuStyle.MUTED, k))
			if on:
				# notch on the left like a broadcast selector
				draw_colored_polygon(PackedVector2Array([pos + Vector2(-22, 13), pos + Vector2(-12, 23), pos + Vector2(-22, 33)]), Color(MenuStyle.GOLD, k))
			MenuStyle.text(self, pos + Vector2(26, 31), row.title, 22, Color(col, k), MenuStyle.font(0.55, 2))
			var tag := ""
			if not row.enabled:
				tag = "CLOSED"
			elif menu.page == "options":
				tag = menu.value_text(row.id)
			if tag != "":
				var tf := MenuStyle.font(0.35, 2)
				var tw := MenuStyle.text_width(tag, 15, tf)
				var tx := pos.x + MainMenu.ROW_W - 26 - tw
				var arrows: bool = menu.page == "options" and on and row.id != "back"
				if arrows:
					tx -= 16
				var tcol := col if row.enabled else (MenuStyle.GOLD if on and menu._deny_t > 0.0 else MenuStyle.MUTED)
				MenuStyle.text(self, Vector2(tx, pos.y + 29), tag, 15, Color(tcol, k), tf)
				if arrows:
					MenuStyle.arrow(self, Vector2(tx - 16, pos.y + 23), -1, MenuStyle.INK)
					MenuStyle.arrow(self, Vector2(tx + tw + 16, pos.y + 23), 1, MenuStyle.INK)
			y += MainMenu.ROW_H + MainMenu.ROW_GAP

		# what the highlighted entry does
		var blurb: String = rows[menu.sel].blurb
		if blurb != "":
			MenuStyle.slab(self, Vector2(x, y + 14), Vector2(3, 54), MenuStyle.GOLD, 0)
			MenuStyle.para(self, Vector2(x + 16, y + 32), blurb, 17, MenuStyle.DIM, 330)

		# controls, bottom of the panel
		var bx := x
		bx = MenuStyle.button(self, Vector2(bx + 11, S.y - 40), "A", "SELECT")
		if menu.page == "options":
			MenuStyle.button(self, Vector2(bx + 11, S.y - 40), "B", "BACK")

		# lower-right ticker
		var s: Dictionary = menu.settings
		var ticker := "%s     %d INNINGS     ATTENDANCE %d" % [GameModes.PARK_NAMES[s.park], s.innings, menu._attendance]
		var tf := MenuStyle.font(0.3, 3)
		var tw := MenuStyle.text_width(ticker, 14, tf)
		var tpos := Vector2(S.x - tw - 70, S.y - 62)
		MenuStyle.slab(self, tpos, Vector2(tw + 48, 34), MenuStyle.PANEL)
		MenuStyle.slab(self, tpos + Vector2(-16, 0), Vector2(10, 34), MenuStyle.GOLD)
		MenuStyle.text(self, tpos + Vector2(24, 23), ticker, 14, MenuStyle.CHALK, tf)
