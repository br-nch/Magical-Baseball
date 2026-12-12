class_name StatCard
extends Control
## Small bar chart of a few 1-10 stats, for the HUD.

var title := ""
var rows: Array = []   # [[label, value], ...]
var accent := Color(1, 0.85, 0.3)


func show_stats(t: String, c: CharacterData, keys: Array, color: Color) -> void:
	title = t
	accent = color
	rows.clear()
	for k in keys:
		rows.append([CharacterData.STAT_NAMES[k], c.get_stat(k)])
	custom_minimum_size = Vector2(230, 26 + rows.size() * 20)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	draw_string(font, Vector2(8, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, accent)
	for i in rows.size():
		var y := 26.0 + i * 20.0
		draw_string(font, Vector2(8, y + 13), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.9))
		for s in 10:
			var r := Rect2(Vector2(110 + s * 11, y + 3), Vector2(9, 11))
			draw_rect(r, accent if s < rows[i][1] else Color(1, 1, 1, 0.15))
