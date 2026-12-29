class_name Rules
extends RefCounted
## The rules of a turn. No randomness: the same moves always give the same result.

const WAIT := Vector2i.ZERO
## Enemy turns a distraction lasts, counting the one in which it happens.
const DISTRACTION := 4
## While at least this many are left, even an enemy that spotted the hero is too slow to follow.
const STUNNED := 3
## An enemy this many steps or fewer from a noise walks to it. The others only look, for as
## long as a distraction lasts. 0 for only looking. After changing this, run tools/count_turns.gd.
const NOISE_REACH := 2
## How many hits the bull takes.
const BULL_HITS := 3
## How many moves you have to hit the bull after it ran into something.
const STUCK := 3
## How many hits the Bell Ringer takes.
const RINGER_HITS := 3
## How many hits the Warden takes: two from gates, which each take armour off him, and a last one
## from anything.
const WARDEN_HITS := 3
const LOOK_ORDER: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Outside every room, for a turn that has nothing to do with the hero.
const NOWHERE := Vector2i(-9, -9)


## Does any action and returns the new state, or null if it is not allowed.
static func perform(state: RoomState, action: HeroAction) -> RoomState:
	match action.kind:
		HeroAction.Kind.SHADOW_STEP:
			return _shadow_step(state, action.enemy_id)
		HeroAction.Kind.DISTRACT:
			return _distract(state, action.direction)
		HeroAction.Kind.NOISE:
			return _make_noise(state, action.direction)
	return step(state, action.direction)


## Nobody chases the hero or looks at it. A hunter that lost the hero may still be on its way.
## Whether this ability can be used now, on anyone or in any direction.
static func can_use(state: RoomState, kind: HeroAction.Kind) -> bool:
	if state.uses(kind) < 1 or not is_in_stealth(state):
		return false
	if kind == HeroAction.Kind.SHADOW_STEP:
		return state.enemies.any(func(enemy: EnemyState) -> bool: return shadow_step_target(state, enemy) != null)
	return not state.enemies.is_empty()


## Shadow step, distract and noise only work from stealth.
static func is_in_stealth(state: RoomState) -> bool:
	return state.status == RoomState.Status.PLAYING and state.enemies.all(
		func(enemy: EnemyState) -> bool:
			return enemy.mode != EnemyState.Mode.CHASING and not state.hero in watched_tiles(state, enemy))


## Where a shadow step to this enemy lands, or null if it is not possible. Raised spikes are
## possible too, and deadly, and so is the tile right in front of another enemy.
static func shadow_step_target(state: RoomState, enemy: EnemyState) -> Variant:
	var to := enemy.pos - enemy.facing
	if _is_shut(state, to, enemy.pos) or to == state.exit or to == state.hero or _enemy_at(state, to) != null:
		return null
	return to


## Plays one turn and returns the new state, or null if the action is not allowed.
## WAIT or a direction. The given state is never changed.
static func step(state: RoomState, action: Vector2i) -> RoomState:
	if state.status != RoomState.Status.PLAYING:
		return null
	# Asked before the whole room is copied for nothing.
	if action != WAIT:
		var to := state.hero + action
		var enemy := _enemy_at(state, to)
		if _is_shut(state, to, state.hero) or (enemy != null and enemy.facing != action):
			return null
	var next := state.copy()
	if action != WAIT:
		_move_hero(next, action)
		_close_gates(next)
		if next.status == RoomState.Status.PLAYING:
			_run_on(next, action)
		if next.status == RoomState.Status.DEAD:
			return next
	if next.hero == next.exit:
		next.status = RoomState.Status.WON
		return next
	if next.spikes_up() and next.spikes.has(next.hero):
		next.status = RoomState.Status.DEAD
		return next
	_end_turn(next)
	return next


## The enemies' turn as it goes when the hero has nothing to do with it, played with the hero out
## of the room. `asked` of what it returns tells where that holds: a hero who takes a single step
## onto a tile that is not marked there, or waits on one, gets this very turn. Null if no turn is
## the same for that many tiles. A hero who steps off crust changes the room, so for
## them it does not hold. The search for the fewest turns plays a turn once this way,
## where it would play it for every tile.
static func turn_without_hero(state: RoomState) -> RoomState:
	if state.status != RoomState.Status.PLAYING or state.stride != 1:
		return null
	var next := state.copy()
	next.hero = NOWHERE
	# A gate that has yet to come down on someone does so before the first enemy moves if the hero
	# stepped away, and after it if they waited.
	for enemy in next.enemies:
		if is_closed(next, enemy.pos):
			return null
	next.asked.resize(next.size.x * next.size.y)
	# Where the hero matters without anyone asking: nobody steps onto an enemy just like that,
	# and these tiles do something to whoever stands on them.
	_ask(next, next.exit)
	for enemy in next.enemies:
		_ask(next, enemy.pos)
	for tiles: Dictionary in [next.plates, next.gates, next.spikes]:
		for tile: Vector2i in tiles:
			_ask(next, tile)
	_end_turn(next)
	return next


