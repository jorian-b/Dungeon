class_name Floors
extends RefCounted
## The rogue's rooms in groups. Each floor brings something new: the basics, abilities, the pressure
## plate. Another character will get floors of its own.

## The ones below are what the game goes by. They are variables only so that the tests can bring floors and rooms of
## their own (tests/campaign.gd): nothing in the game changes them.
##
## The rooms of each floor, in the order you play them. A room keeps the number of its file, so that
## a new one can go anywhere without renaming the others.
static var ROOMS: Array[Array] = [
	[1, 2, 3, 5, 25, 4, 26, 6, 27, 28, 42, 45],
	[7, 8, 9, 10, 11, 12, 43, 29, 13, 14, 44, 35, 31, 15, 32, 51],
	[16, 17, 18, 33, 36, 58, 59, 37, 34, 20, 38, 60, 40, 49, 39, 41, 21, 50],
	# A trial of crust over lava.
	[52, 57, 56, 53, 55, 54],
]
## The boss after the last room of a floor. Bosses have numbers of their own, which only the code uses:
## the one on floor 1 is room 101, the one on floor 2 room 102, and so on.
static var BOSSES: Array[int] = [101, 102, 103]
## How many stars it takes to open each boss, counted over all floors.
static var BOSS_STARS: Dictionary[int, int] = {101: 12, 102: 28, 103: 46}
## Where the room files are.
static var FOLDER := "res://rooms"


## The rooms you can leave out, with how many stars it takes to open them. The others are the main
## path. Rooms that teach something are never in here.
static var SIDE: Dictionary[int, int] = {25: 0, 26: 0, 27: 0, 42: 0, 45: 0, 9: 0, 10: 0, 43: 0, 44: 0, 15: 30, 59: 0, 20: 0, 60: 0, 49: 0, 21: 50, 50: 0, 51: 0}


## The rooms of a floor. The first floor is 1.
static func rooms(number: int) -> Array:
	return ROOMS[number - 1]


## A boss is the last thing on its floor.
static func is_boss(room: int) -> bool:
	return room in BOSSES


## The floor this room is on.
static func of(room: int) -> int:
	if room in BOSSES:
		return room - 100
	return ROOMS.find_custom(func(on_floor: Array) -> bool: return room in on_floor) + 1


## How close the lava is, from 0 to 1. The first two floors are cool and the fourth burns. The third has a hint
## of it, the same in every room: if it got hotter, it would seem to lead to a boss of fire, and the Warden is not.
## In the first room of the fourth the lava has not covered all of the stone.
static func heat(room: int) -> float:
	var number := of(room)
	if number == 4 and room == rooms(4)[0]:
		return 0.9
	if number == 3:
		return 0.1
	return 0.0 if number < 3 else 1.0


## The number the player sees: every floor starts again at 1. Bosses have a skull instead.
static func number_on_floor(room: int) -> int:
	return rooms(of(room)).find(room) + 1


## What is on a floor, in the order you play it: its rooms, then its boss if it has one.
static func stops(number: int) -> Array[int]:
	var all: Array[int] = []
	all.assign(rooms(number))
	if is_boss(100 + number):
		all.append(100 + number)
	return all


## Every room and boss, in the order you play them.
static func order() -> Array[int]:
	var all: Array[int] = []
	for number in range(1, ROOMS.size() + 1):
		all.append_array(stops(number))
	return all


## The file of a room.
static func path_of(room: int) -> String:
	return "%s/%02d.txt" % [FOLDER, room]


## The rooms made for this character. Only the rogue has any yet.
static func of_hero(hero_id: String) -> Array[int]:
	return order() if hero_id == "rogue" else [] as Array[int]


## Whether you play this room before the other one. A room that is on no floor yet comes last.
static func is_before(room: int, other: int) -> bool:
	var all := order()
	return room in all and (not other in all or all.find(room) < all.find(other))


## The room or boss on the main path after this one, or 0 after the last.
static func next(room: int) -> int:
	var all := order()
	var at := all.find(room)
	for i in range(at + 1, all.size() if at >= 0 else 0):
		if not SIDE.has(all[i]):
			return all[i]
	return 0


## The room or boss on the main path before this one, or 0 before the first.
static func before(room: int) -> int:
	var all := order()
	for i in range(all.find(room) - 1, -1, -1):
		if not SIDE.has(all[i]):
			return all[i]
	return 0


## Whether you may enter a room, with the stars you have in each room you finished. Finishing a
## room of the main path opens the next one and the side rooms before that. Bosses and some side
## rooms also want a number of stars.
static func is_open(room: int, stars: Dictionary[int, int]) -> bool:
	# Whatever you finished once, you can play again.
	if stars.has(room):
		return true
	var needed := before(room)
	if needed != 0 and not stars.has(needed):
		return false
	return total(stars) >= wants(room)


## How many stars it takes to open a room, or 0 if it only wants the room before it done.
static func wants(room: int) -> int:
	return BOSS_STARS.get(room, 0) if is_boss(room) else SIDE.get(room, 0)


static func total(stars: Dictionary[int, int]) -> int:
	var all := 0
	for room in stars:
		all += Stars.count(stars[room])
	return all


## How far you got: the first room or boss on the main path that you did not finish, or 0 if there is none left.
static func reached(stars: Dictionary[int, int]) -> int:
	for room in order():
		if not SIDE.has(room) and not stars.has(room):
			return room
	return 0


## Where the game goes on after a room. After a side room that is where you had got to.
static func onward(room: int, stars: Dictionary[int, int]) -> int:
	var to := next(room)
	while SIDE.has(room) and stars.has(to) and next(to) != 0:
		to = next(to)
	return to
