class_name Stars
extends RefCounted
## The stars of a room: one for getting out, one for doing it in the fewest turns, and in some rooms one or two for
## goals. Which of them you have is kept as one number, a bit for each star.

const FINISH := 1
const SHORTEST := 2
## The bit of the first goal. The second one has the next bit.
const GOAL := 4
## Only goals that you can also miss. tools/check_goals.gd tells which are not. The order is that of the saved bits: a new
## goal comes last. Two goals of one room may need two runs,
## and only side rooms have two.
## A variable only so that the tests can bring goals of their own.
static var GOALS: Dictionary[int, Array] = {
	6: [RoomGoal.Kind.KILL_NONE], 27: [RoomGoal.Kind.KILL_ALL], 42: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.ONLY_DAGGER],
	7: [RoomGoal.Kind.KILL_ALL], 8: [RoomGoal.Kind.NEVER_CHASED],
	9: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.NO_DAGGER], 11: [RoomGoal.Kind.KILL_ALL],
	15: [RoomGoal.Kind.NO_DAGGER, RoomGoal.Kind.KILL_ALL], 16: [RoomGoal.Kind.KILL_NONE],
	43: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.KILL_NONE], 44: [RoomGoal.Kind.KILL_NONE, RoomGoal.Kind.KILL_ALL],
	45: [RoomGoal.Kind.NEVER_CHASED, RoomGoal.Kind.ONLY_DAGGER],
	20: [RoomGoal.Kind.KILL_NONE], 41: [RoomGoal.Kind.KILL_NONE],
	21: [RoomGoal.Kind.NO_DAGGER],
}
const NAMES: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Massacre", RoomGoal.Kind.KILL_NONE: "Pacifist",
	RoomGoal.Kind.NEVER_CHASED: "Undetected", RoomGoal.Kind.NO_DAGGER: "Clean hands",
	RoomGoal.Kind.ONLY_DAGGER: "Backstabber",
}
## What to do for each, for whoever taps its skull.
const HOW: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Kill all the enemies.",
	RoomGoal.Kind.KILL_NONE: "Solve the room without any enemies dying.",
	RoomGoal.Kind.NEVER_CHASED: "Solve the room without any enemies noticing you.",
	RoomGoal.Kind.NO_DAGGER: "Solve the room without using your dagger.",
	RoomGoal.Kind.ONLY_DAGGER: "Kill all the enemies by backstabbing them.",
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
		all.append([GOAL << i, NAMES[goals[i]], HOW[goals[i]]])
	return all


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
			got |= GOAL << i
	return got & possible(room)


static func count(got: int) -> int:
	return (got & 1) + (got >> 1 & 1) + (got >> 2 & 1) + (got >> 3 & 1)
