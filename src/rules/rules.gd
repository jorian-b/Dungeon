class_name Rules
extends RefCounted
## The rules of a turn. No randomness: the same moves always give the same result.

const WAIT := Vector2i.ZERO
const LOOK_ORDER: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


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
	for enemy in next.enemies:
		_act(next, enemy)
	next.turn += 1
	if next.spikes_up():
		_trigger_spikes(next)
	return next


## The tiles an enemy is watching, nearest first, so the game can show them.
## Leaves out the exit, because reaching it always wins.
static func watched_tiles(room: RoomState, enemy: EnemyState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var pos := enemy.pos + enemy.facing
	while not _is_wall(room, pos) and _enemy_at(room, pos) == null:
		if pos != room.exit:
			tiles.append(pos)
		if enemy.kind != EnemyState.Kind.HUNTER:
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
	match enemy.kind:
		EnemyState.Kind.PATROL:
			if not _advance(room, enemy):
				enemy.facing = -enemy.facing
		EnemyState.Kind.HUNTER:
			_hunt(room, enemy)


static func _hunt(room: RoomState, enemy: EnemyState) -> void:
	if _sees_hero(room, enemy, enemy.facing):
		enemy.mode = EnemyState.Mode.CHASING
		enemy.target = room.hero
		_advance(room, enemy)
	elif enemy.mode == EnemyState.Mode.CALM:
		return
	elif enemy.pos != enemy.target:
		# The target was seen straight ahead, so walking forward always leads to it.
		enemy.mode = EnemyState.Mode.LOST
		_advance(room, enemy)
	else:
		_look_around(room, enemy)


static func _look_around(room: RoomState, enemy: EnemyState) -> void:
	for direction in LOOK_ORDER:
		if _sees_hero(room, enemy, direction):
			enemy.facing = direction
			enemy.target = room.hero
			enemy.mode = EnemyState.Mode.CHASING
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
