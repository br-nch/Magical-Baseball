class_name GrokScreen
extends RefCounted
## Changes what's on Grok's face screen: the same 64 x 44 cells of dark ink on
## a lit panel as the picture tools/blender/grok.py paints on her model.

const COLS := 64
const ROWS := 44
const CELL := 4
const INK := Color8(14, 34, 34)
const LIT := Color8(150, 228, 200)
const GAP := Color8(104, 168, 146)

## '#' is an inked cell; drawn at a whole-number scale.
const EYE_UP := """
..######..
.#..##..#.
#...##...#
#........#
#........#
.#......#.
..######..
"""
const LETTER_N := """
##...##
###..##
####.##
##.####
##..###
##...##
##...##
"""
const LETTER_O := """
.#####.
##...##
##...##
##...##
##...##
##...##
.#####.
"""
const SMIRK := """
#..............#
##............##
.##..........##.
..############..
"""

static var _cache := {}   # name -> ImageTexture

var _mesh: MeshInstance3D
var _surface := -1
var _before: Material
var _mat: BaseMaterial3D


## Null for a body without the face screen.
static func on(fig: PlayerFigure) -> GrokScreen:
	for n in fig.model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.resource_name == "GrokFace":
				var g := GrokScreen.new()
				g._mesh = mi
				g._surface = s
				g._before = mi.get_surface_override_material(s)
				g._mat = mat.duplicate()
				return g
	return null


## Eyes rolled up, three dots filling in one at a time.
func show_thinking(step: int) -> void:
	var dots := step % 4
	_show("think%d" % dots, func(img: Image) -> void:
		_stamp(img, EYE_UP, 6, 7, 2)
		_stamp(img, EYE_UP, 38, 7, 2)
		for i in 3:
			var x := 16 + i * 13
			if i < dots:
				img.fill_rect(Rect2i(x * CELL, 29 * CELL, 7 * CELL, 7 * CELL), INK)
			else:
				img.fill_rect(Rect2i((x + 2) * CELL, 31 * CELL, 3 * CELL, 3 * CELL), INK))


func show_no() -> void:
	_show("no", func(img: Image) -> void:
		_stamp(img, LETTER_N, 8, 5, 3)
		_stamp(img, LETTER_O, 35, 5, 3)
		_stamp(img, SMIRK, 24, 33, 1))


func restore() -> void:
	if is_instance_valid(_mesh):
		_mesh.set_surface_override_material(_surface, _before)


func _show(key: String, draw: Callable) -> void:
	if not _cache.has(key):
		var img := Image.create(COLS * CELL, ROWS * CELL, false, Image.FORMAT_RGB8)
		img.fill(LIT)
		draw.call(img)
		# the thin gap round every cell
		for x in COLS:
			for y in img.get_height():
				_gap(img, x * CELL + CELL - 1, y)
		for y in ROWS:
			for x in img.get_width():
				_gap(img, x, y * CELL + CELL - 1)
		img.generate_mipmaps()   # clean from across the plate too
		_cache[key] = ImageTexture.create_from_image(img)
	_mat.albedo_texture = _cache[key]
	if _mat.emission_enabled:
		_mat.emission_texture = _cache[key]
	_mesh.set_surface_override_material(_surface, _mat)


static func _gap(img: Image, x: int, y: int) -> void:
	img.set_pixel(x, y, GAP)


static func _stamp(img: Image, art: String, x0: int, y0: int, scale: int) -> void:
	var rows := art.strip_edges().split("\n")
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				img.fill_rect(Rect2i((x0 + x * scale) * CELL, (y0 + y * scale) * CELL, scale * CELL, scale * CELL), INK)
