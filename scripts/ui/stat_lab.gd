class_name StatLab
extends CanvasLayer
## F1 (or the controller's Back/View button): pause and drag stat sliders for
## the current batter, pitcher and fielder. Changes take effect right away.

var match_node: MatchController
var panel: PanelContainer
var tabs: TabContainer
var is_open := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var toggle := false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1:
		toggle = true
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK:
		toggle = true
	if toggle and not get_tree().paused and match_node and is_instance_valid(match_node):
		if is_open:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	is_open = true
	Sfx.ui(&"ui/page")
	match_node.set_physics_process(false)
	_build()


func close() -> void:
	if is_open:
		Sfx.ui(&"ui/page", 0.0, 0.8)
	is_open = false
	if panel:
		panel.queue_free()
		panel = null
	if is_instance_valid(match_node):
		match_node.set_physics_process(true)


func _build() -> void:
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(620, 560)
	panel.position = Vector2(-310, -280)
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var head := Label.new()
	head.text = "STAT LAB  -  sliders change the game live (F1 / Back to close)"
	head.add_theme_font_size_override("font_size", 18)
	v.add_child(head)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	var m := match_node
	_add_tab("Batter - " + m.batter_char().display_name, m.batter_char())
	if m.fielders.size() > 0:
		_add_tab("Pitcher - " + m.pitcher().character.display_name, m.pitcher().character)
	if m.controlled and m.controlled != m.pitcher():
		_add_tab("Fielder - " + m.controlled.character.display_name, m.controlled.character)
	# first slider gets focus so a controller can drive it
	await get_tree().process_frame
	var first := panel.find_children("*", "HSlider", true, false)
	if first.size() > 0:
		(first[0] as Control).grab_focus()


func _add_tab(title: String, c: CharacterData) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = title
	tabs.add_child(scroll)
	var ic := Portraits.icon(c)
	if ic:
		tabs.set_tab_icon(tabs.get_tab_count() - 1, ic)
		tabs.get_tab_bar().set_tab_icon_max_width(tabs.get_tab_count() - 1, 24)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for group in CharacterData.GROUPS.keys():
		var g := Label.new()
		var rk: String = group.to_lower()
		g.text = "%s  %.1f stars" % [group.to_upper(), c.stars(rk)] if CharacterData.RATINGS.has(rk) else group.to_upper()
		g.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		grid.add_child(g)
		grid.add_child(Control.new())
		grid.add_child(Control.new())
		for key in CharacterData.GROUPS[group]:
			var l := Label.new()
			l.text = CharacterData.STAT_NAMES[key]
			l.custom_minimum_size = Vector2(150, 0)
			grid.add_child(l)
			var s := HSlider.new()
			s.min_value = 1
			s.max_value = 10
			s.step = 1
			s.value = c.get_stat(key)
			s.custom_minimum_size = Vector2(330, 28)
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(s)
			var val := Label.new()
			val.text = str(c.get_stat(key))
			grid.add_child(val)
			s.value_changed.connect(func(x: float) -> void:
				c.set_stat(key, int(x))
				val.text = str(int(x)))
	var prof := Label.new()
	prof.text = "PROFILE"
	prof.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	grid.add_child(prof)
	grid.add_child(Control.new())
	grid.add_child(Control.new())
	_add_choice(grid, c, "Bats", "bats", CharacterData.BATS_NAMES)
	_add_choice(grid, c, "Throws", "throws_left", ["Right", "Left"])
	_add_choice(grid, c, "Hit height", "trajectory", CharacterData.TRAJECTORY_NAMES)
	_add_choice(grid, c, "Hit direction", "hit_direction", CharacterData.DIRECTION_NAMES)
	_add_choice(grid, c, "Spread", "spread", CharacterData.SPREAD_NAMES)


func _add_choice(grid: GridContainer, c: CharacterData, label: String, key: String, names: Array) -> void:
	var l := Label.new()
	l.text = label
	grid.add_child(l)
	var ob := OptionButton.new()
	for n in names:
		ob.add_item(n)
	ob.selected = int(c.get(key))
	ob.item_selected.connect(func(i: int) -> void:
		c.set(key, bool(i) if key == "throws_left" else i))
	grid.add_child(ob)
	grid.add_child(Control.new())
