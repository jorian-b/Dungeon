class_name Stars
extends RefCounted
## The stars of a room: one for getting out, one for doing it in the fewest turns, and in some
## rooms one for a goal. Which of them you have is kept as one number, a bit for each star.

const FINISH := 1
const SHORTEST := 2
const GOAL := 4
## Only goals that you can also miss. tests/test_stars.gd checks that.
const GOALS: Dictionary[int, RoomGoal.Kind] = {
	7: RoomGoal.Kind.KILL_NONE, 8: RoomGoal.Kind.KILL_NONE, 9: RoomGoal.Kind.KILL_ALL,
	12: RoomGoal.Kind.KILL_NONE, 13: RoomGoal.Kind.NEVER_CHASED, 30: RoomGoal.Kind.KILL_ALL,
	31: RoomGoal.Kind.NEVER_CHASED, 15: RoomGoal.Kind.NO_DAGGER,
	16: RoomGoal.Kind.KILL_ALL, 41: RoomGoal.Kind.ONLY_DAGGER,
	6: RoomGoal.Kind.KILL_NONE, 27: RoomGoal.Kind.KILL_ALL, 11: RoomGoal.Kind.KILL_ALL,
	20: RoomGoal.Kind.KILL_NONE, 21: RoomGoal.Kind.NO_DAGGER,
}
## The fewest turns with the goal, where it takes longer than just getting out.
const GOAL_TURNS: Dictionary[int, int] = {6: 20, 27: 18, 11: 17, 20: 20, 21: 18}
const NAMES: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Kill all", RoomGoal.Kind.KILL_NONE: "No kills",
	RoomGoal.Kind.NEVER_CHASED: "Undetected", RoomGoal.Kind.NO_DAGGER: "No dagger",
	RoomGoal.Kind.ONLY_DAGGER: "Dagger only",
}
## The first rooms, where you still learn to play, only have a star for finishing.
const ONLY_FINISH: Array[int] = [1, 2]


## Each star of a room: [its bit, what it is for].
static func of(room: int) -> Array[Array]:
	var all: Array[Array] = [[FINISH, "Finish"]]
	if not room in ONLY_FINISH:
		all.append([SHORTEST, "Fastest"])
	if GOALS.has(room):
		all.append([GOAL, NAMES[GOALS[room]]])
	return all


## In how few turns it can be done. `fewest` is the number for just getting out, as text. If the goal takes longer it
## tells both.
static func tell(room: int, fewest: String) -> String:
	if not GOAL_TURNS.has(room):
		return "%s turns" % fewest
	return "Fastest: %s turns\n%s: %d turns" % [fewest, NAMES[GOALS[room]], GOAL_TURNS[room]]


static func how_many(room: int) -> int:
	return count(possible(room))


## The bits of the stars this room has.
static func possible(room: int) -> int:
	if room in ONLY_FINISH:
		return FINISH
	return FINISH | SHORTEST | (GOAL if GOALS.has(room) else 0)


## What a run that got out earns. A run that met the goal is also the fastest if the goal can't be met faster, so
## all stars can be had in one run.
static func earned(room: int, session: RoomSession) -> int:
	var got := FINISH
	if str(session.turns()) == BestTurns.tell(session.start()):
		got |= SHORTEST
	if GOALS.has(room) and RoomGoal.is_met(GOALS[room], session.run()):
		got |= GOAL
		if session.turns() == GOAL_TURNS.get(room, -1):
			got |= SHORTEST
	return got & possible(room)


static func count(got: int) -> int:
	return (got & 1) + (got >> 1 & 1) + (got >> 2 & 1)
