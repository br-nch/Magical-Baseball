class_name DraftOrder
extends RefCounted
## Who picks when: a snake draft for two sides. The side that won the coin
## flip gets pick 1, then the other side gets two in a row, and so on
## (A B B A A B B A ...), so going second is made up for straight away.
## Sides are indices: 0 = away (player 1), 1 = home.

var first := 0
var total := 0  # picks in the whole draft


func _init(first_: int, total_: int) -> void:
	first = first_
	total = total_


## The side that makes pick number `pick` (from 0), or -1 past the end.
func side_at(pick: int) -> int:
	if pick < 0 or pick >= total:
		return -1
	return (first + (pick + 1) / 2) % 2
