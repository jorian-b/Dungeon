class_name Floors
extends RefCounted
## The rooms in groups. Each floor brings something new: the basics, abilities, the pressure plate,
## the character who moves two tiles.

## The last room of each floor.
const LAST_ROOMS: Array[int] = [6, 15, 21, 24]


## The rooms of a floor. The first floor is 1.
static func rooms(number: int) -> Array:
	return range(1 if number == 1 else LAST_ROOMS[number - 2] + 1, LAST_ROOMS[number - 1] + 1)


## Whether this is the first room of its floor: the one you reach by the stairs from above.
static func is_first(room: int) -> bool:
	return room == 1 or room - 1 in LAST_ROOMS


## A boss is the last thing on its floor, and its number is 100 plus the floor.
static func is_boss(room: int) -> bool:
	return room > 100


## The floor this room is on.
static func of(room: int) -> int:
	return LAST_ROOMS.bsearch(room) + 1
