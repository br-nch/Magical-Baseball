class_name SplitView
extends Control
## Side-by-side views for two local players during the pitch: each half is
## one player's own camera (batter view or pitcher view). Online, each
## player just gets their own half full screen.

var cams: Array[BroadcastCamera] = []
var _vps: Array[SubViewport] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	for i in 2:
		var cont := SubViewportContainer.new()
		cont.stretch = true
		cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cont)
		var vp := SubViewport.new()
		vp.msaa_3d = Viewport.MSAA_2X
		cont.add_child(vp)
		var cam := BroadcastCamera.new()
		vp.add_child(cam)
		cam.current = true
		cams.append(cam)
		_vps.append(vp)
	visible = false


## Player p (0 = left half) gets this camera mode.
func set_view(p: int, m: BroadcastCamera.Mode, zone_bottom: float, zone_top: float) -> void:
	cams[p].frame_zone(zone_bottom, zone_top)
	cams[p].set_mode(m)


func set_active(on: bool) -> void:
	visible = on
	for vp in _vps:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