## Whether a hero who steps onto this tile, or waits on it, is caught before anything else can
## happen: someone who can strike looks right at it. The search for the fewest turns asks this
## where it would play the whole turn to find the same. Only tells of a single step that the
## rules allow.
static func is_caught_at_once(state: RoomState, tile: Vector2i) -> bool:
	if state.stride != 1 or tile == state.exit or _enemy_at(state, tile) != null:
		return false
	for enemy in state.enemies:
		# A boss has ways of its own, and a gate may still come down on whoever stands in one.
		if (enemy.pos + enemy.facing == tile and not enemy.is_boss() and not is_dazed(state, enemy)
				and not state.gates.has(enemy.pos)):
			return true
	return false


## Whether the hero stands here. All that an enemy's turn wants to know about where the hero is,
## it asks here, so that turn_without_hero can tell what was asked.
static func _hero_at(room: RoomState, tile: Vector2i) -> bool:
	if not room.asked.is_empty():
		_ask(room, tile)
	return room.hero == tile


static func _ask(room: RoomState, tile: Vector2i) -> void:
	if tile.x >= 0 and tile.y >= 0 and tile.x < room.size.x and tile.y < room.size.y:
		room.asked[tile.y * room.size.x + tile.x] = 1


## Does not use a turn, so the hero can backstab before the enemy moves on.
static func _shadow_step(state: RoomState, enemy_id: int) -> RoomState:
	if state.shadow_steps < 1 or not is_in_stealth(state):
		return null
	for enemy in state.enemies:
		if enemy.id == enemy_id:
			var to: Variant = shadow_step_target(state, enemy)
			if to == null:
				return null
			var next := state.copy()
			_wear_down(next, next.hero)
			next.hero = to
			next.shadow_steps -= 1
			if next.spikes_up() and next.spikes.has(to):
				next.status = RoomState.Status.DEAD
			_close_gates(next)
			# It takes no turn, but whoever stands in front of an enemy is caught.
			for other in next.enemies:
				if _strikes(next, other):
					_catch_hero(next, other)
			return next
	return null


## Every enemy looks one way and stands still, until it wears off and they look back.
static func _distract(state: RoomState, direction: Vector2i) -> RoomState:
	if not can_use(state, HeroAction.Kind.DISTRACT):
		return null
	var next := state.copy()
	next.distracts -= 1
	_turn_heads(next, func(_enemy: EnemyState) -> Vector2i: return direction)
	_end_turn(next)
	return next


## Everyone looks the way `look` says, and the distraction starts.
static func _turn_heads(room: RoomState, look: Callable) -> void:
	for enemy in room.enemies:
		if room.distracted == 0 or enemy.mode != EnemyState.Mode.CALM:
			enemy.facing_before = enemy.facing
		enemy.facing = look.call(enemy)
		enemy.mode = EnemyState.Mode.CALM
		enemy.target = enemy.pos
		enemy.heading = Vector2i.ZERO
	room.distracted = DISTRACTION


## Every enemy looks at the place where a pebble lands, until that wears off. Those close to it stand
## still for a moment and then walk there, the way they come to the bell. The bull and the Bell Ringer
## only look.
static func _make_noise(state: RoomState, direction: Vector2i) -> RoomState:
	if not can_use(state, HeroAction.Kind.NOISE):
		return null
	var next := state.copy()
	next.noises -= 1
	var at := pebble_lands(next, direction)
	_turn_heads(next, _towards.bind(at, direction))
	var coming := called_to(next, at)
	for enemy in next.enemies:
		if enemy.id in coming:
			enemy.mode = EnemyState.Mode.CALLED
			enemy.target = at
	_end_turn(next)
	return next


## The ids of the enemies near enough to walk to a pebble that lands here. The others only look.
static func called_to(room: RoomState, at: Vector2i) -> Array[int]:
	# One look around where it landed, for all of them.
	var near := _steps_to(room, at, NOWHERE, true, NOISE_REACH)
	var coming: Array[int] = []
	for enemy in room.enemies:
		if (not enemy.kind in [EnemyState.Kind.BULL, EnemyState.Kind.RINGER] and enemy.pos != at
				and near.has(enemy.pos)):
			coming.append(enemy.id)
	return coming


