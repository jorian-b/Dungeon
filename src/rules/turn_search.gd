class_name TurnSearch
extends RefCounted
## Finds in how few turns a room can be won. Solver.fewest_turns is the way in.
##
## It is built the way a chess program keeps its positions:
##
## - A position is one number. Everything but where the hero stands (the enemies, the abilities
##   left, the spikes) is a "world", and each world met gets a number once. A position is the
##   number of its world and of the hero's tile, so knowing whether it was seen before is one
##   look in a table, and nothing has to be built to ask.
## - What never changes is worked out once: which tile lies next to which, how far each is from
##   the way out, where the spikes are.
## - What the enemies do in a turn in which they have nothing to do with the hero is played once
##   for each world, and kept with the tiles on which the hero would have been part of it. From
##   then on a step of the hero to any other tile is a sum, not a turn played by the rules.
## - It tries the positions first from which the way out is nearest, so it seldom tries them all.
##
## The third is Rules.turn_without_hero, which tells both. tests/test_rules.gd holds it against
## the turns the rules play.

const UNKNOWN := -1
const NEVER := -2
## No way to win is as long as this. A position and the turns to it are kept as one number.
const MOST_TURNS := 4096
## The four ways and standing still, in the order Solver tries them.
const MOVES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.ZERO]
const STAY := 4

var _size: Vector2i
var _tiles: int
## Whether the room has gates, which are walls for as long as they are shut.
var _gated: bool
## For each tile and each of the four ways: the tile there, or -1 if you can never go.
var _next_tile := PackedInt32Array()
## For each tile and each of the four ways: 1 if a gate is in the way when the gates are shut.
var _gate_ahead := PackedByteArray()
var _plates := PackedByteArray()
## For each tile: the turns it takes at least to the way out, or -1 if no path leads there.
var _far := PackedInt32Array()

## The worlds, by their code.
var _numbers := {}
## For each world: a state of it, with the hero anywhere. The rules never change a state they are
## given, so the search moves the hero of this one about and builds no state of its own.
var _states: Array[RoomState] = []
## For each world: the world after a turn that had nothing to do with the hero, UNKNOWN or NEVER.
var _quiet_next := PackedInt32Array()
## For each world with such a turn: 1 for every tile on which the hero would have to do with it.
var _minded: Array[PackedByteArray] = []
## For each world in a room with gates: 1 if they are shut while the hero is on no plate.
var _shut := PackedByteArray()

## For each world: 1 if it is won, or a shadow step can still be made in it, now or later.
var _can_jump := PackedByteArray()
## Where a step onto a tile where nobody stands leads, by world and tile: a position, or NEVER.
var _steps := {}

## The fewest turns found so far to each position.
var _turns := {}
## The positions still to try, each with the turns it took to it, by the fewest turns a way
## through them can take in all.
var _waiting: Array[PackedInt64Array] = []
var _least := 0


## Without `quick` it plays every turn by the rules, which is only good for checking the shortcut
## it takes otherwise.
static func fewest(start: RoomState, most_states: int, stop: Array = [], quick := true) -> int:
	var search := TurnSearch.new()
	search._read(start)
	return search._search(start, most_states, stop, quick)


func _read(room: RoomState) -> void:
	_size = room.size
	_tiles = _size.x * _size.y
	_gated = not room.gates.is_empty() or not room.fence_gates.is_empty()
	# The walls that are always there are the walls of the room with its gates taken out.
	var open := room.with_hero(room.hero)
	open.gates = {}
	open.fence_gates = {}
	# Nor does the Warden keep the exit shut for good.
	open.enemies = []
	var steps := Solver.steps_to_exit(room)
	for index in _tiles:
		var tile := _tile(index)
		_far.append(ceili(float(steps[tile]) / room.stride) if steps.has(tile) else -1)
		_plates.append(int(room.plates.has(tile)))
		for way in 4:
			var to := tile + MOVES[way]
			_next_tile.append(-1 if Rules._is_wall(open, to, tile) else _number(to))
			_gate_ahead.append(int(room.gates.has(to) or room.fence_gates.has(RoomState.between(tile, to))))


func _number(tile: Vector2i) -> int:
	return tile.y * _size.x + tile.x


func _tile(number: int) -> Vector2i:
	return Vector2i(number % _size.x, number / _size.x)


