class_name Stars
extends RefCounted
## The stars of a room: one for getting out, one for doing it in the fewest turns, and in some rooms one or two for
## goals. Which of them you have is kept as one number, a bit for each star.

const FINISH := 1
const SHORTEST := 2
## The bit of the first goal. The second one has the next bit. See also GONE.
const GOAL := 4
## Only goals that you can also miss. tools/check_goals.gd tells which are not. The order is that of the saved bits: a new
## goal comes last, and one that goes away from the front is counted in GONE. Two goals of one room may need two runs,
## and only side rooms have two.
## A variable only so that the tests can bring goals of their own.
static var GOALS: Dictionary[int, Array] = {
	6: [RoomGoal.Kind.KILL_NONE], 27: [RoomGoal.Kind.KILL_ALL], 42: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.KILL_ONE],
	7: [RoomGoal.Kind.KILL_ALL], 8: [RoomGoal.Kind.KILL_ALL],
	9: [RoomGoal.Kind.KILL_ONE], 10: [RoomGoal.Kind.KILL_NONE], 11: [RoomGoal.Kind.KILL_NONE],
	12: [RoomGoal.Kind.KILL_ALL], 35: [RoomGoal.Kind.KILL_NONE], 37: [RoomGoal.Kind.KILL_ALL], 46: [RoomGoal.Kind.NO_DAGGER],
	15: [RoomGoal.Kind.KILL_ONE], 32: [RoomGoal.Kind.KILL_ALL],
	43: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.KILL_NONE], 44: [RoomGoal.Kind.KILL_NONE, RoomGoal.Kind.KILL_ALL],
	45: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.ONLY_DAGGER], 49: [RoomGoal.Kind.KILL_NONE],
	60: [RoomGoal.Kind.KILL_NONE], 41: [RoomGoal.Kind.KILL_ALL],
	21: [RoomGoal.Kind.NO_DAGGER], 50: [RoomGoal.Kind.NINJA], 51: [RoomGoal.Kind.NINJA],
}
## How many goals a room had before those it has now. Their bits are not used again, or whoever earned an old goal
## would have the new one.
static var GONE: Dictionary[int, int] = {8: 1, 9: 2, 11: 1, 12: 1, 15: 2, 16: 1, 20: 1, 41: 1, 42: 2, 45: 1}
const NAMES: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Massacre", RoomGoal.Kind.KILL_NONE: "Pacifist",
	RoomGoal.Kind.NEVER_CHASED: "Undetected", RoomGoal.Kind.NO_DAGGER: "Clean hands",
	RoomGoal.Kind.ONLY_DAGGER: "Assassin", RoomGoal.Kind.KILL_ONE: "Mercy",
	RoomGoal.Kind.NINJA: "Ninja", RoomGoal.Kind.TACTICIAN: "Tactician",
	RoomGoal.Kind.PUPPETEER: "Puppeteer", RoomGoal.Kind.MOST_WANTED: "Most wanted",
}
## What to do for each, for whoever taps its skull.
const HOW: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Kill all the enemies.",
	RoomGoal.Kind.KILL_NONE: "Solve the room without any enemies dying.",
	RoomGoal.Kind.NEVER_CHASED: "Solve the room without any enemies noticing you.",
	RoomGoal.Kind.NO_DAGGER: "Solve the room without using your dagger.",
	RoomGoal.Kind.ONLY_DAGGER: "Kill all the enemies by backstabbing them.",
	RoomGoal.Kind.KILL_ONE: "Solve the room with at most one enemy dying.",
	RoomGoal.Kind.NINJA: "Solve the room without any enemies noticing you or dying.",
	RoomGoal.Kind.TACTICIAN: "Kill all the enemies in the same turn.",
	RoomGoal.Kind.PUPPETEER: "Kill all the enemies without using your dagger.",
	RoomGoal.Kind.MOST_WANTED: "Have all the enemies chase you at the same time.",
}
const UNKNOWN := "?"
## The first rooms, where you still learn to play, only have a star for finishing.
const ONLY_FINISH: Array[int] = [1, 2]


## Each star of a room: [its bit, its name, how to get it]. `fewest` is in how few turns it can be done, as text.
static func of(room: int, fewest := UNKNOWN) -> Array[Array]:
	var all: Array[Array] = [[FINISH, "Solved", "Solve the room by reaching the exit."]]
	if not room in ONLY_FINISH:
		all.append([SHORTEST, "%s turns" % fewest, "Solve the room to reveal the fewest turns."
				if fewest == UNKNOWN else "Solve the room in %s turns." % fewest])
	var goals: Array = GOALS.get(room, [])
	for i in goals.size():
		all.append([bit(room, i), NAMES[goals[i]], HOW[goals[i]]])
	return all


## The bit of a goal of this room.
static func bit(room: int, goal: int) -> int:
	return GOAL << (GONE.get(room, 0) + goal)


static func how_many(room: int) -> int:
	return count(possible(room))


## The bits of the stars this room has.
static func possible(room: int) -> int:
	var all := 0
	for star in of(room):
		all |= star[0]
	return all


## What a run that got out earns.
static func earned(room: int, session: RoomSession) -> int:
	var got := FINISH
	if str(session.turns()) == BestTurns.tell(session.start()):
		got |= SHORTEST
	var goals: Array = GOALS.get(room, [])
	for i in goals.size():
		if RoomGoal.is_met(goals[i], session.run()):
			got |= bit(room, i)
	return got & possible(room)


static func count(got: int) -> int:
	var all := 0
	while got > 0:
		all += got & 1
		got >>= 1
	return all
