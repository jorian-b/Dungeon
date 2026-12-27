class_name RoomParser
extends RefCounted
## Turns a room text file into a RoomState. One character is one tile.
## After an empty line, a room can list ability uses, such as "shadow_step 1". A room made for
## another character than the rogue says so, such as "hero two_tiles".

## The size of the rooms of the game.
const MAX_SIZE := Vector2i(5, 7)
## The largest room that can be played: one that a player built can be twice as large.
const LARGEST := Vector2i(10, 14)

const ENEMIES := {
	"U": [EnemyState.Kind.GUARD, Vector2i.UP],
	"R": [EnemyState.Kind.GUARD, Vector2i.RIGHT],
	"D": [EnemyState.Kind.GUARD, Vector2i.DOWN],
	"L": [EnemyState.Kind.GUARD, Vector2i.LEFT],
	"u": [EnemyState.Kind.PATROL, Vector2i.UP],
	"r": [EnemyState.Kind.PATROL, Vector2i.RIGHT],
	"d": [EnemyState.Kind.PATROL, Vector2i.DOWN],
	"l": [EnemyState.Kind.PATROL, Vector2i.LEFT],
	"^": [EnemyState.Kind.HUNTER, Vector2i.UP],
	">": [EnemyState.Kind.HUNTER, Vector2i.RIGHT],
	"v": [EnemyState.Kind.HUNTER, Vector2i.DOWN],
	"<": [EnemyState.Kind.HUNTER, Vector2i.LEFT],
	"B": [EnemyState.Kind.BULL, Vector2i.DOWN],
	# He looks away from the wall behind him.
	"T": [EnemyState.Kind.RINGER, Vector2i.DOWN],
	# So does he.
	"W": [EnemyState.Kind.WARDEN, Vector2i.DOWN],
}

static var last_error := ""


## Returns null and sets last_error if the text is not a valid room.
static func parse(text: String) -> RoomState:
	last_error = ""
	var clean := text.replace("\r", "").strip_edges()
	if clean == "":
		return _fail("The room is empty.")
	var parts := clean.split("\n\n")
	var rows := parts[0].split("\n")
	var room := RoomState.new()
	room.size = Vector2i(rows[0].length(), rows.size())
	if room.size.x > LARGEST.x or room.size.y > LARGEST.y:
		return _fail("The room is %s, but the largest size is %s." % [room.size, LARGEST])
	var heroes := 0
	var exits := 0
	for y in rows.size():
		if rows[y].length() != room.size.x:
			return _fail("Row %d has a different length than row 1." % (y + 1))
		for x in room.size.x:
			var pos := Vector2i(x, y)
			var symbol := rows[y][x]
			match symbol:
				".":
					pass
				"#":
					room.walls[pos] = true
				"x":
					room.spikes[pos] = true
				"o":
					room.plates[pos] = true
				"=":
					room.gates[pos] = true
				"S":
					room.hero = pos
					heroes += 1
				"E":
					room.exit = pos
					exits += 1
				_:
					if not ENEMIES.has(symbol):
						return _fail("Unknown tile '%s' in row %d, column %d." % [symbol, y + 1, x + 1])
					room.enemies.append(_make_enemy(symbol, pos, room.enemies.size()))
	if heroes != 1 or exits != 1:
		return _fail("A room needs one S and one E, but has %d and %d." % [heroes, exits])
	for enemy in room.enemies:
		if enemy.kind == EnemyState.Kind.BULL:
			enemy.hits = Rules.BULL_HITS
		elif enemy.is_boss():
			enemy.hits = Rules.RINGER_HITS if enemy.kind == EnemyState.Kind.RINGER else Rules.WARDEN_HITS
			enemy.facing = Rules.away_from_wall(room, enemy.pos)
			enemy.post_facing = enemy.facing
			if enemy.kind == EnemyState.Kind.RINGER:
				enemy.stuck = Rules.toll_every(enemy)
				enemy.rested = true
	if parts.size() > 1 and not _read_kit(room, parts[1]):
		return null
	room.kit = Vector3i(room.shadow_steps, room.distracts, room.noises)
	return room


static func _read_kit(room: RoomState, text: String) -> bool:
	for line in text.split("\n"):
		var words := line.strip_edges().split(" ")
		if words.size() == 2 and words[0] == "hero" and Heroes.ALL.has(words[1]):
			Heroes.enter(room, words[1])
			continue
		if words[0] == "divider":
			if not _read_divider(room, words):
				last_error = "'%s' should be a divider: where, right or down, and wall or gate." % line
				return false
			continue
		if words.size() != 2 or not words[1].is_valid_int() or words[1].to_int() < 0:
			last_error = "'%s' should be an ability and a number." % line
			return false
		match words[0]:
			"shadow_step":
				room.shadow_steps = words[1].to_int()
			"distract":
				room.distracts = words[1].to_int()
			"noise":
				room.noises = words[1].to_int()
			_:
				last_error = "Unknown ability '%s'." % words[0]
				return false
	return true


## "divider 2 3 right wall": between tile 2,3 and the one on its right. Or "down", or "gate".
static func _read_divider(room: RoomState, words: PackedStringArray) -> bool:
	if words.size() != 5 or not words[1].is_valid_int() or not words[2].is_valid_int() \
			or not words[3] in ["right", "down"] or not words[4] in ["wall", "gate"]:
		return false
	var tile := Vector2i(words[1].to_int(), words[2].to_int())
	var other := tile + (Vector2i.RIGHT if words[3] == "right" else Vector2i.DOWN)
	var inside := Rect2i(Vector2i.ZERO, room.size)
	if not inside.has_point(tile) or not inside.has_point(other):
		return false
	var edge := RoomState.between(tile, other)
	room.fences.erase(edge)
	room.fence_gates.erase(edge)
	(room.fences if words[4] == "wall" else room.fence_gates)[edge] = true
	return true


static func _make_enemy(symbol: String, pos: Vector2i, id: int) -> EnemyState:
	var enemy := EnemyState.new()
	enemy.id = id
	enemy.kind = ENEMIES[symbol][0]
	enemy.facing = ENEMIES[symbol][1]
	enemy.pos = pos
	enemy.target = pos
	enemy.post = pos
	enemy.post_facing = enemy.facing
	return enemy


static func _fail(message: String) -> RoomState:
	last_error = message
	return null
