extends RefCounted
## The floors, rooms, goals and turn counts that the tests play in: tests/rooms holds the room files.
## They were the game's once and belong to the tests now. The game's own rooms, their order and what
## is in them can change freely without a test noticing, and a test may know these by number.
##
## tests/run_tests.gd puts these in place of the game's before every test, and the game's own back
## for the room checks, which are about the game's rooms.

const ROOMS: Array[Array] = [
	[1, 2, 3, 25, 4, 26, 5, 6, 27, 28, 42, 45],
	[7, 8, 9, 10, 11, 12, 43, 29, 13, 14, 44, 35, 31, 15, 32],
	[16, 17, 18, 33, 36, 19, 37, 34, 20, 38, 40, 39, 41, 21],
]
const BOSSES: Array[int] = [101, 102, 103]
const SIDE: Dictionary[int, int] = {26: 0, 27: 0, 42: 0, 45: 0, 9: 0, 10: 0, 43: 0, 44: 0, 15: 30, 19: 0, 20: 0, 21: 50}
const GOALS: Dictionary[int, Array] = {
	6: [RoomGoal.Kind.KILL_NONE], 27: [RoomGoal.Kind.KILL_ALL], 42: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.ONLY_DAGGER],
	7: [RoomGoal.Kind.KILL_ALL], 8: [RoomGoal.Kind.NEVER_CHASED],
	9: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.NO_DAGGER], 11: [RoomGoal.Kind.KILL_ALL],
	15: [RoomGoal.Kind.NO_DAGGER, RoomGoal.Kind.KILL_ALL], 16: [RoomGoal.Kind.KILL_NONE],
	43: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.KILL_NONE], 44: [RoomGoal.Kind.KILL_NONE, RoomGoal.Kind.KILL_ALL],
	45: [RoomGoal.Kind.NEVER_CHASED, RoomGoal.Kind.ONLY_DAGGER],
	20: [RoomGoal.Kind.KILL_NONE], 41: [RoomGoal.Kind.KILL_NONE],
	21: [RoomGoal.Kind.NO_DAGGER],
}
const TURNS: Dictionary[int, int] = {
	4075276099: 10, # rogue:01
	209514550: 13, # rogue:02
	3289953291: 17, # rogue:03
	721898070: 18, # rogue:04
	604720758: 14, # rogue:05
	3993276493: 14, # rogue:06
	3861868594: 13, # rogue:07
	1055893722: 19, # rogue:08
	1090589717: 21, # rogue:09
	2786871177: 20, # rogue:10
	797189830: 21, # rogue:101
	4224201087: 36, # rogue:102
	2640831353: 38, # rogue:103
	985736423: 15, # rogue:11
	2204429002: 4, # rogue:12
	1707932239: 5, # rogue:13
	1720551935: 8, # rogue:14
	3340419529: 15, # rogue:15
	1540931557: 14, # rogue:16
	3688406305: 10, # rogue:17
	716208407: 11, # rogue:18
	3155297677: 21, # rogue:19
	928743889: 18, # rogue:20
	2337780880: 16, # rogue:21
	2393478320: 16, # rogue:25
	3385269486: 18, # rogue:26
	502491998: 12, # rogue:27
	1558166765: 16, # rogue:28
	96449643: 8, # rogue:29
	1175344606: 11, # rogue:31
	1725386727: 10, # rogue:32
	3174581671: 15, # rogue:33
	1911259296: 14, # rogue:34
	1621034037: 9, # rogue:35
	807728304: 8, # rogue:36
	2608906593: 9, # rogue:37
	3885281784: 10, # rogue:38
	823935550: 10, # rogue:39
	2637713901: 9, # rogue:40
	359894978: 11, # rogue:41
	1764719475: 16, # rogue:42
	2113001371: 10, # rogue:43
	1266291696: 9, # rogue:44
	161778799: 13, # rogue:45
	2880305412: 8, # two_tiles:01
	2255711703: 7, # two_tiles:02
	2094982604: 12, # two_tiles:03
	1512701303: 5, # two_tiles:04
	3704717367: 9, # two_tiles:05
	2397752718: -1, # two_tiles:06
	770341394: -1, # two_tiles:07
	3056920250: -1, # two_tiles:08
	2709497333: -1, # two_tiles:09
	3845688681: -1, # two_tiles:10
	3221700583: 18, # two_tiles:101
	2910935006: -1, # two_tiles:102
	3512089080: -1, # two_tiles:103
	2449254086: 27, # two_tiles:11
	3075686729: -1, # two_tiles:12
	2291791566: -1, # two_tiles:13
	2304411262: 5, # two_tiles:14
	2027153448: -1, # two_tiles:15
	1784302630: 12, # two_tiles:16
	3931777378: 6, # two_tiles:17
	359841688: 9, # two_tiles:18
	3212348654: 17, # two_tiles:19
	572377170: 11, # two_tiles:20
	674854127: -1, # two_tiles:21
	4288803217: -1, # two_tiles:25
	2272592463: 10, # two_tiles:26
	1861431327: 9, # two_tiles:27
	3982677518: 18, # two_tiles:28
	1805904171: -1, # two_tiles:29
	4041584445: -1, # two_tiles:31
	2784204231: -1, # two_tiles:32
	3231632648: 7, # two_tiles:33
	1968310273: 9, # two_tiles:34
	730359317: -1, # two_tiles:35
	187043472: -1, # two_tiles:36
	2931193377: -1, # two_tiles:37
	184118232: -1, # two_tiles:38
	3393965405: -1, # two_tiles:39
	1838002125: -1, # two_tiles:40
	3040785153: -1, # two_tiles:41
	3118391284: 12, # two_tiles:42
	4114027899: -1, # two_tiles:43
	878183983: -1, # two_tiles:44
	1515450608: 9, # two_tiles:45
}
const MOMENTS: Dictionary[int, Array] = {
	7: [1653738027],
	11: [182980850, 326953224, 531856777, 781155373, 1061415020, 1341674667, 1433277926, 1521923911, 1621934314, 1640672364, 1920932011, 2201191658, 2390130800, 2481451305, 2500189355, 2780449002, 3060708649, 3359706346, 3426949833, 3434039473, 3639965993, 4219223337],
}
const FOLDER := "res://tests/rooms"

static var _game := []


static func use() -> void:
	if _game.is_empty():
		_game = [Floors.ROOMS, Floors.BOSSES, Floors.SIDE, Floors.FOLDER, Stars.GOALS, BestTurns.TURNS, AbilityMoments.MOMENTS]
	Floors.ROOMS = ROOMS
	Floors.BOSSES = BOSSES
	Floors.SIDE = SIDE
	Floors.FOLDER = FOLDER
	Stars.GOALS = GOALS
	BestTurns.TURNS = TURNS
	AbilityMoments.MOMENTS = MOMENTS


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
