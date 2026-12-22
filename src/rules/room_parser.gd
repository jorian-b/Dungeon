class_name RoomParser
extends RefCounted
## Turns a room text file into a RoomState. One character is one tile.

const MAX_SIZE := Vector2i(5, 7)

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
}

static var last_error := ""


## Returns null and sets last_error if the text is not a valid room.
static func parse(text: String) -> RoomState:
	last_error = ""
	var clean := text.replace("\r", "").strip_edges()
	if clean == "":
		return _fail("The room is empty.")
	var rows := clean.split("\n")
	var room := RoomState.new()
	room.size = Vector2i(rows[0].length(), rows.size())
	if room.size.x > MAX_SIZE.x or room.size.y > MAX_SIZE.y:
		return _fail("The room is %s, but the largest size is %s." % [room.size, MAX_SIZE])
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
	return room


static func _make_enemy(symbol: String, pos: Vector2i, id: int) -> EnemyState:
	var enemy := EnemyState.new()
	enemy.id = id
	enemy.kind = ENEMIES[symbol][0]
	enemy.facing = ENEMIES[symbol][1]
	enemy.pos = pos
	enemy.target = pos
	return enemy


static func _fail(message: String) -> RoomState:
	last_error = message
	return null