## Where a pebble thrown from the hero comes down: against the first wall that way.
static func pebble_lands(room: RoomState, thrown: Vector2i) -> Vector2i:
	var tile := room.hero
	while not _is_wall(room, tile + thrown, tile) and tile + thrown != room.exit:
		tile += thrown
	return tile


## The way to look at a tile, even through a wall. If two ways are as good, it keeps the one it
## already looks, or else looks sideways. A pebble on its own tile hit the wall the way it was thrown.
static func _towards(enemy: EnemyState, tile: Vector2i, thrown: Vector2i) -> Vector2i:
	var way := tile - enemy.pos
	var sideways := Vector2i(signi(way.x), 0)
	var along := Vector2i(0, signi(way.y))
	if way == Vector2i.ZERO:
		return thrown
	if absi(way.x) == absi(way.y):
		return along if enemy.facing == along else sideways
	return sideways if absi(way.x) > absi(way.y) else along


static func _end_turn(room: RoomState) -> void:
	for enemy: EnemyState in room.enemies.duplicate():
		# A gate may have crushed it before its turn.
		if enemy in room.enemies:
			_act(room, enemy)
			_close_gates(room)
	room.distracted = maxi(0, room.distracted - 1)
	# Enemies may have walked onto raised spikes, or stand on spikes that rise now.
	if room.spikes_up():
		_trigger_spikes(room, false)
	room.turn += 1
	if room.spikes_up():
		_trigger_spikes(room, true)


## Too distracted to catch the hero. It can still spot the hero and start a chase.
static func is_dazed(room: RoomState, enemy: EnemyState) -> bool:
	return room.distracted >= STUNNED or (room.distracted > 0 and enemy.mode == EnemyState.Mode.CALM)


## Chasing, or on its way back to its post. It can walk up to the hero without striking yet, so
## there is still a moment to get away.
static func is_away(enemy: EnemyState) -> bool:
	if enemy.kind == EnemyState.Kind.RINGER:
		return false
	return (enemy.mode != EnemyState.Mode.CALM
		or (enemy.kind != EnemyState.Kind.PATROL and enemy.pos != enemy.post))


## The tile where an enemy strikes after it has looked back, turned around or walked on this coming
## turn, or null if there is none.
static func next_danger(room: RoomState, enemy: EnemyState) -> Variant:
	if enemy.kind == EnemyState.Kind.PATROL and enemy.mode == EnemyState.Mode.CALM and room.distracted == 0:
		return _patrol_danger(room, enemy)
	var tile := enemy.pos + enemy.facing_before
	if (room.distracted != 1 or enemy.mode != EnemyState.Mode.CALM or enemy.facing == enemy.facing_before
			or tile == room.exit or _is_shut(room, tile, enemy.pos)):
		return null
	return tile


## The tiles an enemy walks onto and watches after this coming turn, if the hero keeps out of everyone's sight:
## it may walk on, turn round, look back from a noise or arrive somewhere and look to all sides. Nobody is caught
## there for sure, so these are tiles to watch out for and not skulls. Empty for one that chases
## the hero, since where that goes depends on the hero, and for the bull.
static func next_watch(room: RoomState, watcher: EnemyState) -> Array[Vector2i]:
	if watcher.mode == EnemyState.Mode.CHASING or watcher.kind == EnemyState.Kind.BULL:
		return []
	var next := room.copy()
	if room.plates.has(room.hero):
		next.gates = {}
		next.fence_gates = {}
	next.hero = NOWHERE
	for enemy: EnemyState in next.enemies.duplicate():
		if not enemy in next.enemies:
			continue
		_act(next, enemy)
		_close_gates(next)
		if enemy.id == watcher.id:
			if not enemy in next.enemies:
				return []
			var tiles: Array[Vector2i] = []
			if next.looked.has(enemy.id):
				# Where it was called to, or where it lost the hero, it looks down all four lines.
				for direction in LOOK_ORDER:
					tiles.append_array(_line(next, enemy.pos, direction))
			else:
				# By then a noise has worn off one turn further.
				next.distracted = maxi(room.distracted - 1, 0)
				tiles = watched_tiles(next, enemy)
			# The tile it walks onto: whoever stands there is in its way and is seen.
			if enemy.pos != watcher.pos:
				tiles.push_front(enemy.pos)
			return tiles
	return []


