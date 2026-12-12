class_name StatCard
extends Control
## Small star chart of a few ratings or stats, for the HUD.

var title := ""
var rows: Array = []   # [[label, stars 0.5-5], ...]
var accent := Color(1, 0.85, 0.3)


## keys are visible ratings (CharacterData.RATINGS) or hidden stat keys.
func show_stats(t: String, c: CharacterData, keys: Array, color: Color) -> void:
	title = t
	accent = color
	rows.clear()
	for k in keys:
		var label: String = CharacterData.RATING_NAMES.get(k, CharacterData.STAT_NAMES.get(k, k))
		rows.append([label, c.stars(k)])
	custom_minimum_size = Vector2(230, 26 + rows.size() * 20)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	draw_string(font, Vector2(8, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, accent)
	for i in rows.size():
		var y := 26.0 + i * 20.0
		draw_string(font, Vector2(8, y + 13), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.9))
		MenuStyle.star_row(self, Vector2(118, y + 9), rows[i][1], 7.0, accent)
