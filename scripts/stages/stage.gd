class_name Stage
extends Node3D
## Base class for a ballpark. Gameplay only asks a stage for geometry
## (bases, fence, fair/foul), so crazy stages can override any of it.
## World space: home at origin, outfield toward -Z, first base on +X, 1 unit = 1 m.

var stage_name := "Stage"
var base_dist := 20.0
var mound_dist := 13.5
var fence_line := 48.0
var fence_center := 58.0
var fence_height := 3.0
var backstop_z := 9.0
var scoreboard: Label3D


func build() -> void:
	pass


## 0 = home, 1 = first, 2 = second, 3 = third, 4 = home again (scoring)
func base_position(i: int) -> Vector3:
	var d := base_dist * 0.70710678
	match i % 4:
		1: return Vector3(d, 0, -d)
		2: return Vector3(0, 0, -2.0 * d)
		3: return Vector3(-d, 0, -d)
	return Vector3.ZERO


func mound_position() -> Vector3:
	return Vector3(0, 0, -mound_dist)


func is_fair(p: Vector3) -> bool:
	return -p.z >= absf(p.x) - 0.05


## Fence distance for a horizontal direction (angle 0 = straight to center).
func fence_distance(angle: float) -> float:
	var a := clampf(angle, -PI / 4.0, PI / 4.0)
	return fence_line + (fence_center - fence_line) * cos(2.0 * a)


func fence_distance_at(p: Vector3) -> float:
	return fence_distance(atan2(p.x, -p.z))


func fielder_spots() -> Dictionary:
	var b1 := base_position(1)
	var b2 := base_position(2)
	var b3 := base_position(3)
	return {
		"P": mound_position(),
		"C": Vector3(0, 0, 1.3),
		"1B": b1 + Vector3(-1.0, 0, -3.0),
		"2B": (b1 + b2) * 0.5 + Vector3(-1.5, 0, -3.5),
		"SS": (b3 + b2) * 0.5 + Vector3(1.5, 0, -3.5),
		"3B": b3 + Vector3(1.0, 0, -3.0),
		"LF": Vector3(-21, 0, -43),
		"CF": Vector3(0, 0, -50),
		"RF": Vector3(21, 0, -43),
	}


func set_scoreboard(text: String) -> void:
	if scoreboard:
		scoreboard.text = text