## In front of a patrol once it has walked on, or turned around because it can't. The enemies before
## it have their turn first.
static func _patrol_danger(room: RoomState, patrol: EnemyState) -> Variant:
	var next := room.copy()
	# If the hero holds a gate open, it stays open.
	if room.plates.has(room.hero):
		next.gates = {}
		next.fence_gates = {}
	next.hero = NOWHERE
	for enemy: EnemyState in next.enemies.duplicate():
		if not enemy in next.enemies:
			continue
		if enemy.id == patrol.id:
			if not _advance(next, enemy):
				enemy.facing = -enemy.facing
			var tile := enemy.pos + enemy.facing
			var blocked := tile == next.exit or _is_shut(next, tile, enemy.pos) or _enemy_at(next, tile) != null
			return null if blocked else tile
		_act(next, enemy)
		_close_gates(next)
	return null


## Pairs of enemies that stand face to face, each on its way back to its post and each in the
## other's way: neither gets past. A patrol turns around instead, so it never takes part.
static func blocking_each_other(room: RoomState) -> Array[Array]:
	var pairs: Array[Array] = []
	for one in room.enemies:
		for other in room.enemies:
			if (one.id < other.id and one.pos + one.facing == other.pos and other.pos + other.facing == one.pos
					and one.pos != one.post and other.pos != other.post
					and one.kind != EnemyState.Kind.PATROL and other.kind != EnemyState.Kind.PATROL
					and one.mode == EnemyState.Mode.CALM and other.mode == EnemyState.Mode.CALM):
				pairs.append([one, other])
	return pairs


## The gates that knock you out if you are in them at the end of this turn, because an enemy is
## about to step off the plate.
static func deadly_gates(room: RoomState) -> Array[Vector2i]:
	var deadly: Array[Vector2i] = []
	for gate: Vector2i in room.gates:
		var away := (gate - room.hero).abs()
		# If only you hold it open, it matters no sooner than when you could step in.
		if (is_closed(room, gate) or _enemy_at(room, gate) != null
				or (room.plates.has(room.hero) and away.x + away.y > room.stride)):
			continue
		var next := room.copy()
		next.hero = gate
		_close_gates(next)
		if next.status == RoomState.Status.PLAYING:
			_end_turn(next)
		if next.status == RoomState.Status.DEAD and next.caught_by < 0:
			deadly.append(gate)
	return deadly


## The tiles an enemy is watching, nearest first, so the game can show them.
## Leaves out the exit, because reaching it always wins.
static func watched_tiles(room: RoomState, enemy: EnemyState) -> Array[Vector2i]:
	if enemy.kind == EnemyState.Kind.BULL:
		return _tiles_of_bull(room, enemy)
	return _line(room, enemy.pos, enemy.facing, _sees_far(room, enemy))


## The tiles you see from here in this direction, or only the first of them. Without the exit.
static func _line(room: RoomState, from: Vector2i, direction: Vector2i, far := true) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var pos := from + direction
	while not _is_wall(room, pos, pos - direction) and _enemy_at(room, pos) == null:
		if pos != room.exit and not room.molten.has(pos):
			tiles.append(pos)
		if not far:
			break
		pos += direction
	return tiles