func _search(start: RoomState, most_states: int, stop: Array, quick: bool) -> int:
	# A copy, because the states it keeps are its own to move the hero about in.
	_file(_world(start.copy()), _number(start.hero), 0)
	while _least < _waiting.size():
		var bucket := _waiting[_least]
		if bucket.is_empty():
			_least += 1
			continue
		if (most_states > 0 and _turns.size() > most_states) or (not stop.is_empty() and stop[0]):
			return Solver.TOO_BIG
		var entry := bucket[-1]
		bucket.resize(bucket.size() - 1)
		var position := entry / MOST_TURNS
		var so_far := entry % MOST_TURNS
		# Reached in fewer turns since.
		if _turns[position] < so_far:
			continue
		var world := position / _tiles
		var at := position % _tiles
		var state := _states[world]
		if state.status == RoomState.Status.WON:
			return so_far
		# The state of this world stands for the hero on any tile, so it is put on this one.
		state.hero = _tile(at)
		var after := _alone(world) if quick else NEVER
		var shut := _gated and _shut[world] == 1 and _plates[at] == 0
		# Stepping off a cracked tile makes another world, wherever the step goes.
		var breaks := state.cracks.has(state.hero)
		for way in MOVES.size():
			var to := at
			if way < STAY:
				to = _next_tile[at * 4 + way]
				if shut and _gate_ahead[at * 4 + way] == 1 and not (to >= 0 and state.broken.has(_tile(to))
						and not state.fence_gates.has(RoomState.between(_tile(at), _tile(to)))):
					to = -1
				if to >= 0 and not state.fallen.is_empty() and state.fallen.has(_tile(to)):
					to = -1
			if to < 0:
				continue
			var plain := way == STAY or not breaks
			if plain and after >= 0 and _minded[world][to] == 0:
				_file(after, to, so_far + 1)
				continue
			# With nobody on the tile, a step there ends the same wherever it came from.
			var step := world * _tiles + to
			var known: int = _steps.get(step, UNKNOWN) if way < STAY and plain else UNKNOWN
			if known == NEVER:
				continue
			if known >= 0:
				_file(known / _tiles, known % _tiles, so_far + 1)
				continue
			# No turn has to be played to know how this one ends.
			if Rules.is_caught_at_once(state, _tile(to)):
				continue
			var keep := way < STAY and plain and state.stride == 1 and Rules._enemy_at(state, _tile(to)) == null
			var next := Rules.step(state, MOVES[way])
			if next == null or next.status == RoomState.Status.DEAD:
				if keep:
					_steps[step] = NEVER
				continue
			var next_world := _world(next)
			_file(next_world, _number(next.hero), so_far + 1)
			if keep:
				_steps[step] = next_world * _tiles + _number(next.hero)
		if state.shadow_steps > 0 or state.distracts > 0 or state.noises > 0:
			# Every ability asks for that, and it is the same answer for all of them.
			if not Rules.is_in_stealth(state):
				continue
			for action in Solver._actions(state):
				if action.kind == HeroAction.Kind.MOVE:
					continue
				var next := Rules.perform(state, action)
				if next != null and next.status != RoomState.Status.DEAD:
					# A shadow step takes no turn.
					_file(_world(next), _number(next.hero),
						so_far + (0 if action.kind == HeroAction.Kind.SHADOW_STEP else 1))
	return Solver.NO_WAY


## The number of the world of this state: a new one if it was not met before.
func _world(state: RoomState) -> int:
	var code := state.code_of_world()
	var number: int = _numbers.get(code, -1)
	if number < 0:
		number = _states.size()
		_numbers[code] = number
		_states.append(state)
		_quiet_next.append(UNKNOWN)
		_minded.append(PackedByteArray())
		_shut.append(0)
		if _gated:
			var hero := state.hero
			state.hero = Rules.NOWHERE
			_shut[number] = int(Rules.gates_closed(state))
			state.hero = hero
		_can_jump.append(int(state.status == RoomState.Status.WON or state.shadow_steps > 0))
	return number


## Puts a position among those to try, unless it was reached in as few turns before.
func _file(world: int, tile: int, turns: int) -> void:
	var position := world * _tiles + tile
	if _turns.get(position, turns + 1) <= turns:
		return
	_turns[position] = turns
	# The turns it takes at least from here. Never more than it really takes, or the answer would
	# no longer be the fewest: a turn moves the hero a stride at most, only a shadow step puts
	# them anywhere else, and no wall ever moves.
	var more := 0 if _can_jump[world] else _far[tile]
	if more < 0 or turns + more >= MOST_TURNS:
		return
	while _waiting.size() <= turns + more:
		_waiting.append(PackedInt64Array())
	_waiting[turns + more].append(position * MOST_TURNS + turns)
	# Never below where it is, as long as the line above keeps its word. If it ever does not,
	# this costs time, not the right answer.
	_least = mini(_least, turns + more)


## The world after a turn of this one that had nothing to do with the hero, or NEVER.
func _alone(world: int) -> int:
	if _quiet_next[world] == UNKNOWN:
		var turn := Rules.turn_without_hero(_states[world])
		_quiet_next[world] = NEVER
		if turn != null:
			_minded[world] = turn.asked
			turn.asked = PackedByteArray()
			_quiet_next[world] = _world(turn)
	return _quiet_next[world]
