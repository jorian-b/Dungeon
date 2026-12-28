class_name RoomGoal
extends RefCounted
## What a room can ask of you on top of getting out.

## ONLY_DAGGER is KILL_ALL with nothing but the dagger. KILL_ONE is one at most: none is fine too.
## NINJA is NEVER_CHASED and KILL_NONE in one. An enemy that comes to look at a noise has not noticed you.
## TACTICIAN is KILL_ALL with all of them in the same turn, PUPPETEER is KILL_ALL without the dagger.
## MOST_WANTED is having everyone the room began with after you at once. That has to happen, the others are lost when something does.
enum Kind { KILL_ALL, KILL_NONE, NEVER_CHASED, NO_DAGGER, ONLY_DAGGER, KILL_ONE, NINJA, TACTICIAN, PUPPETEER, MOST_WANTED }
const MUST_HAPPEN: Array[Kind] = [Kind.MOST_WANTED]


## Whether a run met the goal: every state of it, from the start until you are out.
static func is_met(goal: Kind, run: Array[RoomState]) -> bool:
	if goal in MUST_HAPPEN:
		return run.any(func(state: RoomState) -> bool: return happens(goal, run[0], state))
	for i in range(1, run.size()):
		if breaks(goal, run[0], run[i - 1], run[i]):
			return false
	return true


## Whether a goal that MUST_HAPPEN does in this state, in a room that began as `start`.
static func happens(goal: Kind, start: RoomState, state: RoomState) -> bool:
	return (goal == Kind.MOST_WANTED and not start.enemies.is_empty() and state.enemies.size() == start.enemies.size()
			and state.enemies.all(func(enemy: EnemyState) -> bool: return enemy.mode == EnemyState.Mode.CHASING))


## Whether this one step spoils the goal for good, in a room that began as `start`. Nothing spoils one that MUST_HAPPEN.
static func breaks(goal: Kind, start: RoomState, before: RoomState, after: RoomState) -> bool:
	if goal in MUST_HAPPEN:
		return false
	if goal in [Kind.KILL_ALL, Kind.ONLY_DAGGER, Kind.TACTICIAN, Kind.PUPPETEER] and after.status == RoomState.Status.WON and not after.enemies.is_empty():
		return true
	if goal == Kind.NINJA:
		return breaks(Kind.NEVER_CHASED, start, before, after) or breaks(Kind.KILL_NONE, start, before, after)
	match goal:
		Kind.KILL_ALL:
			return false
		Kind.NEVER_CHASED:
			return after.enemies.any(func(enemy: EnemyState) -> bool: return enemy.mode == EnemyState.Mode.CHASING)
		Kind.KILL_ONE:
			return start.enemies.size() - after.enemies.size() > 1
		Kind.TACTICIAN:
			return after.enemies.size() < before.enemies.size() and not after.enemies.is_empty()
	for enemy in before.enemies:
		if after.enemies.any(func(other: EnemyState) -> bool: return other.id == enemy.id):
			continue
		# A stab takes you to where the enemy stood. Spikes and gates do not.
		var stabbed := after.hero == enemy.pos
		if goal == Kind.KILL_NONE or (goal in [Kind.NO_DAGGER, Kind.PUPPETEER]) == stabbed:
			return true
	return false