## All four lines it looks down, or only the one it is about to charge along.
static func _tiles_of_bull(room: RoomState, bull: EnemyState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if bull.stuck > 0 or is_dazed(room, bull):
		return tiles
	for direction in LOOK_ORDER:
		if bull.mode == EnemyState.Mode.CHASING and direction != bull.facing:
			continue
		var pos := bull.pos + direction
		while not _is_wall(room, pos, pos - direction) and _enemy_at(room, pos) == null and pos != room.exit:
			if not room.molten.has(pos):
				tiles.append(pos)
			pos += direction
	return tiles


## Whoever calls this has made sure that the way is free, or that the enemy there has its back to the hero.
static func _move_hero(room: RoomState, direction: Vector2i) -> void:
	var to := room.hero + direction
	var enemy := _enemy_at(room, to)
	if enemy != null:
		if enemy.is_armoured():
			_turn_on_hero(room, enemy)
			return
		_hit(room, enemy)
		# An enemy that is still up is in the way.
		if enemy.hits > 0:
			if enemy.kind == EnemyState.Kind.RINGER:
				_startle(room, enemy)
			return
	_wear_down(room, room.hero)
	room.hero = to


## The rest of a dash. Every tile on the way counts, and it ends early at the exit, a wall, or the
## front or side of an enemy.
static func _run_on(room: RoomState, direction: Vector2i) -> void:
	for i in room.stride - 1:
		if not room.hurt.is_empty():
			return
		var enemy := _enemy_at(room, room.hero + direction)
		if (room.hero == room.exit or _is_shut(room, room.hero + direction, room.hero)
				or (enemy != null and enemy.facing != direction)):
			return
		if room.spikes_up() and room.spikes.has(room.hero):
			room.status = RoomState.Status.DEAD
			return
		for other in room.enemies:
			if other.kind == EnemyState.Kind.BULL:
				continue
			if _strikes(room, other):
				_catch_hero(room, other)
				return
			_notice(room, other)
		_move_hero(room, direction)
		_close_gates(room)


## Beats an enemy, or takes one of its hits. That shakes the bull loose at once.
static func _hit(room: RoomState, enemy: EnemyState) -> void:
	enemy.hits -= 1
	if enemy.hits < 1:
		room.enemies.erase(enemy)
		room.beaten[enemy.id] = enemy.pos
		return
	room.hurt[enemy.id] = enemy.pos
	enemy.mode = EnemyState.Mode.CALM
	enemy.stuck = 0


## A stab in the Warden's armour does nothing but tell him where you are. He turns round, and that
## takes him his turn.
static func _turn_on_hero(room: RoomState, warden: EnemyState) -> void:
	room.hurt[warden.id] = warden.pos
	warden.facing = -warden.facing
	_start_chase(room, warden)


## A gate that comes up under the Warden takes armour off him and breaks. He stays where he is and
## looks round for you, which takes him his turn if he still had it.
static func _break_gate(room: RoomState, warden: EnemyState) -> void:
	room.broken = room.broken.duplicate()
	room.broken[warden.pos] = true
	_hit(room, warden)
	if warden in room.enemies:
		_look_around(room, warden)


## The bull turns to the hero in any straight line and lowers its head. The turn after, it runs
## that way until something stops it, and is stuck there for a while.
static func _act_bull(room: RoomState, bull: EnemyState) -> void:
	if is_dazed(room, bull):
		if room.distracted == 1:
			_look_back(room, bull)
		return
	if bull.mode == EnemyState.Mode.CHASING:
		bull.mode = EnemyState.Mode.CALM
		bull.stuck = STUCK
		while true:
			if _hero_at(room, bull.pos + bull.facing):
				_catch_hero(room, bull)
				return
			if not _advance(room, bull):
				return
	bull.stuck = maxi(0, bull.stuck - 1)
	if bull.stuck > 0:
		return
	for direction in LOOK_ORDER:
		if _sees_hero(room, bull, direction):
			bull.facing = direction
			_start_chase(room, bull)
			return


## The way the Bell Ringer sets out from this tile: away from the wall at his back, or else the
## way he can walk furthest.
static func away_from_wall(room: RoomState, pos: Vector2i) -> Vector2i:
	var ways: Array[Vector2i] = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]
	for direction in ways:
		if (_is_wall(room, pos - direction, pos) and not _is_wall(room, pos + direction, pos)
				and pos + direction != room.exit):
			return direction
	var best := Vector2i.DOWN
	var most := 0
	for direction in ways:
		var length := 0
		var tile := pos + direction
		while not _is_wall(room, tile, tile - direction) and tile != room.exit:
			length += 1
			tile += direction
		if length > most:
			most = length
			best = direction
	return best


## A stab in the back makes the Bell Ringer spin round to the hero and ring. A guard comes in by
## the door, and everyone comes to where the hero stands.
static func _startle(room: RoomState, ringer: EnemyState) -> void:
	ringer.facing = -ringer.facing
	ringer.facing_before = ringer.facing
	_send_guard(room, 100 + RINGER_HITS - ringer.hits)
	_ring(room, ringer)


## A guard comes in on the tile by the door, or as near to it as there is room. That tile is its post.
static func _send_guard(room: RoomState, id: int) -> void:
	var seen := {room.entry: true}
	var queue: Array[Vector2i] = [room.entry]
	var index := 0
	while index < queue.size():
		var tile := queue[index]
		index += 1
		if tile != room.hero and _enemy_at(room, tile) == null:
			var guard := EnemyState.new()
			guard.id = id
			guard.kind = EnemyState.Kind.GUARD
			guard.pos = tile
			guard.facing = away_from_wall(room, tile)
			guard.facing_before = guard.facing
			guard.post = tile
			guard.post_facing = guard.facing
			room.enemies.append(guard)
			return
		for direction in LOOK_ORDER:
			var to := tile + direction
			if not seen.has(to) and not _is_shut(room, to, tile) and to != room.exit:
				seen[to] = true
				queue.append(to)


## He never leaves his place. If he sees the hero down his line he rings, and everyone else comes
## to that tile. Whoever stands right in front of him is caught.
static func _act_ringer(room: RoomState, ringer: EnemyState) -> void:
	# Right after a hit he still has to find his feet.
	if room.hurt.has(ringer.id):
		return
	if is_dazed(room, ringer):
		if room.distracted == 1:
			ringer.facing = ringer.facing_before
		return
	if _hero_at(room, ringer.pos + ringer.facing):
		_catch_hero(room, ringer)
		return
	ringer.mode = EnemyState.Mode.CALM
	if _sees_hero(room, ringer, ringer.facing):
		_ring(room, ringer)


