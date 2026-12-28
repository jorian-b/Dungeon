extends RefCounted
## The floors, rooms, goals and turn counts that the tests play in: tests/rooms holds the room files.
## Three short floors with a boss each, side rooms, goals, and the rooms that give a lesson. They belong to the
## tests: the game's own rooms, their order and what is in them can change freely without a test
## noticing, and a test may know these by number.
##
## tests/run_tests.gd puts these in place of the game's before every test, and the game's own back
## for the room checks, which are about the game's rooms.

const ROOMS: Array[Array] = [
	[1, 2, 3, 4, 26, 5, 27, 28],
	[7, 8, 9, 11, 12, 13, 15],
	[16, 17, 20, 21],
]
const BOSSES: Array[int] = [101, 102, 103]
## What the main path gives when you only finish its rooms, and one more.
const BOSS_STARS: Dictionary[int, int] = {101: 7, 102: 14, 103: 18}
const SIDE: Dictionary[int, int] = {26: 0, 27: 0, 9: 0, 15: 30, 20: 0, 21: 50}
const GOALS: Dictionary[int, Array] = {
	27: [RoomGoal.Kind.KILL_ALL], 7: [RoomGoal.Kind.KILL_ALL], 8: [RoomGoal.Kind.NEVER_CHASED],
	9: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.NO_DAGGER], 11: [RoomGoal.Kind.KILL_ALL],
	15: [RoomGoal.Kind.NO_DAGGER, RoomGoal.Kind.KILL_ALL], 16: [RoomGoal.Kind.KILL_NONE],
	20: [RoomGoal.Kind.KILL_NONE], 21: [RoomGoal.Kind.NO_DAGGER],
}
const TURNS: Dictionary[int, int] = {
	4075276099: 10, # rogue:01
	209514550: 13, # rogue:02
	3289953291: 17, # rogue:03
	721898070: 18, # rogue:04
	604720758: 14, # rogue:05
	3861868594: 13, # rogue:07
	1055893722: 19, # rogue:08
	1090589717: 21, # rogue:09
	797189830: 21, # rogue:101
	4224201087: 36, # rogue:102
	2640831353: 38, # rogue:103
	985736423: 15, # rogue:11
	2204429002: 4, # rogue:12
	1707932239: 5, # rogue:13
	3340419529: 15, # rogue:15
	1540931557: 14, # rogue:16
	3688406305: 10, # rogue:17
	928743889: 18, # rogue:20
	2337780880: 16, # rogue:21
	3385269486: 18, # rogue:26
	502491998: 12, # rogue:27
	1558166765: 16, # rogue:28
}
const MOMENTS: Dictionary[int, Array] = {
	7: [1653738027],
	11: [182980850, 326953224, 531856777, 781155373, 1061415020, 1341674667, 1433277926, 1521923911, 1621934314, 1640672364, 1920932011, 2201191658, 2390130800, 2481451305, 2500189355, 2780449002, 3060708649, 3359706346, 3426949833, 3434039473, 3639965993, 4219223337],
}
const HINTS: Dictionary[int, String] = {3: "Wait for it.", 9: "Look behind you.", 16: "Mind the gate."}
const GOAL_HINTS: Dictionary[int, Dictionary] = {
	9: {RoomGoal.Kind.KILL_ALL: "Spare nobody.", RoomGoal.Kind.NO_DAGGER: "Use the spikes."},
}
const SHORTEST_HINTS: Dictionary[int, String] = {9: "Take the short cut."}
const FOLDER := "res://tests/rooms"

static var _game := []


static func use() -> void:
	if _game.is_empty():
		_game = [Floors.ROOMS, Floors.BOSSES, Floors.SIDE, Floors.FOLDER, Stars.GOALS, BestTurns.TURNS, AbilityMoments.MOMENTS, Stars.GONE, Floors.BOSS_STARS, Hints.TEXT, Hints.GOALS, Hints.SHORTEST, Hints.TRIES]
	Floors.ROOMS = ROOMS
	Floors.BOSSES = BOSSES
	Floors.SIDE = SIDE
	Floors.BOSS_STARS = BOSS_STARS
	Floors.FOLDER = FOLDER
	Stars.GOALS = GOALS
	Stars.GONE = {}
	BestTurns.TURNS = TURNS
	AbilityMoments.MOMENTS = MOMENTS
	Hints.TEXT = HINTS
	Hints.GOALS = GOAL_HINTS
	Hints.SHORTEST = SHORTEST_HINTS
	# As in the released game.
	Hints.TRIES = 5


## The game's own again.
static func leave() -> void:
	if _game.is_empty():
		return
	Floors.ROOMS = _game[0]
	Floors.BOSSES = _game[1]
	Floors.SIDE = _game[2]
	Floors.FOLDER = _game[3]
	Stars.GOALS = _game[4]
	BestTurns.TURNS = _game[5]
	AbilityMoments.MOMENTS = _game[6]
	Stars.GONE = _game[7]
	Floors.BOSS_STARS = _game[8]
	Hints.TEXT = _game[9]
	Hints.GOALS = _game[10]
	Hints.SHORTEST = _game[11]
	Hints.TRIES = _game[12]
