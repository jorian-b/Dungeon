class_name Floors
extends RefCounted
## The rogue's rooms in groups. Each floor brings something new: the basics, abilities, the pressure
## plate. Another character will get floors of its own.

## The last room of each floor.
const LAST_ROOMS: Array[int] = [6, 15, 21]
## The boss after the last room of a floor. Bosses have no place in the running number of the rooms, which only the code uses:
## the one on floor 1 is room 101, the one on floor 2 room 102.
const BOSSES: Array[int] = [101, 102]


## The rooms of a floor. The first floor is 1.
static func rooms(number: int) -> Array:
	return range(1 if number == 1 else LAST_ROOMS[number - 2] + 1, LAST_ROOMS[number - 1] + 1)


## What each boss is called, when it is shown as you come in.
const BOSS_NAMES := {101: "The Bone Bull", 102: "The Bell Ringer"}


## A boss is the last thing on its floor.
static func is_boss(room: int) -> bool:
	return room in BOSSES


## The floor this room is on.
static func of(room: int) -> int:
	return room - 100 if room in BOSSES else LAST_ROOMS.bsearch(room) + 1


## The number the player sees: every floor starts again at 1. Bosses have a skull instead.
static func number_on_floor(room: int) -> int:
	return rooms(of(room)).find(room) + 1


## Every room and boss, in the order you play them.
static func order() -> Array[int]:
	var all: Array[int] = []
	for number in range(1, LAST_ROOMS.size() + 1):
		all.append_array(rooms(number))
		if 100 + number in BOSSES:
			all.append(100 + number)
	return all


## The room or boss after this one, or 0 after the last.
static func next(room: int) -> int:
	var all := order()
	var at := all.find(room)
	return all[at + 1] if at >= 0 and at + 1 < all.size() else 0
