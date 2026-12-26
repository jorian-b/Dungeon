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
##   for each world, and kept with the tiles they mind in that turn. From then on a step of the
##   hero to any other tile is a sum, not a turn played by the rules.
## - It tries the positions first from which the way out is nearest, so it seldom tries them all.
##
## The third rests on this: a patrol, and a guard or a hunter at its post, only minds the tile it
## stands on and what it looks at, before and after its step. Away from its post one minds all
## around it. If the hero ends the turn on none of those tiles, and on no spikes and not at the
## way out, the enemies do what they would have done alone. Anything else is left to the rules: a
## boss, anyone who is not calm, a distraction, a dash, and every room with a gate, where a plate
## under the hero changes where enemies can go. tests/test_room_writer.gd holds it against the
## rules.

const UNKNOWN := -1
const NEVER := -2
## No way to win is as long as this. A position and the turns to it are kept as one number.
const MOST_TURNS := 4096
## The four ways and standing still, in the order Solver tries them.
const MOVES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.ZERO]
const STAY := 4
const QUIET_KINDS: Array[EnemyState.Kind] = [EnemyState.Kind.GUARD, EnemyState.Kind.PATROL, EnemyState.Kind.HUNTER]

var _size: Vector2i
var _tiles: int
var _exit: int
## Whether walls can open and shut. Then the rules are asked where you can go, every time.
var _gated: bool
## For each tile and each of the four ways: the tile there, or -1 if you can't go.
var _next_tile := PackedInt32Array()
## For each tile: the turns it takes at least to the way out, or -1 if no path leads there.
var _far := PackedInt32Array()
var _spikes := PackedByteArray()

## The worlds, by their code.
var _numbers := {}
## For each world: a state of it, with the hero anywhere.
var _states: Array[RoomState] = []
## For each world: the world after a turn that had nothing to do with the hero, UNKNOWN or NEVER.
var _quiet_next := PackedInt32Array()
## For each world with such a turn: 1 for every tile on which the hero would have to do with it.
var _minded: Array[PackedByteArray] = []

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
	_exit = _number(room.exit)
	_gated = not room.gates.is_empty() or not room.fence_gates.is_empty()
	var steps := Solver.steps_to_exit(room)
	for index in _tiles:
		var tile := _tile(index)
		_far.append(ceili(float(steps[tile]) / room.stride) if steps.has(tile) else -1)
		_spikes.append(int(room.spikes.has(tile)))
		for way in 4:
			var to := tile + MOVES[way]
			_next_tile.append(-1 if Rules._is_wall(room, to, tile) else _number(to))


func _number(tile: Vector2i) -> int:
	return tile.y * _size.x + tile.x


func _tile(number: int) -> Vector2i:
	return Vector2i(number % _size.x, number / _size.x)


func _search(start: RoomState, most_states: int, stop: Array, quick: bool) -> int:
	_file(_world(start), _number(start.hero), 0)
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
		# Only made if the rules have to be asked.
		var here: RoomState = state.with_hero(_tile(at)) if _gated else null
		var after := _quiet_next[world] if quick else NEVER
		for way in MOVES.size():
			var to := at
			if way < STAY:
				to = _next_tile[at * 4 + way]
				if _gated:
					to = -1 if Rules._is_wall(here, here.hero + MOVES[way], here.hero) else _number(here.hero + MOVES[way])
			if to < 0:
				continue
			if after >= 0 and _minded[world][to] == 0 and to != _exit and _spikes[to] == 0:
				_file(after, to, so_far + 1)
				continue
			# With nobody on the tile, a step there ends the same wherever it came from.
			var step := world * _tiles + to
			var known: int = _steps.get(step, UNKNOWN) if way < STAY else UNKNOWN
			if known == NEVER:
				continue
			if known >= 0:
				_file(known / _tiles, known % _tiles, so_far + 1)
				continue
			if here == null:
				here = state.with_hero(_tile(at))
			var keep := way < STAY and state.stride == 1 and Rules._enemy_at(state, _tile(to)) == null
			var next := Rules.step(here, MOVES[way])
			if next == null or next.status == RoomState.Status.DEAD:
				if keep:
					_steps[step] = NEVER
				continue
			var next_world := _world(next)
			_file(next_world, _number(next.hero), so_far + 1)
			if keep:
				_steps[step] = next_world * _tiles + _number(next.hero)
			if after == UNKNOWN:
				_learn(world, next_world, next)
				after = _quiet_next[world] if quick else NEVER
		if state.shadow_steps > 0 or state.distracts > 0 or state.noises > 0:
			if here == null:
				here = state.with_hero(_tile(at))
			# Every ability asks for that, and it is the same answer for all of them.
			if not Rules.is_in_stealth(here):
				continue
			for action in Solver._actions(here):
				if action.kind == HeroAction.Kind.MOVE:
					continue
				var next := Rules.perform(here, action)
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
		# Hitting the Bell Ringer gives the shadow steps back.
		_can_jump.append(int(state.status == RoomState.Status.WON or state.shadow_steps > 0 or (state.kit.x > 0
			and state.enemies.any(func(enemy: EnemyState) -> bool: return enemy.kind == EnemyState.Kind.RINGER))))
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


## Takes in a turn that the rules played from this world: this came of it.
func _learn(world: int, next_world: int, after: RoomState) -> void:
	var before := _states[world]
	if _gated or before.stride != 1 or before.distracted != 0 or not _all_calm(before.enemies):
		# Nothing the hero does changes that.
		_quiet_next[world] = NEVER
		return
	if after.status != RoomState.Status.PLAYING or after.enemies.size() != before.enemies.size() \
			or not after.hurt.is_empty() or not after.beaten.is_empty() or not _all_calm(after.enemies):
		return
	var minded := PackedByteArray()
	minded.resize(_tiles)
	for enemy: EnemyState in before.enemies + after.enemies:
		_mind(before, enemy, minded)
	# Only a turn in which the hero had nothing to do with them shows what the enemies do alone.
	var hero := _number(after.hero)
	if minded[hero] == 0 and hero != _exit and _spikes[hero] == 0:
		_quiet_next[world] = next_world
		_minded[world] = minded


static func _all_calm(enemies: Array[EnemyState]) -> bool:
	for enemy in enemies:
		# Only those whose ways _mind knows. Anyone new is left to the rules until it does.
		if enemy.mode != EnemyState.Mode.CALM or not enemy.kind in QUIET_KINDS:
			return false
	return true


## Marks the tiles on which this calm enemy would have to do with the hero.
func _mind(room: RoomState, enemy: EnemyState, minded: PackedByteArray) -> void:
	minded[_number(enemy.pos)] = 1
	var at_post := enemy.kind == EnemyState.Kind.PATROL or enemy.pos == enemy.post
	for way in 4:
		# At its post it only minds what is in front of it. On its way back it may turn anywhere.
		if at_post and MOVES[way] != enemy.facing:
			continue
		var tile := enemy.pos + MOVES[way]
		if Rect2i(Vector2i.ZERO, _size).has_point(tile):
			minded[_number(tile)] = 1
		# A hunter looks all the way down the line.
		while enemy.kind == EnemyState.Kind.HUNTER and not Rules._is_wall(room, tile, tile - MOVES[way]):
			minded[_number(tile)] = 1
			tile += MOVES[way]