## Everyone who is not chasing the hero already comes to where the hero is now.
static func _ring(room: RoomState, ringer: EnemyState) -> void:
	_start_chase(room, ringer)
	for other in room.enemies:
		if other != ringer and other.mode != EnemyState.Mode.CHASING:
			other.mode = EnemyState.Mode.CALLED
			other.target = room.hero
			other.heading = Vector2i.ZERO


## On its way to where the bell or a noise sent it, by the shortest path. It chases the hero as soon as it
## sees them, and looks around once it is there.
static func _answer(room: RoomState, enemy: EnemyState) -> void:
	if _notice(room, enemy):
		_advance(room, enemy)
		_notice(room, enemy)
		return
	var from := enemy.pos
	_walk_to(room, enemy, enemy.target)
	if _notice(room, enemy):
		return
	# It waits behind someone who is on the way too. Anything else in the way makes it give up.
	var ahead := _enemy_at(room, enemy.pos + enemy.facing)
	if enemy.pos == from and ahead != null and ahead.mode == EnemyState.Mode.CALLED:
		return
	if enemy.pos == enemy.target or enemy.pos == from:
		_look_around(room, enemy)


static func _act(room: RoomState, enemy: EnemyState) -> void:
	if enemy.kind == EnemyState.Kind.BULL:
		_act_bull(room, enemy)
		return
	if enemy.kind == EnemyState.Kind.RINGER:
		_act_ringer(room, enemy)
		return
	if enemy.kind == EnemyState.Kind.WARDEN and room.hurt.has(enemy.id):
		return
	if is_dazed(room, enemy):
		# Too slow to follow, but it keeps watching where the hero goes.
		if _notice(room, enemy):
			return
		if enemy.mode == EnemyState.Mode.CHASING:
			_lose_sight(room, enemy)
		elif room.distracted == 1:
			_look_back(room, enemy)
		return
	if _strikes(room, enemy):
		_catch_hero(room, enemy)
		return
	if enemy.mode == EnemyState.Mode.CALLED:
		_answer(room, enemy)
	elif enemy.kind in [EnemyState.Kind.HUNTER, EnemyState.Kind.WARDEN] or enemy.mode != EnemyState.Mode.CALM:
		_hunt(room, enemy)
	elif enemy.kind == EnemyState.Kind.GUARD:
		_return_to_post(room, enemy)
	else:
		if not _advance(room, enemy):
			enemy.facing = -enemy.facing
		if _hero_at(room, enemy.pos + enemy.facing):
			_catch_hero(room, enemy)


## The distraction wears off. Like a patrol that turns around, it strikes at once.
static func _look_back(room: RoomState, enemy: EnemyState) -> void:
	enemy.facing = enemy.facing_before
	if _hero_at(room, enemy.pos + enemy.facing):
		_catch_hero(room, enemy)
	else:
		_notice(room, enemy)


## Whether the hero is right in front of an enemy that can strike.
static func _strikes(room: RoomState, enemy: EnemyState) -> bool:
	return _hero_at(room, enemy.pos + enemy.facing) and not is_dazed(room, enemy)


static func _catch_hero(room: RoomState, enemy: EnemyState) -> void:
	room.status = RoomState.Status.DEAD
	if room.caught_by < 0:
		room.caught_by = enemy.id


static func _hunt(room: RoomState, enemy: EnemyState) -> void:
	if _notice(room, enemy):
		_advance(room, enemy)
		_notice(room, enemy)
		return
	if enemy.mode == EnemyState.Mode.CALM:
		_return_to_post(room, enemy)
		return
	if enemy.mode == EnemyState.Mode.CHASING:
		_lose_sight(room, enemy)
	if enemy.pos == enemy.target:
		_look_around(room, enemy)
		return
	# The target was seen straight ahead, so walking forward always leads to it.
	var ahead := enemy.pos + enemy.facing
	if not _advance(room, enemy) and (room.molten.has(ahead) or _gate_ahead(room, enemy.pos, ahead)):
		# A gate closed in front of it, or the floor is gone, so it gives up here.
		enemy.target = enemy.pos
		_look_around(room, enemy)
		return
	if enemy.pos == enemy.target and enemy.heading != Vector2i.ZERO:
		enemy.facing = enemy.heading
		enemy.heading = Vector2i.ZERO
		_notice(room, enemy)


