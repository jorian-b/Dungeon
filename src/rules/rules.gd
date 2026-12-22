class_name Rules
extends RefCounted
## The rules of a turn. No randomness: the same moves always give the same result.

const WAIT := Vector2i.ZERO
const LOOK_ORDER: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


## Does any action and returns the new state, or null if it is not allowed.
static func perform(state: RoomState, action: HeroAction) -> RoomState:
	match action.kind:
		HeroAction.Kind.SHADOW_STEP:
			return _shadow_step(state, action.enemy_id)
		HeroAction.Kind.DISTRACT:
			return _distract(state, action.direction)
	return step(state, action.direction)


## Only from stealth: no hunter may be chasing or looking for the hero.
static func can_shadow_step(state: RoomState) -> bool:
	return state.status == RoomState.Status.PLAYING and state.enemies.all(
		func(enemy: EnemyState) -> bool: return enemy.mode == EnemyState.Mode.CALM)


## Where a shadow step to this enemy lands, or null if it is not possible.
static func shadow_step_target(state: RoomState, enemy: EnemyState) -> Variant:
	var to := enemy.pos - enemy.facing
	if _is_wall(state, to) or to == state.exit or to == state.hero or _enemy_at(state, to) != null:
		return null
	return to


## Plays one turn and returns the new state, or null if the action is not allowed.
## WAIT or a direction. The given state is never changed.
static func step(state: RoomState, action: Vector2i) -> RoomState:
	if state.status != RoomState.Status.PLAYING:
		return null
	var next := state.copy()
	if action != WAIT and not _move_hero(next, action):
		return null
	if next.hero == next.exit:
		next.status = RoomState.Status.WON
		return next
	_end_turn(next)
	return next


## Does not use a turn, so the hero can backstab before the enemy moves on.
static func _shadow_step(state: RoomState, enemy_id: int) -> RoomState:
	if state.shadow_steps < 1 or not can_shadow_step(state):
		return null
	for enemy in state.enemies:
		if enemy.id == enemy_id:
			var to: Variant = shadow_step_target(state, enemy)
			if to == null:
				return null
			var next := state.copy()
			next.hero = to
			next.shadow_steps -= 1
			return next
	return null


## Every enemy looks one way and stands still for this turn and the next.
static func _distract(state: RoomState, direction: Vector2i) -> RoomState:
	if state.status != RoomState.Status.PLAYING or state.distracts < 1 or state.enemies.is_empty():
		return null
	var next := state.copy()
	next.distracts -= 1
	next.distracted = 2
	for enemy in next.enemies:
		enemy.facing = direction
		enemy.mode = EnemyState.Mode.CALM
		enemy.target = enemy.pos
		enemy.heading = Vector2i.ZERO
	_end_turn(next)
	return next


static func _end_turn(room: RoomState) -> void:
	for enemy in room.enemies:
		_act(room, enemy)
	room.distracted = maxi(0, room.distracted - 1)
	room.turn += 1
	if room.spikes_up():
		_trigger_spikes(room)


## The tiles an enemy is watching, nearest first, so the game can show them.
## Leaves out the exit, because reaching it always wins.
static func watched_tiles(room: RoomState, enemy: EnemyState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var pos := enemy.pos + enemy.facing
	while not _is_wall(room, pos) and _enemy_at(room, pos) == null:
		if pos != room.exit:
			tiles.append(pos)
		if enemy.kind != EnemyState.Kind.HUNTER or room.distracted > 0:
			break
		pos += enemy.facing
	return tiles


static func _move_hero(room: RoomState, direction: Vector2i) -> bool:
	var to := room.hero + direction
	if _is_wall(room, to):
		return false
	var enemy := _enemy_at(room, to)
	if enemy != null:
		if enemy.facing != direction:
			return false
		room.enemies.erase(enemy)
		room.beaten[enemy.id] = enemy.pos
	room.hero = to
	return true


static func _act(room: RoomState, enemy: EnemyState) -> void:
	if enemy.pos + enemy.facing == room.hero:
		room.status = RoomState.Status.DEAD
		return
	if room.distracted > 0:
		return
	match enemy.kind:
		EnemyState.Kind.PATROL:
			if not _advance(room, enemy):
				enemy.facing = -enemy.facing
		EnemyState.Kind.HUNTER:
			_hunt(room, enemy)


static func _hunt(room: RoomState, enemy: EnemyState) -> void:
	if _notice(room, enemy):
		_advance(room, enemy)
		_notice(room, enemy)
		return
	if enemy.mode == EnemyState.Mode.CALM:
		return
	if enemy.mode == EnemyState.Mode.CHASING:
		# It saw the hero step out of its line, so it knows which way to turn.
		var left := room.hero - enemy.target
		enemy.heading = left if left.length_squared() == 1 else Vector2i.ZERO
		enemy.mode = EnemyState.Mode.LOST
	if enemy.pos == enemy.target:
		_look_around(room, enemy)
		return
	# The target was seen straight ahead, so walking forward always leads to it.
	_advance(room, enemy)
	if enemy.pos == enemy.target and enemy.heading != Vector2i.ZERO:
		enemy.facing = enemy.heading
		enemy.heading = Vector2i.ZERO
		_notice(room, enemy)


## Starts or continues the chase if the hero is in view.
static func _notice(room: RoomState, enemy: EnemyState) -> bool:
	if not _sees_hero(room, enemy, enemy.facing):
		return false
	enemy.mode = EnemyState.Mode.CHASING
	enemy.target = room.hero
	enemy.heading = Vector2i.ZERO
	return true


static func _look_around(room: RoomState, enemy: EnemyState) -> void:
	for direction in LOOK_ORDER:
		if _sees_hero(room, enemy, direction):
			enemy.facing = direction
			_notice(room, enemy)
			return
	enemy.mode = EnemyState.Mode.CALM


static func _advance(room: RoomState, enemy: EnemyState) -> bool:
	var to := enemy.pos + enemy.facing
	if _is_wall(room, to) or to == room.exit or _enemy_at(room, to) != null:
		return false
	enemy.pos = to
	return true


static func _sees_hero(room: RoomState, enemy: EnemyState, direction: Vector2i) -> bool:
	var pos := enemy.pos + direction
	while not _is_wall(room, pos) and _enemy_at(room, pos) == null:
		if pos == room.hero:
			return true
		pos += direction
	return false


static func _trigger_spikes(room: RoomState) -> void:
	for enemy: EnemyState in room.enemies.duplicate():
		if room.spikes.has(enemy.pos):
			room.enemies.erase(enemy)
			room.beaten[enemy.id] = enemy.pos
	if room.spikes.has(room.hero):
		room.status = RoomState.Status.DEAD


static func _is_wall(room: RoomState, pos: Vector2i) -> bool:
	return room.walls.has(pos) or not Rect2i(Vector2i.ZERO, room.size).has_point(pos)


static func _enemy_at(room: RoomState, pos: Vector2i) -> EnemyState:
	for enemy in room.enemies:
		if enemy.pos == pos:
			return enemy
	return null
