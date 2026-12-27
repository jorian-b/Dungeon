class_name Stars
extends RefCounted
## The stars of a room: one for getting out, one for doing it in the fewest turns, and in some rooms one or two for
## goals. Which of them you have is kept as one number, a bit for each star.

const FINISH := 1
const SHORTEST := 2
## The bit of the first goal. The second one has the next bit.
const GOAL := 4
## Only goals that you can also miss. tests/test_stars.gd checks that. The order is that of the saved bits: a new
## goal comes last. Two goals of one room may need two runs.
const GOALS: Dictionary[int, Array] = {
	6: [RoomGoal.Kind.KILL_NONE], 27: [RoomGoal.Kind.KILL_ALL],
	7: [RoomGoal.Kind.KILL_NONE, RoomGoal.Kind.KILL_ALL], 8: [RoomGoal.Kind.KILL_NONE, RoomGoal.Kind.NEVER_CHASED],
	9: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.NO_DAGGER], 11: [RoomGoal.Kind.KILL_ALL],
	12: [RoomGoal.Kind.KILL_NONE], 13: [RoomGoal.Kind.NEVER_CHASED], 31: [RoomGoal.Kind.NEVER_CHASED],
	15: [RoomGoal.Kind.NO_DAGGER, RoomGoal.Kind.KILL_ALL], 16: [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.KILL_NONE],
	20: [RoomGoal.Kind.KILL_NONE], 41: [RoomGoal.Kind.ONLY_DAGGER, RoomGoal.Kind.KILL_NONE],
	21: [RoomGoal.Kind.NO_DAGGER],
}
## The fewest turns with a goal, where it takes longer than just getting out.
const GOAL_TURNS: Dictionary[int, Dictionary] = {
	6: {RoomGoal.Kind.KILL_NONE: 20}, 27: {RoomGoal.Kind.KILL_ALL: 18}, 7: {RoomGoal.Kind.KILL_ALL: 15},
	8: {RoomGoal.Kind.NEVER_CHASED: 21}, 11: {RoomGoal.Kind.KILL_ALL: 17}, 15: {RoomGoal.Kind.KILL_ALL: 18},
	16: {RoomGoal.Kind.KILL_NONE: 15}, 20: {RoomGoal.Kind.KILL_NONE: 20}, 41: {RoomGoal.Kind.KILL_NONE: 12},
	21: {RoomGoal.Kind.NO_DAGGER: 18},
}
const NAMES: Dictionary[RoomGoal.Kind, String] = {
	RoomGoal.Kind.KILL_ALL: "Massacre", RoomGoal.Kind.KILL_NONE: "No kills",
	RoomGoal.Kind.NEVER_CHASED: "Undetected", RoomGoal.Kind.NO_DAGGER: "Pacifist",
	RoomGoal.Kind.ONLY_DAGGER: "Dagger only",
}
## The first rooms, where you still learn to play, only have a star for finishing.
const ONLY_FINISH: Array[int] = [1, 2]


## Each star of a room: [its bit, what it is for].
static func of(room: int) -> Array[Array]:
	var all: Array[Array] = [[FINISH, "Finish"]]
	if not room in ONLY_FINISH:
		all.append([SHORTEST, "Fastest"])
	var goals: Array = GOALS.get(room, [])
	for i in goals.size():
		all.append([GOAL << i, NAMES[goals[i]]])
	return all


## In how few turns it can be done. `fewest` is the number for just getting out, as text. A goal that takes longer is
## told too.
static func tell(room: int, fewest: String) -> String:
	if not GOAL_TURNS.has(room):
		return "%s turns" % fewest
	var text := "Fastest: %s turns" % fewest
	for goal: RoomGoal.Kind in GOAL_TURNS[room]:
		text += "\n%s: %d turns" % [NAMES[goal], GOAL_TURNS[room][goal]]
	return text


static func how_many(room: int) -> int:
	return count(possible(room))


## The bits of the stars this room has.
static func possible(room: int) -> int:
	var all := 0
	for star in of(room):
		all |= star[0]
	return all


## What a run that got out earns. A run that met a goal is also the fastest if that goal can't be met faster, so a
## goal never costs you the star for the fewest turns.
static func earned(room: int, session: RoomSession) -> int:
	var got := FINISH
	if str(session.turns()) == BestTurns.tell(session.start()):
		got |= SHORTEST
	var goals: Array = GOALS.get(room, [])
	for i in goals.size():
		if RoomGoal.is_met(goals[i], session.run()):
			got |= GOAL << i
			if session.turns() == GOAL_TURNS.get(room, {}).get(goals[i], -1):
				got |= SHORTEST
	return got & possible(room)


static func count(got: int) -> int:
	return (got & 1) + (got >> 1 & 1) + (got >> 2 & 1) + (got >> 3 & 1)