## It saw the hero step out of its line, so it knows which way to turn.
static func _lose_sight(room: RoomState, enemy: EnemyState) -> void:
	# The same question as _hero_at, of the four tiles around.
	if not room.asked.is_empty():
		for direction in LOOK_ORDER:
			_ask(room, enemy.target + direction)
	var left := room.hero - enemy.target
	enemy.heading = left if left.length_squared() == 1 else Vector2i.ZERO
	enemy.mode = EnemyState.Mode.LOST


static func _return_to_post(room: RoomState, enemy: EnemyState) -> void:
	# It can also lose the hero on its own post, and then only has to turn back.
	if enemy.pos == enemy.post and enemy.facing == enemy.post_facing:
		return
	if enemy.pos != enemy.post:
		_walk_to(room, enemy, enemy.post, true)
	if enemy.pos == enemy.post:
		enemy.facing = enemy.post_facing
	_notice(room, enemy)


## One step along a shortest path. Prefers to keep going the way it faces. The way goes around the
## Bell Ringer, who never moves aside, or up to him if there is no other. With `around_posted` the same
## goes for whoever stands at its post. Two that are both on their way still block each other.
static func _walk_to(room: RoomState, enemy: EnemyState, goal: Vector2i, around_posted := false) -> void:
	var steps := {}
	if around_posted:
		steps = _steps_to(room, goal, enemy.pos, true, -1, true)
	if not steps.has(enemy.pos):
		steps = _steps_to(room, goal, enemy.pos, true)
	if not steps.has(enemy.pos):
		steps = _steps_to(room, goal, enemy.pos, false)
	var options: Array[Vector2i] = [enemy.facing]
	options.append_array(LOOK_ORDER)
	if not steps.has(enemy.pos):
		# Shut out by a gate, so it waits where it is.
		options.clear()
	for direction in options:
		if steps.get(enemy.pos + direction, -1) == steps.get(enemy.pos, 0) - 1:
			enemy.facing = direction
			if not _hero_at(room, enemy.pos + direction):
				_advance(room, enemy)
			break


## How far every tile is from the goal, at least up to where the walker is.
static func _steps_to(room: RoomState, goal: Vector2i, walker: Vector2i, around_ringer: bool, most := -1,
		around_posted := false) -> Dictionary:
	var steps := {goal: 0}
	var queue: Array[Vector2i] = [goal]
	var index := 0
	while index < queue.size() and not steps.has(walker):
		var pos := queue[index]
		index += 1
		if steps[pos] == most:
			continue
		for direction in LOOK_ORDER:
			var to := pos + direction
			if steps.has(to) or _is_shut(room, to, pos) or to == room.exit:
				continue
			var other := _enemy_at(room, to)
			if around_ringer and other != null and other.kind == EnemyState.Kind.RINGER:
				continue
			if around_posted and other != null and to != walker and _is_posted(other):
				continue
			steps[to] = steps[pos] + 1
			queue.append(to)
	return steps


## Stands at its post with no reason to leave it, so it won't get out of anyone's way.
static func _is_posted(enemy: EnemyState) -> bool:
	return (enemy.kind in [EnemyState.Kind.GUARD, EnemyState.Kind.HUNTER] and enemy.pos == enemy.post
		and enemy.mode == EnemyState.Mode.CALM)


## Starts or continues the chase if the hero is in view. Whoever does not see far still does not miss
## the hero right in front.
static func _notice(room: RoomState, enemy: EnemyState) -> bool:
	if not _hero_at(room, enemy.pos + enemy.facing) and not _sees_far(room, enemy):
		return false
	if not _sees_hero(room, enemy, enemy.facing):
		return false
	_start_chase(room, enemy)
	return true


static func _start_chase(room: RoomState, enemy: EnemyState) -> void:
	enemy.mode = EnemyState.Mode.CHASING
	enemy.target = room.hero
	enemy.heading = Vector2i.ZERO


static func _look_around(room: RoomState, enemy: EnemyState) -> void:
	room.looked[enemy.id] = enemy.facing
	for direction in LOOK_ORDER:
		if _sees_hero(room, enemy, direction):
			enemy.facing = direction
			_start_chase(room, enemy)
			return
	enemy.mode = EnemyState.Mode.CALM


## Hunters and the Warden always look down the whole line. Others only do while they chase. A distraction shortens
## nobody's sight, except that of the Bell Ringer.
static func _sees_far(room: RoomState, enemy: EnemyState) -> bool:
	if enemy.kind == EnemyState.Kind.RINGER:
		return not is_dazed(room, enemy)
	return (enemy.kind == EnemyState.Kind.HUNTER or enemy.kind == EnemyState.Kind.WARDEN
		or enemy.mode != EnemyState.Mode.CALM)


