class_name Stars
extends RefCounted
## The stars of a room: one for getting out, one for doing it in the fewest turns, and in some
## rooms one for a goal. Which of them you have is kept as one number, a bit for each star.

const FINISH := 1
const SHORTEST := 2
const GOAL := 4
## Only goals that one of the shortest ways meets, so that all stars can be had in one run, and
## that you can also miss. tests/test_stars.gd checks both.
const GOALS: Dictionary[int, RoomGoal.Kind] = {
	7: RoomGoal.Kind.KILL_NONE, 8: RoomGoal.Kind.KILL_NONE, 9: RoomGoal.Kind.KILL_ALL,
	12: RoomGoal.Kind.KILL_NONE, 13: RoomGoal.Kind.NEVER_CHASED, 30: RoomGoal.Kind.KILL_ALL,
	31: RoomGoal.Kind.NEVER_CHASED, 15: RoomGoal.Kind.NO_DAGGER,
	16: RoomGoal.Kind.KILL_ALL, 41: RoomGoal.Kind.ONLY_DAGGER,
}
const NAMES: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Kill everyone", RoomGoal.Kind.KILL_NONE: "Kill no one",
	RoomGoal.Kind.NEVER_CHASED: "Never get chased", RoomGoal.Kind.NO_DAGGER: "Don't use the dagger",
	RoomGoal.Kind.ONLY_DAGGER: "Kill only with the dagger",
}
## The first rooms give all their stars for finishing.
const FREE: Array[int] = [1, 2, 3]


## Each star of a room: [its bit, what it is for]. `fewest` is the fewest turns, as text.
static func of(room: int, fewest: String) -> Array[Array]:
	var all: Array[Array] = [[FINISH, "Finish"],
		[SHORTEST, "Free" if room in FREE else "Finish in\n%s turns" % fewest]]
	if GOALS.has(room):
		all.append([GOAL, NAMES[GOALS[room]]])
	return all


static func how_many(room: int) -> int:
	return 3 if GOALS.has(room) else 2


## What a run that got out earns.
static func earned(room: int, session: RoomSession) -> int:
	var got := FINISH
	if room in FREE or str(session.turns()) == BestTurns.tell(session.start()):
		got |= SHORTEST
	if GOALS.has(room) and RoomGoal.is_met(GOALS[room], session.run()):
		got |= GOAL
	return got


static func count(got: int) -> int:
	return (got & 1) + (got >> 1 & 1) + (got >> 2 & 1)
