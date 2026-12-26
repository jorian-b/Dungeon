class_name Solver
extends RefCounted
## Tries every possible way to play a room. Used to check rooms, not during play.

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## What fewest_turns says about a room that can't be won, and about one it gave up on.
const NO_WAY := -1
const TOO_BIG := -2


## The shortest solution, or an empty array if there is none.
static func solve(start: RoomState) -> Array[HeroAction]:
	var graph := _explore(start, true)
	var solution: Array[HeroAction] = []
	var key: String = graph.won
	while key != "" and graph.came_from[key] != null:
		solution.push_front(graph.came_from[key][1])
		key = graph.came_from[key][0]
	return solution


## In how few turns the room can be won, counted as the game counts them: a shadow step takes
## none. With a limit it gives up on a room where it has to try more states than that, so it can
## be asked while someone waits. It also gives up as soon as `stop` holds true, which another
## thread can put there.
##
## TurnSearch tells how.
static func fewest_turns(start: RoomState, most_states: int, stop: Array = []) -> int:
	return TurnSearch.fewest(start, most_states, stop)


## Everything you can do here and survive: each [action, state after, its key].
static func ways_on(from: RoomState) -> Array[Array]:
	var ways: Array[Array] = []
	for action in _actions(from):
		# Rules says no to this too, but only after copying the whole room.
		if action.kind == HeroAction.Kind.MOVE and action.direction != Rules.WAIT \
				and Rules._is_wall(from, from.hero + action.direction, from.hero):
			continue
		var to := Rules.perform(from, action)
		if to != null and to.status != RoomState.Status.DEAD:
			ways.append([action, to, to.key()])
	return ways


## How many steps each tile is from the way out, if nobody stood in the way and every gate were
## open. A tile that is not in it has no way there on foot.
static func steps_to_exit(room: RoomState) -> Dictionary[Vector2i, int]:
	var far: Dictionary[Vector2i, int] = {room.exit: 0}
	var queue: Array[Vector2i] = [room.exit]
	var inside := Rect2i(Vector2i.ZERO, room.size)
	var index := 0
	while index < queue.size():
		var tile := queue[index]
		index += 1
		for direction in DIRECTIONS:
			var next := tile + direction
			if inside.has_point(next) and not room.walls.has(next) and not far.has(next) \
					and not room.fences.has(RoomState.between(tile, next)):
				far[next] = far[tile] + 1
				queue.append(next)
	return far


## True if the player can reach a point where they are not caught yet, but can no longer win.
## With a limit, a room with more states than that counts as one where you can't.
static func can_get_stuck(start: RoomState, most_states := 0) -> bool:
	var graph := _explore(start, false, most_states)
	if graph.is_empty():
		return false
	# Walk back from every win. Any state still in play that this misses is hopeless.
	var hopeful := {}
	var queue: Array = graph.wins.duplicate()
	while not queue.is_empty():
		var key: String = queue.pop_back()
		if hopeful.has(key):
			continue
		hopeful[key] = true
		queue.append_array(graph.parents.get(key, []))
	for key in graph.playing:
		if not hopeful.has(key):
			return true
	return false


static func _actions(state: RoomState) -> Array[HeroAction]:
	var actions: Array[HeroAction] = []
	for direction in DIRECTIONS:
		actions.append(HeroAction.move(direction))
	actions.append(HeroAction.move(Rules.WAIT))
	if state.shadow_steps > 0:
		for enemy in state.enemies:
			actions.append(HeroAction.shadow_step(enemy.id))
	if state.distracts > 0:
		for direction in DIRECTIONS:
			actions.append(HeroAction.distract(direction))
	if state.noises > 0:
		for direction in DIRECTIONS:
			actions.append(HeroAction.noise(direction))
	return actions


static func _explore(start: RoomState, stop_at_win: bool, most_states := 0) -> Dictionary:
	var came_from := {start.key(): null}
	var parents := {}
	var playing: Array[String] = []
	var wins: Array[String] = []
	var queue: Array[RoomState] = [start]
	var keys: Array[String] = [start.key()]
	var index := 0
	while index < queue.size():
		if most_states > 0 and queue.size() > most_states:
			return {}
		var state := queue[index]
		var key := keys[index]
		index += 1
		if state.status == RoomState.Status.WON:
			wins.append(key)
			if stop_at_win:
				break
		if state.status != RoomState.Status.PLAYING:
			continue
		playing.append(key)
		for action in _actions(state):
			var next := Rules.perform(state, action)
			if next == null or next.status == RoomState.Status.DEAD:
				continue
			var next_key := next.key()
			parents.get_or_add(next_key, []).append(key)
			if not came_from.has(next_key):
				came_from[next_key] = [key, action]
				queue.append(next)
				keys.append(next_key)
	return {
		"came_from": came_from, "parents": parents, "playing": playing, "wins": wins,
		"won": wins[0] if not wins.is_empty() else "",
	}