static func _advance(room: RoomState, enemy: EnemyState) -> bool:
	var to := enemy.pos + enemy.facing
	if _is_shut(room, to, enemy.pos) or to == room.exit or _enemy_at(room, to) != null:
		return false
	_wear_down(room, enemy.pos)
	enemy.pos = to
	return true


static func _sees_hero(room: RoomState, enemy: EnemyState, direction: Vector2i) -> bool:
	var pos := enemy.pos + direction
	while not _is_wall(room, pos, pos - direction) and _enemy_at(room, pos) == null:
		if _hero_at(room, pos):
			return true
		pos += direction
	return false


static func _trigger_spikes(room: RoomState, rising: bool) -> void:
	if room.spikes.is_empty():
		return
	for enemy: EnemyState in room.enemies.duplicate():
		# A bull that survived the spikes when they rose is not hit again until the next time.
		var again := enemy.kind == EnemyState.Kind.BULL and not rising and enemy.stuck < STUCK
		if room.spikes.has(enemy.pos) and not again and not enemy.is_armoured():
			_hit(room, enemy)
	if room.spikes.has(room.hero):
		room.status = RoomState.Status.DEAD


## A gate comes up as soon as the last one steps off a plate, and knocks out whoever is in it.
static func _close_gates(room: RoomState) -> void:
	# Asked after every move of everyone, and most rooms have no gate on a tile.
	if room.gates.is_empty():
		return
	# And in a room that has one, nearly always nobody stands in it.
	var someone := room.gates.has(room.hero)
	for enemy in room.enemies:
		someone = someone or room.gates.has(enemy.pos)
	if not someone:
		return
	for enemy: EnemyState in room.enemies.duplicate():
		if not is_closed(room, enemy.pos):
			continue
		if enemy.is_armoured():
			_break_gate(room, enemy)
		else:
			_hit(room, enemy)
	if is_closed(room, room.hero):
		room.status = RoomState.Status.DEAD


## A closed gate is a wall in every way. It is open while anyone stands on a plate.
## Without a plate in the room, it opens when the boss is beaten. A broken one stays open.
static func is_closed(room: RoomState, gate: Vector2i) -> bool:
	return room.gates.has(gate) and not room.broken.has(gate) and gates_closed(room)


## The Warden has the key to the way out: it is shut for as long as he is up.
static func is_exit_shut(room: RoomState) -> bool:
	for enemy in room.enemies:
		if enemy.kind == EnemyState.Kind.WARDEN:
			return true
	return false


## All gates of a room open and shut together: the ones on a tile and the ones between tiles.
static func gates_closed(room: RoomState) -> bool:
	if room.plates.has(room.hero):
		return false
	if room.plates.is_empty():
		return room.enemies.any(func(enemy: EnemyState) -> bool: return enemy.is_boss())
	for enemy in room.enemies:
		if room.plates.has(enemy.pos):
			return false
	return true


## Whether nobody can go from one tile to the one next to it: they can't look there either, or it
## is open lava.
static func _is_shut(room: RoomState, pos: Vector2i, from: Vector2i) -> bool:
	return room.molten.has(pos) or _is_wall(room, pos, from)


## Someone steps off this tile. If it is crust, it cracks, or melts away if it was cracked already.
static func _wear_down(room: RoomState, tile: Vector2i) -> void:
	if not room.crust.has(tile):
		return
	# Earlier states share the sets, so they are never changed themselves.
	if room.crust[tile] == 2 and not room.cracked.has(tile):
		room.cracked = room.cracked.merged({tile: true})
	else:
		room.molten = room.molten.merged({tile: true})


## Whether nobody can go or look from one tile to the one next to it: because that one is a wall,
## or because of what stands between the two.
static func _is_wall(room: RoomState, pos: Vector2i, from: Vector2i) -> bool:
	if pos.x < 0 or pos.y < 0 or pos.x >= room.size.x or pos.y >= room.size.y or room.walls.has(pos):
		return true
	if pos == room.exit and is_exit_shut(room):
		return true
	# The same answer as the line below gives, sooner, for all the rooms with nothing between tiles.
	if room.fences.is_empty() and room.fence_gates.is_empty():
		return is_closed(room, pos)
	return room.fences.has(RoomState.between(from, pos)) or _gate_ahead(room, from, pos)


## Whether a gate that is shut keeps someone from going to the tile next to them.
static func _gate_ahead(room: RoomState, from: Vector2i, to: Vector2i) -> bool:
	return is_closed(room, to) or (room.fence_gates.has(RoomState.between(from, to)) and gates_closed(room))


static func _enemy_at(room: RoomState, pos: Vector2i) -> EnemyState:
	for enemy in room.enemies:
		if enemy.pos == pos:
			return enemy
	return null
