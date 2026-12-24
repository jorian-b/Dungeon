class_name Floors
extends RefCounted
## The rooms in groups. Each floor brings something new: the basics, abilities, the pressure plate,
## the character who moves two tiles.

## The last room of each floor.
const LAST_ROOMS: Array[int] = [6, 15, 21, 24]


## The rooms of a floor. The first floor is 1.
static func rooms(number: int) -> Array:
	return range(1 if number == 1 else LAST_ROOMS[number - 2] + 1, LAST_ROOMS[number - 1] + 1)


## The floor this room is on.
static func of(room: int) -> int:
	return LAST_ROOMS.bsearch(room) + 1
